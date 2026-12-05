import 'package:flutter/material.dart';

import '../common.dart';
import '../i18n.dart';
import '../main.dart' show LanguageSwitch;
import '../offline.dart';
import '../theme.dart';
import 'alerts_tab.dart';
import 'animals_tab.dart';
import 'farm_tab.dart';
import 'production_tab.dart';
import 'today_tab.dart';

/// Home for farm owners and workers: Today, Animals, Production, Records, Farm.
class FarmHome extends StatefulWidget {
  final Json profile;
  const FarmHome({super.key, required this.profile});

  @override
  State<FarmHome> createState() => _FarmHomeState();
}

class _FarmHomeState extends State<FarmHome> {
  List<Json> _farms = [];
  String? _farmId;
  int _tab = 0;
  int _reload = 0; // bumps after a sync so tabs fetch fresh data
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      // Farmers only get back farms they own or work on.
      final farms = await Offline.list('farms', () => db.from('farms').select().order('created_at'));
      if (!mounted) return;
      setState(() {
        _farms = farms;
        if (_farmId == null || !farms.any((f) => f['id'] == _farmId)) {
          final own = farms.where((f) => f['owner_id'] == myId);
          _farmId = own.isNotEmpty ? own.first['id'] as String : (farms.isEmpty ? null : farms.first['id'] as String);
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showMsg(context, errorText(e));
    }
  }

  Json? get _farm {
    for (final f in _farms) {
      if (f['id'] == _farmId) return f;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final farm = _farm;
    if (farm == null) return _setup();

    final owner = farm['owner_id'] == myId;
    final tabs = <({String label, IconData icon, Widget page})>[
      (label: tr('Today'), icon: Icons.wb_sunny_outlined,
        page: TodayTab(farm: farm, profile: widget.profile, isOwner: owner)),
      (label: tr('Animals'), icon: Icons.pets, page: AnimalsTab(farm: farm, isOwner: owner)),
      // Production records: amounts only (litres, eggs, kg), no money. Owners and workers both record.
      (label: tr('Production'), icon: Icons.bar_chart, page: ProductionTab(farm: farm, isOwner: owner)),
      (label: tr('Records'), icon: Icons.assignment_outlined, page: AlertsTab(farm: farm)),
      (label: tr('Farm'), icon: Icons.home_work_outlined,
        page: FarmTab(farm: farm, isOwner: owner, onChanged: _load, onAddFarm: _createFarmDialog)),
    ];
    final tab = _tab.clamp(0, tabs.length - 1);

    return Scaffold(
      appBar: AppBar(
        title: _farms.length > 1
            ? DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _farmId,
                  items: [
                    for (final f in _farms)
                      DropdownMenuItem(
                        value: f['id'] as String,
                        child: Text('${f['name']}${f['owner_id'] == myId ? '' : ' (worker)'}'),
                      ),
                  ],
                  onChanged: (v) => setState(() => _farmId = v),
                ),
              )
            : Text('${farm['name']}'),
        actions: [
          IconButton(
            tooltip: tr('Language'),
            icon: const Icon(Icons.translate),
            onPressed: () => showModalBottomSheet(
              context: context,
              builder: (_) => const Padding(padding: EdgeInsets.all(24), child: LanguageSwitch()),
            ),
          ),
          logoutButton(context),
        ],
      ),
      body: Column(children: [
        OfflineBanner(onSynced: () => setState(() => _reload++)),
        Expanded(child: KeyedSubtree(key: ValueKey('$_farmId-$tab-$_reload'), child: tabs[tab].page)),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [for (final t in tabs) NavigationDestination(icon: Icon(t.icon), label: t.label)],
      ),
    );
  }

  Future<void> _createFarmDialog() async {
    final name = TextEditingController();
    final village = TextEditingController();
    final formKey = GlobalKey<FormState>();
    String? district = widget.profile['district'] as String?;
    double? lat, lng;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(tr('New farm')),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TextFormField(
                  controller: name,
                  decoration: InputDecoration(labelText: tr('Farm name (e.g. Kachenche farm)')),
                  validator: (v) => (v ?? '').trim().isEmpty ? tr('Give the farm a name') : null,
                ),
                const SizedBox(height: 12),
                DistrictField(initial: district, label: tr('Farm district'), onChanged: (d) => district = d),
                const SizedBox(height: 12),
                TextFormField(controller: village, decoration: InputDecoration(labelText: tr('Village / parish'))),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final pos = await currentPosition(ctx);
                    if (pos != null) {
                      setD(() {
                        lat = pos.latitude;
                        lng = pos.longitude;
                      });
                    }
                  },
                  icon: Icon(lat != null ? Icons.check_circle : Icons.my_location,
                      color: lat != null ? AppColors.pasture : null),
                  label: Text(tr(lat != null ? 'Farm location saved' : 'Save farm location (stand on the farm)')),
                ),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Cancel'))),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: Text(tr('Create')),
            ),
          ],
        ),
      ),
    );
    final row = {
      'name': name.text.trim(),
      'district': district,
      'village': village.text.trim().isEmpty ? null : village.text.trim(),
      'lat': lat,
      'lng': lng,
    };
    name.dispose();
    village.dispose();
    if (ok != true || !mounted) return;
    try {
      final f = await db.from('farms').insert(row).select().single();
      _farmId = f['id'] as String;
      _tab = 0;
      await _load();
    } catch (e) {
      if (mounted) showMsg(context, errorText(e));
    }
  }

  Widget _setup() {
    final email = db.auth.currentUser?.email ?? 'your email';
    return Scaffold(
      appBar: AppBar(title: const Text('Welcome to HerdCare UG'), actions: [logoutButton(context)]),
      body: ListView(padding: const EdgeInsets.all(24), children: [
        Text('${greeting()}, ${firstName(widget.profile)}', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 24),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('I own a farm', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18)),
              const SizedBox(height: 8),
              const Text('Create your farm to add animals, tasks, workers and production records.'),
              const SizedBox(height: 12),
              FilledButton.icon(onPressed: _createFarmDialog, icon: const Icon(Icons.add), label: const Text('Create my farm')),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('I work on a farm', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18)),
              const SizedBox(height: 8),
              Text('Ask the farm owner to add you as a worker using your email: $email'),
              const SizedBox(height: 12),
              OutlinedButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Check again')),
            ]),
          ),
        ),
      ]),
    );
  }
}
