import 'package:flutter/material.dart';

import 'common.dart';

class VetDashboard extends StatefulWidget {
  const VetDashboard({super.key});

  @override
  State<VetDashboard> createState() => _VetDashboardState();
}

class _VetDashboardState extends State<VetDashboard> {
  Json? _profile;
  List<Json> _cases = [];
  List<Json> _alerts = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final profile = await db.from('profiles').select().eq('id', myId).single();
      // The database returns only open cases plus cases this vet has taken.
      final cases = await db
          .from('cases')
          .select(caseColumns)
          .order('is_emergency', ascending: false)
          .order('created_at', ascending: false);
      final alerts = await db.from('disease_alerts').select().eq('active', true).order('created_at', ascending: false);
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _cases = cases;
        _alerts = alerts;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showMsg(context, errorText(e));
    }
  }

  Future<void> _take(Json c) async {
    try {
      final rows = await db
          .from('cases')
          .update({'vet_id': myId, 'status': 'taken'})
          .eq('id', c['id'])
          .eq('status', 'open') // stops two vets taking the same case
          .select('id');
      if (mounted) showMsg(context, rows.isEmpty ? 'Another vet already took this case' : 'Case taken');
      await _load();
    } catch (e) {
      if (mounted) showMsg(context, errorText(e));
    }
  }

  Future<void> _resolve(Json c) async {
    final ok = await runAction(
      context,
      () async => await db.from('cases').update({'status': 'resolved'}).eq('id', c['id']),
      'Case marked as resolved',
    );
    if (ok) await _load();
  }

  Future<void> _history(Json c) async {
    final a = c['animal'];
    if (a is! Map) return;
    List<Json> records = [];
    try {
      records = await db
          .from('animal_records')
          .select()
          .eq('animal_id', a['id'])
          .order('record_date', ascending: false)
          .limit(30);
    } catch (e) {
      if (mounted) showMsg(context, errorText(e));
    }
    if (!mounted) return;
    final age = a['birth_date'] == null
        ? null
        : (-daysFromToday(a['birth_date'] as String) / 365).toStringAsFixed(1);
    String? lastOf(String type) {
      for (final r in records) {
        if (r['record_type'] == type) {
          return '${r['product'] ?? recordLabel(type, a['species'] as String?)} on ${fmtDate(r['record_date'] as String?)}';
        }
      }
      return null;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (ctx, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.all(20),
          children: [
            Text(animalLabel(a), style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text([
              if (a['breed'] != null) 'Breed: ${a['breed']}',
              if (a['sex'] != null) 'Sex: ${a['sex']}',
              if (age != null) 'Age: about $age years',
              if (a['due_date'] != null) 'PREGNANT - due ${fmtDate(a['due_date'] as String?)}',
              'Last vaccine: ${lastOf('vaccination') ?? 'none recorded'}',
              'Last deworming: ${lastOf('deworming') ?? 'none recorded'}',
              'Last treatment: ${lastOf('treatment') ?? 'none recorded'}',
            ].join('\n')),
            const Divider(height: 32),
            const Text('All records', style: TextStyle(fontWeight: FontWeight.w600)),
            if (records.isEmpty) const ListTile(title: Text('No records yet')),
            for (final r in records)
              ListTile(
                dense: true,
                title: Text(
                    '${recordLabel(r['record_type'] as String, a['species'] as String?)}${r['product'] != null ? ': ${r['product']}' : ''}'),
                subtitle: Text([
                  fmtDate(r['record_date'] as String?),
                  if (r['quantity'] != null) '${numText(r['quantity'] as num?)} ${r['unit'] ?? ''}',
                  if (r['notes'] != null && '${r['notes']}'.isNotEmpty) r['notes'],
                ].join(' | ')),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _editProfile() async {
    final p = _profile!;
    final r = await formDialog(context, title: 'My profile', fields: [
      field('full_name', 'Full name', initial: p['full_name'] as String? ?? ''),
      field('phone', 'Phone', initial: p['phone'] as String? ?? '', type: TextInputType.phone),
      field('district', 'Location (district)', initial: p['district'] as String? ?? ''),
      field('license_number', 'Licence / registration number', initial: p['license_number'] as String? ?? ''),
      field('education', 'Education', initial: p['education'] as String? ?? ''),
      field('experience_years', 'Years of experience',
          initial: '${p['experience_years'] ?? ''}', type: TextInputType.number),
    ]);
    if (r == null || !mounted) return;
    final update = <String, dynamic>{...r, 'experience_years': int.tryParse(r['experience_years'] ?? '')};
    final ok = await runAction(context, () async => await db.from('profiles').update(update).eq('id', myId), 'Profile saved');
    if (ok) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final uid = db.auth.currentUser?.id;
    final mine = _cases.where((c) => c['vet_id'] == uid).toList();
    final open = _cases.where((c) => c['status'] == 'open').toList();
    final handled = mine.where((c) => c['status'] == 'resolved').length;
    final myDistrict = (_profile?['district'] as String? ?? '').toLowerCase();
    final localAlerts = _alerts.where((a) => '${a['district']}'.toLowerCase() == myDistrict).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Veterinarian dashboard'), actions: [logoutButton(context)]),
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
                  Card(
                    child: ListTile(
                      title: const Text('Cases resolved'),
                      subtitle: Text('${mine.length - handled} in progress'),
                      trailing: Text('$handled', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  Card(
                    child: ListTile(
                      title: Text(nameOf(_profile, 'My profile')),
                      subtitle: const Text('Credentials, contacts, education, location, experience'),
                      trailing: const Icon(Icons.edit),
                      onTap: _editProfile,
                    ),
                  ),
                  for (final a in localAlerts) alertCard(a),
                  const SizedBox(height: 8),
                  Text('New farmer cases (${open.length})', style: const TextStyle(fontWeight: FontWeight.w600)),
                  if (open.isEmpty) const ListTile(title: Text('No new cases')),
                  for (final c in open) _caseCard(c),
                  const SizedBox(height: 8),
                  const Text('My cases', style: TextStyle(fontWeight: FontWeight.w600)),
                  if (mine.isEmpty) const ListTile(title: Text('None yet')),
                  for (final c in mine) _caseCard(c),
                ],
              ),
            ),
    );
  }

  Widget _caseCard(Json c) {
    final farmer = c['farmer'];
    final emergency = c['is_emergency'] == true;
    final contact = farmer is Map
        ? [farmer['phone'], c['location_text'] ?? farmer['district']]
            .where((x) => x != null && '$x'.isNotEmpty)
            .join(' | ')
        : '';
    final Widget action = switch (c['status']) {
      'open' => FilledButton(onPressed: () => _take(c), child: const Text('Handle')),
      'taken' => OutlinedButton(onPressed: () => _resolve(c), child: const Text('Resolved')),
      _ => const Chip(label: Text('Resolved')),
    };
    return Card(
      color: emergency && c['status'] != 'resolved' ? Colors.red.shade50 : null,
      shape: emergency
          ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Colors.red))
          : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (emergency)
            const Text('EMERGENCY', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w700)),
          Text('${nameOf(farmer)} - ${animalLabel(c['animal'])}', style: const TextStyle(fontWeight: FontWeight.w600)),
          Text('${c['signs']}'),
          if (contact.isNotEmpty) Text(contact, style: const TextStyle(color: Colors.black54)),
          Text(fmtDate(c['created_at'] as String?), style: const TextStyle(color: Colors.black54, fontSize: 12)),
          Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (farmer is Map)
              IconButton(
                tooltip: 'Call farmer',
                icon: const Icon(Icons.call),
                onPressed: () => callPhone(context, farmer['phone'] as String?),
              ),
            if (c['lat'] != null && c['lng'] != null)
              IconButton(
                tooltip: 'Open location in maps',
                icon: const Icon(Icons.map),
                onPressed: () => openMap(context, c['lat'] as num, c['lng'] as num),
              ),
            TextButton.icon(
              onPressed: () => _history(c),
              icon: const Icon(Icons.history),
              label: const Text('History'),
            ),
            action,
          ]),
        ]),
      ),
    );
  }
}
