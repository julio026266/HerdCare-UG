import 'package:flutter/material.dart';

import '../common.dart';
import '../i18n.dart';
import '../offline.dart';
import '../reminders.dart';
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
  List<Json> _nearVets = []; // approved vets serving this farm's district, nearest first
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
      final district = widget.farm['district'] as String?;
      final region = regionOf(district);
      final allVets = await Offline.list('near-vets-$_farmId', () => db
          .from('profiles')
          .select('id, full_name, phone, district, service_districts, available')
          .eq('role', 'vet')
          .eq('vet_status', 'approved'));
      final near = allVets.where((v) => vetDistance(v, district) < 2 || (region != null && regionOf(v['district'] as String?) == region)).toList()
        ..sort((a, b) => vetDistance(a, district).compareTo(vetDistance(b, district)));
      if (!mounted) return;
      setState(() {
        _nearVets = near.take(8).toList();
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
    final name = TextEditingController(text: f['name'] as String? ?? '');
    final village = TextEditingController(text: f['village'] as String? ?? '');
    String? district = f['district'] as String?;
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Farm details')),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextFormField(
                controller: name,
                decoration: InputDecoration(labelText: tr('Farm name')),
                validator: (v) => (v ?? '').trim().isEmpty ? tr('Give the farm a name') : null,
              ),
              const SizedBox(height: 12),
              DistrictField(initial: district, label: tr('Farm district'), onChanged: (d) => district = d),
              const SizedBox(height: 12),
              TextFormField(controller: village, decoration: InputDecoration(labelText: tr('Village / parish'))),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Cancel'))),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: Text(tr('Save')),
          ),
        ],
      ),
    );
    final row = {
      'name': name.text.trim(),
      'district': district,
      'village': village.text.trim().isEmpty ? null : village.text.trim(),
    };
    name.dispose();
    village.dispose();
    if (ok != true || !mounted) return;
    final saved = await runAction(context, () async => await db.from('farms').update(row).eq('id', _farmId), 'Saved');
    if (saved) await widget.onChanged();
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
          .select('id, full_name, district, phone, service_districts')
          .eq('role', 'vet')
          .eq('vet_status', 'approved')
          .order('full_name');
    } catch (e) {
      if (mounted) showMsg(context, errorText(e));
      return;
    }
    final district = widget.farm['district'] as String?;
    vets.sort((a, b) => vetDistance(a, district).compareTo(vetDistance(b, district)));
    final already = {for (final s in _shares) s['vet_id']};
    if (!mounted) return;
    final picked = await showDialog<Json>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(tr('Share with a vet')),
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Text('The vet will see all animals and records on this farm. You can stop sharing any time.',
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
        ReminderSettingsCard(farmId: _farmId),
        const SizedBox(height: 12),
        // Vets serving this farm's district: reports from this farm go to them first.
        Text(tr('Vets near your farm'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
        Text(
          '${tr('Sick-animal reports and emergencies from this farm go to a vet in')} ${f['district'] ?? tr('your district')} '
          '${tr('first, then nearby vets.')}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (_nearVets.isEmpty)
          ListTile(title: Text(tr('No approved vet in your area yet. Reports go to all vets.'))),
        for (final v in _nearVets)
          ListTile(
            leading: const Icon(Icons.medical_services_outlined, color: AppColors.pasture),
            title: Text(nameOf(v)),
            subtitle: Text([
              v['district'] == f['district']
                  ? '${v['district']} (${tr('your district')})'
                  : vetDistance(v, f['district'] as String?) == 1
                      ? '${v['district']}, ${tr('also covers')} ${f['district']}'
                      : '${v['district']}',
              if (v['available'] == false) tr('away now'),
            ].join(' | ')),
            trailing: IconButton(
              tooltip: tr('Call'),
              icon: const Icon(Icons.call),
              onPressed: () => callPhone(context, v['phone'] as String?),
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
                  'They see animals, tasks and production records.'),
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

/// Phone reminders for this farm's vaccinations (saved on this phone).
class ReminderSettingsCard extends StatefulWidget {
  final String farmId;
  const ReminderSettingsCard({super.key, required this.farmId});

  @override
  State<ReminderSettingsCard> createState() => _ReminderSettingsCardState();
}

class _ReminderSettingsCardState extends State<ReminderSettingsCard> {
  late ReminderSettings _s = Reminders.settings;

  Future<void> _set(ReminderSettings s) async {
    setState(() => _s = s);
    if (s.on) await Reminders.askPermission();
    await Reminders.save(s, farmId: widget.farmId);
  }

  ReminderSettings _with({bool? on, int? hour, int? minute, bool? eve, bool? all}) => ReminderSettings(
        on: on ?? _s.on,
        hour: hour ?? _s.hour,
        minute: minute ?? _s.minute,
        eveBefore: eve ?? _s.eveBefore,
        allTasks: all ?? _s.allTasks,
      );

  @override
  Widget build(BuildContext context) {
    final time = TimeOfDay(hour: _s.hour, minute: _s.minute);
    return Card(
      child: Column(children: [
        SwitchListTile(
          secondary: const Icon(Icons.notifications_active_outlined, color: AppColors.pasture),
          title: Text(tr('Vaccination reminders on this phone')),
          subtitle: Text(tr('Rings on the day a vaccine or dewormer is due, even with no internet')),
          value: _s.on,
          onChanged: (v) => _set(_with(on: v)),
        ),
        if (_s.on) ...[
          ListTile(
            leading: const Icon(Icons.schedule),
            title: Text(tr('Morning reminder time')),
            trailing: Text(time.format(context), style: const TextStyle(fontWeight: FontWeight.w700)),
            onTap: () async {
              final t = await showTimePicker(context: context, initialTime: time);
              if (t != null) await _set(_with(hour: t.hour, minute: t.minute));
            },
          ),
          SwitchListTile(
            title: Text(tr('Also remind me the evening before')),
            subtitle: Text(tr('At 6:30 pm, to get the vaccine ready')),
            value: _s.eveBefore,
            onChanged: (v) => _set(_with(eve: v)),
          ),
          SwitchListTile(
            title: Text(tr('Remind me of all farm tasks')),
            subtitle: Text(tr('Off: vaccines, deworming and iron injections only')),
            value: _s.allTasks,
            onChanged: (v) => _set(_with(all: v)),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: TextButton.icon(
                onPressed: () async {
                  await Reminders.askPermission();
                  await Reminders.test();
                },
                icon: const Icon(Icons.notifications_none),
                label: Text(tr('Send a test reminder')),
              ),
            ),
          ),
        ],
      ]),
    );
  }
}
