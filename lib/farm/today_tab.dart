import 'package:flutter/material.dart';

import '../common.dart';
import '../i18n.dart';
import '../offline.dart';
import '../reminders.dart';
import '../theme.dart';
import 'emergency_screen.dart';

/// The morning screen: greeting, district alerts, herd summary and today's tasks.
class TodayTab extends StatefulWidget {
  final Json farm;
  final Json profile;
  final bool isOwner;
  const TodayTab({super.key, required this.farm, required this.profile, required this.isOwner});

  @override
  State<TodayTab> createState() => _TodayTabState();
}

class _Group {
  final String title;
  final String due;
  final List<Json> tasks;
  _Group(this.title, this.due, this.tasks);
}

class _TodayTabState extends State<TodayTab> {
  List<Json> _tasks = [];
  List<Json> _animals = [];
  List<Json> _milk = [];
  List<Json> _eggs = [];
  List<Json> _alerts = [];
  List<Json> _workers = [];
  bool _loading = true;

  String get _farmId => widget.farm['id'] as String;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final weekAhead = isoDate(today.add(const Duration(days: 7)));
    final weekAgo = isoDate(today.subtract(const Duration(days: 7)));
    try {
      final tasks = await Offline.list('today-tasks-$_farmId', () => db
          .from('tasks')
          .select('*, animal:animals(id, species, tag, flock_size, birth_date)')
          .eq('farm_id', _farmId)
          .eq('status', 'pending')
          .lte('due_date', weekAhead)
          .order('due_date'));
      final animals = await Offline.list('today-animals-$_farmId', () => db
          .from('animals')
          .select('id, species, tag, sex, flock_size, birth_date, due_date')
          .eq('farm_id', _farmId)
          .eq('status', 'active'));
      final prod = await Offline.list('today-production-$_farmId', () => db
          .from('animal_records')
          .select('record_type, quantity, record_date, enterprise')
          .eq('farm_id', _farmId)
          .inFilter('record_type', ['milk', 'eggs'])
          .gte('record_date', weekAgo));
      final alerts = await Offline.list(
          'alerts', () => db.from('disease_alerts').select().eq('active', true).order('created_at', ascending: false));
      List<Json> workers = [];
      if (widget.isOwner) {
        workers = await Offline.list('workers-$_farmId', () => db
            .from('farm_workers')
            .select('worker_id, worker:profiles!farm_workers_worker_id_fkey(full_name)')
            .eq('farm_id', _farmId));
      }
      if (!mounted) return;
      final district = '${widget.farm['district'] ?? widget.profile['district'] ?? ''}'.toLowerCase();
      setState(() {
        _tasks = tasks;
        _animals = animals;
        // Cow milk only here (goat milk is on the Production tab).
        _milk = prod.where((r) => r['record_type'] == 'milk' && (r['enterprise'] ?? 'cattle') == 'cattle').toList();
        _eggs = prod.where((r) => r['record_type'] == 'eggs').toList();
        _alerts = alerts.where((a) => '${a['district']}'.toLowerCase() == district).toList();
        _workers = workers;
        _loading = false;
      });
      _syncReminders();
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showMsg(context, errorText(e));
    }
  }

  /// Phone reminders for vaccinations follow the farm's tasks: rebuild them after each load.
  Future<void> _syncReminders() async {
    if (Offline.prefs.getBool('reminders_asked') != true) {
      await Offline.prefs.setBool('reminders_asked', true);
      await Reminders.askPermission();
    }
    await Reminders.syncFarm(_farmId);
  }

  // ---------------------------------------------------------------- actions

  Future<void> _finish(_Group g, String status, {bool photo = false}) async {
    String? path;
    if (photo) {
      path = await takeAndUploadPhoto(context, _farmId, 'tasks');
      if (path == null) return;
    }
    if (!mounted) return;
    final ids = [for (final t in g.tasks) t['id']];
    final ok = await saveOp(
      context,
      Offline.updateOp('tasks', {'status': status, if (path != null) 'photo_path': path}, inCol: 'id', inVals: ids),
      status == 'done' ? '${tr('DONE')}: ${g.title}' : 'Skipped: ${g.title}',
    );
    if (!ok || !mounted) return;
    if (Offline.online.value) {
      await _load();
    } else {
      setState(() => _tasks.removeWhere((t) => ids.contains(t['id'])));
    }
  }

  Future<void> _recordProduction(String type) async {
    final isMilk = type == 'milk';
    final r = await formDialog(context, title: tr(isMilk ? "Today's milk" : "Today's eggs"), fields: [
      field('qty', isMilk ? 'Total litres today' : 'Eggs collected today', type: TextInputType.number),
      field('notes', 'Notes (optional)'),
    ]);
    if (r == null || !mounted) return;
    final qty = num.tryParse(r['qty'] ?? '');
    if (qty == null) {
      showMsg(context, 'Enter a number');
      return;
    }
    final ok = await saveOp(
      context,
      Offline.insertOp('animal_records', {
        'farm_id': _farmId,
        'record_type': type,
        'quantity': qty,
        'unit': isMilk ? 'litres' : 'eggs',
        'enterprise': isMilk ? 'cattle' : 'poultry',
        'notes': r['notes'],
        'record_date': todayIso,
        'created_by': myId,
      }),
      tr('Saved'),
    );
    if (ok && Offline.online.value) await _load();
  }

  Future<void> _addTask() async {
    final title = TextEditingController();
    DateTime due = today;
    String? assignee;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(tr('New task')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: title, decoration: InputDecoration(labelText: tr('What needs doing?'))),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Due ${fmtDate(isoDate(due))}'),
              trailing: const Icon(Icons.calendar_month),
              onTap: () async {
                final d = await pickDate(ctx, due);
                if (d != null) setD(() => due = d);
              },
            ),
            if (_workers.isNotEmpty)
              DropdownButton<String?>(
                isExpanded: true,
                value: assignee,
                hint: const Text('Assign to (optional)'),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('Anyone')),
                  for (final w in _workers)
                    DropdownMenuItem<String?>(value: w['worker_id'] as String, child: Text(nameOf(w['worker']))),
                ],
                onChanged: (v) => setD(() => assignee = v),
              ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
          ],
        ),
      ),
    );
    final text = title.text.trim();
    title.dispose();
    if (ok != true || text.isEmpty || !mounted) return;
    final saved = await saveOp(
      context,
      Offline.insertOp('tasks', {
        'farm_id': _farmId,
        'title': text,
        'due_date': isoDate(due),
        'assigned_to': assignee,
      }),
      tr('Saved'),
    );
    if (saved && Offline.online.value) await _load();
  }

  // ---------------------------------------------------------------- summary helpers

  List<_Group> _group(Iterable<Json> tasks) {
    final map = <String, _Group>{};
    for (final t in tasks) {
      final key = '${t['title']}|${t['due_date']}';
      map.putIfAbsent(key, () => _Group(t['title'] as String, t['due_date'] as String, [])).tasks.add(t);
    }
    return map.values.toList();
  }

  String _groupSubtitle(_Group g) {
    final animals = [for (final t in g.tasks) t['animal']].whereType<Map>().toList();
    if (animals.isEmpty) {
      final who = g.tasks.first['assigned_to'];
      final w = _workers.where((x) => x['worker_id'] == who);
      return w.isEmpty ? 'Farm task' : 'For ${nameOf(w.first['worker'])}';
    }
    if (animals.length == 1) {
      final a = animals.first;
      if (isFlock(a['species'] as String?) && a['birth_date'] != null) {
        return '${animalLabel(a)} - ${tr('Day')} ${1 - daysFromToday(a['birth_date'] as String)}';
      }
      return animalLabel(a);
    }
    final bySpecies = <String, int>{};
    for (final a in animals) {
      final s = a['species'] as String;
      bySpecies[s] = (bySpecies[s] ?? 0) + (isFlock(s) ? (a['flock_size'] as int? ?? 1) : 1);
    }
    return bySpecies.entries.map((e) => '${e.value} ${plural(e.key, e.value)}').join(', ');
  }

  double? _expectedPerDay(List<Json> rows) {
    final byDay = <String, num>{};
    for (final r in rows) {
      if (r['record_date'] == todayIso) continue;
      byDay[r['record_date'] as String] = (byDay[r['record_date']] ?? 0) + ((r['quantity'] as num?) ?? 0);
    }
    if (byDay.isEmpty) return null;
    return byDay.values.fold<num>(0, (a, b) => a + b) / byDay.length;
  }

  num _todayTotal(List<Json> rows) =>
      rows.where((r) => r['record_date'] == todayIso).fold<num>(0, (a, r) => a + ((r['quantity'] as num?) ?? 0));

  // ---------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    final dueNow = _tasks.where((t) => daysFromToday(t['due_date'] as String) <= 0 && t['task_type'] != 'birth_due');
    final upcoming = _tasks.where((t) => daysFromToday(t['due_date'] as String) > 0 && t['task_type'] != 'birth_due');
    final births = _tasks.where((t) => t['task_type'] == 'birth_due').toList();
    final cows = _animals.where((a) => a['species'] == 'Cattle' && a['sex'] == 'female').length;
    final layers = _animals.where((a) => a['species'] == 'Layers' || a['species'] == 'Poultry').toList();
    final broilers = _animals.where((a) => a['species'] == 'Broilers' && a['birth_date'] != null).toList();
    final milkExp = _expectedPerDay(_milk);
    final eggExp = _expectedPerDay(_eggs);

    final summary = <Widget>[
      if (cows > 0)
        _summaryTile('Cattle', '$cows ${tr('cows to milk')}',
            '${milkExp == null ? 'Record milk to see what to expect' : 'About ${numText(milkExp)} L expected'}'
                ' | Today: ${numText(_todayTotal(_milk))} L',
            action: TextButton(onPressed: () => _recordProduction('milk'), child: Text(tr('Record')))),
      if (layers.isNotEmpty)
        _summaryTile('Layers', '${layers.fold<int>(0, (s, a) => s + (a['flock_size'] as int? ?? 0))} ${tr('layers')}',
            '${eggExp == null ? 'Record eggs to see what to expect' : 'About ${eggExp.round()} eggs expected'}'
                ' | Today: ${numText(_todayTotal(_eggs))}',
            action: TextButton(onPressed: () => _recordProduction('eggs'), child: Text(tr('Record')))),
      for (final b in broilers)
        _summaryTile('Broilers', '${b['flock_size']} Broilers (${b['tag']})',
            'Day ${1 - daysFromToday(b['birth_date'] as String)}'),
      for (final t in births)
        _summaryTile(
          t['animal'] is Map ? t['animal']['species'] as String? : null,
          '${t['animal'] is Map ? animalLabel(t['animal']) : t['title']}',
          () {
            final d = daysFromToday(t['due_date'] as String);
            final verb = birthWord(t['animal'] is Map ? t['animal']['species'] as String? : null);
            if (d < 0) return 'Was due to $verb ${-d} days ago - record the birth';
            if (d == 0) return 'Due to $verb TODAY';
            return 'Due to $verb in $d day${d == 1 ? '' : 's'}';
          }(),
        ),
    ];

    final dueGroups = _group(dueNow);
    final upGroups = _group(upcoming);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          BrandHeader(
            title: '${greeting()}, ${firstName(widget.profile)}',
            subtitle: '${widget.farm['name'] ?? ''} | ${fmtDate(todayIso)}',
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 60,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.emergency),
              onPressed: () async {
                await Navigator.push(context,
                    MaterialPageRoute(builder: (_) => EmergencyScreen(farm: widget.farm)));
                await _load();
              },
              icon: const Icon(Icons.emergency),
              label: Text(tr('EMERGENCY - call a vet now'), style: const TextStyle(fontSize: 17)),
            ),
          ),
          const SizedBox(height: 12),
          for (final a in _alerts) alertCard(a),
          if (summary.isNotEmpty) ...[
            const SizedBox(height: 4),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(children: [
                  for (var i = 0; i < summary.length; i++) ...[
                    if (i > 0) const Divider(height: 1, indent: 64),
                    summary[i],
                  ],
                ]),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: Text('${tr('Today')} (${dueGroups.length})', style: Theme.of(context).textTheme.titleLarge),
            ),
            TextButton.icon(onPressed: _addTask, icon: const Icon(Icons.add), label: Text(tr('Task'))),
          ]),
          if (dueGroups.isEmpty) EmptyState(tr('All done for today')),
          for (final g in dueGroups) _taskCard(g),
          if (upGroups.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(tr('Coming up this week'), style: Theme.of(context).textTheme.titleMedium),
            for (final g in upGroups)
              ListTile(
                dense: true,
                leading: SpeciesStrip(g.tasks.first['animal'] is Map ? g.tasks.first['animal']['species'] as String? : null,
                    height: 32),
                title: Text(g.title),
                subtitle: Text('${_groupSubtitle(g)} | in ${daysFromToday(g.due)} days'),
              ),
          ],
        ],
      ),
    );
  }

  Widget _summaryTile(String? species, String title, String sub, {Widget? action}) => ListTile(
        leading: SpeciesBadge(species, size: 48),
        title: Text(title, style: Theme.of(context).textTheme.titleSmall),
        subtitle: Text(sub, style: Theme.of(context).textTheme.bodySmall),
        trailing: action,
      );

  Widget _taskCard(_Group g) {
    final late = daysFromToday(g.due) < 0;
    final product = g.tasks.first['product'];
    final a = g.tasks.first['animal'];
    final species = a is Map ? a['species'] as String? : null;
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
        child: Row(children: [
          SpeciesStrip(species, height: 52),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(g.title, style: text.titleMedium),
              const SizedBox(height: 2),
              Text(_groupSubtitle(g), style: text.bodyMedium),
              if (product != null && !g.title.contains('$product')) Text('$product', style: text.bodySmall),
              // How to do it (e.g. "In drinking water or eye drop"), from the MAAIF calendar.
              if ((g.tasks.first['notes'] as String?)?.isNotEmpty ?? false)
                Text('${g.tasks.first['notes']}', style: text.bodySmall),
              if (late)
                Text('${tr('Late by')} ${-daysFromToday(g.due)} ${-daysFromToday(g.due) == 1 ? tr('day') : tr('days')}',
                    style: text.bodySmall?.copyWith(color: AppColors.emergency, fontWeight: FontWeight.w700)),
            ]),
          ),
          const SizedBox(width: 8),
          FilledButton(onPressed: () => _finish(g, 'done'), child: Text(tr('DONE'))),
          PopupMenuButton<String>(
            onSelected: (v) => v == 'photo' ? _finish(g, 'done', photo: true) : _finish(g, 'skipped'),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'photo', child: Text(tr('Done + take photo'))),
              PopupMenuItem(value: 'skip', child: Text(tr('Skip / already done'))),
            ],
          ),
        ]),
      ),
    );
  }
}
