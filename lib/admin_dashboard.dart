import 'package:flutter/material.dart';

import 'common.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  List<Json> _pending = [];
  List<Json> _verified = [];
  List<Json> _openCases = [];
  List<Json> _alerts = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final vets = await db.from('profiles').select().eq('role', 'vet').order('created_at');
      final cases = await db
          .from('cases')
          .select(caseColumns)
          .eq('status', 'open')
          .order('is_emergency', ascending: false)
          .order('created_at', ascending: false);
      final alerts = await db.from('disease_alerts').select().eq('active', true).order('created_at', ascending: false);
      if (!mounted) return;
      setState(() {
        _pending = vets.where((v) => v['vet_status'] == 'pending').toList();
        _verified = vets.where((v) => v['vet_status'] == 'approved').toList();
        _openCases = cases;
        _alerts = alerts;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showMsg(context, errorText(e));
    }
  }

  Future<void> _setVetStatus(Json vet, String status) async {
    final ok = await runAction(
      context,
      () async => await db.from('profiles').update({'vet_status': status}).eq('id', vet['id']),
      '${nameOf(vet)} ${status == 'approved' ? 'approved' : 'rejected'}',
    );
    if (ok) await _load();
  }

  Future<void> _allocate(Json vet) async {
    if (_openCases.isEmpty) {
      showMsg(context, 'No open cases to allocate');
      return;
    }
    final picked = await showDialog<Json>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Allocate a case to ${nameOf(vet)}'),
        children: [
          for (final c in _openCases)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, c),
              child: Text('${c['is_emergency'] == true ? 'EMERGENCY - ' : ''}'
                  '${nameOf(c['farmer'])} - ${animalLabel(c['animal'])}: ${c['signs']}'),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    final ok = await runAction(
      context,
      () async => await db.from('cases').update({'vet_id': vet['id'], 'status': 'taken'}).eq('id', picked['id']),
      'Case allocated to ${nameOf(vet)}',
    );
    if (ok) await _load();
  }

  Future<void> _endAlert(Json a) async {
    final ok = await runAction(
      context,
      () async => await db.from('disease_alerts').update({'active': false}).eq('id', a['id']),
      'Alert ended',
    );
    if (ok) await _load();
  }

  @override
  Widget build(BuildContext context) {
    const heading = TextStyle(fontWeight: FontWeight.w600);
    return Scaffold(
      appBar: AppBar(title: const Text('Admin dashboard'), actions: [logoutButton(context)]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          if (await postAlertDialog(context)) await _load();
        },
        icon: const Icon(Icons.campaign),
        label: const Text('Disease alert'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  const Text('Vets waiting for approval', style: heading),
                  if (_pending.isEmpty) const ListTile(title: Text('None')),
                  for (final v in _pending)
                    ListTile(
                      title: Text(nameOf(v)),
                      subtitle: Text([v['district'], v['phone']].where((x) => x != null && '$x'.isNotEmpty).join(' | ')),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          tooltip: 'Approve',
                          icon: const Icon(Icons.check_circle, color: Colors.green),
                          onPressed: () => _setVetStatus(v, 'approved'),
                        ),
                        IconButton(
                          tooltip: 'Reject',
                          icon: const Icon(Icons.cancel, color: Colors.red),
                          onPressed: () => _setVetStatus(v, 'rejected'),
                        ),
                      ]),
                    ),
                  const Divider(),
                  const Text('Verified vets', style: heading),
                  if (_verified.isEmpty) const ListTile(title: Text('None yet')),
                  for (final v in _verified)
                    ListTile(
                      title: Text(nameOf(v)),
                      subtitle: Text(v['district'] as String? ?? ''),
                      trailing: TextButton(onPressed: () => _allocate(v), child: const Text('Allocate case')),
                    ),
                  const Divider(),
                  Text('Open cases (${_openCases.length})', style: heading),
                  for (final c in _openCases)
                    ListTile(
                      leading: Icon(c['is_emergency'] == true ? Icons.emergency : Icons.flag,
                          color: c['is_emergency'] == true ? Colors.red : null),
                      title: Text('${nameOf(c['farmer'])} - ${animalLabel(c['animal'])}'),
                      subtitle: Text('${c['signs']} | ${fmtDate(c['created_at'] as String?)}'),
                    ),
                  const Divider(),
                  Text('Active disease alerts (${_alerts.length})', style: heading),
                  for (final a in _alerts)
                    alertCard(a,
                        trailing: IconButton(
                          tooltip: 'End alert',
                          icon: const Icon(Icons.close),
                          onPressed: () => _endAlert(a),
                        )),
                ],
              ),
            ),
    );
  }
}
