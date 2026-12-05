import 'package:flutter/material.dart';

import '../common.dart';
import '../i18n.dart';
import '../offline.dart';
import '../theme.dart';

const _incomeCats = {
  'milk': 'Milk sold',
  'eggs': 'Eggs sold',
  'animals': 'Animals sold',
  'meat': 'Meat sold',
  'manure': 'Manure sold',
  'other_income': 'Other income',
};
const _expenseCats = {
  'feed': 'Feed',
  'drugs': 'Drugs and vaccines',
  'vet': 'Vet fees',
  'labour': 'Workers / labour',
  'equipment': 'Equipment',
  'transport': 'Transport',
  'other_expense': 'Other costs',
};
const _units = {'milk': 'litres', 'eggs': 'trays', 'animals': 'animals', 'meat': 'kg', 'feed': 'kg'};

String _catLabel(String c) => _incomeCats[c] ?? _expenseCats[c] ?? c;

const _monthNames = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August',
  'September', 'October', 'November', 'December'];

/// Farm money: sales and costs, monthly profit or loss (owner only).
class MoneyTab extends StatefulWidget {
  final Json farm;
  const MoneyTab({super.key, required this.farm});

  @override
  State<MoneyTab> createState() => _MoneyTabState();
}

class _MoneyTabState extends State<MoneyTab> {
  DateTime _month = DateTime(today.year, today.month);
  List<Json> _rows = [];
  List<Json> _sixMonths = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final start = DateTime(_month.year, _month.month - 5);
    final end = DateTime(_month.year, _month.month + 1);
    try {
      final rows = await Offline.list('money-${widget.farm['id']}-${isoDate(_month)}', () => db
          .from('farm_transactions')
          .select()
          .eq('farm_id', widget.farm['id'])
          .gte('tx_date', isoDate(start))
          .lt('tx_date', isoDate(end))
          .order('tx_date', ascending: false));
      if (!mounted) return;
      final monthStart = isoDate(_month);
      setState(() {
        _sixMonths = rows;
        _rows = rows.where((r) => (r['tx_date'] as String).compareTo(monthStart) >= 0).toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showMsg(context, errorText(e));
    }
  }

  num _sum(Iterable<Json> rows, String kind) =>
      rows.where((r) => r['kind'] == kind).fold<num>(0, (a, r) => a + (r['amount'] as num));

  Future<void> _add(String kind) async {
    final cats = kind == 'income' ? _incomeCats : _expenseCats;
    String cat = cats.keys.first;
    DateTime date = today;
    final qty = TextEditingController();
    final price = TextEditingController();
    final amount = TextEditingController();
    final notes = TextEditingController();
    void recalc() {
      final q = num.tryParse(qty.text);
      final p = num.tryParse(price.text);
      if (q != null && p != null) amount.text = (q * p).round().toString();
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(kind == 'income' ? 'Money in (sale)' : 'Money out (cost)'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButton<String>(
                isExpanded: true,
                value: cat,
                items: [for (final e in cats.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
                onChanged: (v) => setD(() => cat = v!),
              ),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: qty,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: 'Quantity${_units[cat] != null ? ' (${_units[cat]})' : ''}'),
                    onChanged: (_) => recalc(),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: price,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Price each (UGX)'),
                    onChanged: (_) => recalc(),
                  ),
                ),
              ]),
              TextField(
                controller: amount,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Total amount (UGX)'),
              ),
              TextField(controller: notes, decoration: const InputDecoration(labelText: 'Notes (e.g. buyer)')),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Date: ${fmtDate(isoDate(date))}'),
                trailing: const Icon(Icons.calendar_month),
                onTap: () async {
                  final d = await pickDate(ctx, date);
                  if (d != null) setD(() => date = d);
                },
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
    final p = num.tryParse(price.text.trim());
    final a = num.tryParse(amount.text.trim().replaceAll(',', ''));
    final n = notes.text.trim();
    for (final c in [qty, price, amount, notes]) {
      c.dispose();
    }
    if (ok != true || !mounted) return;
    if (a == null || a < 0) {
      showMsg(context, 'Enter the total amount');
      return;
    }
    final saved = await saveOp(
      context,
      Offline.insertOp('farm_transactions', {
        'farm_id': widget.farm['id'],
        'kind': kind,
        'category': cat,
        'quantity': q,
        'unit': _units[cat],
        'unit_price': p,
        'amount': a,
        'tx_date': isoDate(date),
        'notes': n.isEmpty ? null : n,
        'created_by': myId,
      }),
      tr('Saved'),
    );
    if (saved && Offline.online.value) await _load();
  }

  Future<void> _delete(Json r) async {
    if (!await confirm(context, 'Delete this entry?', '${_catLabel(r['category'] as String)}: ${ugx(r['amount'] as num)}',
        ok: 'Delete')) {
      return;
    }
    if (!mounted) return;
    final ok = await runAction(context, () async => await db.from('farm_transactions').delete().eq('id', r['id']), 'Deleted');
    if (ok) await _load();
  }

  String _report() {
    final b = StringBuffer()
      ..writeln('HerdCare UG - Farm profit and loss')
      ..writeln('Farm: ${widget.farm['name']}${widget.farm['district'] != null ? ', ${widget.farm['district']}' : ''}')
      ..writeln();
    for (var i = 5; i >= 0; i--) {
      final m = DateTime(_month.year, _month.month - i);
      final key = isoDate(m).substring(0, 7);
      final rows = _sixMonths.where((r) => (r['tx_date'] as String).startsWith(key));
      final inc = _sum(rows, 'income');
      final exp = _sum(rows, 'expense');
      b.writeln('${_monthNames[m.month - 1]} ${m.year}: in ${ugx(inc)}, out ${ugx(exp)}, '
          '${inc - exp >= 0 ? 'profit' : 'loss'} ${ugx((inc - exp).abs())}');
    }
    final inc = _sum(_sixMonths, 'income');
    final exp = _sum(_sixMonths, 'expense');
    b
      ..writeln()
      ..writeln('6-month total: in ${ugx(inc)}, out ${ugx(exp)}, '
          '${inc - exp >= 0 ? 'profit' : 'loss'} ${ugx((inc - exp).abs())}');
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final inc = _sum(_rows, 'income');
    final exp = _sum(_rows, 'expense');
    final profit = inc - exp;
    final byCat = <String, num>{};
    for (final r in _rows) {
      byCat[r['category'] as String] = (byCat[r['category']] ?? 0) + (r['amount'] as num);
    }
    final isCurrent = _month.year == today.year && _month.month == today.month;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: () {
              setState(() => _month = DateTime(_month.year, _month.month - 1));
              _load();
            },
          ),
          Expanded(
            child: Text('${_monthNames[_month.month - 1]} ${_month.year}',
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: isCurrent
                ? null
                : () {
                    setState(() => _month = DateTime(_month.year, _month.month + 1));
                    _load();
                  },
          ),
        ]),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              _line(tr('Money in'), inc, AppColors.pasture),
              _line(tr('Money out'), exp, AppColors.emergency),
              const Divider(),
              _line(tr(profit >= 0 ? 'Profit' : 'Loss'), profit.abs(), profit >= 0 ? AppColors.pasture : AppColors.emergency,
                  bold: true),
            ]),
          ),
        ),
        Row(children: [
          Expanded(
            child: FilledButton.icon(onPressed: () => _add('income'), icon: const Icon(Icons.add), label: Text(tr('Money in'))),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
                onPressed: () => _add('expense'), icon: const Icon(Icons.remove), label: Text(tr('Money out'))),
          ),
        ]),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: () => copyText(context, _report(), 'Report copied - paste it into WhatsApp, SMS or a letter'),
          icon: const Icon(Icons.copy),
          label: const Text('Copy 6-month report for SACCO / bank'),
        ),
        if (byCat.isNotEmpty) ...[
          const SizedBox(height: 8),
          const Text('By type', style: TextStyle(fontWeight: FontWeight.w600)),
          for (final e in byCat.entries)
            ListTile(
              dense: true,
              title: Text(_catLabel(e.key)),
              trailing: Text(ugx(e.value),
                  style: TextStyle(color: _incomeCats.containsKey(e.key) ? AppColors.pasture : AppColors.emergency)),
            ),
        ],
        const SizedBox(height: 8),
        Text('Entries (${_rows.length})', style: const TextStyle(fontWeight: FontWeight.w600)),
        if (_rows.isEmpty) const ListTile(title: Text('Nothing recorded this month')),
        for (final r in _rows)
          ListTile(
            leading: Icon(r['kind'] == 'income' ? Icons.arrow_downward : Icons.arrow_upward,
                color: r['kind'] == 'income' ? AppColors.pasture : AppColors.emergency),
            title: Text(_catLabel(r['category'] as String)),
            subtitle: Text([
              fmtDate(r['tx_date'] as String?),
              if (r['quantity'] != null)
                '${numText(r['quantity'] as num?)} ${r['unit'] ?? ''}'
                    '${r['unit_price'] != null ? ' x ${ugx(r['unit_price'] as num)}' : ''}',
              if (r['notes'] != null) r['notes'],
            ].join(' | ')),
            trailing: Text(ugx(r['amount'] as num)),
            onLongPress: () => _delete(r),
          ),
      ]),
    );
  }

  Widget _line(String label, num v, Color c, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w400))),
          Text(ugx(v), style: TextStyle(color: c, fontWeight: bold ? FontWeight.w700 : FontWeight.w500, fontSize: bold ? 18 : 15)),
        ]),
      );
}
