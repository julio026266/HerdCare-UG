import 'package:flutter/material.dart';

import '../case_report.dart';
import '../common.dart';
import '../guides/cattle_guide.dart';
import '../guides/goat_sheep_guide.dart';
import '../guides/poultry_guide.dart';
import '../i18n.dart';
import '../offline.dart';
import '../reminders.dart';
import 'emergency_screen.dart';
import '../theme.dart';

class AnimalsTab extends StatefulWidget {
  final Json farm;
  final bool isOwner;
  const AnimalsTab({super.key, required this.farm, required this.isOwner});

  @override
  State<AnimalsTab> createState() => _AnimalsTabState();
}

class _AnimalsTabState extends State<AnimalsTab> {
  List<Json> _animals = [];
  bool _loading = true;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final animals = await Offline.list('animals-${widget.farm['id']}', () => db
          .from('animals')
          .select()
          .eq('farm_id', widget.farm['id'])
          .eq('status', 'active')
          .order('species')
          .order('tag'));
      if (!mounted) return;
      setState(() {
        _animals = animals;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showMsg(context, errorText(e));
    }
  }

  Future<void> _addAnimal() async {
    String species = addableSpecies.first;
    String? sex;
    DateTime? born;
    final tag = TextEditingController();
    final breed = TextEditingController();
    final count = TextEditingController(text: '100');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          final flock = isFlock(species);
          return AlertDialog(
            title: Text(tr('Add animal')),
            content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                DropdownButton<String>(
                  isExpanded: true,
                  value: species,
                  items: [for (final s in addableSpecies) DropdownMenuItem(value: s, child: SpeciesLabel(s))],
                  onChanged: (v) => setD(() => species = v!),
                ),
                TextField(
                  controller: tag,
                  decoration: InputDecoration(labelText: flock ? 'Batch name (e.g. Batch A)' : 'Name or tag (e.g. GOAT-KCH-001)'),
                ),
                if (species == 'Cattle' || species == 'Goat' || species == 'Pig' || species == 'Dog')
                  TextField(
                    controller: breed,
                    decoration: InputDecoration(
                        labelText: species == 'Cattle' ? 'Breed (e.g. Ankole, Friesian)' : 'Breed (optional)'),
                  ),
                if (flock)
                  TextField(
                    controller: count,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Number of birds'),
                  )
                else
                  DropdownButton<String?>(
                    isExpanded: true,
                    value: sex,
                    hint: const Text('Sex'),
                    items: const [
                      DropdownMenuItem(value: 'female', child: Text('Female')),
                      DropdownMenuItem(value: 'male', child: Text('Male')),
                    ],
                    onChanged: (v) => setD(() => sex = v),
                  ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(born == null
                      ? (isFlock(species)
                          ? tr('Hatch date (Day 1) - needed for the vaccine calendar')
                          : species == 'Goat' || species == 'Sheep'
                              ? tr('Date of birth - for the kid/lamb calendar (optional for adults)')
                              : 'Date of birth (optional)')
                      : '${isFlock(species) ? tr('Hatched') : 'Born'} ${fmtDate(isoDate(born!))}'),
                  trailing: const Icon(Icons.calendar_month),
                  onTap: () async {
                    final d = await pickDate(ctx, born ?? today);
                    if (d != null) setD(() => born = d);
                  },
                ),
                const Text('Vaccination and deworming reminders are added automatically.',
                    style: TextStyle(fontSize: 12, color: Colors.black54)),
              ]),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              FilledButton(
                onPressed: () {
                  // Every poultry reminder counts from the hatch date, so it is needed.
                  if (isFlock(species) && born == null) {
                    showMsg(ctx, tr('Choose the hatch date (or about when the birds hatched)'));
                    return;
                  }
                  Navigator.pop(ctx, true);
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
    if (ok == true && mounted) {
      final t = tag.text.trim();
      final n = int.tryParse(count.text) ?? 1;
      final saved = await saveOp(
        context,
        Offline.insertOp('animals', {
          'farm_id': widget.farm['id'],
          'species': species,
          'tag': t.isEmpty ? 'No tag' : t,
          'breed': breed.text.trim().isEmpty ? null : breed.text.trim(),
          'sex': isFlock(species) ? null : sex,
          'flock_size': isFlock(species) ? (n < 1 ? 1 : n) : 1,
          'birth_date': born == null ? null : isoDate(born!),
        }),
        'Animal added with its health schedule and predicted dates',
      );
      if (saved && Offline.online.value) await _load();
    }
    tag.dispose();
    breed.dispose();
    count.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _search.toLowerCase();
    final shown = _animals
        .where((a) => q.isEmpty || '${a['tag']} ${a['species']} ${a['breed'] ?? ''}'.toLowerCase().contains(q))
        .toList();
    final counts = <String, int>{};
    for (final a in _animals) {
      final s = a['species'] as String;
      counts[s] = (counts[s] ?? 0) + (isFlock(s) ? (a['flock_size'] as int? ?? 1) : 1);
    }
    return Scaffold(
      floatingActionButton: FloatingActionButton(onPressed: _addAnimal, child: const Icon(Icons.add)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 96), children: [
                TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Find by tag or name (e.g. GOAT-KCH-001)',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) => setState(() => _search = v),
                ),
                const SizedBox(height: 8),
                if (counts.isNotEmpty)
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final e in counts.entries)
                      Chip(
                        avatar: CircleAvatar(backgroundColor: speciesColor(e.key), radius: 6),
                        label: Text('${e.value} ${plural(e.key, e.value)}'),
                      ),
                  ]),
                if (_animals.isEmpty) EmptyState(tr('No animals yet. Tap + to add.'), top: 60),
                for (final a in shown)
                  ListTile(
                    leading: a['photo_path'] != null
                        ? StoragePhoto(a['photo_path'] as String, size: 52, species: a['species'] as String?)
                        : SpeciesBadge(a['species'] as String?),
                    title: Text(animalLabel(a)),
                    subtitle: Text([
                      if (a['breed'] != null) a['breed'],
                      if (a['due_date'] != null) 'Due ${fmtDate(a['due_date'] as String?)}',
                      if (isFlock(a['species'] as String?) && a['birth_date'] != null)
                        '${tr('Day')} ${1 - daysFromToday(a['birth_date'] as String)} '
                            '(${tr('week')} ${(-daysFromToday(a['birth_date'] as String)) ~/ 7 + 1})',
                    ].join(' | ')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AnimalDetailScreen(farm: widget.farm, animal: a, isOwner: widget.isOwner),
                        ),
                      );
                      await _load();
                    },
                  ),
              ]),
            ),
    );
  }
}

// ---------------------------------------------------------------- one animal

class AnimalDetailScreen extends StatefulWidget {
  final Json farm;
  final Json animal;
  final bool isOwner;
  const AnimalDetailScreen({super.key, required this.farm, required this.animal, required this.isOwner});

  @override
  State<AnimalDetailScreen> createState() => _AnimalDetailScreenState();
}

class _AnimalDetailScreenState extends State<AnimalDetailScreen> {
  late Json _a = widget.animal;
  List<Json> _records = [];
  List<Json> _tasks = [];
  bool _loading = true;

  String? get _species => _a['species'] as String?;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final id = _a['id'];
      final a = await Offline.one('animal-$id', () => db.from('animals').select().eq('id', id).single());
      final records = await Offline.list('records-$id', () => db
          .from('animal_records')
          .select()
          .eq('animal_id', id)
          .order('record_date', ascending: false)
          .order('created_at', ascending: false));
      final tasks = await Offline.list('animal-tasks-$id', () => db
          .from('tasks')
          .select()
          .eq('animal_id', id)
          .eq('status', 'pending')
          .order('due_date'));
      if (!mounted) return;
      setState(() {
        _a = a;
        _records = records;
        _tasks = tasks;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showMsg(context, errorText(e));
    }
  }

  Future<void> _addRecord(RecordType type) async {
    DateTime date = today;
    final qty = TextEditingController();
    final product = TextEditingController();
    final notes = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(type.label),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${type.key == 'pregnancy' ? 'Date served' : 'Date'}: ${fmtDate(isoDate(date))}'),
                trailing: const Icon(Icons.calendar_month),
                onTap: () async {
                  final d = await pickDate(ctx, date);
                  if (d != null) setD(() => date = d);
                },
              ),
              if (type.unit != null)
                TextField(
                  controller: qty,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: 'Amount (${type.unit})'),
                ),
              if (type.product)
                TextField(
                  controller: product,
                  decoration: InputDecoration(labelText: type.key == 'feed' ? 'Feed type' : 'Drug / vaccine name'),
                ),
              TextField(controller: notes, decoration: const InputDecoration(labelText: 'Notes (optional)')),
              if (type.key == 'pregnancy')
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('HerdCare works out the date to ${birthWord(_species)} and reminds you.',
                      style: const TextStyle(fontSize: 12, color: Colors.black54)),
                ),
              if (type.key == 'treatment')
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('You will get a reminder in 3 days to check the animal.',
                      style: TextStyle(fontSize: 12, color: Colors.black54)),
                ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    final q = num.tryParse(qty.text.trim());
    final p = product.text.trim();
    final n = notes.text.trim();
    qty.dispose();
    product.dispose();
    notes.dispose();
    if (ok != true || !mounted) return;

    final before = _engineDates();
    final saved = await saveOp(
      context,
      Offline.insertOp('animal_records', {
        'farm_id': widget.farm['id'],
        'animal_id': _a['id'],
        'record_type': type.key,
        'quantity': q,
        'unit': type.unit,
        'product': p.isEmpty ? null : p,
        'record_date': isoDate(date),
        'notes': n.isEmpty ? null : n,
        'created_by': myId,
      }),
      tr('Saved'),
    );
    if (!saved || !mounted) return;
    // Flock deaths reduce the flock size.
    if (type.key == 'mortality' && q != null && isFlock(_species)) {
      final left = (_a['flock_size'] as int? ?? 1) - q.round();
      await saveOp(
        context,
        Offline.updateOp('animals', left > 0 ? {'flock_size': left} : {'status': 'dead'}, eq: {'id': _a['id'] as Object}),
        'Flock size updated',
      );
    }
    await _afterChange(before);
  }

  // ---------------------------------------------------------------- recalculation on screen

  /// Predicted dates (by engine key) and the next vaccine/deworming of each kind (by title).
  Map<String, Json> _engineDates() {
    final m = <String, Json>{
      for (final t in _tasks.where((t) => t['source'] == 'engine')) '${t['engine_key']}': t,
    };
    for (final t in _tasks.where((t) => t['source'] != 'engine' &&
        ['vaccination', 'deworming', 'iron_injection', 'washing'].contains(t['task_type']))) {
      m.putIfAbsent('h:${t['title']}', () => t); // tasks are sorted by date: keeps the next one
    }
    return m;
  }

  /// Reloads and shows which predicted dates moved, appeared or were cleared.
  Future<void> _afterChange(Map<String, Json> before) async {
    Reminders.syncFarm('${widget.farm['id']}');
    if (!Offline.online.value) {
      if (mounted) showMsg(context, 'Dates will update when the change is sent');
      return;
    }
    await _load();
    if (!mounted) return;
    final after = _engineDates();
    final lines = <String>[];
    for (final e in after.entries) {
      final old = before[e.key];
      final due = fmtDate(e.value['due_date'] as String?);
      final health = e.key.startsWith('h:');
      if (old == null) {
        lines.add('${health ? tr('Next') : 'New'}: ${e.value['title']} - $due');
      } else if (old['id'] != e.value['id'] && health) {
        // The record ticked off this reminder; the next one is counted from the date given.
        lines.add('${tr('Done')}: ${old['title']} (${fmtDate(old['due_date'] as String?)})');
        lines.add('${tr('Next')}: ${e.value['title']} - $due');
      } else if (old['due_date'] != e.value['due_date']) {
        lines.add('Moved: ${e.value['title']} - ${fmtDate(old['due_date'] as String?)} -> $due');
      }
    }
    for (final e in before.entries) {
      if (!after.containsKey(e.key)) {
        lines.add(e.key.startsWith('h:') ? '${tr('Done')}: ${e.value['title']}' : 'Cleared: ${e.value['title']}');
      }
    }
    if (lines.isEmpty) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Reminders updated')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [for (final l in lines) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(l))],
        ),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
      ),
    );
  }

  Future<void> _editRecord(Json r) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            title: Text('${recordLabel(r['record_type'] as String, _species)} - ${fmtDate(r['record_date'] as String?)}'),
          ),
          ListTile(
            leading: const Icon(Icons.edit_calendar),
            title: Text(tr('Change date')),
            onTap: () => Navigator.pop(ctx, 'date'),
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: Text(tr('Delete')),
            onTap: () => Navigator.pop(ctx, 'delete'),
          ),
        ]),
      ),
    );
    if (action == null || !mounted) return;
    final before = _engineDates();
    if (action == 'date') {
      final d = await pickDate(context, DateTime.parse(r['record_date'] as String));
      if (d == null || !mounted) return;
      final ok = await saveOp(
        context,
        Offline.updateOp('animal_records', {'record_date': isoDate(d)}, eq: {'id': r['id'] as Object}),
        tr('Saved'),
      );
      if (ok) await _afterChange(before);
    } else {
      if (!await confirm(context, '${tr('Delete')}?', recordLabel(r['record_type'] as String, _species), ok: tr('Delete'))) {
        return;
      }
      if (!mounted) return;
      final ok = await saveOp(context, Offline.deleteOp('animal_records', {'id': r['id'] as Object}), 'Deleted');
      if (ok) await _afterChange(before);
    }
  }

  Future<void> _setPhoto() async {
    final source = await pickPhotoSource(context, species: _species, title: animalLabel(_a));
    if (source == null || !mounted) return;
    final path = await takeAndUploadPhoto(context, widget.farm['id'] as String, 'animals',
        source: source, fileName: _a['id'] as String);
    if (path == null || !mounted) return;
    final ok = await runAction(
      context,
      () async => await db.from('animals').update({'photo_path': path}).eq('id', _a['id']),
      tr('Saved'),
    );
    if (ok) await _load();
  }

  /// Full report (signs, since when, how many, treatment, photo, voice note), then the chat with the vet.
  Future<void> _reportSick() async {
    final caseId = await reportSickAnimal(context, animals: [_a], animalId: _a['id'] as String);
    if (caseId != null && mounted) await openCaseChat(context, caseId);
  }

  Future<void> _remove() async {
    if (!await confirm(context, 'Remove animal?', '${animalLabel(_a)}, its records and tasks will be deleted.',
        ok: 'Remove')) {
      return;
    }
    if (!mounted) return;
    final ok = await runAction(context, () async => await db.from('animals').delete().eq('id', _a['id']), 'Removed');
    if (ok && mounted) Navigator.pop(context);
  }

  Future<void> _markSold() async {
    final ok = await runAction(
      context,
      () async => await db.from('animals').update({'status': 'sold'}).eq('id', _a['id']),
      'Marked as sold',
    );
    if (ok && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final types = recordTypesFor(_species);
    return Scaffold(
      appBar: AppBar(
        title: Text(animalLabel(_a)),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'sold') _markSold();
              if (v == 'remove') _remove();
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'sold', child: Text('Mark as sold')),
              if (widget.isOwner) const PopupMenuItem(value: 'remove', child: Text('Remove animal')),
            ],
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.all(16), children: [
                if (_a['photo_path'] != null)
                  GestureDetector(
                    onTap: _setPhoto,
                    child: StoragePhoto(_a['photo_path'] as String,
                        size: double.infinity, height: 220, species: _species),
                  )
                else
                  // No photo yet: the enterprise icon fills the photo space; tap it to take one.
                  PhotoSpace(_species, height: 200, onTap: _setPhoto),
                if (_a['photo_path'] != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _setPhoto,
                      icon: const Icon(Icons.photo_camera_outlined, size: 18),
                      label: Text(tr('Change photo')),
                    ),
                  ),
                const SizedBox(height: 8),
                Text([
                  if (_a['breed'] != null) 'Breed: ${_a['breed']}',
                  if (_a['sex'] != null) 'Sex: ${_a['sex']}',
                  if (_a['birth_date'] != null)
                    '${isFlock(_species) ? 'Hatched' : 'Born'}: ${fmtDate(_a['birth_date'] as String?)}',
                  if (_a['due_date'] != null) 'Due to ${birthWord(_species)}: ${fmtDate(_a['due_date'] as String?)}',
                ].join('\n')),
                // Poultry: this week's heat, water, feed and target weight (MAAIF), with the calendar.
                if (isFlock(_species)) ...[const SizedBox(height: 8), PoultryThisWeekCard(_a)],
                // Goats and sheep: life stage or pregnancy, what to do now, calendar and breeding planner.
                if (_species == 'Goat' || _species == 'Sheep') ...[const SizedBox(height: 8), GoatSheepStageCard(_a)],
                // Cattle: calf stage, heifer or cow (or pregnancy), what to do now, calendar and breeding planner.
                if (_species == 'Cattle') ...[const SizedBox(height: 8), CattleStageCard(_a)],
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _reportSick,
                      icon: const Icon(Icons.flag),
                      label: Text(tr('Report sick')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: AppColors.emergency),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => EmergencyScreen(farm: widget.farm, animal: _a)),
                      ),
                      icon: const Icon(Icons.emergency),
                      label: Text(tr('Emergency')),
                    ),
                  ),
                ]),
                const SizedBox(height: 16),
                Text(tr('Add a record'), style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final t in types) ActionChip(label: Text(t.label), onPressed: () => _addRecord(t)),
                ]),
                const SizedBox(height: 16),
                if (_tasks.any((t) => t['source'] == 'engine')) ...[
                  Card(
                    color: Colors.green.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr('Expected dates'), style: const TextStyle(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        for (final t in _tasks.where((t) => t['source'] == 'engine'))
                          Text('${fmtDate(t['due_date'] as String?)}  ${t['title']}'),
                        const SizedBox(height: 4),
                        const Text('Worked out from the records below. Record an early or late birth, heat or '
                            'weaning and these dates update. Long-press a record to fix its date.',
                            style: TextStyle(fontSize: 12, color: Colors.black54)),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                Text('${tr('Coming up')} (${_tasks.length})', style: const TextStyle(fontWeight: FontWeight.w600)),
                for (final t in _tasks)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.event_outlined),
                    title: Text('${t['title']}'),
                    subtitle: Text(() {
                      final d = daysFromToday(t['due_date'] as String);
                      return d < 0 ? 'Late by ${-d} days' : d == 0 ? 'Today' : 'In $d days (${fmtDate(t['due_date'] as String?)})';
                    }()),
                  ),
                const SizedBox(height: 16),
                Text('${tr('History')} (${_records.length})', style: const TextStyle(fontWeight: FontWeight.w600)),
                if (_records.isEmpty) EmptyState(tr('No records yet')),
                for (final r in _records)
                  ListTile(
                    dense: true,
                    title: Text(
                        '${recordLabel(r['record_type'] as String, _species)}${r['product'] != null ? ': ${r['product']}' : ''}'),
                    subtitle: Text([
                      fmtDate(r['record_date'] as String?),
                      if (r['quantity'] != null) '${numText(r['quantity'] as num?)} ${r['unit'] ?? ''}',
                      if (r['notes'] != null) r['notes'],
                    ].join(' | ')),
                    onLongPress: () => _editRecord(r),
                  ),
              ]),
            ),
    );
  }
}
