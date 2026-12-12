import 'package:flutter/material.dart';

import 'case_chat.dart';
import 'common.dart';
import 'guides/cattle_guide.dart';
import 'guides/goat_sheep_guide.dart';
import 'guides/poultry_guide.dart';
import 'i18n.dart';
import 'offline.dart';
import 'theme.dart';

class VetDashboard extends StatefulWidget {
  const VetDashboard({super.key});

  @override
  State<VetDashboard> createState() => _VetDashboardState();
}

class _VetDashboardState extends State<VetDashboard> {
  Json? _profile;
  List<Json> _cases = [];
  List<Json> _alerts = [];
  List<Json> _shares = [];
  bool _loading = true;
  String? _zone; // district
  String? _species;
  String _urgency = 'all'; // all | emergency | normal

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final profile = await Offline.one('profile', () => db.from('profiles').select().eq('id', myId).single());
      // The database returns cases assigned to this vet, open cases with no vet in their area, and this vet's own cases.
      final cases = await Offline.list('vet-cases', () => db
          .from('cases')
          .select(caseColumns)
          .order('is_emergency', ascending: false)
          .order('created_at', ascending: false));
      final alerts = await Offline.list(
          'alerts', () => db.from('disease_alerts').select().eq('active', true).order('created_at', ascending: false));
      final shares = await Offline.list('vet-shared-farms', () => db
          .from('vet_shares')
          .select('farm_id, created_at, farm:farms(id, name, district, village, lat, lng, '
              'owner:profiles!farms_owner_id_fkey(full_name, phone))')
          .eq('vet_id', myId));
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _cases = cases;
        _alerts = alerts;
        _shares = shares;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showMsg(context, errorText(e));
    }
  }

  Future<void> _take(Json c) async {
    if (!Offline.online.value) {
      await saveOp(
        context,
        Offline.updateOp('cases', {'vet_id': myId, 'status': 'taken'}, eq: {'id': c['id'] as Object, 'status': 'open'}),
        'Case taken',
      );
      return;
    }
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
      if (Offline.isNetworkError(e) && mounted) {
        Offline.online.value = false;
        await _take(c);
        return;
      }
      if (mounted) showMsg(context, errorText(e));
    }
  }

  Future<void> _resolve(Json c) async {
    final ok = await saveOp(
      context,
      Offline.updateOp('cases', {'status': 'resolved'}, eq: {'id': c['id'] as Object}),
      'Case marked as resolved',
    );
    if (ok && Offline.online.value) await _load();
  }

  /// Pass the case to the next vet in the area.
  Future<void> _decline(Json c) async {
    if (!Offline.online.value) {
      showMsg(context, tr('Passing a case on needs internet'));
      return;
    }
    if (!await confirm(context, tr('Pass this case on?'),
        tr('It will go to the next vet in the area. Call the farmer first if you can help by phone.'),
        ok: tr('Pass on'))) {
      return;
    }
    if (!mounted) return;
    final ok = await runAction(context, () async => await db.rpc('decline_case', params: {'p_case': c['id']}),
        tr('Case passed to the next vet'));
    if (ok) await _load();
  }

  Future<void> _setAvailable(bool v) async {
    final ok = await runAction(context, () async => await db.from('profiles').update({'available': v}).eq('id', myId),
        v ? tr('You will get new cases') : tr('New cases will go to other vets'));
    if (ok) await _load();
  }

  // ---------------------------------------------------------------- filters

  String? _caseZone(Json c) {
    final f = c['farmer'];
    final d = c['district'] as String? ?? (f is Map ? f['district'] as String? : null);
    return (d == null || d.trim().isEmpty) ? null : d.trim();
  }

  bool _caseMatches(Json c) {
    final a = c['animal'];
    if (_zone != null && (_caseZone(c) ?? '').toLowerCase() != _zone!.toLowerCase()) return false;
    if (_species != null && (a is! Map || a['species'] != _species)) return false;
    if (_urgency == 'emergency' && c['is_emergency'] != true) return false;
    if (_urgency == 'normal' && c['is_emergency'] == true) return false;
    return true;
  }

  bool _alertMatches(Json a) {
    if (_zone != null && '${a['district']}'.toLowerCase() != _zone!.toLowerCase()) return false;
    if (_species != null && a['species'] != null && a['species'] != _species) return false;
    if (_urgency == 'emergency' && a['severity'] != 'danger') return false;
    if (_urgency == 'normal' && a['severity'] == 'danger') return false;
    return true;
  }

  Widget _filters() {
    final zones = <String>{
      for (final c in _cases)
        if (_caseZone(c) != null) _caseZone(c)!,
      for (final a in _alerts) '${a['district']}',
      if (_profile?['district'] != null && '${_profile!['district']}'.trim().isNotEmpty) '${_profile!['district']}'.trim(),
    }.toList()
      ..sort();
    return Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
      DropdownButton<String?>(
        value: zones.contains(_zone) ? _zone : null,
        hint: const Text('All zones'),
        items: [
          const DropdownMenuItem<String?>(value: null, child: Text('All zones')),
          for (final z in zones) DropdownMenuItem<String?>(value: z, child: Text(z)),
        ],
        onChanged: (v) => setState(() => _zone = v),
      ),
      DropdownButton<String?>(
        value: _species,
        hint: const Text('All species'),
        items: [
          const DropdownMenuItem<String?>(value: null, child: Text('All species')),
          for (final sp in addableSpecies) DropdownMenuItem<String?>(value: sp, child: SpeciesLabel(sp)),
        ],
        onChanged: (v) => setState(() => _species = v),
      ),
      SegmentedButton<String>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: 'all', label: Text('All')),
          ButtonSegment(value: 'emergency', label: Text('Urgent')),
          ButtonSegment(value: 'normal', label: Text('Routine')),
        ],
        selected: {_urgency},
        onSelectionChanged: (v) => setState(() => _urgency = v.first),
      ),
    ]);
  }

  Future<void> _history(Json c) => showAnimalHistory(context, c['animal']);

  Future<void> _openChat(Json c) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => CaseChatScreen(caseId: c['id'] as String)));
    if (mounted) setState(() {}); // refresh the new-message dots
  }

  Future<void> _editProfile() async {
    final p = _profile!;
    final r = await formDialog(context, title: 'My profile', fields: [
      field('full_name', 'Full name', initial: p['full_name'] as String? ?? ''),
      field('phone', 'Phone', initial: p['phone'] as String? ?? '', type: TextInputType.phone),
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

  /// Home district and other districts covered decide which farms' cases come to this vet.
  Future<void> _editDistricts() async {
    final p = _profile!;
    final home = await pickDistrict(context, current: p['district'] as String?, title: tr('District where I work'));
    if (home == null || !mounted) return;
    final current = [for (final d in (p['service_districts'] as List? ?? const [])) '$d']..remove(home);
    final covers = await pickDistricts(context, current, exclude: home);
    if (!mounted) return;
    final ok = await runAction(
      context,
      () async => await db
          .from('profiles')
          .update({'district': home, 'service_districts': covers ?? current}).eq('id', myId),
      tr('Districts saved'),
    );
    if (ok) await _load();
  }

  @override
  Widget build(BuildContext context) =>
      Theme(data: AppTheme.vet, child: Builder(builder: _dashboard)); // vets: violet-blue

  Widget _dashboard(BuildContext context) {
    final uid = db.auth.currentUser?.id;
    final allMine = _cases.where((c) => c['vet_id'] == uid).toList();
    final handled = allMine.where((c) => c['status'] == 'resolved').length;
    final mine = allMine.where(_caseMatches).toList();
    final waiting = _cases.where((c) => c['status'] == 'open' && c['assigned_vet_id'] == uid).toList();
    final pool = _cases
        .where((c) => c['status'] == 'open' && c['vet_id'] == null && c['assigned_vet_id'] == null)
        .where(_caseMatches)
        .toList();
    final shownAlerts = _alerts.where(_alertMatches).toList();
    final p = _profile;
    final covers = [for (final d in (p?['service_districts'] as List? ?? const [])) '$d'];
    final available = p?['available'] != false;
    final title = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.vet,
        foregroundColor: Colors.white,
        titleTextStyle: Theme.of(context).textTheme.titleLarge?.copyWith(color: Colors.white),
        title: const Text('Veterinarian dashboard'),
        actions: [
          PopupMenuButton<String>(
            tooltip: tr('Guides'),
            icon: const Icon(Icons.menu_book),
            onSelected: (g) => switch (g) {
              'poultry' => PoultryGuideScreen.open(context),
              'cattle' => CattleGuideScreen.open(context),
              _ => GoatSheepGuideScreen.open(context),
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'cattle',
                child: ListTile(leading: const SpeciesIcon('Cattle', size: 30), title: Text(tr('Cattle guide'))),
              ),
              PopupMenuItem(
                value: 'poultry',
                child: ListTile(leading: const SpeciesIcon('Layers', size: 30), title: Text(tr('Poultry guide'))),
              ),
              PopupMenuItem(
                value: 'goat',
                child: ListTile(leading: const SpeciesIcon('Goat', size: 30), title: Text(tr('Goat and sheep guide'))),
              ),
            ],
          ),
          logoutButton(context),
        ],
      ),
      bottomNavigationBar: const SafeArea(child: OfflineBanner()),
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
                      subtitle: Text('${allMine.where((c) => c['status'] == 'taken').length} in progress'),
                      trailing: Text('$handled', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  // Where this vet works: decides which farms' cases are sent here.
                  Card(
                    child: Column(children: [
                      ListTile(
                        leading: const Icon(Icons.location_on_outlined, color: AppColors.pasture),
                        title: Text('${tr('My district')}: ${p?['district'] ?? tr('not set')}'),
                        subtitle: Text(covers.isEmpty
                            ? tr('Tap to add other districts you cover')
                            : '${tr('Also covering')}: ${covers.join(', ')}'),
                        trailing: const Icon(Icons.edit),
                        onTap: _editDistricts,
                      ),
                      SwitchListTile(
                        title: Text(tr('Available for new cases')),
                        subtitle: Text(available
                            ? tr('Cases from farms in your area come to you')
                            : tr('Away: new cases go to other vets')),
                        value: available,
                        onChanged: _setAvailable,
                      ),
                    ]),
                  ),
                  Card(
                    child: ListTile(
                      title: Text(nameOf(_profile, 'My profile')),
                      subtitle: const Text('Credentials, contacts, education, experience'),
                      trailing: const Icon(Icons.edit),
                      onTap: _editProfile,
                    ),
                  ),
                  for (final a in shownAlerts) alertCard(a),
                  const SizedBox(height: 8),
                  Text('${tr('Assigned to you')} (${waiting.length})', style: title),
                  Text(tr('Accept to handle the case, or pass it on. Emergencies move to the next vet after 15 minutes.'),
                      style: Theme.of(context).textTheme.bodySmall),
                  if (waiting.isEmpty) EmptyState(tr('No new cases for you')),
                  for (final c in waiting) _caseCard(c),
                  const SizedBox(height: 8),
                  _filters(),
                  Text('${tr('Open to all vets')} (${pool.length})', style: title),
                  Text(tr('From areas where no vet is available. Any vet can take them.'),
                      style: Theme.of(context).textTheme.bodySmall),
                  if (pool.isEmpty) ListTile(title: Text(tr('None'))),
                  for (final c in pool) _caseCard(c),
                  const SizedBox(height: 8),
                  Text(tr('My cases'), style: title),
                  if (mine.isEmpty) const ListTile(title: Text('None yet')),
                  for (final c in mine) _caseCard(c),
                  const SizedBox(height: 8),
                  Text('Farms sharing records with me (${_shares.length})', style: title),
                  if (_shares.isEmpty) const ListTile(title: Text('None yet')),
                  for (final sh in _shares)
                    if (sh['farm'] is Map)
                      ListTile(
                        leading: const Icon(Icons.home_work_outlined),
                        title: Text('${sh['farm']['name']}'),
                        subtitle: Text('${nameOf(sh['farm']['owner'])} | '
                            '${[sh['farm']['village'], sh['farm']['district']].where((x) => x != null).join(', ')}'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => VetFarmScreen(farm: Json.from(sh['farm'] as Map))),
                        ),
                      ),
                ],
              ),
            ),
    );
  }

  Widget _caseCard(Json c) {
    final farmer = c['farmer'];
    final emergency = c['is_emergency'] == true;
    final contact = farmer is Map
        ? [farmer['phone'], c['district'] ?? farmer['district']]
            .where((x) => x != null && '$x'.isNotEmpty)
            .join(' | ')
        : '';
    final assignedToMe = c['status'] == 'open' && c['assigned_vet_id'] == db.auth.currentUser?.id;
    final Widget action = switch (c['status']) {
      'open' when assignedToMe => Wrap(spacing: 6, children: [
          OutlinedButton(onPressed: () => _decline(c), child: Text(tr('Pass on'))),
          FilledButton(onPressed: () => _take(c), child: Text(tr('Accept'))),
        ]),
      'open' => FilledButton(onPressed: () => _take(c), child: const Text('Handle')),
      'taken' => OutlinedButton(onPressed: () => _resolve(c), child: const Text('Resolved')),
      _ => const Chip(label: Text('Resolved')),
    };
    final place = [c['location_text'], c['district']].where((x) => x != null && '$x'.isNotEmpty).join(', ');
    final waitedMin = c['assigned_at'] == null
        ? null
        : DateTime.now().difference(DateTime.parse(c['assigned_at'] as String).toLocal()).inMinutes;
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
          // The farmer's report: signs ticked, since when, how many, treatment already given.
          for (final l in caseDetailLines(c))
            Text(l, style: const TextStyle(fontSize: 13)),
          if (contact.isNotEmpty) Text(contact, style: const TextStyle(color: Colors.black54)),
          if (place.isNotEmpty && place != c['district'])
            Text(place, style: const TextStyle(color: Colors.black54)),
          Text(fmtDate(c['created_at'] as String?), style: const TextStyle(color: Colors.black54, fontSize: 12)),
          if (assignedToMe && waitedMin != null)
            Text(
              '${tr('Sent to you')} $waitedMin ${tr('min ago')}'
              '${c['is_emergency'] == true ? ' - ${tr('moves to the next vet after 15 min')}' : ''}',
              style: const TextStyle(color: AppColors.emergency, fontSize: 13, fontWeight: FontWeight.w600),
            ),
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
            ChatButton(c, onPressed: () => _openChat(c)),
            action,
          ]),
        ]),
      ),
    );
  }
}

/// Animal details and its records, for vets.
Future<void> showAnimalHistory(BuildContext context, dynamic a) async {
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
      if (context.mounted) showMsg(context, errorText(e));
    }
    if (!context.mounted) return;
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
            if (a['photo_path'] != null)
              StoragePhoto(a['photo_path'] as String,
                  size: double.infinity, height: 220, species: a['species'] as String?)
            else
              PhotoSpace(a['species'] as String?, height: 150),
            const SizedBox(height: 12),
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

/// A farm shared with this vet: its animals, tap one for its full history.
class VetFarmScreen extends StatelessWidget {
  final Json farm;
  const VetFarmScreen({super.key, required this.farm});

  @override
  Widget build(BuildContext context) {
    final owner = farm['owner'];
    return Scaffold(
      appBar: AppBar(title: Text('${farm['name']}')),
      body: FutureBuilder<List<Json>>(
        future: Offline.list('vet-farm-${farm['id']}', () => db
            .from('animals')
            .select()
            .eq('farm_id', farm['id'])
            .eq('status', 'active')
            .order('species')
            .order('tag')),
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text(errorText(snap.error!)));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final animals = snap.data!;
          return ListView(padding: const EdgeInsets.all(16), children: [
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text(nameOf(owner, 'Farmer')),
              subtitle: Text([farm['village'], farm['district']].where((x) => x != null).join(', ')),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if (owner is Map)
                  IconButton(icon: const Icon(Icons.call), onPressed: () => callPhone(context, owner['phone'] as String?)),
                if (farm['lat'] != null && farm['lng'] != null)
                  IconButton(
                    icon: const Icon(Icons.map),
                    onPressed: () => openMap(context, farm['lat'] as num, farm['lng'] as num),
                  ),
              ]),
            ),
            const Divider(),
            Text('Animals (${animals.length})', style: const TextStyle(fontWeight: FontWeight.w600)),
            for (final a in animals)
              ListTile(
                leading: a['photo_path'] != null
                    ? StoragePhoto(a['photo_path'] as String, size: 52, species: a['species'] as String?)
                    : SpeciesBadge(a['species'] as String?),
                title: Text(animalLabel(a)),
                subtitle: Text([
                  if (a['breed'] != null) a['breed'],
                  if (a['due_date'] != null) 'Due ${fmtDate(a['due_date'] as String?)}',
                ].join(' | ')),
                onTap: () => showAnimalHistory(context, a),
              ),
          ]);
        },
      ),
    );
  }
}
