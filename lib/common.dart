// Shared helpers for HerdCare UG.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'districts.dart';
import 'guides/poultry_data.dart';
import 'i18n.dart';
import 'main.dart' show StartScreen;
import 'offline.dart';
import 'reminders.dart';
import 'theme.dart';

SupabaseClient get db => Supabase.instance.client;
String get myId => db.auth.currentUser!.id;

typedef Json = Map<String, dynamic>;

// ---------------------------------------------------------------- messages

void showMsg(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

String errorText(Object e) {
  if (Offline.isNetworkError(e)) return 'No internet, and nothing saved on this phone yet for this screen.';
  if (e is AuthException) return e.message;
  if (e is PostgrestException) return e.message;
  if (e is StorageException) return e.message;
  return 'Something went wrong. Check your internet and try again.';
}

/// Runs a database action, shows [done] or the error, and returns true on success.
Future<bool> runAction(BuildContext context, Future<void> Function() action, [String? done]) async {
  try {
    await action();
    if (context.mounted && done != null) showMsg(context, done);
    return true;
  } catch (e) {
    if (context.mounted) showMsg(context, errorText(e));
    return false;
  }
}

/// Saves a change: sends it now, or keeps it on the phone until there is internet.
Future<bool> saveOp(BuildContext context, Op op, String done) async {
  try {
    final sent = await Offline.write(op);
    if (context.mounted) showMsg(context, sent ? done : tr('Saved on this phone - will send when there is internet'));
    return true;
  } catch (e) {
    if (context.mounted) showMsg(context, errorText(e));
    return false;
  }
}

/// Banner shown while offline or while changes wait to be sent.
class OfflineBanner extends StatelessWidget {
  final VoidCallback? onSynced;
  const OfflineBanner({super.key, this.onSynced});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: Offline.online,
      builder: (context, online, _) => ValueListenableBuilder<int>(
        valueListenable: Offline.pending,
        builder: (context, waiting, _) {
          if (online && waiting == 0) return const SizedBox.shrink();
          return Material(
            color: online ? Colors.amber.shade100 : Colors.grey.shade300,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(children: [
                Icon(online ? Icons.sync : Icons.cloud_off, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text([
                    if (!online) tr('Offline - showing saved data'),
                    if (waiting > 0) '$waiting ${tr('changes waiting to send')}',
                  ].join('. ')),
                ),
                TextButton(
                  onPressed: () async {
                    final n = await Offline.flush();
                    if (context.mounted && n > 0) showMsg(context, 'Sent $n');
                    onSynced?.call();
                  },
                  child: Text(tr('Send now')),
                ),
              ]),
            ),
          );
        },
      ),
    );
  }
}

Future<void> signOut(BuildContext context) async {
  await Reminders.clearAll();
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

// ---------------------------------------------------------------- formatting

String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime get today {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

String get todayIso => isoDate(today);

String fmtDate(String? iso) {
  if (iso == null) return '';
  final d = DateTime.parse(iso).toLocal();
  return '${d.day}/${d.month}/${d.year}';
}

int daysFromToday(String isoDay) => DateTime.parse(isoDay).difference(today).inDays;

String numText(num? v) {
  if (v == null) return '';
  return v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);
}

String nameOf(dynamic person, [String fallback = 'Unknown']) =>
    (person is Map && person['full_name'] != null && '${person['full_name']}'.isNotEmpty)
        ? person['full_name'] as String
        : fallback;

String firstName(dynamic person) => nameOf(person, 'farmer').split(' ').first;

String animalLabel(dynamic a) {
  if (a is! Map) return 'Animal removed';
  if (isFlock(a['species'] as String?)) return '${a['flock_size']} ${a['species']} (${a['tag']})';
  return '${a['species']} - ${a['tag']}';
}

String greeting() {
  final h = DateTime.now().hour;
  if (h < 12) return tr('Good morning');
  if (h < 17) return tr('Good afternoon');
  return tr('Good evening');
}

// ---------------------------------------------------------------- species

const addableSpecies = ['Cattle', 'Goat', 'Sheep', 'Broilers', 'Layers', 'Improved chicken', 'Local chicken', 'Turkey',
  'Duck', 'Guinea fowl', 'Pig', 'Rabbit', 'Dog', 'Cat'];

/// Poultry are kept as flocks (a number of birds with one hatch date).
bool isFlock(String? species) => poultrySpecies.contains(species);

String plural(String species, int n) {
  if (n == 1 || isFlock(species)) return species;
  return switch (species) {
    'Cattle' => 'Cattle',
    'Sheep' => 'Sheep',
    'Goat' => 'Goats',
    'Pig' => 'Pigs',
    'Rabbit' => 'Rabbits',
    'Dog' => 'Dogs',
    'Cat' => 'Cats',
    _ => species,
  };
}

String birthWord(String? species) => switch (species) {
      'Cattle' => 'calve',
      'Goat' => 'kid',
      'Sheep' => 'lamb',
      'Pig' => 'farrow',
      'Rabbit' => 'kindle',
      _ => 'give birth',
    };

String birthNoun(String? species) => switch (species) {
      'Cattle' => 'Calving',
      'Goat' => 'Kidding',
      'Sheep' => 'Lambing',
      'Pig' => 'Farrowing',
      'Rabbit' => 'Kindling',
      _ => 'Birth',
    };

IconData speciesIcon(String? s) => switch (s) {
      _ when isFlock(s) => Icons.egg_alt,
      'Dog' || 'Cat' => Icons.pets,
      _ => Icons.grass,
    };

class RecordType {
  final String key;
  final String label;
  final String? unit; // shows a number field when not null
  final bool product; // shows a product / drug field
  const RecordType(this.key, this.label, {this.unit, this.product = false});
}

List<RecordType> recordTypesFor(String? species) {
  const vacc = RecordType('vaccination', 'Vaccination', product: true);
  const dew = RecordType('deworming', 'Deworming', product: true);
  const treat = RecordType('treatment', 'Treatment given', product: true);
  const weight = RecordType('weight', 'Weight', unit: 'kg');
  const death = RecordType('death', 'Death');
  const note = RecordType('note', 'Note');
  final birth = RecordType('birth', birthNoun(species), unit: 'born');
  const preg = RecordType('pregnancy', 'Served / mated (pregnancy)');
  final heat = RecordType('heat', tr('Seen on heat'));
  return switch (species) {
    'Cattle' => [const RecordType('milk', 'Milk', unit: 'litres'), heat, preg, birth,
        RecordType('dry_off', tr('Dry off')), RecordType('weaning', 'Calf weaned'), vacc, dew, treat, weight, death, note],
    'Goat' || 'Sheep' => [heat, preg, birth, const RecordType('weaning', 'Weaning'), dew, vacc, treat, weight, death, note],
    'Broilers' => [const RecordType('mortality', 'Mortality (deaths)', unit: 'birds'),
        const RecordType('feed', 'Feed used', unit: 'kg', product: true), const RecordType('weight', 'Average weight', unit: 'kg'), vacc, note],
    _ when isFlock(species) => [const RecordType('eggs', 'Eggs collected', unit: 'eggs'),
        const RecordType('feed', 'Feed used', unit: 'kg', product: true), const RecordType('mortality', 'Mortality (deaths)', unit: 'birds'), vacc, dew, note],
    'Pig' => [heat, preg, RecordType('birth', 'Farrowing', unit: 'piglets born'), const RecordType('weaning', 'Piglets weaned'),
        const RecordType('iron_injection', 'Iron injection', product: true), dew, treat, weight, death, note],
    'Rabbit' => [preg, RecordType('birth', 'Kindling', unit: 'kits born'), const RecordType('weaning', 'Weaning'), dew, treat, weight, death, note],
    _ => [vacc, dew, const RecordType('washing', 'Washing'), treat, weight, death, note],
  };
}

String recordLabel(String type, String? species) {
  for (final t in recordTypesFor(species)) {
    if (t.key == type) return t.label;
  }
  return switch (type) {
    'milk' => 'Milk',
    'eggs' => 'Eggs collected',
    'iron_injection' => 'Iron injection',
    'heat' => tr('Seen on heat'),
    'dry_off' => tr('Dry off'),
    _ => type[0].toUpperCase() + type.substring(1),
  };
}

// ---------------------------------------------------------------- enterprises and production

/// Livestock enterprises (production records are kept per enterprise).
const enterprises = ['cattle', 'goats', 'sheep', 'poultry', 'pigs', 'rabbits', 'pets'];

String? enterpriseOf(String? species) => switch (species) {
      'Cattle' => 'cattle',
      'Goat' => 'goats',
      'Sheep' => 'sheep',
      _ when isFlock(species) => 'poultry',
      'Pig' => 'pigs',
      'Rabbit' => 'rabbits',
      'Dog' || 'Cat' => 'pets',
      _ => null,
    };

String enterpriseName(String e) => tr(switch (e) {
      'cattle' => 'Cattle',
      'goats' => 'Goats',
      'sheep' => 'Sheep',
      'poultry' => 'Poultry',
      'pigs' => 'Piggery',
      'rabbits' => 'Rabbits',
      'pets' => 'Pets',
      _ => e,
    });

/// A species that stands for the enterprise, for its icon and colour.
String enterpriseSpecies(String e) => switch (e) {
      'cattle' => 'Cattle',
      'goats' => 'Goat',
      'sheep' => 'Sheep',
      'poultry' => 'Layers',
      'pigs' => 'Pig',
      'rabbits' => 'Rabbit',
      _ => 'Dog',
    };

class ProductionItem {
  final String type; // animal_records.record_type
  final String label;
  final String unit;
  final bool total; // true: add up over the month (milk, eggs, feed); false: latest value (weight)
  const ProductionItem(this.type, this.label, this.unit, {this.total = true});
}

/// What is measured for each enterprise. Amounts only: no money.
List<ProductionItem> productionItems(String e) {
  const feed = ProductionItem('feed', 'Feed used', 'kg');
  const weight = ProductionItem('weight', 'Average weight', 'kg', total: false);
  return switch (e) {
    'cattle' || 'goats' => [const ProductionItem('milk', 'Milk', 'litres'), feed, weight],
    'poultry' => [const ProductionItem('eggs', 'Eggs collected', 'eggs'), feed, weight,
        const ProductionItem('mortality', 'Birds died', 'birds')],
    _ => [feed, weight],
  };
}

// ---------------------------------------------------------------- dialogs

Future<DateTime?> pickDate(BuildContext context, DateTime initial) => showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2015),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );

Future<bool> confirm(BuildContext context, String title, String message, {String ok = 'Yes'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ok)),
      ],
    ),
  );
  return r == true;
}

/// Simple form dialog. Returns field values by key, or null when cancelled.
Future<Map<String, String>?> formDialog(
  BuildContext context, {
  required String title,
  required List<({String key, String label, String initial, TextInputType type})> fields,
  String ok = 'Save',
}) async {
  final ctrls = {for (final f in fields) f.key: TextEditingController(text: f.initial)};
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final f in fields)
            TextField(
              controller: ctrls[f.key],
              keyboardType: f.type,
              decoration: InputDecoration(labelText: f.label),
            ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ok)),
      ],
    ),
  );
  final out = r == true ? {for (final e in ctrls.entries) e.key: e.value.text.trim()} : null;
  for (final c in ctrls.values) {
    c.dispose();
  }
  return out;
}

({String key, String label, String initial, TextInputType type}) field(String key, String label,
        {String initial = '', TextInputType type = TextInputType.text}) =>
    (key: key, label: label, initial: initial, type: type);

// ---------------------------------------------------------------- phone, maps, GPS, camera

Future<void> callPhone(BuildContext context, String? phone) async {
  if (phone == null || phone.trim().isEmpty) {
    showMsg(context, 'No phone number saved');
    return;
  }
  final ok = await launchUrl(Uri(scheme: 'tel', path: phone.replaceAll(' ', '')));
  if (!ok && context.mounted) showMsg(context, 'Could not open the phone app');
}

Future<void> openMap(BuildContext context, num lat, num lng) async {
  final ok = await launchUrl(
    Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng'),
    mode: LaunchMode.externalApplication,
  );
  if (!ok && context.mounted) showMsg(context, 'Could not open maps');
}

/// Current GPS position, or null with a reason shown to the user.
Future<Position?> currentPosition(BuildContext context) async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      if (context.mounted) showMsg(context, 'Turn on location (GPS) to send your position');
      return null;
    }
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
    if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
      if (context.mounted) showMsg(context, 'Location permission was not given');
      return null;
    }
    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
  } catch (_) {
    if (context.mounted) showMsg(context, 'Could not get your location');
    return null;
  }
}

/// Asks whether to use the camera or the gallery. Shows the enterprise icon and the animal's name.
Future<ImageSource?> pickPhotoSource(BuildContext context, {String? species, String? title}) =>
    showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (species != null || title != null)
            ListTile(
              leading: SpeciesIcon(species, size: 48),
              title: Text(title ?? species ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(tr('Photo')),
            ),
          if (species != null || title != null) const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.photo_camera),
            title: Text(tr('Take photo')),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library),
            title: Text(tr('Choose from gallery')),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
        ]),
      ),
    );

/// Takes or picks a photo and uploads it to '<farm id>/<folder>/<name>.jpg'. Returns the storage path.
Future<String?> takeAndUploadPhoto(BuildContext context, String farmId, String folder,
    {ImageSource source = ImageSource.camera, String? fileName}) async {
  try {
    final x = await ImagePicker().pickImage(source: source, imageQuality: 60, maxWidth: 1280);
    if (x == null) return null;
    final bytes = await x.readAsBytes();
    final path = '$farmId/$folder/${fileName ?? DateTime.now().millisecondsSinceEpoch}.jpg';
    await db.storage.from('farm-photos').uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true),
        );
    return path;
  } catch (e) {
    if (context.mounted) showMsg(context, errorText(e));
    return null;
  }
}

class StoragePhoto extends StatelessWidget {
  final String path;
  final double size; // width (and height when [height] is not given)
  final double? height;
  final String? species; // shows this enterprise's icon while loading or if the photo fails
  final String bucket;
  const StoragePhoto(this.path, {super.key, this.size = 56, this.height, this.species, this.bucket = 'farm-photos'});

  @override
  Widget build(BuildContext context) {
    final w = size, h = height ?? size;
    final placeholder = PhotoSpace(species, width: w, height: h, caption: false);
    return FutureBuilder<String>(
      future: db.storage.from(bucket).createSignedUrl(path, 3600),
      builder: (context, snap) => ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: w,
          height: h,
          child: snap.hasData
              ? Image.network(snap.data!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => placeholder)
              : placeholder,
        ),
      ),
    );
  }
}

/// The space where an animal's photo goes. Shows the enterprise icon (cow, goat, sheep, chicken,
/// pig, dog) until a photo is taken. With [onTap] it becomes the "add photo" button.
class PhotoSpace extends StatelessWidget {
  final String? species;
  final double width;
  final double height;
  final VoidCallback? onTap;
  final bool caption;
  const PhotoSpace(this.species,
      {super.key, this.width = double.infinity, this.height = 200, this.onTap, this.caption = true});

  @override
  Widget build(BuildContext context) {
    final iconSize = (height < width ? height : width) * (caption ? 0.5 : 0.62);
    final box = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.pastureSoft,
        borderRadius: BorderRadius.circular(caption ? 16 : 8),
        border: caption ? Border.all(color: AppColors.line) : null,
      ),
      alignment: Alignment.center,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SpeciesIcon(species, size: iconSize),
        if (caption) ...[
          const SizedBox(height: 10),
          Row(mainAxisSize: MainAxisSize.min, children: [
            if (onTap != null) const Icon(Icons.add_a_photo_outlined, size: 20, color: AppColors.pasture),
            if (onTap != null) const SizedBox(width: 8),
            Text(tr(onTap != null ? 'Add photo' : 'No photo yet'),
                style: TextStyle(
                    color: onTap != null ? AppColors.pasture : AppColors.inkSoft, fontWeight: FontWeight.w700)),
          ]),
        ],
      ]),
    );
    if (onTap == null) return box;
    return Semantics(
      button: true,
      label: tr('Add photo'),
      child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(16), child: box),
    );
  }
}

Future<void> copyText(BuildContext context, String text, String done) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) showMsg(context, done);
}

// ---------------------------------------------------------------- disease alerts

const alertColors = {
  'danger': Color(0xFFB3261E),
  'warning': Color(0xFFB26A00),
  'info': Color(0xFF386A20),
};

Widget alertCard(Json a, {Widget? trailing}) {
  final c = alertColors[a['severity']] ?? alertColors['warning']!;
  final where = [a['location'], a['district']].where((x) => x != null && '$x'.isNotEmpty).join(', ');
  return Card(
    color: c.withValues(alpha: 0.08),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: c.withValues(alpha: 0.5)),
    ),
    child: ListTile(
      leading: Icon(Icons.warning_amber_rounded, color: c),
      title: Text('${a['disease']}${a['species'] != null ? ' (${a['species']})' : ''} - $where',
          style: TextStyle(color: c, fontWeight: FontWeight.w600)),
      subtitle: Text([
        if (a['advice'] != null && '${a['advice']}'.isNotEmpty) a['advice'],
        'Posted ${fmtDate(a['created_at'] as String?)}',
      ].join('\n')),
      isThreeLine: a['advice'] != null && '${a['advice']}'.isNotEmpty,
      trailing: trailing,
    ),
  );
}

/// Admins and approved vets post a district disease alert.
Future<bool> postAlertDialog(BuildContext context) async {
  String severity = 'danger';
  String? species;
  final disease = TextEditingController();
  final district = TextEditingController();
  final location = TextEditingController();
  final advice = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) => AlertDialog(
        title: const Text('Post disease alert'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: disease, decoration: const InputDecoration(labelText: 'Disease (e.g. Anthrax, FMD)')),
            TextField(controller: district, decoration: const InputDecoration(labelText: 'District (e.g. Lyantonde)')),
            TextField(controller: location, decoration: const InputDecoration(labelText: 'Sub-county / village')),
            TextField(
              controller: advice,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Advice (e.g. Do not buy animals from here this week)'),
            ),
            DropdownButton<String?>(
              isExpanded: true,
              value: species,
              hint: const Text('Animals affected (optional)'),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('All animals')),
                for (final s in addableSpecies) DropdownMenuItem<String?>(value: s, child: SpeciesLabel(s)),
              ],
              onChanged: (v) => setD(() => species = v),
            ),
            const SizedBox(height: 8),
            DropdownButton<String>(
              isExpanded: true,
              value: severity,
              items: const [
                DropdownMenuItem(value: 'danger', child: Text('Danger')),
                DropdownMenuItem(value: 'warning', child: Text('Warning')),
                DropdownMenuItem(value: 'info', child: Text('Information')),
              ],
              onChanged: (v) => setD(() => severity = v!),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Post')),
        ],
      ),
    ),
  );
  var posted = false;
  if (ok == true && context.mounted) {
    if (disease.text.trim().isEmpty || district.text.trim().isEmpty) {
      showMsg(context, 'Disease and district are needed');
    } else {
      posted = await runAction(
        context,
        () async => await db.from('disease_alerts').insert({
          'disease': disease.text.trim(),
          'district': district.text.trim(),
          'location': location.text.trim(),
          'advice': advice.text.trim(),
          'severity': severity,
          'species': species,
        }),
        'Alert posted',
      );
    }
  }
  for (final c in [disease, district, location, advice]) {
    c.dispose();
  }
  return posted;
}

// Case query with the animal, farmer and vet attached.
const caseColumns = 'id, signs, status, created_at, vet_id, farmer_id, is_emergency, lat, lng, location_text, '
    'district, assigned_vet_id, assigned_at, assignment, '
    'symptoms, started, animals_affected, treatment_given, last_message_at, last_message_by, '
    'animal:animals(id, species, tag, breed, sex, birth_date, due_date, flock_size, photo_path), '
    'farmer:profiles!cases_farmer_id_fkey(full_name, phone, district), '
    'vet:profiles!cases_vet_id_fkey(full_name, phone, district), '
    'assigned:profiles!cases_assigned_vet_id_fkey(full_name, phone, district)';

// ---------------------------------------------------------------- districts and vet allocation

String? regionOf(String? district) => district == null ? null : ugandaDistricts[district];

/// Sorts vets: same district first, then vets covering the district, then the same region.
int vetDistance(Json vet, String? district) {
  if (district == null) return 3;
  if (vet['district'] == district) return 0;
  final covers = vet['service_districts'];
  if (covers is List && covers.contains(district)) return 1;
  final region = regionOf(district);
  if (region != null && regionOf(vet['district'] as String?) == region) return 2;
  return 3;
}

/// Searchable list of Uganda's districts. Returns the chosen district.
Future<String?> pickDistrict(BuildContext context, {String? current, String? title}) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _DistrictSheet(title: title ?? tr('Choose district'), current: current),
    );

/// Several districts (for vets: other districts they cover).
Future<List<String>?> pickDistricts(BuildContext context, List<String> current, {String? exclude}) =>
    showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _DistrictSheet(
          title: tr('Other districts I cover'), multi: true, selected: current.toSet(), exclude: exclude),
    );

class _DistrictSheet extends StatefulWidget {
  final String title;
  final String? current;
  final bool multi;
  final Set<String> selected;
  final String? exclude;
  const _DistrictSheet({required this.title, this.current, this.multi = false, this.selected = const <String>{}, this.exclude});

  @override
  State<_DistrictSheet> createState() => _DistrictSheetState();
}

class _DistrictSheetState extends State<_DistrictSheet> {
  String _q = '';
  late final Set<String> _picked = {...widget.selected};

  @override
  Widget build(BuildContext context) {
    final q = _q.trim().toLowerCase();
    final names = ugandaDistricts.keys
        .where((d) => d != widget.exclude && (q.isEmpty || d.toLowerCase().contains(q)))
        .toList();
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.85,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(children: [
              Expanded(child: Text(widget.title, style: Theme.of(context).textTheme.titleLarge)),
              if (widget.multi)
                FilledButton(onPressed: () => Navigator.pop(context, _picked.toList()..sort()), child: Text(tr('Done'))),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              autofocus: true,
              decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: tr('Type the district name')),
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: names.length,
              itemBuilder: (_, i) {
                final d = names[i];
                if (widget.multi) {
                  return CheckboxListTile(
                    value: _picked.contains(d),
                    title: Text(d),
                    subtitle: Text(tr(ugandaDistricts[d]!)),
                    onChanged: (v) => setState(() => v == true ? _picked.add(d) : _picked.remove(d)),
                  );
                }
                return ListTile(
                  title: Text(d),
                  subtitle: Text(tr(ugandaDistricts[d]!)),
                  trailing: d == widget.current ? const Icon(Icons.check, color: AppColors.pasture) : null,
                  onTap: () => Navigator.pop(context, d),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

/// A form field that opens the district list. Required unless [optional].
class DistrictField extends FormField<String> {
  DistrictField({super.key, String? initial, required ValueChanged<String?> onChanged, String? label, bool optional = false})
      : super(
          initialValue: ugandaDistricts.containsKey(initial) ? initial : null,
          validator: (v) => optional || (v != null && v.isNotEmpty) ? null : tr('Choose the district'),
          builder: (state) => InkWell(
            onTap: () async {
              final d = await pickDistrict(state.context, current: state.value, title: label);
              if (d != null) {
                state.didChange(d);
                onChanged(d);
              }
            },
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: label ?? tr('District'),
                border: const OutlineInputBorder(),
                errorText: state.errorText,
                suffixIcon: const Icon(Icons.arrow_drop_down),
              ),
              isEmpty: state.value == null,
              child: Text(state.value ?? ''),
            ),
          ),
        );
}

/// Where a farmer's case is: who it was sent to, who is handling it.
String caseStatusText(Json c) {
  final vet = c['vet'];
  final assigned = c['assigned'];
  if (c['status'] == 'resolved') return '${tr('Resolved by')} ${nameOf(vet, 'a vet')}';
  if (vet is Map) return '${tr('Being handled by')} ${nameOf(vet)}${vet['phone'] != null ? ' (${vet['phone']})' : ''}';
  if (assigned is Map) {
    return '${tr('Sent to')} ${nameOf(assigned)}${assigned['district'] != null ? ' (${assigned['district']})' : ''}'
        ' - ${tr('waiting for the vet to accept')}';
  }
  return tr('No vet in your district yet: sent to all vets');
}

// ---------------------------------------------------------------- case chat

/// True when someone else wrote in the case chat after this phone last opened it.
bool hasUnread(Json c) {
  final at = c['last_message_at'] as String?;
  if (at == null || c['last_message_by'] == myId) return false;
  final seen = Offline.prefs.getString('chat-read:${c['id']}');
  return seen == null || DateTime.parse(at).isAfter(DateTime.parse(seen));
}

void markChatRead(String caseId, String? lastAt) {
  if (lastAt != null) Offline.prefs.setString('chat-read:$caseId', lastAt);
}

/// Uploads a photo or voice note into the case's folder; returns the storage path.
Future<String> uploadCaseMedia(String caseId, Uint8List bytes, String ext, String contentType) async {
  final path = '$caseId/${DateTime.now().millisecondsSinceEpoch}.$ext';
  await db.storage.from('case-media').uploadBinary(path, bytes, fileOptions: FileOptions(contentType: contentType));
  return path;
}

/// Chat button with a dot when there are new messages.
class ChatButton extends StatelessWidget {
  final Json caseRow;
  final VoidCallback onPressed;
  const ChatButton(this.caseRow, {super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) => Badge(
        isLabelVisible: hasUnread(caseRow),
        backgroundColor: AppColors.emergency,
        smallSize: 10,
        child: FilledButton.tonalIcon(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.vetSoft,
            foregroundColor: AppColors.vetInk,
            minimumSize: const Size(64, 48),
          ),
          onPressed: onPressed,
          icon: const Icon(Icons.chat_bubble_outline, size: 18),
          label: Text(tr('Chat')),
        ),
      );
}

/// The farmer's report, for the vet: since when, how many, treatment given (the ticked signs are
/// already in the case's 'signs' text).
List<String> caseDetailLines(Json c) => [
      if (c['started'] != null) '${tr('Started')}: ${tr('${c['started']}')}',
      if (c['animals_affected'] != null) '${tr('Animals sick')}: ${c['animals_affected']}',
      if (c['treatment_given'] != null && '${c['treatment_given']}'.isNotEmpty)
        '${tr('Already given')}: ${c['treatment_given']}',
    ];
