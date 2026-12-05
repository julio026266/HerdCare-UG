import 'package:flutter/material.dart';

import '../common.dart';
import '../i18n.dart';
import '../offline.dart';
import '../theme.dart';

/// Red-button flow: pick the animal, send an emergency case with GPS, then call a vet.
class EmergencyScreen extends StatefulWidget {
  final Json farm;
  final Json? animal; // pre-selected when opened from an animal's page
  const EmergencyScreen({super.key, required this.farm, this.animal});

  @override
  State<EmergencyScreen> createState() => _EmergencyScreenState();
}

class _EmergencyScreenState extends State<EmergencyScreen> {
  final _signs = TextEditingController();
  List<Json> _animals = [];
  List<Json> _vets = [];
  String? _animalId;
  bool _loading = true;
  bool _sending = false;
  bool _sent = false;
  bool _queued = false;
  String _where = '';

  @override
  void initState() {
    super.initState();
    _animalId = widget.animal?['id'] as String?;
    _load();
  }

  @override
  void dispose() {
    _signs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final animals = await Offline.list('emergency-animals-${widget.farm['id']}', () => db
          .from('animals')
          .select('id, species, tag, flock_size')
          .eq('farm_id', widget.farm['id'])
          .eq('status', 'active')
          .order('species'));
      final vets = await Offline.list('vets', () => db
          .from('profiles')
          .select('id, full_name, phone, district')
          .eq('role', 'vet')
          .eq('vet_status', 'approved'));
      final district = '${widget.farm['district'] ?? ''}'.toLowerCase();
      vets.sort((a, b) {
        final ad = '${a['district']}'.toLowerCase() == district ? 0 : 1;
        final bd = '${b['district']}'.toLowerCase() == district ? 0 : 1;
        return ad.compareTo(bd);
      });
      if (!mounted) return;
      setState(() {
        _animals = animals;
        _vets = vets;
        _animalId ??= animals.isEmpty ? null : animals.first['id'] as String;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showMsg(context, errorText(e));
    }
  }

  Future<void> _send() async {
    if (_animalId == null) {
      showMsg(context, 'Add the animal on the Animals tab first');
      return;
    }
    setState(() => _sending = true);
    final pos = await currentPosition(context);
    final place = [widget.farm['village'], widget.farm['district']]
        .where((x) => x != null && '$x'.isNotEmpty)
        .join(', ');
    if (!mounted) return;
    var ok = false;
    var queued = false;
    try {
      final sentNow = await Offline.write(Offline.insertOp('cases', {
        'animal_id': _animalId,
        'reporter_id': myId,
        'signs': _signs.text.trim().isEmpty ? 'EMERGENCY - animal very sick' : _signs.text.trim(),
        'is_emergency': true,
        'lat': pos?.latitude ?? widget.farm['lat'],
        'lng': pos?.longitude ?? widget.farm['lng'],
        'location_text': place.isEmpty ? null : place,
      }));
      ok = true;
      queued = !sentNow;
    } catch (e) {
      if (mounted) showMsg(context, errorText(e));
    }
    if (!mounted) return;
    setState(() {
      _sending = false;
      _sent = ok;
      _queued = queued;
      _where = pos != null ? 'with your GPS location' : 'without GPS (farm location used if saved)';
    });
  }

  @override
  Widget build(BuildContext context) {
    final district = '${widget.farm['district'] ?? ''}';
    return Scaffold(
      appBar: AppBar(title: Text(tr('Emergency')), backgroundColor: AppColors.emergency, foregroundColor: Colors.white),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              if (!_sent) ...[
                const Text('Which animal?', style: TextStyle(fontWeight: FontWeight.w600)),
                DropdownButton<String>(
                  isExpanded: true,
                  value: _animalId,
                  hint: const Text('No animals yet'),
                  items: [
                    for (final a in _animals)
                      DropdownMenuItem(value: a['id'] as String, child: Text(animalLabel(a))),
                  ],
                  onChanged: (v) => setState(() => _animalId = v),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _signs,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'What is happening? (e.g. Cow collapsed, not breathing well)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 56,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: AppColors.emergency),
                    onPressed: _sending ? null : _send,
                    icon: _sending
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.send),
                    label: const Text('Send to vets with my location'),
                  ),
                ),
                const SizedBox(height: 8),
                const Text('Approved vets see it at the top of their list, with the animal\'s history.',
                    style: TextStyle(color: Colors.black54)),
              ] else
                Card(
                  color: _queued ? Colors.amber.shade50 : Colors.green.shade50,
                  child: ListTile(
                    leading: Icon(_queued ? Icons.cloud_off : Icons.check_circle,
                        color: _queued ? Colors.orange : Colors.green),
                    title: Text(_queued ? 'No internet: emergency saved on this phone' : 'Emergency sent to vets'),
                    subtitle: Text(_queued
                        ? 'It will be sent automatically when there is internet. CALL A VET NOW below - phone calls work without internet.'
                        : 'Sent $_where. Now call a vet below.'),
                  ),
                ),
              const SizedBox(height: 16),
              Text('Call a vet${district.isEmpty ? '' : ' (nearest: $district first)'}',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              if (_vets.isEmpty) const ListTile(title: Text('No approved vets yet')),
              for (final v in _vets)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.medical_services),
                    title: Text(nameOf(v)),
                    subtitle: Text('${v['district'] ?? ''}${v['phone'] != null ? ' | ${v['phone']}' : ''}'),
                    trailing: IconButton.filled(
                      icon: const Icon(Icons.call),
                      onPressed: () => callPhone(context, v['phone'] as String?),
                    ),
                  ),
                ),
            ]),
    );
  }
}
