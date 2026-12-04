// English / Luganda. tr('English text') returns the Luganda text when Luganda is chosen,
// or the English text when no translation exists yet.
// The Luganda below is a first draft: please have a fluent speaker check it.
import 'package:flutter/foundation.dart';

import 'offline.dart';

final lang = ValueNotifier<String>('en');

void loadLanguage() => lang.value = Offline.prefs.getString('lang') ?? 'en';

Future<void> setLanguage(String code) async {
  await Offline.prefs.setString('lang', code);
  lang.value = code;
}

String tr(String en) => lang.value == 'lg' ? (_lg[en] ?? en) : en;

const _lg = <String, String>{
  // start and login
  'For farmers, workers and vets': "Ku balimi, abakozi n'abasawo b'ebisolo",
  'Veterinarian': "Omusawo w'ebisolo",
  'My farm (owners and workers)': 'Faamu yange (bannannyini n\'abakozi)',
  'Log in': 'Yingira',
  'Log out': 'Fuluma',
  'Create account': 'Kola akawunti',
  'New here? Create an account': 'Oli mupya? Kola akawunti',
  'Already have an account? Log in': 'Olina akawunti? Yingira',
  'Full name': 'Amannya gombi',
  'Phone number (e.g. +256...)': "Ennamba y'essimu (e.g. +256...)",
  'District': 'Disitulikiti',
  'Email': 'Imeeyiro',
  'Password': "Ekigambo eky'ekyama",
  'Language': 'Olulimi',
  // greetings
  'Good morning': 'Wasuze otya',
  'Good afternoon': 'Osiibye otya',
  'Good evening': 'Osiibye otya',
  // tabs
  'Today': 'Leero',
  'Animals': 'Ebisolo',
  'Money': 'Ssente',
  'Alerts': 'Okulabula',
  'Farm': 'Faamu',
  // today
  'EMERGENCY - call a vet now': "KABENJE - kuba omusawo w'ebisolo kati",
  'All done for today': 'Byonna biwedde leero',
  'Coming up this week': 'Ebijja wiiki eno',
  'Task': 'Omulimu',
  'DONE': 'KIKOLEDDWA',
  'Done + take photo': 'Kikoleddwa + kuba ekifaananyi',
  'Skip / already done': 'Buuka / kyakolebwa dda',
  'Record': 'Wandiika',
  'cows to milk': "ente ez'okukama",
  'layers': 'enkoko ezibiika',
  "Today's milk": "Amata ga leero",
  "Today's eggs": 'Amagi ga leero',
  'Late by': 'Kikereye ennaku',
  'days': 'ennaku',
  'New task': 'Omulimu omupya',
  'What needs doing?': 'Kiki ekyetaaga okukolebwa?',
  'Saved': 'Kiterekeddwa',
  'Saved on this phone - will send when there is internet':
      "Kiterekeddwa ku ssimu - kijja kuweerezebwa nga waliwo intaneeti",
  'Offline - showing saved data': 'Tewali intaneeti - tulaga ebyaterekebwa',
  'changes waiting to send': 'ebikyusiddwa birindiridde okuweerezebwa',
  'Send now': 'Weereza kati',
  // animals
  'Add animal': 'Yongerako ekisolo',
  'Report sick': 'Loopa obulwadde',
  'Emergency': 'Kabenje',
  'Add a record': 'Wandiika ekikoleddwa',
  'Coming up': 'Ebijja',
  'History': 'Ebyafaayo',
  'Expected dates': 'Ennaku ezisuubirwa',
  'Reminders updated': 'Ebijjukizo bikyusiddwa',
  'Seen on heat': "Alabiddwa ng'ayagala ennume",
  'Dry off': 'Okumukaliza',
  'Save': 'Tereka',
  'Cancel': 'Sazaamu',
  'Delete': 'Sazaamu',
  'Change date': "Kyusa olunaku",
  'No animals yet. Tap + to add.': 'Tewali bisolo. Nyiga + okwongerako.',
  // money
  'Money in': 'Ssente eziyingidde',
  'Money out': 'Ssente ezifulumye',
  'Profit': 'Amagoba',
  'Loss': 'Okufiirwa',
  // alerts
  'No disease alerts in your district': 'Tewali kulabula kwa ndwadde mu disitulikiti yo',
  'My sick-animal reports': 'Lipooti zange ez\'ebisolo ebirwadde',
  'Waiting for a vet': "Kirindiridde omusawo w'ebisolo",
  // farm
  'Workers': 'Abakozi',
  'Vets who can see my records': "Abasawo b'ebisolo abalaba ebiwandiiko byange",
  'Share with a vet': "Gabana n'omusawo w'ebisolo",
  'Work done this week': 'Emirimu egikoleddwa wiiki eno',
};
