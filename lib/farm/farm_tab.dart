import 'package:flutter/material.dart';

import '../common.dart';
import '../i18n.dart';
import '../offline.dart';
import '../theme.dart';

/// Farm details, GPS location, workers and the work they have done.
class FarmTab extends StatefulWidget {
  final Json farm;
  final bool isOwner;
  final Future<void> Function() onChanged;
  final Future<void> Function() onAddFarm;
  const FarmTab({
    super.key,
    required this.farm,
    required this.isOwner,
    required this.onChanged,
    required this.onAddFarm,
  });

  @override
  State<FarmTab> createState() => _FarmTabState();
}

class _FarmTabState extends State<FarmTab> {
  List<Json> _workers = [];
  List<Json> _done = [];
  List<Json> _shares = [];
  Json? _owner;
  bool _loading = true;

  String get _farmId => widget.farm['id'] as String;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final workers = await Offline.list('farm-workers-$_farmId', () => db
          .from('farm_workers')
          .select('worker_id, added_at, worker:profiles!farm_workers_worker_id_fkey(full_name, phone)')
          .eq('farm_id', _farmId));
      final since = today.subtract(const Duration(days: 7)).toUtc().toIso8601String();
      final done = await Offline.list('farm-done-$_farmId', () => db
          .from('tasks')
          .select('id, title, done_at, done_by, photo_path, status, animal:animals(species, tag, flock_size)')
          .eq('farm_id', _farmId)
          .eq('status', 'done')
          .gte('done_at', since)
          .order('done_at', ascending: false)
          .limit(40));
      Json? owner;
      List<Json> shares = [];
      if (widget.isOwner) {
        shares = await Offline.list('vet-shares-$_farmId', () => db
            .from('vet_shares')
            .select('vet_id, created_at, vet:profiles!vet_shares_vet_id_fkey(full_name, phone, district)')
            .eq('farm_id', _farmId));
      } else {
        owner = await Offline.one('farm-owner-$_farmId',
            () => db.from('profiles').select('full_name, phone').eq('id', widget.farm['owner_id']).single());
      }
      if (!mounted) return;
      setState(() {
        _workers = workers;
        _done = done;
        _owner = owner;
        _shares = shares;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showMsg(context, errorText(e));
    }
  }

  String _who(String? id) {
    if (id == null) return '';
    if (id == myId) return 'You';
    for (final w in _workers) {
      if (w['worker_id'] == id) return nameOf(w['worker']);
    }
    return id == widget.farm['owner_id'] ? 'Owner' : 'Someone';
  }

  Future<void> _editFarm() async {
    final f = widget.farm;
    final r = await formDialog(context, title: 'Farm details', fields: [
      field('name', 'Farm name', initial: f['name'] as String? ?? ''),
      field('district', 'District', initial: f['district'] as String? ?? ''),
      field('village', 'Village / parish', initial: f['village'] as String? ?? ''),
    ]);
    if (r == null || !mounted) return;
    final ok = await runAction(context, () async => await db.from('farms').update(r).eq('id', _farmId), 'Saved');
    if (ok) await widget.onChanged();
  }

  Future<void> _saveLocation() async {
    final pos = await currentPosition(context);
    if (pos == null || !mounted) return;
    final ok = await runAction(
      context,
      () async => await db.from('farms').update({'lat': pos.latitude, 'lng': pos.longitude}).eq('id', _farmId),
      'Farm location saved',
    );
    if (ok) await widget.onChanged();
  }

  Future<void> _addWorker() async {
    final r = await formDialog(context, title: 'Add a worker', ok: 'Add', fields: [
      field('email', "Worker's email (they must sign up first)", type: TextInputType.emailAddress),
    ]);
    if (r == null || (r['email'] ?? '').isEmpty || !mounted) return;
    try {
      final res = await db.rpc('add_farm_worker', params: {'p_farm_id': _farmId, 'p_email': r['email']});
      if (mounted) showMsg(context, '${nameOf(res, 'Worker')} added. They will see this farm when they log in.');
      await _load();
    } catch (e) {
      if (mounted) showMsg(context, errorText(e));
    }
  }

  Future<void> _removeWorker(Json w) async {
    if (!await confirm(context, 'Remove worker?', '${nameOf(w['worker'])} will no longer see this farm.', ok: 'Remove')) {
      return;
    }
    if (!mounted) return;
    final ok = await runAction(
      context,
      () async => await db.from('farm_workers').delete().eq('farm_id', _farmId).eq('worker_id', w['worker_id']),
      'Worker removed',
    );
    if (ok) await _load();
  }

  Future<void> _shareWithVet() async {
    List<Json> vets;
    try {
      vets = await db
          .from('profiles')
          .select('id, full_name, district, phone')
          .eq('role', 'vet')
          .eq('vet_status', 'approved')
          .order('full_name');
    } catch (e) {
      if (mounted) showMsg(context, errorText(e));
      return;
    }
    final district = '${widget.farm['district'] ?? ''}'.toLowerCase();
    vets.sort((a, b) => ('${a['district']}'.toLowerCase() == district ? 0 : 1)
        .compareTo('${b['district']}'.toLowerCase() == district ? 0 : 1));
    final already = {for (final s in _shares) s['vet_id']};
    if (!mounted) return;
    final picked = await showDialog<Json>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(tr('Share with a vet')),
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Text('The vet will see all animals and records on this farm (not money). You can stop sharing any time.',
                style: TextStyle(fontSize: 13)),
          ),
          for (final v in vets.where((v) => !already.contains(v['id'])))
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, v),
              child: Text('${nameOf(v)}${v['district'] != null ? ' - ${v['district']}' : ''}'),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    final ok = await runAction(
      context,
      () async => await db.from('vet_shares').insert({'farm_id': _farmId, 'vet_id': picked['id'], 'shared_by': myId}),
      'Records shared with ${nameOf(picked)}',
    );
    if (ok) await _load();
  }

  Future<void> _stopSharing(Json s) async {
    final ok = await runAction(
      context,
      () async => await db.from('vet_shares').delete().eq('farm_id', _farmId).eq('vet_id', s['vet_id']),
      'Sharing stopped',
    );
    if (ok) await _load();
  }

  Future<void> _leave() async {
    if (!await confirm(context, 'Leave this farm?', 'You will no longer see ${widget.farm['name']}.', ok: 'Leave')) return;
    if (!mounted) return;
    final ok = await runAction(
      context,
      () async => await db.from('farm_workers').delete().eq('farm_id', _farmId).eq('worker_id', myId),
      'You left the farm',
    );
    if (ok) await widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final f = widget.farm;
    final hasGps = f['lat'] != null && f['lng'] != null;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.home_work_outlined),
            title: Text('${f['name']}'),
            subtitle: Text([f['village'], f['district']].where((x) => x != null && '$x'.isNotEmpty).join(', ')),
            trailing: widget.isOwner ? const Icon(Icons.edit) : null,
            onTap: widget.isOwner ? _editFarm : null,
          ),
        ),
        Card(
          child: ListTile(
            leading: Icon(Icons.location_on_outlined, color: hasGps ? Colors.green : null),
            title: Text(hasGps ? 'Farm location saved' : 'Farm location not saved'),
            subtitle: const Text('Helps vets find you in an emergency'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (hasGps)
                IconButton(icon: const Icon(Icons.map), onPressed: () => openMap(context, f['lat'] as num, f['lng'] as num)),
              if (widget.isOwner)
                TextButton(onPressed: _saveLocation, child: Text(hasGps ? 'Update' : 'Save here')),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        if (widget.isOwner) ...[
          Row(children: [
            Expanded(child: Text(tr('Workers'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16))),
            TextButton.icon(onPressed: _addWorker, icon: const Icon(Icons.person_add), label: const Text('Add')),
          ]),
          if (_workers.isEmpty)
            const ListTile(
              title: Text('No workers yet'),
              subtitle: Text('Workers sign up with "My farm", then you add them here by email. '
                  'They see animals and tasks, but not money.'),
            ),
          for (final w in _workers)
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text(nameOf(w['worker'])),
              subtitle: Text(w['worker'] is Map ? '${w['worker']['phone'] ?? ''}' : ''),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  icon: const Icon(Icons.call),
                  onPressed: () => callPhone(context, w['worker'] is Map ? w['worker']['phone'] as String? : null),
                ),
                IconButton(icon: const Icon(Icons.close), onPressed: () => _removeWorker(w)),
              ]),
            ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: Text(tr('Vets who can see my records'),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
            ),
            TextButton.icon(onPressed: _shareWithVet, icon: const Icon(Icons.share), label: Text(tr('Share with a vet'))),
          ]),
          if (_shares.isEmpty)
            const ListTile(
              title: Text('Not shared with any vet'),
              subtitle: Text('Vets only see an animal when you report it sick. Share to let your vet see the whole farm history.'),
            ),
          for (final sh in _shares)
            ListTile(
              leading: const Icon(Icons.medical_services_outlined),
              title: Text(nameOf(sh['vet'])),
              subtitle: Text('Since ${fmtDate(sh['created_at'] as String?)}'),
              trailing: TextButton(onPressed: () => _stopSharing(sh), child: const Text('Stop')),
            ),
        ] else
          Card(
            child: ListTile(
              leading: const Icon(Icons.badge_outlined),
              title: Text('You work on this farm for ${nameOf(_owner, 'the owner')}'),
              trailing: _owner?['phone'] != null
                  ? IconButton(icon: const Icon(Icons.call), onPressed: () => callPhone(context, _owner!['phone'] as String?))
                  : null,
            ),
          ),
        const SizedBox(height: 12),
        Text(tr('Work done this week'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
        if (_done.isEmpty) const ListTile(title: Text('Nothing ticked DONE yet this week')),
        for (final t in _done)
          ListTile(
            leading: t['photo_path'] != null
                ? GestureDetector(
                    onTap: () => showDialog(
                      context: context,
                      builder: (_) => Dialog(child: StoragePhoto(t['photo_path'] as String, size: 320)),
                    ),
                    child: StoragePhoto(t['photo_path'] as String,
                        species: t['animal'] is Map ? t['animal']['species'] as String? : null),
                  )
                : t['animal'] is Map
                    ? SpeciesBadge(t['animal']['species'] as String?, size: 48)
                    : const Icon(Icons.check_circle, color: AppColors.pasture),
            title: Text('${t['title']}'),
            subtitle: Text([
              if (t['animal'] is Map) animalLabel(t['animal']),
              '${_who(t['done_by'] as String?)} - ${fmtDate(t['done_at'] as String?)}',
            ].join('\n')),
          ),
        const SizedBox(height: 24),
        if (widget.isOwner)
          OutlinedButton.icon(onPressed: widget.onAddFarm, icon: const Icon(Icons.add), label: const Text('Add another farm'))
        else
          OutlinedButton.icon(onPressed: _leave, icon: const Icon(Icons.exit_to_app), label: const Text('Leave this farm')),
      ]),
    );
  }
}
