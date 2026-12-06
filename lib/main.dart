// HerdCare UG - Flutter app connected to Supabase.
// Flow: Start screen (Veterinarian / My farm) -> Log in or sign up -> screen chosen
// by the role stored in the database. Hidden admin login: tap the start screen 9 times.

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'admin_dashboard.dart';
import 'common.dart';
import 'farm/farm_home.dart';
import 'i18n.dart';
import 'offline.dart';
import 'reminders.dart';
import 'theme.dart';
import 'vet_dashboard.dart';

// The publishable key is safe to ship inside the app. Never put a secret key here.
const supabaseUrl = 'https://frhfutoahxoxvgbahymj.supabase.co';
const supabaseKey = 'sb_publishable_Rt9vv08uDXJTqBMpIqsaxw_9pPvOfeB';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseKey);
  await Offline.init();
  await Reminders.init();
  loadLanguage();
  runApp(const HerdCareApp());
}

enum Role { admin, vet, farmer }

class HerdCareApp extends StatelessWidget {
  const HerdCareApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Changing the language rebuilds the whole app in the new language.
    // The login is kept on the phone, so users stay logged in without internet.
    return ValueListenableBuilder<String>(
      valueListenable: lang,
      builder: (context, code, _) => MaterialApp(
        key: ValueKey(code),
        title: 'HerdCare UG',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: db.auth.currentSession == null ? const StartScreen() : const HomeRouter(),
      ),
    );
  }
}

// ---------------------------------------------------------------- Start

class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  int _taps = 0;
  DateTime _last = DateTime.now();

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
        child: LogoWatermark(
          child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // The logo already carries the name "Herd Care Uganda", so no separate title.
                const Center(child: HerdCareLogo(width: 280)),
                const SizedBox(height: 14),
                Text(tr('For farmers and vets'),
                    textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: AppColors.inkSoft)),
                const SizedBox(height: 44),
                FilledButton.icon(
                  onPressed: () => _open(Role.farmer),
                  icon: const Icon(Icons.agriculture),
                  label: Text(tr('My farm')),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.card,
                    foregroundColor: AppColors.vet,
                    side: const BorderSide(color: AppColors.vet, width: 1.5),
                  ),
                  onPressed: () => _open(Role.vet),
                  icon: const Icon(Icons.medical_services),
                  label: Text(tr('Veterinarian')),
                ),
                const SizedBox(height: 24),
                const LanguageSwitch(),
              ],
            ),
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
  final _farmName = TextEditingController();
  final _village = TextEditingController();
  String? _district; // the user's district (vets: where they work)
  List<String> _covers = []; // vets: other districts they cover
  bool _ownsFarm = true; // farmers: owner (creates the farm now) or worker
  double? _lat, _lng; // farm GPS, taken during sign-up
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
          data: {
            'role': widget.role == Role.vet ? 'vet' : 'farmer',
            'full_name': _name.text.trim(),
            'phone': _phone.text.trim(),
            'district': _district,
            if (widget.role == Role.vet) 'service_districts': _covers,
            if (widget.role == Role.farmer && _ownsFarm) ...{
              'farm_name': _farmName.text.trim(),
              'farm_district': _district,
              'village': _village.text.trim(),
              if (_lat != null) 'lat': _lat,
              if (_lng != null) 'lng': _lng,
            },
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
    for (final c in [_email, _pw, _name, _phone, _farmName, _village]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _takeGps() async {
    final pos = await currentPosition(context);
    if (pos == null || !mounted) return;
    setState(() {
      _lat = pos.latitude;
      _lng = pos.longitude;
    });
  }

  /// District (everyone), farm details (farm owners), districts covered (vets).
  List<Widget> _locationFields(InputDecoration Function(String) deco) {
    final isVet = widget.role == Role.vet;
    return [
      DistrictField(
        initial: _district,
        label: tr(isVet ? 'District where I work' : 'My district'),
        onChanged: (d) => setState(() {
          _district = d;
          _covers.remove(d);
        }),
      ),
      const SizedBox(height: 16),
      if (isVet) ...[
        OutlinedButton.icon(
          onPressed: () async {
            final r = await pickDistricts(context, _covers, exclude: _district);
            if (r != null) setState(() => _covers = r);
          },
          icon: const Icon(Icons.map_outlined),
          label: Text(_covers.isEmpty
              ? tr('Other districts I cover (optional)')
              : '${tr('Also covering')}: ${_covers.join(', ')}'),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(tr('Cases from farms in your district come to you first.'),
              style: Theme.of(context).textTheme.bodySmall),
        ),
        const SizedBox(height: 16),
      ] else ...[
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: true, label: Text(tr('I own a farm'))),
            ButtonSegment(value: false, label: Text(tr('I work on a farm'))),
          ],
          selected: {_ownsFarm},
          onSelectionChanged: (v) => setState(() => _ownsFarm = v.first),
        ),
        const SizedBox(height: 16),
        if (_ownsFarm) ...[
          TextFormField(
            controller: _farmName,
            decoration: deco('Farm name'),
            validator: (v) => (v ?? '').trim().isEmpty ? tr('Give the farm a name') : null,
          ),
          const SizedBox(height: 16),
          TextFormField(controller: _village, decoration: deco('Village / parish')),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _takeGps,
            icon: Icon(_lat != null ? Icons.check_circle : Icons.my_location,
                color: _lat != null ? AppColors.pasture : null),
            label: Text(tr(_lat != null ? 'Farm location saved' : 'Save farm location (stand on the farm)')),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(tr('Vets in your district get your sick-animal reports and find you with this location.'),
                style: Theme.of(context).textTheme.bodySmall),
          ),
        ] else
          Text(tr('Ask the farm owner to add you as a worker after you sign up.'),
              style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 16),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    InputDecoration deco(String label) =>
        InputDecoration(labelText: tr(label), border: const OutlineInputBorder());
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
                validator: (v) => RegExp(r'^\+?\d{9,13}$').hasMatch((v ?? '').replaceAll(' ', ''))
                    ? null
                    : 'Enter a valid phone number',
              ),
              const SizedBox(height: 16),
              ..._locationFields(deco),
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
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(tr(_signUp ? 'Create account' : 'Log in')),
            ),
            if (_canSignUp)
              TextButton(
                onPressed: _busy ? null : () => setState(() => _signUp = !_signUp),
                child: Text(tr(_signUp ? 'Already have an account? Log in' : 'New here? Create an account')),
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
    return FutureBuilder<Json>(
      // Saved on the phone, so the right screen opens even without internet.
      future: Offline.one('profile', () => db.from('profiles').select().eq('id', myId).single()),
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
            return FarmHome(profile: p);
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
            onPressed: () =>
                Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const HomeRouter())),
            icon: const Icon(Icons.refresh),
            label: const Text('Check again'),
          ),
        ]),
      ),
    );
  }
}

/// English / Luganda / Runyankore switch.
class LanguageSwitch extends StatelessWidget {
  const LanguageSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SegmentedButton<String>(
        segments: const [
          ButtonSegment(value: 'en', label: Text('English')),
          ButtonSegment(value: 'lg', label: Text('Luganda')),
          ButtonSegment(value: 'nyn', label: Text('Runyankore')),
        ],
        showSelectedIcon: false,
        selected: {lang.value},
        onSelectionChanged: (v) => setLanguage(v.first),
      ),
    );
  }
}
