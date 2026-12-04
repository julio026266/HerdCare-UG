// Offline support: the last data seen is saved on the phone, and changes made
// without internet wait in a queue and are sent when the connection is back.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

typedef Op = Map<String, dynamic>;

class Offline {
  static late SharedPreferences prefs;

  /// false while the last request failed for lack of internet.
  static final online = ValueNotifier<bool>(true);

  /// Number of changes waiting to be sent.
  static final pending = ValueNotifier<int>(0);

  /// Changes the server refused while syncing (e.g. a rule no longer allows it).
  static final rejected = ValueNotifier<int>(0);

  static bool _flushing = false;

  static Future<void> init() async {
    prefs = await SharedPreferences.getInstance();
    pending.value = _queue().length;
  }

  static String _uid() => Supabase.instance.client.auth.currentUser?.id ?? 'signed-out';
  static String _cacheKey(String key) => 'cache:${_uid()}:$key';
  static String get _queueKey => 'queue:${_uid()}';

  static bool isNetworkError(Object e) {
    if (e is AuthRetryableFetchException) return true;
    return e is! PostgrestException && e is! AuthException && e is! StorageException && e is! FormatException;
  }

  // ---------------------------------------------------------------- cache

  static void save(String key, Object? data) => prefs.setString(_cacheKey(key), jsonEncode(data));

  static Object? load(String key) {
    final s = prefs.getString(_cacheKey(key));
    return s == null ? null : jsonDecode(s);
  }

  /// Fetches a list; without internet returns the copy saved last time.
  static Future<List<Map<String, dynamic>>> list(
      String key, Future<List<Map<String, dynamic>>> Function() fetch) async {
    try {
      final r = await fetch();
      save(key, r);
      _wentOnline();
      return r;
    } catch (e) {
      if (isNetworkError(e)) {
        online.value = false;
        final c = load(key);
        if (c is List) return c.cast<Map<String, dynamic>>();
      }
      rethrow;
    }
  }

  /// Fetches one row; without internet returns the copy saved last time.
  static Future<Map<String, dynamic>> one(String key, Future<Map<String, dynamic>> Function() fetch) async {
    try {
      final r = await fetch();
      save(key, r);
      _wentOnline();
      return r;
    } catch (e) {
      if (isNetworkError(e)) {
        online.value = false;
        final c = load(key);
        if (c is Map) return Map<String, dynamic>.from(c);
      }
      rethrow;
    }
  }

  static void _wentOnline() {
    online.value = true;
    if (pending.value > 0) unawaited(flush());
  }

  // ---------------------------------------------------------------- queue

  static List<Op> _queue() {
    final s = prefs.getString(_queueKey);
    if (s == null) return [];
    return (jsonDecode(s) as List).cast<Op>();
  }

  static Future<void> _saveQueue(List<Op> q) async {
    await prefs.setString(_queueKey, jsonEncode(q));
    pending.value = q.length;
  }

  static Op insertOp(String table, Map<String, dynamic> values) =>
      {'table': table, 'kind': 'insert', 'values': values, 'at': DateTime.now().toIso8601String()};

  static Op updateOp(String table, Map<String, dynamic> values,
          {Map<String, Object>? eq, String? inCol, List<Object?>? inVals}) =>
      {
        'table': table,
        'kind': 'update',
        'values': values,
        if (eq != null) 'eq': eq,
        if (inCol != null) 'in': {'col': inCol, 'vals': inVals},
        'at': DateTime.now().toIso8601String(),
      };

  static Op deleteOp(String table, Map<String, Object> eq) =>
      {'table': table, 'kind': 'delete', 'values': <String, dynamic>{}, 'eq': eq, 'at': DateTime.now().toIso8601String()};

  static Future<void> _run(Op op) async {
    final db = Supabase.instance.client;
    final table = op['table'] as String;
    final values = Map<String, dynamic>.from(op['values'] as Map);
    if (op['kind'] == 'insert') {
      await db.from(table).insert(values);
      return;
    }
    if (op['kind'] == 'delete') {
      var d = db.from(table).delete();
      for (final e in (op['eq'] as Map).entries) {
        d = d.eq(e.key as String, e.value as Object);
      }
      await d;
      return;
    }
    var q = db.from(table).update(values);
    final eq = op['eq'] as Map?;
    if (eq != null) {
      for (final e in eq.entries) {
        q = q.eq(e.key as String, e.value as Object);
      }
    }
    final inn = op['in'] as Map?;
    if (inn != null) q = q.inFilter(inn['col'] as String, inn['vals'] as List);
    await q;
  }

  /// Sends now, or keeps it for later when there is no internet.
  /// Returns true when sent now, false when saved for later. Throws when the server refuses it.
  static Future<bool> write(Op op) async {
    try {
      await _run(op);
      _wentOnline();
      return true;
    } catch (e) {
      if (isNetworkError(e)) {
        online.value = false;
        await _saveQueue(_queue()..add(op));
        return false;
      }
      rethrow;
    }
  }

  /// Sends waiting changes in order. Returns how many were sent.
  static Future<int> flush() async {
    if (_flushing) return 0;
    _flushing = true;
    var sent = 0;
    try {
      while (true) {
        final q = _queue();
        if (q.isEmpty) break;
        try {
          await _run(q.first);
          sent++;
          online.value = true;
        } catch (e) {
          if (isNetworkError(e)) {
            online.value = false;
            break;
          }
          rejected.value++;
        }
        final rest = _queue();
        if (rest.isNotEmpty) rest.removeAt(0);
        await _saveQueue(rest);
      }
    } finally {
      _flushing = false;
    }
    return sent;
  }
}
