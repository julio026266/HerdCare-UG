// Goat and sheep guide, health calendar, breeding planner and the stage card on goat/sheep pages.
import 'package:flutter/material.dart';

import '../common.dart';
import '../i18n.dart';
import '../offline.dart';
import '../theme.dart';
import 'goat_sheep_content.dart';
import 'poultry_guide.dart';

/// The guide's table of contents.
class GoatSheepGuideScreen extends StatelessWidget {
  final String species;
  const GoatSheepGuideScreen({super.key, this.species = 'Goat'});

  static Future<void> open(BuildContext context, {String species = 'Goat'}) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => GoatSheepGuideScreen(species: species)));

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Goat and sheep guide'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          const SpeciesIcon('Goat', size: 52),
          const SizedBox(width: 8),
          const SpeciesIcon('Sheep', size: 52),
          const SizedBox(width: 12),
          Expanded(
            child: Text(tr('Rearing, breeding, diseases and vaccines for goats and sheep'), style: text.titleMedium),
          ),
        ]),
        const SizedBox(height: 6),
        Text('${tr('From')} $goatSources', style: text.bodySmall),
        const SizedBox(height: 12),
        Card(
          color: AppColors.pastureSoft,
          child: ListTile(
            leading: const Icon(Icons.calendar_month, color: AppColors.pasture),
            title: Text(tr('Health and vaccination calendar'), style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(tr('From birth, every year, and each pregnancy')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => GoatSheepCalendarScreen.open(context, species: species),
          ),
        ),
        Card(
          color: AppColors.milletSoft,
          child: ListTile(
            leading: const Icon(Icons.event_available, color: AppColors.ink),
            title: Text(tr('Breeding planner'), style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(tr('Pick a mating date: see the due date, steaming up, weaning and next mating')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => BreedingPlannerScreen.open(context, species: species),
          ),
        ),
        for (final s in goatSheepGuide)
          Card(
            shape: species == 'Sheep' && s.id == 'sheep'
                ? RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16), side: const BorderSide(color: AppColors.millet, width: 2))
                : null,
            child: ListTile(
              leading: Icon(s.icon, color: AppColors.pasture),
              title: Text(tr(s.title), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(tr(s.summary)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => GuideSectionScreen(s, source: goatSources))),
            ),
          ),
      ]),
    );
  }
}

// ---------------------------------------------------------------- helpers

String ageLabel(int days) {
  if (days == 0) return tr('At birth');
  if (days < 35) return '${tr('Day')} $days';
  if (days < 84) return '${tr('Week')} ${days ~/ 7}';
  if (days < 365) return '${tr('Month')} ${(days / 30).round()}';
  return days == 365 ? tr('1 year') : '${tr('Year')} ${days ~/ 365}';
}

String everyLabel(int days) => switch (days) {
      7 => tr('Every week'),
      14 => tr('Every 2 weeks'),
      30 => tr('Every month'),
      90 => tr('Every 3 months'),
      182 || 183 => tr('Twice a year'),
      365 => tr('Once a year'),
      1095 => tr('Every 3 years'),
      _ => '${tr('Every')} $days ${tr('days')}',
    };

String whenFromToday(DateTime d) {
  final n = d.difference(today).inDays;
  if (n == 0) return tr('today');
  if (n > 0) return '${tr('in')} $n ${tr('days')}';
  return '${-n} ${tr('days ago')}';
}

IconData taskIcon(String? type) => switch (type) {
      'vaccination' => Icons.vaccines_outlined,
      'deworming' => Icons.medication_outlined,
      'feeding' => Icons.grain,
      'washing' => Icons.water_drop_outlined,
      _ => Icons.checklist,
    };

int? ageDays(Json a) {
  final b = a['birth_date'] as String?;
  return b == null ? null : today.difference(DateTime.parse(b)).inDays;
}

// ---------------------------------------------------------------- calendar

/// The goat or sheep health calendar. With an animal, shows its own dates and what is done.
class GoatSheepCalendarScreen extends StatefulWidget {
  final String species;
  final Json? animal;
  const GoatSheepCalendarScreen({super.key, required this.species, this.animal});

  static Future<void> open(BuildContext context, {required String species, Json? animal}) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => GoatSheepCalendarScreen(species: species, animal: animal)));

  @override
  State<GoatSheepCalendarScreen> createState() => _GoatSheepCalendarScreenState();
}

class _GoatSheepCalendarScreenState extends State<GoatSheepCalendarScreen> {
  late String _species = widget.species == 'Sheep' ? 'Sheep' : 'Goat';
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
      final rows = await Offline.list('templates-$_species', () => db
          .from('schedule_templates')
          .select('task_type, title, product, base, offset_days, recur_days, min_age_days, sex, note, reference')
          .eq('species', _species)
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

  /// The animal's next pending task with this title (for the yearly routines).
  Json? _nextFor(String title) {
    for (final t in _tasks) {
      if (t['title'] == title && t['status'] == 'pending') return t;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final b = smallRuminant(_species);
    bool keep(Json r) =>
        _forThisAnimal(r) && (!_vaccinesOnly || r['task_type'] == 'vaccination' || r['task_type'] == 'deworming');
    final young = _rows.where((r) => r['base'] == 'birth' && keep(r)).toList();
    final adult = _rows.where((r) => r['base'] != 'birth' && keep(r)).toList();
    final a = widget.animal;
    final showPregnancy = a == null || a['sex'] != 'male';
    return Scaffold(
      appBar: AppBar(title: Text(a == null ? tr('Health calendar') : animalLabel(a))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.all(16), children: [
                if (a == null)
                  Wrap(spacing: 8, children: [
                    for (final s in ['Goat', 'Sheep'])
                      ChoiceChip(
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
                  ]),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilterChip(
                    label: Text(tr('Vaccines and deworming only')),
                    selected: _vaccinesOnly,
                    onSelected: (v) => setState(() => _vaccinesOnly = v),
                  ),
                ),
                const SizedBox(height: 8),
                Text('${tr('From birth')}: ${tr(b.young)}', style: text.titleMedium),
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
                Text(tr('Every adult, all year'), style: text.titleMedium),
                Text(tr('These start 2 weeks after an animal is added, or when it is old enough.'), style: text.bodySmall),
                const SizedBox(height: 6),
                for (final r in adult) _adultLine(r),
                if (showPregnancy && !_vaccinesOnly) ...[
                  const SizedBox(height: 12),
                  Text('${tr('Each pregnancy')}: ${tr(b.mother)}', style: text.titleMedium),
                  Text(tr('The app adds these to Today when you record a mating.'), style: text.bodySmall),
                  const SizedBox(height: 6),
                  ..._pregnancyLines(b),
                ],
                const SizedBox(height: 12),
                Text(
                  '${tr('Source')}: $goatSources; ICAR-IVRI 2025; Fieldvet. '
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

  List<Widget> _pregnancyLines(SmallRuminant b) {
    final text = Theme.of(context).textTheme;
    final dueIso = widget.animal?['due_date'] as String?;
    final due = dueIso == null ? null : DateTime.parse(dueIso);
    final lines = <(int, String, IconData)>[
      (-(b.gestation - b.heatCycle), '${tr('Pregnancy check')}: ${tr('no heat')} ${b.heatCycle - 3}-${b.heatCycle} ${tr('days after mating')}', Icons.visibility_outlined),
      (-56, tr('Stop milking (if milked)'), Icons.water_drop_outlined),
      (-42, tr('Steam up: extra feed for the last 6 weeks'), Icons.grain),
      (-21, tr('Clostridial booster for the mother'), Icons.vaccines_outlined),
      (-(b.gestation - b.gestationMin), '${tr('Get ready')}: ${tr(b.birthing)} ${tr('can start')}', Icons.home_outlined),
      (0, '${tr('Due date')} (${b.gestation} ${tr('days after mating')})', Icons.child_friendly_outlined),
      (b.rebreedDays - 14, tr('Flush before the next mating'), Icons.grass),
      (b.rebreedDays, tr('Watch for heat - ready to mate again'), Icons.favorite_border),
      (b.weanDays, '${tr('Wean')}; ${tr('deworm mother and young')}', Icons.child_care_outlined),
    ];
    String rel(int d) {
      if (d == 0) return tr('due date');
      final w = d.abs() % 7 == 0 ? '${d.abs() ~/ 7} ${tr('weeks')}' : '${d.abs()} ${tr('days')}';
      return d < 0 ? '$w ${tr('before')} ${tr(b.birthing)}' : '$w ${tr('after')} ${tr(b.birthing)}';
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

/// Pick a mating date (or the date you want young born) and see every date that follows.
class BreedingPlannerScreen extends StatefulWidget {
  final String species;
  final DateTime? mated;
  const BreedingPlannerScreen({super.key, required this.species, this.mated});

  static Future<void> open(BuildContext context, {required String species, DateTime? mated}) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => BreedingPlannerScreen(species: species, mated: mated)));

  @override
  State<BreedingPlannerScreen> createState() => _BreedingPlannerScreenState();
}

class _BreedingPlannerScreenState extends State<BreedingPlannerScreen> {
  late String _species = widget.species == 'Sheep' ? 'Sheep' : 'Goat';
  late DateTime _picked = widget.mated ?? today;
  bool _fromBirth = false; // false: _picked is the mating date; true: the wanted birth date

  SmallRuminant get _b => smallRuminant(_species);
  DateTime get _mated => _fromBirth ? _picked.subtract(Duration(days: _b.gestation)) : _picked;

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
    final b = _b;
    final events = breedingPlan(b, _mated);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Breeding planner'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Wrap(spacing: 8, children: [
          for (final s in ['Goat', 'Sheep'])
            ChoiceChip(
              showCheckmark: false,
              avatar: SpeciesIcon(s, size: 26),
              label: Text(tr(s)),
              selected: s == _species,
              selectedColor: AppColors.milletSoft,
              onSelected: (_) => setState(() => _species = s),
            ),
        ]),
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: false, label: Text(tr('I mated on')), icon: const Icon(Icons.favorite_border)),
            ButtonSegment(value: true, label: Text('${tr('Born around')}...'), icon: const Icon(Icons.child_friendly_outlined)),
          ],
          selected: {_fromBirth},
          onSelectionChanged: (s) => setState(() => _fromBirth = s.first),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: _pick,
          icon: const Icon(Icons.calendar_today),
          label: Text('${_fromBirth ? tr('Wanted birth date') : tr('Mating date')}: ${fmtDate(isoDate(_picked))}'),
        ),
        if (_fromBirth)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Card(
              color: AppColors.milletSoft,
              child: ListTile(
                leading: const Icon(Icons.event_available, color: AppColors.ink),
                title: Text('${tr('Mate on')} ${fmtDate(isoDate(_mated))}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                    '${tr('Start flushing')} ${fmtDate(isoDate(_mated.subtract(const Duration(days: 14))))}. '
                    '${tr('Feed the')} ${tr(b.male)} ${tr('well from')} ${fmtDate(isoDate(_mated.subtract(const Duration(days: 56))))}.'),
              ),
            ),
          ),
        const SizedBox(height: 12),
        Text(
          '${tr('Pregnancy')}: ${b.gestationMin}-${b.gestationMax} ${tr('days')} (${tr('average')} ${b.gestation}). '
          '${tr('Heat every')} ${b.heatCycle} ${tr('days')}.',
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
        GNoteBox(tr('Record the heat or mating on the animal\'s page: the app then puts these dates on your Today list.')),
      ]),
    );
  }
}

class GNoteBox extends StatelessWidget {
  final String text;
  const GNoteBox(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppColors.pastureSoft, borderRadius: BorderRadius.circular(12)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.info_outline, color: AppColors.pasture),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ]),
      );
}

// ---------------------------------------------------------------- stage card

/// On a goat's or sheep's page: its life stage (or pregnancy), what to do now, and links.
class GoatSheepStageCard extends StatelessWidget {
  final Json animal;
  const GoatSheepStageCard(this.animal, {super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final species = animal['species'] as String? ?? 'Goat';
    final b = smallRuminant(species);
    final sex = animal['sex'] as String?;
    final age = ageDays(animal);
    final stage = lifeStage(b, age ?? 100000, sex: sex);
    final dueIso = animal['due_date'] as String?;
    final toDue = dueIso == null ? null : daysFromToday(dueIso);
    final progress = toDue == null ? null : ((b.gestation - toDue) / b.gestation).clamp(0.0, 1.0);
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
            Text(tr('Add the date of birth to see the young-stock calendar.'), style: text.bodySmall),
          if (toDue != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.milletSoft, borderRadius: BorderRadius.circular(12)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  '${tr('Due to')} ${birthWord(species)}: ${fmtDate(dueIso)} (${whenFromToday(DateTime.parse(dueIso!))})',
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
                Text(tr(pregnancyStage(b, toDue))),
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
              onPressed: () => GoatSheepCalendarScreen.open(context, species: species, animal: animal),
              icon: const Icon(Icons.calendar_month, size: 18),
              label: Text(tr('Health calendar')),
            ),
            if (sex != 'male')
              OutlinedButton.icon(
                onPressed: () => BreedingPlannerScreen.open(context, species: species),
                icon: const Icon(Icons.event_available, size: 18),
                label: Text(tr('Breeding planner')),
              ),
            TextButton.icon(
              onPressed: () => GoatSheepGuideScreen.open(context, species: species),
              icon: const Icon(Icons.menu_book, size: 18),
              label: Text(tr('Goat and sheep guide')),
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
