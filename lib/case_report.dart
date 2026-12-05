// Reporting a sick animal: the farmer's details go to the vet, with an optional photo and voice note.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'case_chat.dart';
import 'common.dart';
import 'i18n.dart';
import 'offline.dart';
import 'theme.dart';
import 'voice.dart';

/// Signs a farmer can tick, by kind of animal (plus the common ones).
List<String> symptomChoices(String? species) {
  const common = ['Fever', 'Not eating', 'Diarrhoea', 'Coughing or fast breathing', 'Weak or lying down',
    'Limping', 'Swelling or lumps', 'Wounds or sores', 'Discharge from nose or eyes'];
  final extra = switch (species) {
    'Cattle' => ['Drop in milk', 'Swollen or hard udder', 'Bloated belly', 'Red or dark urine', 'Many ticks',
        'Blisters in mouth or feet', 'Abortion'],
    'Goat' || 'Sheep' => ['Bloated belly', 'Pale eyelids', 'Many ticks', 'Abortion', 'Blisters in mouth or feet'],
    'Broilers' || 'Layers' || 'Poultry' => ['Drop in eggs', 'Twisted neck', 'Many birds dying', 'Swollen head',
        'Green or bloody droppings'],
    'Pig' => ['Red or purple skin patches', 'Cannot stand', 'Abortion', 'Piglets dying'],
    'Rabbit' => ['Runny nose (snuffles)', 'Swollen eyes', 'Head tilt'],
    'Dog' || 'Cat' => ['Vomiting', 'Itching or hair loss', 'Bit by another animal'],
    _ => <String>[],
  };
  return [...extra, ...common];
}

const startedChoices = ['today', '1-2 days', '3-7 days', 'over a week'];

/// Opens the report form. Returns the new case's id when it was sent online (so the chat can open).
Future<String?> reportSickAnimal(BuildContext context, {required List<Json> animals, String? animalId}) =>
    Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => ReportCaseScreen(animals: animals, animalId: animalId)),
    );

class ReportCaseScreen extends StatefulWidget {
  final List<Json> animals; // active animals on the farm
  final String? animalId;
  const ReportCaseScreen({super.key, required this.animals, this.animalId});

  @override
  State<ReportCaseScreen> createState() => _ReportCaseScreenState();
}

class _ReportCaseScreenState extends State<ReportCaseScreen> {
  late String? _animalId = widget.animalId ?? (widget.animals.isEmpty ? null : widget.animals.first['id'] as String);
  final _picked = <String>{};
  String? _started;
  final _count = TextEditingController(text: '1');
  final _treatment = TextEditingController();
  final _more = TextEditingController();
  Uint8List? _photo;
  VoiceNote? _voice;
  bool _sending = false;

  Json? get _animal {
    for (final a in widget.animals) {
      if (a['id'] == _animalId) return a;
    }
    return null;
  }

  @override
  void dispose() {
    _count.dispose();
    _treatment.dispose();
    _more.dispose();
    super.dispose();
  }

  Future<void> _takePhoto() async {
    final a = _animal;
    final source = await pickPhotoSource(context, species: a?['species'] as String?, title: a == null ? null : animalLabel(a));
    if (source == null) return;
    final x = await ImagePicker().pickImage(source: source, imageQuality: 60, maxWidth: 1280);
    if (x == null) return;
    final bytes = await x.readAsBytes();
    if (mounted) setState(() => _photo = bytes);
  }

  Future<void> _recordVoice() async {
    final v = await recordVoiceNote(context);
    if (v != null && mounted) setState(() => _voice = v);
  }

  Future<void> _send() async {
    final a = _animal;
    if (a == null) {
      showMsg(context, tr('Add the animal on the Animals tab first'));
      return;
    }
    final more = _more.text.trim();
    if (_picked.isEmpty && more.isEmpty && _voice == null) {
      showMsg(context, tr('Tick the signs you see, describe them, or record a voice note'));
      return;
    }
    setState(() => _sending = true);
    final signs = [..._picked, if (more.isNotEmpty) more].join('; ');
    final row = <String, dynamic>{
      'animal_id': a['id'],
      'reporter_id': myId,
      'signs': signs.isEmpty ? tr('See voice note') : signs,
      'symptoms': _picked.toList(),
      'started': _started,
      'animals_affected': int.tryParse(_count.text.trim()),
      'treatment_given': _treatment.text.trim().isEmpty ? null : _treatment.text.trim(),
    };
    try {
      if (!Offline.online.value) throw const _Offline();
      // Online: create the case, then add the photo and voice note to its chat.
      final c = await db.from('cases').insert(row).select('id').single();
      final caseId = c['id'] as String;
      if (_photo != null) {
        final path = await uploadCaseMedia(caseId, _photo!, 'jpg', 'image/jpeg');
        await db.from('case_messages').insert({'case_id': caseId, 'kind': 'image', 'media_path': path});
      }
      if (_voice != null) {
        final path = await uploadCaseMedia(caseId, _voice!.bytes, _voice!.ext, _voice!.contentType);
        await db.from('case_messages').insert(
            {'case_id': caseId, 'kind': 'audio', 'media_path': path, 'duration_seconds': _voice!.seconds});
      }
      if (!mounted) return;
      showMsg(context, tr('Report sent to a vet in your district'));
      Navigator.pop(context, caseId);
    } catch (e) {
      if (e is _Offline || Offline.isNetworkError(e)) {
        // No internet: the report waits on the phone; photos and voice notes need internet.
        Offline.online.value = false;
        final ok = mounted && await saveOp(context, Offline.insertOp('cases', row), tr('Saved. It will be sent when there is internet'));
        if (ok && mounted) {
          if (_photo != null || _voice != null) {
            showMsg(context, tr('Send the photo or voice note in the chat when you are back online'));
          }
          Navigator.pop(context);
        }
      } else if (mounted) {
        showMsg(context, errorText(e));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = _animal;
    final species = a?['species'] as String?;
    final text = Theme.of(context).textTheme;
    final flock = isFlock(species);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Report sick animal'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(tr('Which animal?'), style: text.titleSmall),
        DropdownButton<String>(
          isExpanded: true,
          value: _animalId,
          hint: Text(tr('No animals yet')),
          items: [
            for (final x in widget.animals)
              DropdownMenuItem(
                value: x['id'] as String,
                child: Row(children: [
                  SpeciesIcon(x['species'] as String?, size: 30),
                  const SizedBox(width: 10),
                  Flexible(child: Text(animalLabel(x), overflow: TextOverflow.ellipsis)),
                ]),
              ),
          ],
          onChanged: (v) => setState(() {
            _animalId = v;
            _picked.clear();
          }),
        ),
        const SizedBox(height: 12),
        Text(tr('What do you see? (tick all that apply)'), style: text.titleSmall),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final s in symptomChoices(species))
            FilterChip(
              label: Text(tr(s)),
              selected: _picked.contains(s),
              onSelected: (on) => setState(() => on ? _picked.add(s) : _picked.remove(s)),
            ),
        ]),
        const SizedBox(height: 12),
        Text(tr('When did it start?'), style: text.titleSmall),
        const SizedBox(height: 6),
        Wrap(spacing: 8, children: [
          for (final s in startedChoices)
            ChoiceChip(
              label: Text(tr(s)),
              selected: _started == s,
              onSelected: (on) => setState(() => _started = on ? s : null),
            ),
        ]),
        const SizedBox(height: 12),
        TextField(
          controller: _count,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: tr(flock ? 'How many birds are sick?' : 'How many animals are sick?')),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _treatment,
          decoration: InputDecoration(labelText: tr('Medicine or treatment already given (if any)')),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _more,
          maxLines: 3,
          decoration: InputDecoration(labelText: tr('Anything else the vet should know')),
        ),
        const SizedBox(height: 16),
        Text(tr('Show the vet'), style: text.titleSmall),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(
            child: _photo == null
                ? PhotoSpace(species, height: 120, onTap: _takePhoto)
                : Stack(children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.memory(_photo!, height: 120, width: double.infinity, fit: BoxFit.cover),
                    ),
                    Positioned(
                      right: 4,
                      top: 4,
                      child: IconButton.filledTonal(
                        tooltip: tr('Remove photo'),
                        onPressed: () => setState(() => _photo = null),
                        icon: const Icon(Icons.close),
                      ),
                    ),
                  ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: InkWell(
              onTap: _recordVoice,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                height: 120,
                decoration: BoxDecoration(
                  color: AppColors.milletSoft,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.line),
                ),
                alignment: Alignment.center,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(_voice == null ? Icons.mic : Icons.check_circle, size: 40, color: AppColors.pasture),
                  const SizedBox(height: 6),
                  Text(
                    _voice == null
                        ? tr('Record a voice note')
                        : '${tr('Voice note')} ${formatSeconds(_voice!.seconds)} (${tr('tap to redo')})',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.pasture, fontWeight: FontWeight.w700),
                  ),
                ]),
              ),
            ),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(tr('Speak in any language. The vet hears it with the animal\'s history.'), style: text.bodySmall),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: _sending ? null : _send,
          icon: _sending
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.send),
          label: Text(tr('Send to the vet')),
        ),
        const SizedBox(height: 8),
        Text(tr('It goes to a vet in your district. You can then chat with them.'), style: text.bodySmall),
      ]),
    );
  }
}

class _Offline implements Exception {
  const _Offline();
}

/// After a report: open the chat with the vet.
Future<void> openCaseChat(BuildContext context, String caseId) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => CaseChatScreen(caseId: caseId)));
