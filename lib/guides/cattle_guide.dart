// Cattle guide, health calendar, breeding planner and the stage card on cattle pages.
import 'package:flutter/material.dart';

import '../common.dart';
import '../i18n.dart';
import '../offline.dart';
import '../theme.dart';
import 'cattle_content.dart';
import 'goat_sheep_guide.dart' show ageDays, ageLabel, everyLabel, taskIcon, whenFromToday, GNoteBox;
import 'poultry_guide.dart' show GuideSectionScreen;

/// The guide's table of contents.
class CattleGuideScreen extends StatelessWidget {
  const CattleGuideScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => const CattleGuideScreen()));

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Cattle guide'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          const SpeciesIcon('Cattle', size: 56),
          const SizedBox(width: 12),
          Expanded(
            child: Text(tr('Rearing, breeding, milking, diseases and vaccines for cattle'), style: text.titleMedium),
          ),
        ]),
        const SizedBox(height: 6),
        Text('${tr('From')} $cattleSources', style: text.bodySmall),
        const SizedBox(height: 12),
        Card(
          color: AppColors.pastureSoft,
          child: ListTile(
            leading: const Icon(Icons.calendar_month, color: AppColors.pasture),
            title: Text(tr('Health and vaccination calendar'), style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(tr('Calf plan, every year, and each pregnancy')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => CattleCalendarScreen.open(context),
          ),
        ),
        Card(
          color: AppColors.milletSoft,
          child: ListTile(
            leading: const Icon(Icons.event_available, color: AppColors.ink),
            title: Text(tr('Breeding planner'), style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(tr('Pick a service date: see the pregnancy test, dry off, calving and next service')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => CattleBreedingPlannerScreen.open(context),
          ),
        ),
        for (final s in cattleGuide)
          Card(
            child: ListTile(
              leading: Icon(s.icon, color: AppColors.pasture),
              title: Text(tr(s.title), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(tr(s.summary)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => GuideSectionScreen(s, source: cattleSources))),
            ),
          ),
      ]),
    );
  }
}

// ---------------------------------------------------------------- calendar

/// The cattle health calendar. With an animal, shows its own dates and what is done.
class CattleCalendarScreen extends StatefulWidget {
  final Json? animal;
  const CattleCalendarScreen({super.key, this.animal});

  static Future<void> open(BuildContext context, {Json? animal}) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => CattleCalendarScreen(animal: animal)));

  @override
  State<CattleCalendarScreen> createState() => _CattleCalendarScreenState();
}

class _CattleCalendarScreenState extends State<CattleCalendarScreen> {
  List<Json> _rows = [];
  List<Json> _tasks = [];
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
      final rows = await Offline.list('templates-Cattle', () => db
          .from('schedule_templates')
          .select('task_type, title, product, base, offset_days, recur_days, min_age_days, sex, note, reference')
          .eq('species', 'Cattle')
          .order('offset_days'));
      var tasks = <Json>[];
      final a = widget.animal;
      if (a != null) {
        tasks = await Offline.list('animal-calendar-${a['id']}', () => db
            .from('tasks')
            .select('title, due_date, status, recur_days')
            .eq('animal_id', a['id'])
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

  DateTime? get _born {
    final b = widget.animal?['birth_date'] as String?;
    return b == null ? null : DateTime.parse(b);
  }

  bool _forThisAnimal(Json r) {
    final sex = widget.animal?['sex'] as String?;
    return r['sex'] == null || sex == null || r['sex'] == sex;
  }

  Json? _taskFor(String title, DateTime due) {
    final iso = isoDate(due);
    for (final t in _tasks) {
      if (t['title'] == title && t['due_date'] == iso) return t;
    }
    return null;
  }

  Json? _nextFor(String title) {
    for (final t in _tasks) {
      if (t['title'] == title && t['status'] == 'pending') return t;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    bool keep(Json r) =>
        _forThisAnimal(r) && (!_vaccinesOnly || r['task_type'] == 'vaccination' || r['task_type'] == 'deworming');
    final young = _rows.where((r) => r['base'] == 'birth' && keep(r)).toList();
    final adult = _rows.where((r) => r['base'] != 'birth' && keep(r)).toList();
    final a = widget.animal;
    final showPregnancy = a == null || a['sex'] != 'male';
    return Scaffold(
      appBar: AppBar(title: Text(a == null ? tr('Cattle health calendar') : animalLabel(a))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.all(16), children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilterChip(
                    label: Text(tr('Vaccines and deworming only')),
                    selected: _vaccinesOnly,
                    onSelected: (v) => setState(() => _vaccinesOnly = v),
                  ),
                ),
                const SizedBox(height: 8),
                Text('${tr('From birth')}: ${tr('calf')}', style: text.titleMedium),
                Text(
                  _born == null
                      ? (a == null
                          ? tr('Add the animal with its date of birth to see real dates.')
                          : tr('Add the date of birth to see these dates.'))
                      : '${tr('Born')} ${fmtDate(isoDate(_born!))}',
                  style: text.bodySmall,
                ),
                const SizedBox(height: 6),
                for (final r in young) _youngLine(r),
                const SizedBox(height: 12),
                Text(tr('Every animal, all year'), style: text.titleMedium),
                Text(tr('These start 1-4 weeks after an animal is added, or when it is old enough.'), style: text.bodySmall),
                const SizedBox(height: 6),
                for (final r in adult) _adultLine(r),
                if (showPregnancy && !_vaccinesOnly) ...[
                  const SizedBox(height: 12),
                  Text('${tr('Each pregnancy')}: ${tr('cow')}', style: text.titleMedium),
                  Text(tr('The app adds these to Today when you record a service or AI.'), style: text.bodySmall),
                  const SizedBox(height: 6),
                  ..._pregnancyLines(),
                ],
                const SizedBox(height: 12),
                Text(
                  '${tr('Source')}: $cattleSources. '
                  '${tr('Follow the vaccine maker\'s instructions and your vet\'s advice for your area.')}',
                  style: text.bodySmall,
                ),
              ]),
            ),
    );
  }

  Widget _youngLine(Json r) {
    final text = Theme.of(context).textTheme;
    final offset = r['offset_days'] as int;
    final due = _born?.add(Duration(days: offset));
    final task = due == null ? null : _taskFor('${r['title']}', due);
    final done = task?['status'] == 'done';
    final overdue = due != null && !done && due.isBefore(today);
    final isVaccine = r['task_type'] == 'vaccination';
    final sex = r['sex'] as String?;
    return Card(
      color: isVaccine ? AppColors.card : AppColors.surface,
      child: ListTile(
        leading: Icon(done ? Icons.check_circle : taskIcon(r['task_type'] as String?),
            color: done || isVaccine ? AppColors.pasture : AppColors.inkSoft),
        title: Text('${r['title']}', style: TextStyle(fontWeight: isVaccine ? FontWeight.w700 : FontWeight.w500)),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            [
              ageLabel(offset),
              if (due != null) fmtDate(isoDate(due)),
              if (sex != null && widget.animal?['sex'] == null) sex == 'male' ? tr('males') : tr('females'),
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

  Widget _adultLine(Json r) {
    final text = Theme.of(context).textTheme;
    final recur = r['recur_days'] as int?;
    final minAge = r['min_age_days'] as int?;
    final sex = r['sex'] as String?;
    final next = widget.animal == null ? null : _nextFor('${r['title']}');
    final isVaccine = r['task_type'] == 'vaccination';
    return Card(
      color: isVaccine ? AppColors.card : AppColors.surface,
      child: ListTile(
        leading: Icon(taskIcon(r['task_type'] as String?), color: isVaccine ? AppColors.pasture : AppColors.inkSoft),
        title: Text('${r['title']}', style: TextStyle(fontWeight: isVaccine ? FontWeight.w700 : FontWeight.w500)),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            [
              if (recur != null) everyLabel(recur),
              if (minAge != null) '${tr('from age')} ${ageLabel(minAge).toLowerCase()}',
              if (sex != null && widget.animal?['sex'] == null) sex == 'male' ? tr('males') : tr('females'),
              if (next != null) '${tr('next')} ${fmtDate(next['due_date'] as String?)}',
            ].join(' | '),
            style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
          ),
          if ((r['note'] as String?)?.isNotEmpty ?? false) Text('${r['note']}', style: text.bodySmall),
        ]),
        isThreeLine: true,
      ),
    );
  }

  List<Widget> _pregnancyLines() {
    final text = Theme.of(context).textTheme;
    final dueIso = widget.animal?['due_date'] as String?;
    final due = dueIso == null ? null : DateTime.parse(dueIso);
    const g = CattleBiology.gestation;
    final lines = <(int, String, IconData)>[
      (-(g - CattleBiology.heatCycle), '${tr('Pregnancy check')}: ${tr('no heat 18-24 days after service')}', Icons.visibility_outlined),
      (-(g - CattleBiology.pregnancyTest), tr('Pregnancy test (PD) by a vet, 6-8 weeks after service'), Icons.medical_services_outlined),
      (-CattleBiology.dryOff, tr('Dry off: stop milking'), Icons.water_drop_outlined),
      (-CattleBiology.steamUp, tr('Steam up: start concentrates'), Icons.grain),
      (-CattleBiology.calvingPen, tr('Move to a clean calving pen'), Icons.home_outlined),
      (0, '${tr('Due date')} ($g ${tr('days after service')})', Icons.child_friendly_outlined),
      (CattleBiology.rebreedDays, tr('Watch for heat - serve or AI at 50-75 days'), Icons.favorite_border),
      (CattleBiology.weanDays, tr('Wean the calf (dairy: about 12 weeks)'), Icons.child_care_outlined),
    ];
    String rel(int d) {
      if (d == 0) return tr('due date');
      final w = d.abs() % 7 == 0 ? '${d.abs() ~/ 7} ${tr('weeks')}' : '${d.abs()} ${tr('days')}';
      return d < 0 ? '$w ${tr('before')} ${tr('calving')}' : '$w ${tr('after')} ${tr('calving')}';
    }

    return [
      for (final (d, title, icon) in lines)
        Card(
          color: d == 0 ? AppColors.milletSoft : AppColors.surface,
          child: ListTile(
            dense: true,
            leading: Icon(icon, color: AppColors.pasture),
            title: Text(title, style: TextStyle(fontWeight: d == 0 ? FontWeight.w700 : FontWeight.w500)),
            subtitle: Text(
              [rel(d), if (due != null) fmtDate(isoDate(due.add(Duration(days: d))))].join(' | '),
              style: text.bodySmall,
            ),
          ),
        ),
    ];
  }
}

// ---------------------------------------------------------------- breeding planner

/// Pick a service date (or the date you want the calf born) and see every date that follows.
class CattleBreedingPlannerScreen extends StatefulWidget {
  final DateTime? served;
  const CattleBreedingPlannerScreen({super.key, this.served});

  static Future<void> open(BuildContext context, {DateTime? served}) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => CattleBreedingPlannerScreen(served: served)));

  @override
  State<CattleBreedingPlannerScreen> createState() => _CattleBreedingPlannerScreenState();
}

class _CattleBreedingPlannerScreenState extends State<CattleBreedingPlannerScreen> {
  late DateTime _picked = widget.served ?? today;
  bool _fromBirth = false; // false: _picked is the service date; true: the wanted calving date

  DateTime get _served =>
      _fromBirth ? _picked.subtract(const Duration(days: CattleBiology.gestation)) : _picked;

  Future<void> _pick() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _picked,
      firstDate: today.subtract(const Duration(days: 400)),
      lastDate: today.add(const Duration(days: 730)),
    );
    if (d != null) setState(() => _picked = d);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final events = cattleBreedingPlan(_served);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Breeding planner'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          const SpeciesIcon('Cattle', size: 40),
          const SizedBox(width: 10),
          Expanded(child: Text(tr('Cattle'), style: text.titleMedium)),
        ]),
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: false, label: Text(tr('Served on')), icon: const Icon(Icons.favorite_border)),
            ButtonSegment(value: true, label: Text('${tr('Calve around')}...'), icon: const Icon(Icons.child_friendly_outlined)),
          ],
          selected: {_fromBirth},
          onSelectionChanged: (s) => setState(() => _fromBirth = s.first),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: _pick,
          icon: const Icon(Icons.calendar_today),
          label: Text('${_fromBirth ? tr('Wanted calving date') : tr('Service or AI date')}: ${fmtDate(isoDate(_picked))}'),
        ),
        if (_fromBirth)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Card(
              color: AppColors.milletSoft,
              child: ListTile(
                leading: const Icon(Icons.event_available, color: AppColors.ink),
                title: Text('${tr('Serve or AI around')} ${fmtDate(isoDate(_served))}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(tr('Watch her for heat in the 3 weeks before this date and use the AM/PM rule.')),
              ),
            ),
          ),
        const SizedBox(height: 12),
        Text(
          '${tr('Pregnancy')}: ${CattleBiology.gestationMin}-${CattleBiology.gestationMax} ${tr('days')} '
          '(${tr('average')} ${CattleBiology.gestation}). ${tr('Heat every 18-24 days')}.',
          style: text.bodySmall,
        ),
        const SizedBox(height: 8),
        for (final e in events)
          Card(
            color: e.key ? AppColors.milletSoft : (e.date.isBefore(today) ? AppColors.surface : AppColors.card),
            child: ListTile(
              leading: Icon(e.icon, color: AppColors.pasture),
              title: Text(tr(e.title), style: TextStyle(fontWeight: e.key ? FontWeight.w800 : FontWeight.w600)),
              subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${fmtDate(isoDate(e.date))} | ${whenFromToday(e.date)}',
                    style: text.bodySmall?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
                Text(tr(e.detail), style: text.bodySmall),
              ]),
            ),
          ),
        const SizedBox(height: 8),
        GNoteBox(tr('Record the heat or service on the cow\'s page: the app then puts these dates on your Today list.')),
      ]),
    );
  }
}

// ---------------------------------------------------------------- stage card

/// On a cow's, heifer's, calf's or bull's page: its life stage (or pregnancy), what to do now, and links.
class CattleStageCard extends StatelessWidget {
  final Json animal;
  const CattleStageCard(this.animal, {super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final sex = animal['sex'] as String?;
    final age = ageDays(animal);
    final stage = cattleLifeStage(age ?? 100000, sex: sex);
    final dueIso = animal['due_date'] as String?;
    final toDue = dueIso == null ? null : daysFromToday(dueIso);
    final progress = toDue == null
        ? null
        : ((CattleBiology.gestation - toDue) / CattleBiology.gestation).clamp(0.0, 1.0).toDouble();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.timeline, color: AppColors.pasture),
            const SizedBox(width: 8),
            Expanded(child: Text(tr(stage.name), style: text.titleMedium)),
          ]),
          if (age != null)
            Text('${tr('Age')}: ${_ageText(age)}', style: text.bodySmall)
          else
            Text(tr('Add the date of birth to see the calf calendar.'), style: text.bodySmall),
          if (toDue != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.milletSoft, borderRadius: BorderRadius.circular(12)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  '${tr('Due to')} ${tr('calve')}: ${fmtDate(dueIso)} (${whenFromToday(DateTime.parse(dueIso!))})',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: progress,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                  backgroundColor: AppColors.card,
                  color: AppColors.pasture,
                ),
                const SizedBox(height: 6),
                Text(tr(cattlePregnancyStage(toDue))),
              ]),
            ),
          ],
          const SizedBox(height: 8),
          for (final t in stage.tips)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(
                  padding: EdgeInsets.only(top: 8, right: 8),
                  child: Icon(Icons.circle, size: 6, color: AppColors.pasture),
                ),
                Expanded(child: Text(tr(t), style: text.bodyMedium)),
              ]),
            ),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 4, children: [
            OutlinedButton.icon(
              onPressed: () => CattleCalendarScreen.open(context, animal: animal),
              icon: const Icon(Icons.calendar_month, size: 18),
              label: Text(tr('Health calendar')),
            ),
            if (sex != 'male')
              OutlinedButton.icon(
                onPressed: () => CattleBreedingPlannerScreen.open(context),
                icon: const Icon(Icons.event_available, size: 18),
                label: Text(tr('Breeding planner')),
              ),
            TextButton.icon(
              onPressed: () => CattleGuideScreen.open(context),
              icon: const Icon(Icons.menu_book, size: 18),
              label: Text(tr('Cattle guide')),
            ),
          ]),
        ]),
      ),
    );
  }

  String _ageText(int days) {
    if (days < 0) return tr('not born yet');
    if (days < 14) return '$days ${tr('days')}';
    if (days < 98) return '${days ~/ 7} ${tr('weeks')}';
    if (days < 730) return '${(days / 30.4).floor()} ${tr('months')}';
    final y = days ~/ 365;
    final m = ((days - y * 365) / 30.4).floor();
    return m == 0 ? '$y ${tr('years')}' : '$y ${tr('years')} $m ${tr('months')}';
  }
}
