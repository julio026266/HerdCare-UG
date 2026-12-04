import 'package:flutter/material.dart';

import '../common.dart';
import '../i18n.dart';
import '../offline.dart';

/// District disease alerts: the farm's own district first, then the rest of Uganda.
class AlertsTab extends StatefulWidget {
  final Json farm;
  const AlertsTab({super.key, required this.farm});

  @override
  State<AlertsTab> createState() => _AlertsTabState();
}

class _AlertsTabState extends State<AlertsTab> {
  List<Json> _alerts = [];
  List<Json> _cases = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final fid = widget.farm['id'];
      final alerts = await Offline.list(
          'alerts', () => db.from('disease_alerts').select().eq('active', true).order('created_at', ascending: false));
      final animalIds = await Offline.list('animal-ids-$fid', () => db.from('animals').select('id').eq('farm_id', fid));
      List<Json> cases = [];
      if (animalIds.isNotEmpty) {
        cases = await Offline.list('farm-cases-$fid', () => db
            .from('cases')
            .select(caseColumns)
            .inFilter('animal_id', [for (final a in animalIds) a['id']])
            .order('created_at', ascending: false)
            .limit(30));
      }
      if (!mounted) return;
      setState(() {
        _alerts = alerts;
        _cases = cases;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showMsg(context, errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final district = '${widget.farm['district'] ?? ''}';
    final mine = _alerts.where((a) => '${a['district']}'.toLowerCase() == district.toLowerCase()).toList();
    final others = _alerts.where((a) => !mine.contains(a)).toList();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Text(district.isEmpty ? 'Set your farm district on the Farm tab to see local alerts' : 'Alerts in $district',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
        if (district.isNotEmpty && mine.isEmpty)
          Card(
              child: ListTile(
                  leading: const Icon(Icons.check_circle, color: Colors.green),
                  title: Text(tr('No disease alerts in your district')))),
        for (final a in mine) alertCard(a),
        if (others.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Text('Other districts', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
          for (final a in others) alertCard(a),
        ],
        const SizedBox(height: 16),
        Text(tr('My sick-animal reports'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
        if (_cases.isEmpty) const ListTile(title: Text('No reports yet')),
        for (final c in _cases)
          ListTile(
            leading: Icon(
              c['status'] == 'resolved' ? Icons.check_circle : (c['is_emergency'] == true ? Icons.emergency : Icons.flag),
              color: c['status'] == 'resolved' ? Colors.green : (c['is_emergency'] == true ? Colors.red : null),
            ),
            title: Text('${animalLabel(c['animal'])}: ${c['signs']}'),
            subtitle: Text(switch (c['status']) {
              'open' => '${tr('Waiting for a vet')} | ${fmtDate(c['created_at'] as String?)}',
              'taken' => 'Being handled by ${nameOf(c['vet'], 'a vet')}'
                  '${c['vet'] is Map && c['vet']['phone'] != null ? ' (${c['vet']['phone']})' : ''}',
              _ => 'Resolved by ${nameOf(c['vet'], 'a vet')}',
            }),
            trailing: c['status'] == 'taken' && c['vet'] is Map
                ? IconButton(
                    icon: const Icon(Icons.call),
                    onPressed: () => callPhone(context, c['vet']['phone'] as String?),
                  )
                : null,
          ),
      ]),
    );
  }
}
