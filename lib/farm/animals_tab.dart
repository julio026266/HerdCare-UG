import 'package:flutter/material.dart';

import '../common.dart';
import 'emergency_screen.dart';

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
      final animals = await db
          .from('animals')
          .select()
          .eq('farm_id', widget.farm['id'])
          .eq('status', 'active')
          .order('species')
          .order('tag');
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
            title: const Text('Add animal'),
            content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                DropdownButton<String>(
                  isExpanded: true,
                  value: species,
                  items: [for (final s in addableSpecies) DropdownMenuItem(value: s, child: Text(s))],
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
                      ? (species == 'Broilers' ? 'Hatch date (day 1) - needed for vaccines' : 'Date of birth (optional)')
                      : '${species == 'Broilers' ? 'Hatched' : 'Born'} ${fmtDate(isoDate(born!))}'),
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
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
            ],
          );
        },
      ),
    );
    if (ok == true && mounted) {
      final t = tag.text.trim();
      final n = int.tryParse(count.text) ?? 1;
      final saved = await runAction(
        context,
        () async => await db.from('animals').insert({
          'farm_id': widget.farm['id'],
          'species': species,
          'tag': t.isEmpty ? 'No tag' : t,
          'breed': breed.text.trim().isEmpty ? null : breed.text.trim(),
          'sex': isFlock(species) ? null : sex,
          'flock_size': isFlock(species) ? (n < 1 ? 1 : n) : 1,
          'birth_date': born == null ? (species == 'Broilers' ? todayIso : null) : isoDate(born!),
        }),
        'Animal added with its health schedule',
      );
      if (saved) await _load();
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
                    for (final e in counts.entries) Chip(label: Text('${e.value} ${plural(e.key, e.value)}')),
                  ]),
                if (_animals.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 80),
                    child: Center(child: Text('No animals yet. Tap + to add.')),
                  ),
                for (final a in shown)
                  ListTile(
                    leading: CircleAvatar(child: Icon(speciesIcon(a['species'] as String?))),
                    title: Text(animalLabel(a)),
                    subtitle: Text([
                      if (a['breed'] != null) a['breed'],
                      if (a['due_date'] != null) 'Due ${fmtDate(a['due_date'] as String?)}',
                      if (a['species'] == 'Broilers' && a['birth_date'] != null)
                        'Day ${1 - daysFromToday(a['birth_date'] as String)}',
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
      final a = await db.from('animals').select().eq('id', _a['id']).single();
      final records = await db
          .from('animal_records')
          .select()
          .eq('animal_id', _a['id'])
          .order('record_date', ascending: false)
          .order('created_at', ascending: false);
      final tasks = await db
          .from('tasks')
          .select()
          .eq('animal_id', _a['id'])
          .eq('status', 'pending')
          .order('due_date');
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

    final saved = await runAction(
      context,
      () async {
        await db.from('animal_records').insert({
          'farm_id': widget.farm['id'],
          'animal_id': _a['id'],
          'record_type': type.key,
          'quantity': q,
          'unit': type.unit,
          'product': p.isEmpty ? null : p,
          'record_date': isoDate(date),
          'notes': n.isEmpty ? null : n,
          'created_by': myId,
        });
        // Flock deaths reduce the flock size.
        if (type.key == 'mortality' && q != null && isFlock(_species)) {
          final left = (_a['flock_size'] as int? ?? 1) - q.round();
          await db
              .from('animals')
              .update(left > 0 ? {'flock_size': left} : {'status': 'dead'})
              .eq('id', _a['id']);
        }
      },
      'Saved',
    );
    if (saved) await _load();
  }

  Future<void> _reportSick() async {
    final r = await formDialog(context, title: 'Report sick animal', ok: 'Send to vets', fields: [
      field('signs', 'Disease signs seen (e.g. not eating, fever)'),
    ]);
    if (r == null || !mounted) return;
    if ((r['signs'] ?? '').isEmpty) {
      showMsg(context, 'Describe the signs you saw');
      return;
    }
    await runAction(
      context,
      () async => await db.from('cases').insert({'animal_id': _a['id'], 'signs': r['signs']}),
      'Report sent to vets',
    );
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
      'Marked as sold. Add the sale on the Money tab.',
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
                Text([
                  if (_a['breed'] != null) 'Breed: ${_a['breed']}',
                  if (_a['sex'] != null) 'Sex: ${_a['sex']}',
                  if (_a['birth_date'] != null)
                    '${_species == 'Broilers' ? 'Hatched' : 'Born'}: ${fmtDate(_a['birth_date'] as String?)}',
                  if (_a['due_date'] != null) 'Due to ${birthWord(_species)}: ${fmtDate(_a['due_date'] as String?)}',
                ].join('\n')),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _reportSick,
                      icon: const Icon(Icons.flag),
                      label: const Text('Report sick'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => EmergencyScreen(farm: widget.farm, animal: _a)),
                      ),
                      icon: const Icon(Icons.emergency),
                      label: const Text('Emergency'),
                    ),
                  ),
                ]),
                const SizedBox(height: 16),
                const Text('Add a record', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final t in types) ActionChip(label: Text(t.label), onPressed: () => _addRecord(t)),
                ]),
                const SizedBox(height: 16),
                Text('Coming up (${_tasks.length})', style: const TextStyle(fontWeight: FontWeight.w600)),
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
                Text('History (${_records.length})', style: const TextStyle(fontWeight: FontWeight.w600)),
                if (_records.isEmpty) const ListTile(title: Text('No records yet')),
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
                  ),
              ]),
            ),
    );
  }
}
