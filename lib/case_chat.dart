// Chat between the farm and the vet on one case: text, voice notes and photos, updated live.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'common.dart';
import 'i18n.dart';
import 'offline.dart';
import 'theme.dart';
import 'voice.dart';

class CaseChatScreen extends StatefulWidget {
  final String caseId;
  const CaseChatScreen({super.key, required this.caseId});

  @override
  State<CaseChatScreen> createState() => _CaseChatScreenState();
}

class _CaseChatScreenState extends State<CaseChatScreen> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  Json? _case;
  List<Json> _messages = [];
  final _names = <String, Json>{}; // sender id -> profile (name, role)
  StreamSubscription<List<Json>>? _sub;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCase();
    _sub = db
        .from('case_messages')
        .stream(primaryKey: ['id'])
        .eq('case_id', widget.caseId)
        .order('created_at')
        .listen(_onMessages, onError: (Object e) {
          if (mounted) setState(() => _error = errorText(e));
        });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadCase() async {
    try {
      final c = await db.from('cases').select(caseColumns).eq('id', widget.caseId).single();
      if (mounted) setState(() => _case = c);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  Future<void> _onMessages(List<Json> rows) async {
    final unknown = {for (final m in rows) m['sender_id'] as String}.where((id) => !_names.containsKey(id)).toList();
    if (unknown.isNotEmpty) {
      try {
        final people = await db.from('profiles').select('id, full_name, role, phone').inFilter('id', unknown);
        for (final p in people) {
          _names[p['id'] as String] = p;
        }
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => _messages = rows);
    if (rows.isNotEmpty) markChatRead(widget.caseId, rows.last['created_at'] as String?);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  Future<void> _send(Future<Json> Function() build) async {
    if (!Offline.online.value) {
      showMsg(context, tr('The chat needs internet. Calls work without it.'));
      return;
    }
    setState(() => _sending = true);
    try {
      await db.from('case_messages').insert({'case_id': widget.caseId, ...await build()});
    } catch (e) {
      if (mounted) showMsg(context, errorText(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _sendText() async {
    final t = _text.text.trim();
    if (t.isEmpty) return;
    _text.clear();
    await _send(() async => {'kind': 'text', 'body': t});
  }

  Future<void> _sendPhoto() async {
    final a = _case?['animal'];
    final source = await pickPhotoSource(context,
        species: a is Map ? a['species'] as String? : null, title: a is Map ? animalLabel(a) : null);
    if (source == null) return;
    final x = await ImagePicker().pickImage(source: source, imageQuality: 60, maxWidth: 1280);
    if (x == null) return;
    final bytes = await x.readAsBytes();
    await _send(() async =>
        {'kind': 'image', 'media_path': await uploadCaseMedia(widget.caseId, bytes, 'jpg', 'image/jpeg')});
  }

  Future<void> _sendVoice() async {
    final v = await recordVoiceNote(context);
    if (v == null) return;
    await _send(() async => {
          'kind': 'audio',
          'media_path': await uploadCaseMedia(widget.caseId, v.bytes, v.ext, v.contentType),
          'duration_seconds': v.seconds,
        });
  }

  /// The other side of the conversation, for the call button.
  Json? get _otherParty {
    final c = _case;
    if (c == null) return null;
    final amVet = c['vet_id'] == myId || c['assigned_vet_id'] == myId;
    if (amVet) return c['farmer'] is Map ? Json.from(c['farmer'] as Map) : null;
    if (c['vet'] is Map) return Json.from(c['vet'] as Map);
    if (c['assigned'] is Map) return Json.from(c['assigned'] as Map);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = _case;
    final other = _otherParty;
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(c == null ? tr('Chat') : animalLabel(c['animal']), overflow: TextOverflow.ellipsis),
          if (other != null)
            Text(nameOf(other), style: Theme.of(context).textTheme.bodySmall, overflow: TextOverflow.ellipsis),
        ]),
        actions: [
          if (other != null && other['phone'] != null)
            IconButton(
              tooltip: '${tr('Call')} ${nameOf(other)}',
              icon: const Icon(Icons.call),
              onPressed: () => callPhone(context, other['phone'] as String?),
            ),
        ],
      ),
      body: Column(children: [
        const OfflineBanner(),
        if (c != null) _ReportCard(c),
        if (_error != null)
          Padding(padding: const EdgeInsets.all(12), child: Text(_error!, style: const TextStyle(color: AppColors.emergency))),
        Expanded(
          child: _messages.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(tr('No messages yet. Send a message, a photo or a voice note.'),
                        textAlign: TextAlign.center),
                  ),
                )
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  itemCount: _messages.length,
                  itemBuilder: (_, i) => _bubble(_messages[i]),
                ),
        ),
        _composer(),
      ]),
    );
  }

  Widget _bubble(Json m) {
    final mine = m['sender_id'] == myId;
    final who = _names[m['sender_id']];
    final role = who?['role'] == 'vet' ? tr('Vet') : (who?['role'] == 'admin' ? 'Admin' : tr('Farm'));
    final time = DateTime.tryParse(m['created_at'] as String? ?? '')?.toLocal();
    final text = Theme.of(context).textTheme;
    final Widget content = switch (m['kind']) {
      'audio' => VoiceNotePlayer(
          bucket: 'case-media', path: m['media_path'] as String, seconds: m['duration_seconds'] as int?),
      'image' => GestureDetector(
          onTap: () => showDialog(
            context: context,
            builder: (_) => Dialog(
              child: StoragePhoto(m['media_path'] as String, bucket: 'case-media', size: 340, height: 420),
            ),
          ),
          child: StoragePhoto(m['media_path'] as String, bucket: 'case-media', size: 220, height: 180),
        ),
      _ => Text('${m['body'] ?? ''}', style: text.bodyLarge),
    };
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
        decoration: BoxDecoration(
          color: mine ? AppColors.pastureSoft : AppColors.card,
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(mine ? 16 : 4),
            bottomRight: Radius.circular(mine ? 4 : 16),
          ),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          if (!mine)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('${nameOf(who, '')} ($role)',
                  style: text.bodySmall?.copyWith(fontWeight: FontWeight.w700, color: AppColors.pasture)),
            ),
          content,
          const SizedBox(height: 2),
          Text(
            time == null ? '' : '${fmtDate(isoDate(time))} ${time.hour}:${time.minute.toString().padLeft(2, '0')}',
            style: text.bodySmall?.copyWith(fontSize: 11),
          ),
        ]),
      ),
    );
  }

  Widget _composer() => SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
          decoration: const BoxDecoration(color: AppColors.card, border: Border(top: BorderSide(color: AppColors.line))),
          child: Row(children: [
            IconButton(
              tooltip: tr('Send a photo'),
              onPressed: _sending ? null : _sendPhoto,
              icon: const Icon(Icons.photo_camera_outlined),
            ),
            Expanded(
              child: TextField(
                controller: _text,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(hintText: tr('Write a message'), isDense: true),
                onSubmitted: (_) => _sendText(),
              ),
            ),
            const SizedBox(width: 4),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _text,
              builder: (_, v, __) => v.text.trim().isEmpty
                  ? IconButton.filled(
                      tooltip: tr('Record a voice note'),
                      onPressed: _sending ? null : _sendVoice,
                      icon: const Icon(Icons.mic),
                    )
                  : IconButton.filled(
                      tooltip: tr('Send'),
                      onPressed: _sending ? null : _sendText,
                      icon: _sending
                          ? const SizedBox(
                              width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.send),
                    ),
            ),
          ]),
        ),
      );
}

/// The farmer's report at the top of the chat (folds away).
class _ReportCard extends StatelessWidget {
  final Json c;
  const _ReportCard(this.c);

  @override
  Widget build(BuildContext context) {
    final a = c['animal'];
    final details = caseDetailLines(c);
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: ExpansionTile(
        leading: SpeciesIcon(a is Map ? a['species'] as String? : null, size: 40),
        title: Text(c['is_emergency'] == true ? '${tr('EMERGENCY')}: ${c['signs']}' : '${c['signs']}',
            maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(caseStatusText(c), maxLines: 2, overflow: TextOverflow.ellipsis),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final l in details) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(l)),
          Text([
            if (c['district'] != null) c['district'],
            if (c['farmer'] is Map) nameOf(c['farmer']),
            fmtDate(c['created_at'] as String?),
          ].join(' | '), style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
