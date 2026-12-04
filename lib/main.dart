// HerdCare UG - Flutter app connected to Supabase.
// Flow: Start screen (Veterinarian / My farm) -> Log in or sign up -> dashboard
// chosen by the role stored in the database (not by the button pressed).
// Hidden admin login: tap the start screen 9 times quickly. Being an admin is
// decided only by the database, so the hidden screen is a shortcut, not a lock.

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// The publishable key is safe to ship inside the app. Never put the
// service_role / secret key here.
const supabaseUrl = 'https://frhfutoahxoxvgbahymj.supabase.co';
const supabaseKey = 'sb_publishable_Rt9vv08uDXJTqBMpIqsaxw_9pPvOfeB';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseKey);
  runApp(const HerdCareApp());
}

SupabaseClient get db => Supabase.instance.client;
String get myId => db.auth.currentUser!.id;

enum Role { admin, vet, farmer }

class HerdCareApp extends StatelessWidget {
  const HerdCareApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HerdCare UG',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.green, useMaterial3: true),
      // Stay logged in between app launches.
      home: db.auth.currentSession == null ? const StartScreen() : const HomeRouter(),
    );
  }
}

// ---------------------------------------------------------------- helpers

void showMsg(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

String errorText(Object e) {
  if (e is AuthException) return e.message;
  if (e is PostgrestException) return e.message;
  if (e is StorageException) return e.message;
  return 'Something went wrong. Check your internet and try again.';
}

Future<void> signOut(BuildContext context) async {
  await db.auth.signOut();
  if (!context.mounted) return;
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const StartScreen()),
    (_) => false,
  );
}

Widget logoutButton(BuildContext context) => IconButton(
      tooltip: 'Log out',
      icon: const Icon(Icons.logout),
      onPressed: () => signOut(context),
    );

String fmtDate(String? iso) {
  if (iso == null) return '';
  final d = DateTime.parse(iso).toLocal();
  return '${d.day}/${d.month}/${d.year}';
}

/// Reads the farmer/vet/animal objects that Supabase returns for embedded rows.
String nameOf(dynamic person, [String fallback = 'Unknown']) =>
    (person is Map && person['full_name'] != null) ? person['full_name'] as String : fallback;

String animalLabel(dynamic a) =>
    a is Map ? '${a['species']} - ${a['tag']}' : 'Animal removed';

// Case query with the animal, farmer and vet attached.
const caseColumns = 'id, signs, status, created_at, vet_id, farmer_id, '
    'animal:animals(species, tag), '
    'farmer:profiles!cases_farmer_id_fkey(full_name, phone, district), '
    'vet:profiles!cases_vet_id_fkey(full_name, phone)';

// ---------------------------------------------------------------- Start

class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  int _taps = 0;
  DateTime _last = DateTime.now();

  // 9 taps on the background, each within 2 seconds of the last, opens admin login.
  void _countTap() {
    final now = DateTime.now();
    if (now.difference(_last) > const Duration(seconds: 2)) _taps = 0;
    _last = now;
    _taps++;
    if (_taps >= 9) {
      _taps = 0;
      _open(Role.admin);
    }
  }

  void _open(Role role) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => LoginScreen(role: role)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _countTap,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.pets, size: 72, color: Colors.green),
                const SizedBox(height: 12),
                const Text(
                  'HerdCare UG',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 40),
                FilledButton.icon(
                  onPressed: () => _open(Role.vet),
                  icon: const Icon(Icons.medical_services),
                  label: const Text('Veterinarian'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => _open(Role.farmer),
                  icon: const Icon(Icons.agriculture),
                  label: const Text('My farm'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Login / sign up

class LoginScreen extends StatefulWidget {
  final Role role;
  const LoginScreen({super.key, required this.role});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pw = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _district = TextEditingController();
  bool _signUp = false;
  bool _busy = false;

  bool get _canSignUp => widget.role != Role.admin;

  String get _title {
    final who = switch (widget.role) {
      Role.admin => 'Admin',
      Role.vet => 'Veterinarian',
      Role.farmer => 'My farm',
    };
    return _signUp ? '$who sign up' : '$who login';
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      if (_signUp) {
        final res = await db.auth.signUp(
          email: _email.text.trim(),
          password: _pw.text,
          // Only 'vet' or 'farmer' is accepted by the database; vets start as pending.
          data: {
            'role': widget.role == Role.vet ? 'vet' : 'farmer',
            'full_name': _name.text.trim(),
            'phone': _phone.text.trim(),
            'district': _district.text.trim(),
          },
        );
        if (res.session == null) {
          if (!mounted) return;
          setState(() => _signUp = false);
          showMsg(context, 'Account created. Open the link sent to your email, then log in.');
          return;
        }
      } else {
        await db.auth.signInWithPassword(email: _email.text.trim(), password: _pw.text);
      }
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const HomeRouter()),
        (_) => false,
      );
    } catch (e) {
      if (mounted) showMsg(context, errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    for (final c in [_email, _pw, _name, _phone, _district]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    InputDecoration deco(String label) =>
        InputDecoration(labelText: label, border: const OutlineInputBorder());
    return Scaffold(
      appBar: AppBar(title: Text(_title)),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            if (_signUp) ...[
              TextFormField(
                controller: _name,
                decoration: deco('Full name'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Enter your name' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: deco('Phone number (e.g. +256...)'),
                validator: (v) => RegExp(r'^\+?\d{9,13}$').hasMatch((v ?? '').trim())
                    ? null
                    : 'Enter a valid phone number',
              ),
              const SizedBox(height: 16),
              TextFormField(controller: _district, decoration: deco('District')),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: deco('Email'),
              validator: (v) =>
                  RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch((v ?? '').trim())
                      ? null
                      : 'Enter a valid email',
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _pw,
              obscureText: true,
              decoration: deco('Password'),
              validator: (v) => (v ?? '').length < 6 ? 'At least 6 characters' : null,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(
                      height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(_signUp ? 'Create account' : 'Log in'),
            ),
            if (_canSignUp)
              TextButton(
                onPressed: _busy ? null : () => setState(() => _signUp = !_signUp),
                child: Text(_signUp
                    ? 'Already have an account? Log in'
                    : 'New here? Create an account'),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Route by role

class HomeRouter extends StatelessWidget {
  const HomeRouter({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: db.from('profiles').select().eq('id', myId).single(),
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(actions: [logoutButton(context)]),
            body: Center(child: Text(errorText(snap.error!))),
          );
        }
        if (!snap.hasData) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final p = snap.data!;
        switch (p['role']) {
          case 'admin':
            return const AdminDashboard();
          case 'vet':
            return p['vet_status'] == 'approved'
                ? const VetDashboard()
                : PendingVetScreen(status: p['vet_status'] as String? ?? 'pending');
          default:
            return const FarmerDashboard();
        }
      },
    );
  }
}

class PendingVetScreen extends StatelessWidget {
  final String status;
  const PendingVetScreen({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final rejected = status == 'rejected';
    return Scaffold(
      appBar: AppBar(title: const Text('Veterinarian account'), actions: [logoutButton(context)]),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(rejected ? Icons.block : Icons.hourglass_top, size: 64),
          const SizedBox(height: 16),
          Text(
            rejected
                ? 'Your veterinarian account was not approved. Contact HerdCare UG for help.'
                : 'Your account is waiting for approval by a HerdCare UG admin. '
                    'You will see farmer cases once you are approved.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: () => Navigator.pushReplacement(
                context, MaterialPageRoute(builder: (_) => const HomeRouter())),
            icon: const Icon(Icons.refresh),
            label: const Text('Check again'),
          ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- Admin

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  List<Map<String, dynamic>> _pending = [];
  List<Map<String, dynamic>> _verified = [];
  List<Map<String, dynamic>> _openCases = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final vets = await db.from('profiles').select().eq('role', 'vet').order('created_at');
      final cases = await db
          .from('cases')
          .select(caseColumns)
          .eq('status', 'open')
          .order('created_at', ascending: false);
      if (!mounted) return;
      setState(() {
        _pending = vets.where((v) => v['vet_status'] == 'pending').toList();
        _verified = vets.where((v) => v['vet_status'] == 'approved').toList();
        _openCases = cases;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showMsg(context, errorText(e));
    }
  }

  Future<void> _setVetStatus(Map<String, dynamic> vet, String status) async {
    try {
      await db.from('profiles').update({'vet_status': status}).eq('id', vet['id']);
      if (mounted) showMsg(context, '${nameOf(vet)} ${status == 'approved' ? 'approved' : 'rejected'}');
      await _load();
    } catch (e) {
      if (mounted) showMsg(context, errorText(e));
    }
  }

  Future<void> _allocate(Map<String, dynamic> vet) async {
    if (_openCases.isEmpty) {
      showMsg(context, 'No open cases to allocate');
      return;
    }
    final picked = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Allocate a case to ${nameOf(vet)}'),
        children: [
          for (final c in _openCases)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, c),
              child: Text('${nameOf(c['farmer'])} - ${animalLabel(c['animal'])}: ${c['signs']}'),
            ),
        ],
      ),
    );
    if (picked == null) return;
    try {
      await db
          .from('cases')
          .update({'vet_id': vet['id'], 'status': 'taken'}).eq('id', picked['id']);
      if (mounted) showMsg(context, 'Case allocated to ${nameOf(vet)}');
      await _load();
    } catch (e) {
      if (mounted) showMsg(context, errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    const heading = TextStyle(fontWeight: FontWeight.w600);
    return Scaffold(
      appBar: AppBar(title: const Text('Admin dashboard'), actions: [logoutButton(context)]),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text('Vets waiting for approval', style: heading),
                  if (_pending.isEmpty) const ListTile(title: Text('None')),
                  for (final v in _pending)
                    ListTile(
                      title: Text(nameOf(v)),
                      subtitle: Text([v['district'], v['phone']]
                          .where((x) => x != null && '$x'.isNotEmpty)
                          .join(' | ')),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          tooltip: 'Approve',
                          icon: const Icon(Icons.check_circle, color: Colors.green),
                          onPressed: () => _setVetStatus(v, 'approved'),
                        ),
                        IconButton(
                          tooltip: 'Reject',
                          icon: const Icon(Icons.cancel, color: Colors.red),
                          onPressed: () => _setVetStatus(v, 'rejected'),
                        ),
                      ]),
                    ),
                  const Divider(),
                  const Text('Verified vets', style: heading),
                  if (_verified.isEmpty) const ListTile(title: Text('None yet')),
                  for (final v in _verified)
                    ListTile(
                      title: Text(nameOf(v)),
                      subtitle: Text(v['district'] as String? ?? ''),
                      trailing: TextButton(
                        onPressed: () => _allocate(v),
                        child: const Text('Allocate case'),
                      ),
                    ),
                  const Divider(),
                  Text('Open cases (${_openCases.length})', style: heading),
                  for (final c in _openCases)
                    ListTile(
                      leading: const Icon(Icons.flag),
                      title: Text('${nameOf(c['farmer'])} - ${animalLabel(c['animal'])}'),
                      subtitle: Text('${c['signs']} | ${fmtDate(c['created_at'] as String?)}'),
                    ),
                ],
              ),
            ),
    );
  }
}

// ---------------------------------------------------------------- Vet

class VetDashboard extends StatefulWidget {
  const VetDashboard({super.key});

  @override
  State<VetDashboard> createState() => _VetDashboardState();
}

class _VetDashboardState extends State<VetDashboard> {
  Map<String, dynamic>? _profile;
  List<Map<String, dynamic>> _cases = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final profile = await db.from('profiles').select().eq('id', myId).single();
      // The database only returns open cases plus cases this vet has taken.
      final cases = await db.from('cases').select(caseColumns).order('created_at', ascending: false);
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _cases = cases;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showMsg(context, errorText(e));
    }
  }

  Future<void> _take(Map<String, dynamic> c) async {
    try {
      final rows = await db
          .from('cases')
          .update({'vet_id': myId, 'status': 'taken'})
          .eq('id', c['id'])
          .eq('status', 'open') // stops two vets taking the same case
          .select('id');
      if (mounted) {
        showMsg(context, rows.isEmpty ? 'Another vet already took this case' : 'Case taken');
      }
      await _load();
    } catch (e) {
      if (mounted) showMsg(context, errorText(e));
    }
  }

  Future<void> _resolve(Map<String, dynamic> c) async {
    try {
      await db.from('cases').update({'status': 'resolved'}).eq('id', c['id']);
      if (mounted) showMsg(context, 'Case marked as resolved');
      await _load();
    } catch (e) {
      if (mounted) showMsg(context, errorText(e));
    }
  }

  Future<void> _editProfile() async {
    final p = _profile!;
    final ctrl = {
      'full_name': TextEditingController(text: p['full_name'] as String? ?? ''),
      'phone': TextEditingController(text: p['phone'] as String? ?? ''),
      'district': TextEditingController(text: p['district'] as String? ?? ''),
      'license_number': TextEditingController(text: p['license_number'] as String? ?? ''),
      'education': TextEditingController(text: p['education'] as String? ?? ''),
      'experience_years': TextEditingController(text: '${p['experience_years'] ?? ''}'),
    };
    const labels = {
      'full_name': 'Full name',
      'phone': 'Phone',
      'district': 'Location (district)',
      'license_number': 'Licence / registration number',
      'education': 'Education',
      'experience_years': 'Years of experience',
    };
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('My profile'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final e in ctrl.entries)
              TextField(
                controller: e.value,
                keyboardType: e.key == 'experience_years'
                    ? TextInputType.number
                    : e.key == 'phone'
                        ? TextInputType.phone
                        : TextInputType.text,
                decoration: InputDecoration(labelText: labels[e.key]),
              ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true) {
      final update = <String, dynamic>{
        for (final e in ctrl.entries)
          if (e.key != 'experience_years') e.key: e.value.text.trim(),
        'experience_years': int.tryParse(ctrl['experience_years']!.text.trim()),
      };
      try {
        await db.from('profiles').update(update).eq('id', myId);
        if (mounted) showMsg(context, 'Profile saved');
        await _load();
      } catch (e) {
        if (mounted) showMsg(context, errorText(e));
      }
    }
    for (final c in ctrl.values) {
      c.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final mine = _cases.where((c) => c['vet_id'] == (db.auth.currentUser?.id)).toList();
    final open = _cases.where((c) => c['status'] == 'open').toList();
    final handled = mine.where((c) => c['status'] == 'resolved').length;
    return Scaffold(
      appBar: AppBar(title: const Text('Veterinarian dashboard'), actions: [logoutButton(context)]),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: ListTile(
                      title: const Text('Cases resolved'),
                      subtitle: Text('${mine.length - handled} in progress'),
                      trailing: Text('$handled',
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  Card(
                    child: ListTile(
                      title: Text(nameOf(_profile, 'My profile')),
                      subtitle: const Text('Credentials, contacts, education, location, experience'),
                      trailing: const Icon(Icons.edit),
                      onTap: _editProfile,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('New farmer cases (${open.length})',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  if (open.isEmpty) const ListTile(title: Text('No new cases')),
                  for (final c in open) _caseCard(c),
                  const SizedBox(height: 8),
                  const Text('My cases', style: TextStyle(fontWeight: FontWeight.w600)),
                  if (mine.isEmpty) const ListTile(title: Text('None yet')),
                  for (final c in mine) _caseCard(c),
                ],
              ),
            ),
    );
  }

  Widget _caseCard(Map<String, dynamic> c) {
    final farmer = c['farmer'];
    final contact = farmer is Map
        ? [farmer['phone'], farmer['district']].where((x) => x != null && '$x'.isNotEmpty).join(' | ')
        : '';
    final Widget trailing = switch (c['status']) {
      'open' => FilledButton(onPressed: () => _take(c), child: const Text('Handle')),
      'taken' => OutlinedButton(onPressed: () => _resolve(c), child: const Text('Resolved')),
      _ => const Icon(Icons.check, color: Colors.green),
    };
    return Card(
      child: ListTile(
        title: Text('${nameOf(farmer)} - ${animalLabel(c['animal'])}'),
        subtitle: Text('${c['signs']}\n$contact'),
        isThreeLine: true,
        trailing: trailing,
      ),
    );
  }
}

// ---------------------------------------------------------------- Farmer

class FarmerDashboard extends StatefulWidget {
  const FarmerDashboard({super.key});

  @override
  State<FarmerDashboard> createState() => _FarmerDashboardState();
}

class _FarmerDashboardState extends State<FarmerDashboard> {
  static const _species = ['Cattle', 'Goat', 'Sheep', 'Pig', 'Poultry'];
  List<Map<String, dynamic>> _animals = [];
  List<Map<String, dynamic>> _cases = [];
  List<Map<String, dynamic>> _events = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final animals =
          await db.from('animals').select().eq('owner_id', myId).order('created_at');
      final cases = await db
          .from('cases')
          .select(caseColumns)
          .eq('farmer_id', myId)
          .order('created_at', ascending: false);
      final since = DateTime(DateTime.now().year, DateTime.now().month - 5, 1);
      final events = await db
          .from('animal_events')
          .select()
          .eq('owner_id', myId)
          .gte('event_date', since.toIso8601String().substring(0, 10));
      if (!mounted) return;
      setState(() {
        _animals = animals;
        _cases = cases;
        _events = events;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showMsg(context, errorText(e));
    }
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    try {
      await action();
      if (mounted) showMsg(context, done);
      await _load();
    } catch (e) {
      if (mounted) showMsg(context, errorText(e));
    }
  }

  Future<void> _addAnimal() async {
    String species = _species.first;
    final tag = TextEditingController();
    final count = TextEditingController(text: '1');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Add animal'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButton<String>(
              isExpanded: true,
              value: species,
              items: [for (final s in _species) DropdownMenuItem(value: s, child: Text(s))],
              onChanged: (v) => setD(() => species = v!),
            ),
            TextField(
              controller: tag,
              decoration: const InputDecoration(labelText: 'Name or tag number'),
            ),
            if (species == 'Poultry')
              TextField(
                controller: count,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Flock size'),
              ),
            // TODO: photo upload. The 'animal-photos' storage bucket is ready:
            // add image_picker, upload to '$myId/<animal id>.jpg', save the path
            // in animals.photo_path.
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok == true) {
      final t = tag.text.trim();
      final size = species == 'Poultry' ? (int.tryParse(count.text) ?? 1) : 1;
      await _run(
        () async => await db.from('animals').insert({
          'species': species,
          'tag': t.isEmpty ? 'No tag' : t,
          'flock_size': size < 1 ? 1 : size,
        }),
        'Animal added',
      );
    }
    tag.dispose();
    count.dispose();
  }

  Future<void> _recordEvent(Map<String, dynamic> animal, String type) async {
    final count = TextEditingController(text: '1');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(type == 'birth'
            ? 'Record birth - ${animalLabel(animal)}'
            : 'Record death - ${animalLabel(animal)}'),
        content: TextField(
          controller: count,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
              labelText: type == 'birth' ? 'Number born' : 'Number that died'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true) {
      final n = int.tryParse(count.text) ?? 1;
      await _run(
        () async => await db.from('animal_events').insert({
          'animal_id': animal['id'],
          'event_type': type,
          'count': n < 1 ? 1 : n,
        }),
        type == 'birth' ? 'Birth recorded' : 'Death recorded',
      );
    }
    count.dispose();
  }

  Future<void> _deleteAnimal(Map<String, dynamic> animal) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove animal?'),
        content: Text('${animalLabel(animal)} and its sick reports will be deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok == true) {
      await _run(() async => await db.from('animals').delete().eq('id', animal['id']),
          'Animal removed');
    }
  }

  Future<void> _reportSick() async {
    if (_animals.isEmpty) {
      showMsg(context, 'Add an animal first');
      return;
    }
    final sign = TextEditingController();
    Map<String, dynamic> selected = _animals.first;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Report sick animal'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButton<String>(
              isExpanded: true,
              value: selected['id'] as String,
              items: [
                for (final a in _animals)
                  DropdownMenuItem(value: a['id'] as String, child: Text(animalLabel(a)))
              ],
              onChanged: (v) => setD(() => selected = _animals.firstWhere((a) => a['id'] == v)),
            ),
            TextField(
              controller: sign,
              decoration: const InputDecoration(labelText: 'Disease signs seen'),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Send')),
          ],
        ),
      ),
    );
    if (ok == true) {
      final s = sign.text.trim();
      if (s.isEmpty) {
        if (mounted) showMsg(context, 'Describe the signs you saw');
      } else {
        await _run(
          () async => await db.from('cases').insert({'animal_id': selected['id'], 'signs': s}),
          'Report sent to vets',
        );
      }
    }
    sign.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final months = List.generate(6, (i) => DateTime(now.year, now.month - 5 + i));
    int sumFor(String type, DateTime m) => _events
        .where((e) => e['event_type'] == type)
        .where((e) {
          final d = DateTime.parse(e['event_date'] as String);
          return d.year == m.year && d.month == m.month;
        })
        .fold(0, (s, e) => s + (e['count'] as int));
    final births = [for (final m in months) sumFor('birth', m)];
    final maxBirths = births.fold(0, (a, b) => a > b ? a : b);
    final deathsThisMonth = sumFor('death', months.last);
    const monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My farm'),
          actions: [logoutButton(context)],
          bottom: const TabBar(tabs: [Tab(text: 'Animals'), Tab(text: 'Alerts')]),
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: _addAnimal,
          child: const Icon(Icons.add),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(children: [
                RefreshIndicator(
                  onRefresh: _load,
                  child: _animals.isEmpty
                      ? ListView(children: const [
                          SizedBox(height: 120),
                          Center(child: Text('No animals yet. Tap + to add.')),
                        ])
                      : ListView(children: [
                          for (final a in _animals)
                            ListTile(
                              leading: const Icon(Icons.pets),
                              title: Text(animalLabel(a)),
                              subtitle: Text(a['species'] == 'Poultry'
                                  ? 'Flock size: ${a['flock_size']}'
                                  : 'Added ${fmtDate(a['created_at'] as String?)}'),
                              trailing: PopupMenuButton<String>(
                                onSelected: (v) {
                                  if (v == 'delete') {
                                    _deleteAnimal(a);
                                  } else {
                                    _recordEvent(a, v);
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(value: 'birth', child: Text('Record birth')),
                                  PopupMenuItem(value: 'death', child: Text('Record death')),
                                  PopupMenuItem(value: 'delete', child: Text('Remove animal')),
                                ],
                              ),
                            ),
                        ]),
                ),
                RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(padding: const EdgeInsets.all(16), children: [
                    const Text('Births (last 6 months)',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 120,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (var i = 0; i < months.length; i++)
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Text('${births[i]}', style: const TextStyle(fontSize: 11)),
                                  Container(
                                    margin: const EdgeInsets.symmetric(horizontal: 4),
                                    height: maxBirths == 0 ? 2.0 : 2.0 + births[i] / maxBirths * 70,
                                    color: Colors.green,
                                  ),
                                  Text(monthNames[months[i].month - 1],
                                      style: const TextStyle(fontSize: 11)),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    ListTile(
                      title: const Text('Death records'),
                      subtitle: Text('$deathsThisMonth this month'),
                    ),
                    const ListTile(
                      title: Text('Disease signs to watch for'),
                      subtitle: Text('Fever, loss of appetite, coughing, swollen joints'),
                    ),
                    FilledButton.icon(
                      onPressed: _reportSick,
                      icon: const Icon(Icons.warning),
                      label: const Text('Report sick animal'),
                    ),
                    const SizedBox(height: 8),
                    if (_cases.isNotEmpty)
                      const Text('My reports', style: TextStyle(fontWeight: FontWeight.w600)),
                    for (final c in _cases)
                      ListTile(
                        leading: Icon(
                          c['status'] == 'resolved' ? Icons.check_circle : Icons.flag,
                          color: c['status'] == 'resolved' ? Colors.green : null,
                        ),
                        title: Text('${animalLabel(c['animal'])}: ${c['signs']}'),
                        subtitle: Text(switch (c['status']) {
                          'open' => 'Waiting for a vet | ${fmtDate(c['created_at'] as String?)}',
                          'taken' =>
                            'Being handled by ${nameOf(c['vet'], 'a vet')}${c['vet'] is Map && c['vet']['phone'] != null ? ' (${c['vet']['phone']})' : ''}',
                          _ => 'Resolved by ${nameOf(c['vet'], 'a vet')}',
                        }),
                      ),
                  ]),
                ),
              ]),
      ),
    );
  }
}
