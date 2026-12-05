// Voice notes: record on the phone, play back in the chat.
import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import 'common.dart';
import 'i18n.dart';
import 'theme.dart';

class VoiceNote {
  final Uint8List bytes;
  final int seconds;
  final String ext; // m4a on phones, webm in a browser
  final String contentType;
  const VoiceNote(this.bytes, this.seconds, this.ext, this.contentType);
}

const _maxSeconds = 300; // 5 minutes

/// Opens a recorder sheet. Returns the recording, or null if cancelled.
Future<VoiceNote?> recordVoiceNote(BuildContext context) => showModalBottomSheet<VoiceNote>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => const _RecorderSheet(),
    );

class _RecorderSheet extends StatefulWidget {
  const _RecorderSheet();

  @override
  State<_RecorderSheet> createState() => _RecorderSheetState();
}

class _RecorderSheetState extends State<_RecorderSheet> {
  final _rec = AudioRecorder();
  Timer? _timer;
  int _seconds = 0;
  bool _recording = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _rec.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    try {
      if (!await _rec.hasPermission()) {
        if (mounted) {
          showMsg(context, tr('Allow the microphone to record a voice note'));
          Navigator.pop(context);
        }
        return;
      }
      final path = kIsWeb
          ? 'voice-note'
          : '${(await getTemporaryDirectory()).path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _rec.start(
        RecordConfig(encoder: kIsWeb ? AudioEncoder.opus : AudioEncoder.aacLc, numChannels: 1, bitRate: 64000),
        path: path,
      );
      if (!mounted) return;
      setState(() => _recording = true);
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _seconds++);
        if (_seconds >= _maxSeconds) _stop();
      });
    } catch (e) {
      if (mounted) {
        showMsg(context, errorText(e));
        Navigator.pop(context);
      }
    }
  }

  Future<void> _stop() async {
    if (_busy) return;
    setState(() => _busy = true);
    _timer?.cancel();
    try {
      final path = await _rec.stop();
      if (path == null || !mounted) return;
      final bytes = await XFile(path).readAsBytes();
      if (!mounted) return;
      Navigator.pop(
        context,
        VoiceNote(bytes, _seconds < 1 ? 1 : _seconds, kIsWeb ? 'webm' : 'm4a', kIsWeb ? 'audio/webm' : 'audio/mp4'),
      );
    } catch (e) {
      if (mounted) {
        showMsg(context, errorText(e));
        Navigator.pop(context);
      }
    }
  }

  Future<void> _cancel() async {
    _timer?.cancel();
    try {
      await _rec.cancel();
    } catch (_) {}
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(tr(_recording ? 'Recording... speak now' : 'Starting the microphone...'), style: text.titleMedium),
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.fiber_manual_record, color: _recording ? AppColors.emergency : AppColors.line),
            const SizedBox(width: 8),
            Text(formatSeconds(_seconds), style: text.headlineMedium),
          ]),
          Text('${tr('Up to')} ${_maxSeconds ~/ 60} ${tr('minutes')}', style: text.bodySmall),
          const SizedBox(height: 20),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _cancel,
                icon: const Icon(Icons.delete_outline),
                label: Text(tr('Cancel')),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: _recording && !_busy ? _stop : null,
                icon: const Icon(Icons.stop),
                label: Text(tr('Stop and use')),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

String formatSeconds(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

/// Play button with progress for a voice note stored in Supabase Storage.
class VoiceNotePlayer extends StatefulWidget {
  final String bucket;
  final String path;
  final int? seconds;
  final Color color;
  const VoiceNotePlayer({super.key, required this.bucket, required this.path, this.seconds, this.color = AppColors.pasture});

  @override
  State<VoiceNotePlayer> createState() => _VoiceNotePlayerState();
}

class _VoiceNotePlayerState extends State<VoiceNotePlayer> {
  final _player = AudioPlayer();
  final _subs = <StreamSubscription<dynamic>>[];
  PlayerState _state = PlayerState.stopped;
  Duration _pos = Duration.zero;
  Duration? _total;
  bool _loaded = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _subs
      ..add(_player.onPlayerStateChanged.listen((s) {
        if (mounted) setState(() => _state = s);
      }))
      ..add(_player.onPositionChanged.listen((p) {
        if (mounted) setState(() => _pos = p);
      }))
      ..add(_player.onDurationChanged.listen((d) {
        if (mounted) setState(() => _total = d);
      }))
      ..add(_player.onPlayerComplete.listen((_) {
        if (mounted) setState(() => _pos = Duration.zero);
      }));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    try {
      if (_state == PlayerState.playing) {
        await _player.pause();
      } else if (_loaded && _state == PlayerState.paused) {
        await _player.resume();
      } else {
        setState(() => _loading = true);
        final url = await db.storage.from(widget.bucket).createSignedUrl(widget.path, 3600);
        await _player.play(UrlSource(url));
        _loaded = true;
      }
    } catch (e) {
      if (mounted) showMsg(context, errorText(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _total ?? Duration(seconds: widget.seconds ?? 0);
    final progress = total.inMilliseconds == 0 ? 0.0 : (_pos.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
    final playing = _state == PlayerState.playing;
    return SizedBox(
      width: 220,
      child: Row(children: [
        IconButton.filled(
          style: IconButton.styleFrom(backgroundColor: widget.color),
          tooltip: tr(playing ? 'Pause' : 'Play voice note'),
          onPressed: _loading ? null : _toggle,
          icon: _loading
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Icon(playing ? Icons.pause : Icons.play_arrow),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            LinearProgressIndicator(value: progress, color: widget.color, backgroundColor: AppColors.line, minHeight: 4),
            const SizedBox(height: 4),
            Text(
              '${playing || _pos > Duration.zero ? '${formatSeconds(_pos.inSeconds)} / ' : ''}${formatSeconds(total.inSeconds)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ]),
        ),
      ]),
    );
  }
}
