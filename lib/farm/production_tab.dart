import 'package:flutter/material.dart';

import '../common.dart';
import '../i18n.dart';
import '../offline.dart';
import '../theme.dart';

const _monthNames = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August',
  'September', 'October', 'November', 'December'];

const _productionTypes = ['milk', 'eggs', 'feed', 'weight', 'mortality'];

/// Production records per livestock enterprise: amounts only (litres, eggs, kg, birds), no money.
/// Owners and workers both record; the month's totals, a daily graph and the entries are shown.
class ProductionTab extends StatefulWidget {
  final Json farm;
  final bool isOwner;
  const ProductionTab({super.key, required this.farm, required this.isOwner});

  @override
  State<ProductionTab> createState() => _ProductionTabState();
}

class _ProductionTabState extends State<ProductionTab> {
  DateTime _month = DateTime(today.year, today.month);
  List<Json> _animals = [];
  List<Json> _rows = [];
  String? _ent; // selected enterprise
  bool _loading = true;

  String get _fid => widget.farm['id'] as String;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final start = isoDate(_month);
    final end = isoDate(DateTime(_month.year, _month.month + 1));
    try {
      final animals = await Offline.list('prod-animals-$_fid', () => db
          .from('animals')
          .select('id, species, tag, flock_size, status')
          .eq('farm_id', _fid)
          .eq('status', 'active'));
      final rows = await Offline.list('production-$_fid-$start', () => db
          .from('animal_records')
          .select('id, animal_id, record_type, quantity, unit, record_date, enterprise, notes, created_by, '
              'animal:animals(species, tag, flock_size)')
          .eq('farm_id', _fid)
          .inFilter('record_type', _productionTypes)
          .gte('record_date', start)
          .lt('record_date', end)
          .order('record_date', ascending: false));
      if (!mounted) return;
      setState(() {
        _animals = animals;
        _rows = rows;
        final present = _present;
        if (_ent == null || !present.contains(_ent)) _ent = present.isEmpty ? null : present.first;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showMsg(context, errorText(e));
    }
  }

  String? _entOf(Json r) {
    final e = r['enterprise'] as String?;
    if (e != null) return e;
    final a = r['animal'];
    if (a is Map) return enterpriseOf(a['species'] as String?);
    return switch (r['record_type']) { 'milk' => 'cattle', 'eggs' || 'mortality' => 'poultry', _ => null };
  }

  /// Enterprises on this farm (from its animals and its records), in a fixed order.
  List<String> get _present {
    final s = <String>{
      for (final a in _animals) ?enterpriseOf(a['species'] as String?),
      for (final r in _rows) ?_entOf(r),
    };
    return [for (final e in enterprises) if (s.contains(e)) e];
  }

  /// Head count for the enterprise: animals, or birds for poultry batches.
  int _count(String e, {String? species}) => _animals
      .where((a) => enterpriseOf(a['species'] as String?) == e && (species == null || a['species'] == species))
      .fold<int>(0, (n, a) => n + (isFlock(a['species'] as String?) ? ((a['flock_size'] as num?)?.toInt() ?? 0) : 1));

  List<Json> _of(String e, String type) =>
      _rows.where((r) => _entOf(r) == e && r['record_type'] == type).toList();

  num _sum(List<Json> rows) => rows.fold<num>(0, (a, r) => a + ((r['quantity'] as num?) ?? 0));

  int _days(List<Json> rows) => {for (final r in rows) r['record_date']}.length;

  int get _daysInMonth => DateTime(_month.year, _month.month + 1, 0).day;

  // ---------------------------------------------------------------- add / delete

  Future<void> _add() async {
    final present = _present;
    if (present.isEmpty) {
      showMsg(context, tr('Add animals first on the Animals tab'));
      return;
    }
    String ent = _ent ?? present.first;
    ProductionItem item = productionItems(ent).first;
    String? animalId;
    DateTime date = today;
    final qty = TextEditingController();
    final notes = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) {
        final herd = _animals.where((a) => enterpriseOf(a['species'] as String?) == ent).toList();
        return AlertDialog(
          title: Text(tr('Record production')),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              DropdownButtonFormField<String>(
                initialValue: ent,
                decoration: InputDecoration(labelText: tr('Enterprise')),
                items: [
                  for (final e in present)
                    DropdownMenuItem(
                      value: e,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        SpeciesIcon(enterpriseSpecies(e), size: 30),
                        const SizedBox(width: 10),
                        Text(enterpriseName(e)),
                      ]),
                    ),
                ],
                onChanged: (v) => setD(() {
                  ent = v!;
                  item = productionItems(ent).first;
                  animalId = null;
                }),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                key: ValueKey('item-$ent'),
                initialValue: item.type,
                decoration: InputDecoration(labelText: tr('What was measured')),
                items: [
                  for (final i in productionItems(ent))
                    DropdownMenuItem(value: i.type, child: Text('${tr(i.label)} (${tr(i.unit)})')),
                ],
                onChanged: (v) => setD(() => item = productionItems(ent).firstWhere((i) => i.type == v)),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: qty,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: tr('Amount'), suffixText: tr(item.unit)),
              ),
              if (herd.isNotEmpty) ...[
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  key: ValueKey('animal-$ent'),
                  initialValue: animalId,
                  decoration: InputDecoration(labelText: tr('Animal or batch (optional)')),
                  items: [
                    DropdownMenuItem<String?>(value: null, child: Text(tr('Whole enterprise'))),
                    for (final a in herd)
                      DropdownMenuItem<String?>(value: a['id'] as String, child: Text(animalLabel(a))),
                  ],
                  onChanged: (v) => setD(() => animalId = v),
                ),
              ],
              const SizedBox(height: 6),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${tr('Date')}: ${fmtDate(isoDate(date))}'),
                trailing: const Icon(Icons.calendar_month),
                onTap: () async {
                  final d = await pickDate(ctx, date);
                  if (d != null) setD(() => date = d);
                },
              ),
              TextField(controller: notes, decoration: InputDecoration(labelText: tr('Notes (optional)'))),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('Save'))),
          ],
        );
      }),
    );
    final q = num.tryParse(qty.text.trim().replaceAll(',', ''));
    final n = notes.text.trim();
    qty.dispose();
    notes.dispose();
    if (ok != true || !mounted) return;
    if (q == null || q < 0) {
      showMsg(context, tr('Enter a number'));
      return;
    }
    final saved = await saveOp(
      context,
      Offline.insertOp('animal_records', {
        'farm_id': _fid,
        'animal_id': animalId,
        'record_type': item.type,
        'quantity': q,
        'unit': item.unit,
        'enterprise': ent,
        'record_date': isoDate(date),
        'notes': n.isEmpty ? null : n,
        'created_by': myId,
      }),
      tr('Saved'),
    );
    if (!mounted) return;
    setState(() => _ent = ent);
    if (saved && Offline.online.value) await _load();
  }

  Future<void> _delete(Json r) async {
    if (!widget.isOwner && r['created_by'] != myId) return;
    final label = '${tr(_itemLabel(r))}: ${numText(r['quantity'] as num?)} ${tr('${r['unit'] ?? ''}')}';
    if (!await confirm(context, tr('Delete this entry?'), label, ok: tr('Delete'))) return;
    if (!mounted) return;
    final ok = await saveOp(context, Offline.deleteOp('animal_records', {'id': r['id'] as Object}), tr('Deleted'));
    if (ok && Offline.online.value) await _load();
  }

  String _itemLabel(Json r) {
    final e = _entOf(r);
    for (final i in productionItems(e ?? '')) {
      if (i.type == r['record_type']) return i.label;
    }
    return recordLabel(r['record_type'] as String, null);
  }

  // ---------------------------------------------------------------- report

  String _report() {
    final b = StringBuffer()
      ..writeln('HerdCare UG - Production records')
      ..writeln('Farm: ${widget.farm['name']}${widget.farm['district'] != null ? ', ${widget.farm['district']}' : ''}')
      ..writeln('Month: ${_monthNames[_month.month - 1]} ${_month.year}');
    for (final e in _present) {
      b
        ..writeln()
        ..writeln('${enterpriseName(e)} (${_count(e)})');
      for (final line in _lines(e)) {
        b.writeln('- ${line.$1}: ${line.$2}${line.$3.isEmpty ? '' : ' (${line.$3})'}');
      }
    }
    return b.toString();
  }

  /// (label, value, detail) lines for an enterprise's month.
  List<(String, String, String)> _lines(String e) {
    final out = <(String, String, String)>[];
    for (final item in productionItems(e)) {
      final rows = _of(e, item.type);
      if (rows.isEmpty) {
        out.add((tr(item.label), tr('Not recorded'), ''));
        continue;
      }
      if (!item.total) {
        final latest = rows.first; // newest first
        out.add((tr(item.label), '${numText(latest['quantity'] as num?)} ${tr(item.unit)}',
            '${tr('latest')}, ${fmtDate(latest['record_date'] as String?)}'));
        continue;
      }
      final total = _sum(rows);
      final days = _days(rows);
      var detail = '';
      if (item.type == 'milk' || item.type == 'eggs') {
        final perDay = total / days;
        detail = '${tr('about')} ${numText(perDay)} ${tr('per day')}, $days ${tr('days recorded')}';
        if (item.type == 'eggs') {
          final layers = _count('poultry', species: 'Layers');
          detail += ', ${numText(total / 30)} ${tr('trays')}';
          if (layers > 0) detail += ', ${tr('laying rate')} ${(perDay / layers * 100).round()}%';
        }
      }
      out.add((tr(item.label), '${numText(total)} ${tr(item.unit)}', detail));
    }
    return out;
  }

  // ---------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final present = _present;
    final isCurrent = _month.year == today.year && _month.month == today.month;
    final text = Theme.of(context).textTheme;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          IconButton(
            tooltip: tr('Previous month'),
            icon: const Icon(Icons.chevron_left),
            onPressed: () {
              setState(() => _month = DateTime(_month.year, _month.month - 1));
              _load();
            },
          ),
          Expanded(
            child: Text('${_monthNames[_month.month - 1]} ${_month.year}',
                textAlign: TextAlign.center, style: text.titleMedium),
          ),
          IconButton(
            tooltip: tr('Next month'),
            icon: const Icon(Icons.chevron_right),
            onPressed: isCurrent
                ? null
                : () {
                    setState(() => _month = DateTime(_month.year, _month.month + 1));
                    _load();
                  },
          ),
        ]),
        if (present.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(tr('Add animals on the Animals tab, then record milk, eggs, feed and weights here.')),
            ),
          )
        else ...[
          // Enterprise picker with the farm's icons
          SizedBox(
            height: 56,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final e in present)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    selected: e == _ent,
                    showCheckmark: false,
                    avatar: SpeciesIcon(enterpriseSpecies(e), size: 30),
                    label: Text(enterpriseName(e)),
                    selectedColor: AppColors.milletSoft,
                    onSelected: (_) => setState(() => _ent = e),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 8),
          if (_ent != null) _summary(_ent!),
        ],
        const SizedBox(height: 8),
        FilledButton.icon(onPressed: _add, icon: const Icon(Icons.add), label: Text(tr('Record production'))),
        if (present.isNotEmpty)
          TextButton.icon(
            onPressed: () => copyText(context, _report(), tr('Report copied - paste it into WhatsApp, SMS or a letter')),
            icon: const Icon(Icons.copy),
            label: Text(tr('Copy production report')),
          ),
        if (_ent != null) ..._entries(_ent!),
        const SizedBox(height: 24),
      ]),
    );
  }

  Widget _summary(String e) {
    final text = Theme.of(context).textTheme;
    final color = speciesColor(enterpriseSpecies(e));
    final main = productionItems(e).first;
    final mainRows = main.total ? _of(e, main.type) : <Json>[];
    final daily = List<num>.filled(_daysInMonth, 0);
    for (final r in mainRows) {
      final d = DateTime.tryParse(r['record_date'] as String? ?? '');
      if (d != null) daily[d.day - 1] += (r['quantity'] as num?) ?? 0;
    }
    final count = _count(e);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            SpeciesIcon(enterpriseSpecies(e), size: 52),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(enterpriseName(e), style: text.titleLarge),
                Text(e == 'poultry' ? '$count ${tr('birds')}' : '$count ${tr('animals')}', style: text.bodySmall),
              ]),
            ),
          ]),
          const SizedBox(height: 8),
          for (final l in _lines(e))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(l.$1, style: text.bodyMedium),
                    if (l.$3.isNotEmpty) Text(l.$3, style: text.bodySmall),
                  ]),
                ),
                Text(l.$2, style: text.titleMedium),
              ]),
            ),
          if (mainRows.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('${tr(main.label)} ${tr('per day')} (${tr(main.unit)})', style: text.titleSmall),
            const SizedBox(height: 6),
            _DailyChart(values: daily, color: color, unit: tr(main.unit)),
          ],
        ]),
      ),
    );
  }

  List<Widget> _entries(String e) {
    final rows = _rows.where((r) => _entOf(r) == e).toList();
    return [
      const SizedBox(height: 8),
      Text('${tr('Entries')} (${rows.length})', style: Theme.of(context).textTheme.titleSmall),
      if (rows.isEmpty) ListTile(title: Text(tr('Nothing recorded this month'))),
      for (final r in rows)
        ListTile(
          leading: SpeciesIcon(
              r['animal'] is Map ? r['animal']['species'] as String? : enterpriseSpecies(e), size: 40),
          title: Text('${tr(_itemLabel(r))}: ${numText(r['quantity'] as num?)} ${tr('${r['unit'] ?? ''}')}'),
          subtitle: Text([
            fmtDate(r['record_date'] as String?),
            if (r['animal'] is Map) animalLabel(r['animal']),
            if (r['notes'] != null) '${r['notes']}',
          ].join(' | ')),
          onLongPress: (widget.isOwner || r['created_by'] == myId) ? () => _delete(r) : null,
        ),
    ];
  }
}

/// Bars for each day of the month (same style as the births graph: thin bars, rounded tops,
/// a baseline, only the highest and the latest day labelled; tap a bar for its value).
class _DailyChart extends StatelessWidget {
  final List<num> values;
  final Color color;
  final String unit;
  const _DailyChart({required this.values, required this.color, required this.unit});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final maxV = values.fold<num>(0, (a, b) => a > b ? a : b);
    final maxI = values.indexOf(maxV);
    var lastI = -1;
    for (var i = values.length - 1; i >= 0; i--) {
      if (values[i] > 0) {
        lastI = i;
        break;
      }
    }
    final n = values.length;
    return SizedBox(
      height: 150,
      child: Column(children: [
        Expanded(
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < n; i++)
              Expanded(
                child: Tooltip(
                  triggerMode: TooltipTriggerMode.tap,
                  message: '${tr('Day')} ${i + 1}: ${numText(values[i])} $unit',
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1), // 2px gap between bars
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      if (values[i] > 0 && (i == maxI || i == lastI))
                        FittedBox(
                          child: Text(numText(values[i]), style: text.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
                        ),
                      const SizedBox(height: 2),
                      Container(
                        height: maxV == 0 ? 0 : values[i] / maxV * 100,
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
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
          for (var i = 0; i < n; i++)
            Expanded(
              child: (i == 0 || (i + 1) % 5 == 0)
                  ? FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('${i + 1}', style: text.bodySmall?.copyWith(fontSize: 11)),
                    )
                  : const SizedBox.shrink(),
            ),
        ]),
      ]),
    );
  }
}
