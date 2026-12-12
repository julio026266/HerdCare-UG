// Poultry guide (MAAIF manual), vaccination calendars and the "This week" card on poultry flocks.
import 'package:flutter/material.dart';

import '../common.dart';
import '../i18n.dart';
import '../offline.dart';
import '../theme.dart';
import 'cattle_guide.dart';
import 'goat_sheep_guide.dart';
import 'poultry_data.dart';
import 'poultry_guide_content.dart';

/// The guide's table of contents.
class PoultryGuideScreen extends StatelessWidget {
  final String? species; // highlights this kind of bird's section
  const PoultryGuideScreen({super.key, this.species});

  static Future<void> open(BuildContext context, {String? species}) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => PoultryGuideScreen(species: species)));

  String? get _focus => switch (species) {
        'Broilers' => 'broilers',
        'Layers' || 'Poultry' => 'layers',
        'Improved chicken' => 'improved',
        'Local chicken' => 'local',
        'Turkey' => 'turkeys',
        'Duck' => 'ducks',
        'Guinea fowl' => 'guinea',
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Poultry guide'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          SpeciesIcon(species ?? 'Layers', size: 52),
          const SizedBox(width: 12),
          Expanded(
            child: Text(tr('Care, feeding and vaccines for every kind of poultry'), style: text.titleMedium),
          ),
        ]),
        const SizedBox(height: 6),
        Text('${tr('From')} $maaifSource', style: text.bodySmall),
        const SizedBox(height: 12),
        Card(
          color: AppColors.pastureSoft,
          child: ListTile(
            leading: const Icon(Icons.calendar_month, color: AppColors.pasture),
            title: Text(tr('Vaccination calendars'), style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(tr('Broilers, layers, improved and local chicken, turkeys, ducks, guinea fowl')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => VaccinationCalendarScreen.open(context, species: species ?? 'Broilers'),
          ),
        ),
        for (final s in poultryGuide)
          Card(
            shape: s.id == _focus
                ? RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16), side: const BorderSide(color: AppColors.millet, width: 2))
                : null,
            child: ListTile(
              leading: Icon(s.icon, color: AppColors.pasture),
              title: Text(tr(s.title), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(tr(s.summary)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => GuideSectionScreen(s))),
            ),
          ),
      ]),
    );
  }
}

class GuideSectionScreen extends StatelessWidget {
  final GuideSection section;
  final String source;
  const GuideSectionScreen(this.section, {super.key, this.source = maaifSource});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(tr(section.title))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        for (final b in section.blocks)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: switch (b) {
              GText(:final text) => Text(text, style: tt.bodyLarge),
              GHeading(:final text) => Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(text, style: tt.titleMedium),
                ),
              GBullets(:final items) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final i in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 9, right: 10),
                          child: Icon(Icons.circle, size: 6, color: AppColors.pasture),
                        ),
                        Expanded(child: Text(i, style: tt.bodyMedium)),
                      ]),
                    ),
                ]),
              GTable t => _GuideTable(t),
              GNote(:final text) => Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: AppColors.milletSoft, borderRadius: BorderRadius.circular(12)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.info_outline, color: AppColors.ink),
                    const SizedBox(width: 10),
                    Expanded(child: Text(text)),
                  ]),
                ),
              GCalendar(:final species) => OutlinedButton.icon(
                  onPressed: () => species == 'Cattle'
                      ? CattleCalendarScreen.open(context)
                      : species == 'Goat' || species == 'Sheep'
                          ? GoatSheepCalendarScreen.open(context, species: species)
                          : VaccinationCalendarScreen.open(context, species: species),
                  icon: const Icon(Icons.calendar_month),
                  label: Text('${tr('Vaccination calendar')}: ${tr(species)}'),
                ),
              GPlanner(:final species) => FilledButton.icon(
                  onPressed: () => species == 'Cattle'
                      ? CattleBreedingPlannerScreen.open(context)
                      : BreedingPlannerScreen.open(context, species: species),
                  icon: const Icon(Icons.event_available),
                  label: Text('${tr('Breeding planner')}: ${tr(species)}'),
                ),
            },
          ),
        Text('${tr('Source')}: $source', style: tt.bodySmall),
      ]),
    );
  }
}

class _GuideTable extends StatelessWidget {
  final GTable t;
  const _GuideTable(this.t);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget cell(String s, {bool head = false}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Text(s, style: head ? text.labelLarge?.copyWith(fontSize: 13) : text.bodySmall?.copyWith(color: AppColors.ink)),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (t.caption != null) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(t.caption!, style: text.titleSmall)),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.card,
            border: Border.all(color: AppColors.line),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Table(
            defaultColumnWidth: const IntrinsicColumnWidth(),
            border: const TableBorder(horizontalInside: BorderSide(color: AppColors.line)),
            children: [
              if (t.header.any((h) => h.isNotEmpty))
                TableRow(
                  decoration: const BoxDecoration(color: AppColors.pastureSoft),
                  children: [for (final h in t.header) cell(h, head: true)],
                ),
              for (final r in t.rows) TableRow(children: [for (final c in r) cell(c)]),
            ],
          ),
        ),
      ),
    ]);
  }
}

// ---------------------------------------------------------------- vaccination calendar

/// The calendar for a kind of poultry. With a flock, shows its real dates and what is done.
class VaccinationCalendarScreen extends StatefulWidget {
  final String species;
  final Json? flock;
  const VaccinationCalendarScreen({super.key, required this.species, this.flock});

  static Future<void> open(BuildContext context, {required String species, Json? flock}) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => VaccinationCalendarScreen(species: species, flock: flock)));

  @override
  State<VaccinationCalendarScreen> createState() => _VaccinationCalendarScreenState();
}

class _VaccinationCalendarScreenState extends State<VaccinationCalendarScreen> {
  late String _species = widget.species == 'Poultry' ? 'Layers' : widget.species;
  List<Json> _rows = [];
  List<Json> _tasks = []; // the flock's own tasks (with done / pending)
  bool _vaccinesOnly = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final rows = await Offline.list('templates-$_species', () => db
          .from('schedule_templates')
          .select('task_type, title, product, offset_days, recur_days, note, reference')
          .eq('species', _species)
          .order('offset_days'));
      var tasks = <Json>[];
      final f = widget.flock;
      if (f != null) {
        tasks = await Offline.list('flock-tasks-${f['id']}', () => db
            .from('tasks')
            .select('title, due_date, status, done_at')
            .eq('animal_id', f['id'])
            .order('due_date'));
      }
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _tasks = tasks;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showMsg(context, errorText(e));
    }
  }

  DateTime? get _hatch {
    final b = widget.flock?['birth_date'] as String?;
    return b == null ? null : DateTime.parse(b);
  }

  /// The flock's task for this calendar line, if one exists (same title, due on that day).
  Json? _taskFor(Json r, DateTime due) {
    final iso = isoDate(due);
    for (final t in _tasks) {
      if (t['title'] == r['title'] && t['due_date'] == iso) return t;
    }
    return null;
  }

  IconData _icon(String? type) => switch (type) {
        'vaccination' => Icons.vaccines_outlined,
        'deworming' => Icons.medication_outlined,
        'feeding' => Icons.grain,
        _ => Icons.checklist,
      };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final hatch = _hatch;
    final rows = _vaccinesOnly ? _rows.where((r) => r['task_type'] == 'vaccination' || r['task_type'] == 'deworming').toList() : _rows;
    final birds = ['Broilers', 'Layers', 'Improved chicken', 'Local chicken', 'Turkey', 'Duck', 'Guinea fowl'];
    return Scaffold(
      appBar: AppBar(title: Text(widget.flock == null ? tr('Vaccination calendar') : animalLabel(widget.flock))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              if (widget.flock == null)
                SizedBox(
                  height: 52,
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    for (final s in birds)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          showCheckmark: false,
                          avatar: SpeciesIcon(s, size: 26),
                          label: Text(tr(s)),
                          selected: s == _species,
                          selectedColor: AppColors.milletSoft,
                          onSelected: (_) {
                            setState(() => _species = s);
                            _load();
                          },
                        ),
                      ),
                  ]),
                ),
              Row(children: [
                Expanded(
                  child: Text(
                    hatch == null
                        ? tr('Day 1 is the hatch day. Add the flock to see real dates.')
                        : '${tr('Hatched')} ${fmtDate(isoDate(hatch))}. ${tr('Day 1 is the hatch day.')}',
                    style: text.bodySmall,
                  ),
                ),
                FilterChip(
                  label: Text(tr('Vaccines and deworming only')),
                  selected: _vaccinesOnly,
                  onSelected: (v) => setState(() => _vaccinesOnly = v),
                ),
              ]),
              const SizedBox(height: 8),
              if (rows.isEmpty) ListTile(title: Text(tr('No calendar for this kind of bird yet'))),
              for (final r in rows) _line(r, hatch),
              const SizedBox(height: 8),
              Text(
                '${tr('Source')}: $maaifSource. ${tr('Follow the vaccine maker\'s instructions and your vet\'s advice for your area.')}',
                style: text.bodySmall,
              ),
            ]),
    );
  }

  Widget _line(Json r, DateTime? hatch) {
    final text = Theme.of(context).textTheme;
    final day = (r['offset_days'] as int) + 1;
    final week = ((day - 1) ~/ 7) + 1;
    final due = hatch?.add(Duration(days: r['offset_days'] as int));
    final task = due == null ? null : _taskFor(r, due);
    final done = task?['status'] == 'done';
    final overdue = due != null && !done && due.isBefore(today);
    final isVaccine = r['task_type'] == 'vaccination';
    return Card(
      color: isVaccine ? AppColors.card : AppColors.surface,
      child: ListTile(
        leading: Icon(done ? Icons.check_circle : _icon(r['task_type'] as String?),
            color: done ? AppColors.pasture : (isVaccine ? AppColors.pasture : AppColors.inkSoft)),
        title: Text('${r['title']}', style: TextStyle(fontWeight: isVaccine ? FontWeight.w700 : FontWeight.w500)),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            [
              '${tr('Day')} $day (${tr('week')} $week)',
              if (due != null) fmtDate(isoDate(due)),
              if (r['recur_days'] != null) '${tr('then every')} ${r['recur_days']} ${tr('days')}',
            ].join(' | '),
            style: text.bodySmall?.copyWith(
                color: overdue ? AppColors.emergency : AppColors.inkSoft, fontWeight: overdue ? FontWeight.w700 : null),
          ),
          if ((r['note'] as String?)?.isNotEmpty ?? false) Text('${r['note']}', style: text.bodySmall),
          if (done) Text(tr('Done'), style: text.bodySmall?.copyWith(color: AppColors.pasture, fontWeight: FontWeight.w700)),
        ]),
        isThreeLine: true,
      ),
    );
  }
}

// ---------------------------------------------------------------- this week

/// For a poultry flock: brooder heat, water, feed and target weight for its age, from the MAAIF tables.
class PoultryThisWeekCard extends StatelessWidget {
  final Json flock;
  const PoultryThisWeekCard(this.flock, {super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final species = flock['species'] as String? ?? '';
    final b = flock['birth_date'] as String?;
    if (b == null) {
      return Card(child: ListTile(title: Text(tr('Add the hatch date to see this week\'s care and the vaccine dates'))));
    }
    final day = 1 - daysFromToday(b);
    final week = ((day - 1) ~/ 7) + 1;
    final birds = (flock['flock_size'] as num?)?.toInt() ?? 0;
    final lines = thisWeek(species, day, birds);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.today, color: AppColors.pasture),
            const SizedBox(width: 8),
            Expanded(child: Text('${tr('This week')}: ${tr('Day')} $day, ${tr('week')} $week', style: text.titleMedium)),
          ]),
          const SizedBox(height: 6),
          if (lines.isEmpty) Text(tr('See the poultry guide for this age.'), style: text.bodySmall),
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 118, child: Text(tr(l.label), style: text.bodySmall?.copyWith(fontWeight: FontWeight.w700))),
                Expanded(child: Text(l.value, style: text.bodyMedium)),
              ]),
            ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 4, children: [
            OutlinedButton.icon(
              onPressed: () => VaccinationCalendarScreen.open(context, species: species, flock: flock),
              icon: const Icon(Icons.calendar_month, size: 18),
              label: Text(tr('Vaccination calendar')),
            ),
            TextButton.icon(
              onPressed: () => PoultryGuideScreen.open(context, species: species),
              icon: const Icon(Icons.menu_book, size: 18),
              label: Text(tr('Poultry guide')),
            ),
          ]),
          Text('MAAIF 2019', style: text.bodySmall?.copyWith(fontSize: 11)),
        ]),
      ),
    );
  }
}
