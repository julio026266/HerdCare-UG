import 'package:flutter/material.dart';

import '../case_report.dart';
import '../common.dart';
import '../guides/cattle_guide.dart';
import '../guides/goat_sheep_guide.dart';
import '../guides/poultry_guide.dart';
import '../i18n.dart';
import '../offline.dart';
import '../theme.dart';

const _monthShort = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// Signs that mean an animal should be checked by a vet. A general guide, not a diagnosis.
const _signsToWatch = <String, String>{
  'Fever': 'hot ears and body, shivering, dull',
  'Not eating or drinking': 'or eating much less than usual',
  'Drop in milk': 'sudden fall in litres',
  'Diarrhoea': 'watery or bloody dung',
  'Coughing or fast breathing': 'nasal discharge, breathing with mouth open',
  'Lameness or swollen joints': 'not walking well, lying down a lot',
  'Blisters or sores': 'in the mouth, on the feet or teats (report at once: may be FMD)',
  'Lumps on the skin': 'round nodules all over the body (may be lumpy skin disease)',
  'Sudden death': 'do not open or eat the carcass, call a vet (anthrax risk)',
  'Birds: drop in eggs, twisted necks, many deaths': 'may be Newcastle disease',
  'Pigs: red-blue skin, high fever, many deaths': 'may be African swine fever: do not move pigs',
};

/// "Records" tab: farm records (herd, births, deaths, disease signs, sick reports) and disease alerts.
class AlertsTab extends StatefulWidget {
  final Json farm;
  const AlertsTab({super.key, required this.farm});

  @override
  State<AlertsTab> createState() => _AlertsTabState();
}

class _AlertsTabState extends State<AlertsTab> {
  String _view = 'records';
  String? _species; // births graph filter
  List<Json> _alerts = [];
  List<Json> _cases = [];
  List<Json> _animals = [];
  List<Json> _events = [];
  bool _loading = true;

  String get _fid => widget.farm['id'] as String;

  List<DateTime> get _months => List.generate(12, (i) => DateTime(today.year, today.month - 11 + i));

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final since = isoDate(_months.first);
    try {
      final alerts = await Offline.list(
          'alerts', () => db.from('disease_alerts').select().eq('active', true).order('created_at', ascending: false));
      final animals = await Offline.list('records-animals-$_fid',
          () => db.from('animals').select('id, species, tag, flock_size, status, sex, photo_path').eq('farm_id', _fid));
      final events = await Offline.list('records-events-$_fid', () => db
          .from('animal_records')
          .select('id, record_type, quantity, record_date, notes, animal_id, animal:animals(species, tag, flock_size)')
          .eq('farm_id', _fid)
          .inFilter('record_type', ['birth', 'death', 'mortality'])
          .gte('record_date', since)
          .order('record_date', ascending: false));
      List<Json> cases = [];
      if (animals.isNotEmpty) {
        cases = await Offline.list('farm-cases-$_fid', () => db
            .from('cases')
            .select(caseColumns)
            .inFilter('animal_id', [for (final a in animals) a['id']])
            .order('created_at', ascending: false)
            .limit(30));
      }
      if (!mounted) return;
      setState(() {
        _alerts = alerts;
        _animals = animals;
        _events = events;
        _cases = cases;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showMsg(context, errorText(e));
    }
  }

  // ---------------------------------------------------------------- numbers

  num _qty(Json r) => (r['quantity'] as num?) ?? 1;

  String? _speciesOf(Json r) => r['animal'] is Map ? r['animal']['species'] as String? : null;

  bool _inMonth(Json r, DateTime m) {
    final d = DateTime.parse(r['record_date'] as String);
    return d.year == m.year && d.month == m.month;
  }

  Iterable<Json> get _births =>
      _events.where((r) => r['record_type'] == 'birth' && (_species == null || _speciesOf(r) == _species));

  Iterable<Json> get _deaths => _events.where((r) => r['record_type'] == 'death' || r['record_type'] == 'mortality');

  Map<String, int> _herdCounts() {
    final counts = <String, int>{};
    for (final a in _animals.where((a) => a['status'] == 'active')) {
      final s = a['species'] as String;
      counts[s] = (counts[s] ?? 0) + (isFlock(s) ? (a['flock_size'] as int? ?? 1) : 1);
    }
    return counts;
  }

  // ---------------------------------------------------------------- actions

  Future<void> _reportSick() async {
    final active = _animals.where((a) => a['status'] == 'active').toList();
    if (active.isEmpty) {
      showMsg(context, tr('Add the animal on the Animals tab first'));
      return;
    }
    final caseId = await reportSickAnimal(context, animals: active);
    if (!mounted) return;
    if (caseId != null) await openCaseChat(context, caseId);
    if (mounted && Offline.online.value) await _load();
  }

  Future<void> _openChat(Json c) async {
    await openCaseChat(context, c['id'] as String);
    if (mounted) setState(() {}); // refresh the new-message dots
  }

  String _summaryText() {
    final f = widget.farm;
    final b = StringBuffer()
      ..writeln('HerdCare UG - Farm records')
      ..writeln('Farm: ${f['name']}${f['district'] != null ? ', ${f['district']}' : ''}')
      ..writeln('Date: ${fmtDate(todayIso)}')
      ..writeln()
      ..writeln('Animals now:');
    _herdCounts().forEach((s, n) => b.writeln('  $n ${plural(s, n)}'));
    b
      ..writeln()
      ..writeln('Last 12 months:')
      ..writeln('  Births: ${numText(_events.where((r) => r['record_type'] == 'birth').fold<num>(0, (a, r) => a + _qty(r)))}')
      ..writeln('  Deaths: ${numText(_deaths.fold<num>(0, (a, r) => a + _qty(r)))}')
      ..writeln('  Sold: ${_animals.where((a) => a['status'] == 'sold').length}')
      ..writeln()
      ..writeln('Sick-animal reports:');
    for (final c in _cases.take(10)) {
      b.writeln('  ${fmtDate(c['created_at'] as String?)} ${animalLabel(c['animal'])}: ${c['signs']} (${c['status']})');
    }
    return b.toString();
  }

  // ---------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Center(
          child: SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: 'records', label: Text(tr('Farm records'))),
              ButtonSegment(value: 'alerts', label: Text(tr('Disease alerts'))),
            ],
            selected: {_view},
            onSelectionChanged: (v) => setState(() => _view = v.first),
          ),
        ),
        const SizedBox(height: 12),
        ...(_view == 'records' ? _recordsView() : _alertsView()),
      ]),
    );
  }

  List<Widget> _recordsView() {
    const h = TextStyle(fontWeight: FontWeight.w600, fontSize: 16);
    final counts = _herdCounts();
    final months = _months;
    final births = [for (final m in months) _births.where((r) => _inMonth(r, m)).fold<num>(0, (a, r) => a + _qty(r))];
    final birthSpecies = <String>{
      for (final r in _events.where((r) => r['record_type'] == 'birth'))
        if (_speciesOf(r) != null) _speciesOf(r)!,
    }.toList()
      ..sort();
    final deaths = _deaths.toList();
    final deathsThisMonth = deaths.where((r) => _inMonth(r, months.last)).fold<num>(0, (a, r) => a + _qty(r));
    final deathsYear = deaths.fold<num>(0, (a, r) => a + _qty(r));
    final sold = _animals.where((a) => a['status'] == 'sold').length;

    return [
      // herd summary
      Text(tr('Animals now'), style: h),
      const SizedBox(height: 6),
      if (counts.isEmpty) const Text('No animals yet'),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final e in counts.entries) Chip(label: Text('${e.value} ${plural(e.key, e.value)}')),
        if (sold > 0) Chip(label: Text('$sold sold')),
      ]),
      const SizedBox(height: 16),

      // births graph
      Row(children: [
        Expanded(child: Text('${tr('Births')} (12 months)', style: h)),
        if (birthSpecies.isNotEmpty)
          DropdownButton<String?>(
            value: _species,
            hint: const Text('All animals'),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('All animals')),
              for (final s in birthSpecies) DropdownMenuItem<String?>(value: s, child: Text(s)),
            ],
            onChanged: (v) => setState(() => _species = v),
          ),
      ]),
      _BirthsChart(
        months: months,
        values: births,
        color: _species == null ? AppColors.pasture : speciesColor(_species),
      ),
      Text(
        'Total ${numText(births.fold<num>(0, (a, b) => a + b))} born. Record births on each animal\'s page '
        '(calving, kidding, farrowing...).',
        style: const TextStyle(fontSize: 12, color: Colors.black54),
      ),
      const SizedBox(height: 16),

      // deaths
      Text(tr('Death records'), style: h),
      Card(
        child: ListTile(
          leading: const Icon(Icons.sentiment_dissatisfied_outlined),
          title: Text('${numText(deathsThisMonth)} this month'),
          subtitle: Text('${numText(deathsYear)} in the last 12 months'),
        ),
      ),
      for (final r in deaths.take(10))
        ListTile(
          dense: true,
          title: Text(animalLabel(r['animal'])),
          subtitle: Text([
            fmtDate(r['record_date'] as String?),
            if (r['record_type'] == 'mortality') '${numText(_qty(r))} birds',
            if (r['notes'] != null && '${r['notes']}'.isNotEmpty) r['notes'],
          ].join(' | ')),
        ),
      const SizedBox(height: 16),

      // report sick + disease signs
      FilledButton.icon(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        onPressed: _reportSick,
        icon: const Icon(Icons.flag),
        label: Text(tr('Report sick animal')),
      ),
      const SizedBox(height: 8),
      Text(tr('My sick-animal reports'), style: h),
      if (_cases.isEmpty) const ListTile(title: Text('No reports yet')),
      for (final c in _cases) _caseTile(c),
      const SizedBox(height: 8),
      // Cattle guide: calf rearing, breeding planner, milking, diseases and the health calendar.
      Card(
        color: AppColors.pastureSoft,
        child: ListTile(
          leading: const SpeciesIcon('Cattle', size: 44),
          title: Text(tr('Cattle guide'), style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(tr('Calf care, breeding planner, milking, diseases, vaccination calendar')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => CattleGuideScreen.open(context),
        ),
      ),
      // MAAIF poultry guide and vaccination calendars.
      Card(
        color: AppColors.pastureSoft,
        child: ListTile(
          leading: const SpeciesIcon('Layers', size: 44),
          title: Text(tr('Poultry guide'), style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(tr('Vaccination calendars, brooding, feeding, diseases (MAAIF)')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => PoultryGuideScreen.open(context),
        ),
      ),
      // Goat and sheep guide: rearing, breeding planner, diseases and calendars.
      Card(
        color: AppColors.pastureSoft,
        child: ListTile(
          leading: const SpeciesIcon('Goat', size: 44),
          title: Text(tr('Goat and sheep guide'), style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(tr('Breeding planner, kid care, diseases, vaccination calendar')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => GoatSheepGuideScreen.open(context),
        ),
      ),
      Card(
        child: ExpansionTile(
          leading: const Icon(Icons.health_and_safety_outlined),
          title: Text(tr('Disease signs to watch for')),
          subtitle: const Text('Report the animal if you see any of these'),
          children: [
            for (final e in _signsToWatch.entries) ListTile(dense: true, title: Text(e.key), subtitle: Text(e.value)),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text('A guide only: a vet confirms the disease.',
                  style: TextStyle(fontSize: 12, color: Colors.black54)),
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: () => copyText(context, _summaryText(), 'Farm records copied - paste into WhatsApp, SMS or a letter'),
        icon: const Icon(Icons.copy),
        label: const Text('Copy farm records summary'),
      ),
    ];
  }

  Widget _caseTile(Json c) {
    // The vet to call: the one handling the case, or the one it was sent to.
    final vet = c['vet'] is Map ? c['vet'] : (c['status'] == 'open' && c['assigned'] is Map ? c['assigned'] : null);
    final queued = c['id'] == null; // saved offline, not sent yet
    return ListTile(
      leading: Icon(
        c['status'] == 'resolved' ? Icons.check_circle : (c['is_emergency'] == true ? Icons.emergency : Icons.flag),
        color: c['status'] == 'resolved' ? Colors.green : (c['is_emergency'] == true ? Colors.red : null),
      ),
      title: Text('${animalLabel(c['animal'])}: ${c['signs']}'),
      subtitle: Text('${caseStatusText(c)}\n${fmtDate(c['created_at'] as String?)}'),
      isThreeLine: true,
      onTap: queued ? null : () => _openChat(c),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (!queued)
          Badge(
            isLabelVisible: hasUnread(c),
            backgroundColor: AppColors.emergency,
            smallSize: 10,
            child: IconButton(
              tooltip: tr('Chat with the vet'),
              icon: const Icon(Icons.chat_bubble_outline),
              onPressed: () => _openChat(c),
            ),
          ),
        if (c['status'] != 'resolved' && vet is Map && vet['phone'] != null)
          IconButton(
            tooltip: '${tr('Call')} ${nameOf(vet)}',
            icon: const Icon(Icons.call),
            onPressed: () => callPhone(context, vet['phone'] as String?),
          ),
      ]),
    );
  }

  List<Widget> _alertsView() {
    final district = '${widget.farm['district'] ?? ''}';
    final mine = _alerts.where((a) => '${a['district']}'.toLowerCase() == district.toLowerCase()).toList();
    final others = _alerts.where((a) => !mine.contains(a)).toList();
    const h = TextStyle(fontWeight: FontWeight.w600, fontSize: 16);
    return [
      Text(district.isEmpty ? 'Set your farm district on the Farm tab to see local alerts' : 'Alerts in $district',
          style: h),
      if (district.isNotEmpty && mine.isEmpty)
        Card(
          child: ListTile(
            leading: const Icon(Icons.check_circle, color: Colors.green),
            title: Text(tr('No disease alerts in your district')),
          ),
        ),
      for (final a in mine) alertCard(a),
      if (others.isNotEmpty) ...[
        const SizedBox(height: 16),
        const Text('Other districts', style: h),
        for (final a in others) alertCard(a),
      ],
    ];
  }
}

/// Births per month. Data-viz rules: thin bars with rounded tops on a baseline, 2px gaps,
/// values written only on the highest and the latest month, tap a bar for its value.
class _BirthsChart extends StatelessWidget {
  final List<DateTime> months;
  final List<num> values;
  final Color color;
  const _BirthsChart({required this.months, required this.values, required this.color});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final maxV = values.fold<num>(0, (a, b) => a > b ? a : b);
    final maxI = values.indexOf(maxV);
    final last = values.length - 1;
    return SizedBox(
      height: 168,
      child: Column(children: [
        Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < values.length; i++)
              Expanded(
                child: Tooltip(
                  triggerMode: TooltipTriggerMode.tap,
                  message: '${_monthShort[months[i].month - 1]} ${months[i].year}: ${numText(values[i])} born',
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1), // 2px gap between bars
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      if (values[i] > 0 && (i == maxI || i == last))
                        Text(numText(values[i]), style: text.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Container(
                        height: maxV == 0 ? 0 : values[i] / maxV * 110,
                        constraints: const BoxConstraints(maxWidth: 18),
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
        Container(height: 1, color: AppColors.line), // baseline
        const SizedBox(height: 4),
        Row(children: [
          for (var i = 0; i < months.length; i++)
            Expanded(
              child: Text(
                _monthShort[months[i].month - 1].substring(0, 1),
                textAlign: TextAlign.center,
                style: text.bodySmall?.copyWith(
                    fontSize: 12, fontWeight: i == last ? FontWeight.w700 : FontWeight.w400),
              ),
            ),
        ]),
      ]),
    );
  }
}
