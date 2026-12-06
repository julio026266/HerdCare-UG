// Phone reminders for vaccinations and deworming.
//
// The farm's pending vaccination, deworming and iron-injection tasks (made from the vaccination
// calendars and moved by the farm's records) are turned into notifications on the phone:
//   - the evening before (18:30): "Tomorrow: ..."
//   - the morning they are due (07:00 by default): "Today: ..."
//   - the next morning for anything late: "Late: ..."
// They are scheduled on the phone, so they ring even with no internet and the app closed.
// Every time the farm's tasks load (and after a record or a DONE), the schedule is rebuilt.
// If the app is not opened for a week, a "please open HerdCare" reminder rings, so the
// schedule never goes stale.
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'common.dart';
import 'i18n.dart';
import 'offline.dart';

class ReminderSettings {
  final bool on;
  final int hour; // morning reminder hour (0-23)
  final int minute;
  final bool eveBefore;
  final bool allTasks; // false: vaccines, deworming and iron injections only
  const ReminderSettings({this.on = true, this.hour = 7, this.minute = 0, this.eveBefore = true, this.allTasks = false});
}

class Reminders {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static const _healthTypes = ['vaccination', 'deworming', 'iron_injection'];

  static NotificationDetails _details(String body) => NotificationDetails(
        android: AndroidNotificationDetails(
          'herdcare_vaccines',
          'Vaccination reminders',
          channelDescription: 'Vaccinations and deworming due on your farm',
          importance: Importance.high,
          priority: Priority.high,
          styleInformation: BigTextStyleInformation(body),
        ),
        iOS: const DarwinNotificationDetails(presentAlert: true, presentSound: true),
      );

  /// Call once at start-up. Uganda has one time zone and no daylight saving.
  static Future<void> init() async {
    if (_ready || kIsWeb) return;
    try {
      tzdata.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Africa/Kampala'));
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/launcher_icon'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      _ready = true;
    } catch (e) {
      debugPrint('Reminders not available: $e');
    }
  }

  /// Asks the phone for permission to show notifications (Android 13+, iOS). Returns true if allowed.
  static Future<bool> askPermission() async {
    if (!_ready) return false;
    final android =
        _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) return await android.requestNotificationsPermission() ?? false;
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) return await ios.requestPermissions(alert: true, badge: true, sound: true) ?? false;
    return true;
  }

  // ---------------------------------------------------------------- settings (saved on this phone)

  static ReminderSettings get settings {
    final p = Offline.prefs;
    return ReminderSettings(
      on: p.getBool('reminders_on') ?? true,
      hour: p.getInt('reminders_hour') ?? 7,
      minute: p.getInt('reminders_minute') ?? 0,
      eveBefore: p.getBool('reminders_eve') ?? true,
      allTasks: p.getBool('reminders_all') ?? false,
    );
  }

  static Future<void> save(ReminderSettings s, {String? farmId}) async {
    final p = Offline.prefs;
    await p.setBool('reminders_on', s.on);
    await p.setInt('reminders_hour', s.hour);
    await p.setInt('reminders_minute', s.minute);
    await p.setBool('reminders_eve', s.eveBefore);
    await p.setBool('reminders_all', s.allTasks);
    if (farmId != null) await syncFarm(farmId);
  }

  // ---------------------------------------------------------------- scheduling

  static String _idsKey(String farmId) => 'reminder_ids:$farmId';

  /// Rebuilds this farm's reminders from its pending tasks (uses the saved copy when offline).
  static Future<void> syncFarm(String farmId) async {
    if (!_ready) return;
    try {
      final s = settings;
      await _cancelFarm(farmId);
      if (!s.on) return;
      final until = isoDate(today.add(const Duration(days: 60)));
      final tasks = await Offline.list('reminder-tasks-$farmId', () {
        var q = db
            .from('tasks')
            .select('id, title, task_type, product, due_date, animal:animals(species, tag, flock_size)')
            .eq('farm_id', farmId)
            .eq('status', 'pending')
            .lte('due_date', until);
        if (!s.allTasks) q = q.inFilter('task_type', _healthTypes);
        return q.order('due_date');
      });
      await _schedule(farmId, tasks, s);
    } catch (e) {
      debugPrint('Could not schedule reminders: $e');
    }
  }

  static Future<void> _cancelFarm(String farmId) async {
    final ids = Offline.prefs.getStringList(_idsKey(farmId)) ?? const [];
    for (final id in ids) {
      await _plugin.cancel(id: int.parse(id));
    }
    await Offline.prefs.remove(_idsKey(farmId));
  }

  static String _line(Json t) {
    final a = t['animal'];
    final what = '${t['title']}';
    return a is Map ? '$what - ${animalLabel(a)}' : what;
  }

  static String _body(List<Json> ts) {
    final lines = [for (final t in ts.take(6)) _line(t)];
    if (ts.length > 6) lines.add('+ ${ts.length - 6} ${tr('more')}');
    return lines.join('\n');
  }

  static String _count(List<Json> ts) {
    final vaccines = ts.where((t) => t['task_type'] == 'vaccination').length;
    if (vaccines == ts.length) return vaccines == 1 ? tr('1 vaccination') : '$vaccines ${tr('vaccinations')}';
    return ts.length == 1 ? tr('1 health task') : '${ts.length} ${tr('health tasks')}';
  }

  static Future<void> _schedule(String farmId, List<Json> tasks, ReminderSettings s) async {
    final now = tz.TZDateTime.now(tz.local);
    final ids = <String>[];
    var n = 0;
    final base = farmId.hashCode.abs() % 100000 * 1000; // ids unique per farm

    Future<void> at(tz.TZDateTime when, String title, String body) async {
      if (!when.isAfter(now) || n >= 50) return; // iOS keeps at most 64 pending
      final id = base + n++;
      await _plugin.zonedSchedule(
        id: id,
        scheduledDate: when,
        notificationDetails: _details(body),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: title,
        body: body,
        payload: 'today:$farmId',
      );
      ids.add('$id');
    }

    tz.TZDateTime morning(DateTime d) => tz.TZDateTime(tz.local, d.year, d.month, d.day, s.hour, s.minute);

    // Late ones: one reminder at the next morning time.
    final late = tasks.where((t) => daysFromToday(t['due_date'] as String) < 0).toList();
    if (late.isNotEmpty) {
      var when = morning(today);
      if (!when.isAfter(now)) when = morning(today.add(const Duration(days: 1)));
      await at(when, '${tr('Late')}: ${_count(late)}', _body(late));
    }

    // Due ones, grouped by day.
    final byDay = <String, List<Json>>{};
    for (final t in tasks.where((t) => daysFromToday(t['due_date'] as String) >= 0)) {
      byDay.putIfAbsent(t['due_date'] as String, () => []).add(t);
    }
    for (final e in byDay.entries) {
      final day = DateTime.parse(e.key);
      await at(morning(day), '${tr('Today')}: ${_count(e.value)} ${tr('due')}', _body(e.value));
      if (s.eveBefore) {
        final eve = day.subtract(const Duration(days: 1));
        await at(tz.TZDateTime(tz.local, eve.year, eve.month, eve.day, 18, 30), '${tr('Tomorrow')}: ${_count(e.value)}',
            '${_body(e.value)}\n${tr('Get the vaccine or dewormer ready today.')}');
      }
    }

    // If the app is not opened for a week, ask the farmer to open it so reminders stay up to date.
    await at(morning(today.add(const Duration(days: 7))), tr('Open HerdCare'),
        tr('Open the app to check this week\'s vaccinations and update your reminders.'));

    await Offline.prefs.setStringList(_idsKey(farmId), ids);
  }

  /// A test notification right now, so the farmer can see what reminders look like.
  static Future<void> test() async {
    if (!_ready) return;
    await _plugin.show(
      id: 999999,
      title: '${tr('Today')}: ${tr('1 vaccination')} ${tr('due')}',
      body: tr('This is how HerdCare reminds you of vaccinations.'),
      notificationDetails: _details(tr('This is how HerdCare reminds you of vaccinations.')),
    );
  }

  /// Signing out: remove this phone's reminders.
  static Future<void> clearAll() async {
    if (!_ready) return;
    await _plugin.cancelAll();
    for (final k in Offline.prefs.getKeys().where((k) => k.startsWith('reminder_ids:')).toList()) {
      await Offline.prefs.remove(k);
    }
  }
}
