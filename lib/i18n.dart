// English / Luganda / Runyankore. tr('English text') returns the chosen language's text,
// or the English text when no translation exists yet.
// The Luganda and Runyankore below are first drafts: please have fluent speakers check them.
// Words left out on purpose (e.g. 'Seen on heat', 'Dry off' in Runyankore) show in English
// until a fluent speaker adds them.
import 'package:flutter/foundation.dart';

import 'offline.dart';

final lang = ValueNotifier<String>('en');

void loadLanguage() => lang.value = Offline.prefs.getString('lang') ?? 'en';

Future<void> setLanguage(String code) async {
  await Offline.prefs.setString('lang', code);
  lang.value = code;
}

String tr(String en) => switch (lang.value) {
      'lg' => _lg[en] ?? en,
      'nyn' => _nyn[en] ?? en,
      _ => en,
    };

const _lg = <String, String>{
  // start and login
  'For farmers and vets': "Ku balimi n'abasawo b'ebisolo",
  'Veterinarian': "Omusawo w'ebisolo",
  'My farm': 'Faamu yange',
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
  'day': 'olunaku',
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
  // records + photos
  'Records': 'Ebiwandiiko',
  'Farm records': 'Ebiwandiiko bya faamu',
  'Disease alerts': "Okulabula ku ndwadde",
  'Animals now': 'Ebisolo ebiriwo',
  'Births': 'Okuzaala',
  'Death records': "Ebiwandiiko by'okufa",
  'Report sick animal': 'Loopa ekisolo ekirwadde',
  'Disease signs to watch for': "Obubonero bw'endwadde",
  'Add photo': 'Teekako ekifaananyi',
  'Change photo': 'Kyusa ekifaananyi',
  'Take photo': 'Kuba ekifaananyi',
  'Choose from gallery': 'Londa mu bifaananyi',
};

const _nyn = <String, String>{
  // start and login
  'For farmers and vets': "Ahabw'aborozi n'abashaho b'ebitungwa",
  'Veterinarian': "Omushaho w'ebitungwa",
  'My farm': 'Faamu yangye',
  'Log in': 'Taahamu',
  'Log out': 'Shohoka',
  'Create account': 'Kora akawunti',
  'New here? Create an account': 'Ori musya? Kora akawunti',
  'Already have an account? Log in': 'Oine akawunti? Taahamu',
  'Full name': 'Amaziina gaawe goona',
  'Phone number (e.g. +256...)': "Namba y'esimu (e.g. +256...)",
  'District': 'Disitirikiti',
  'Email': 'Imeelo',
  'Password': "Ekigambo ky'ebanga",
  'Language': 'Orurimi',
  // greetings
  'Good morning': 'Oraire ota',
  'Good afternoon': 'Osiibire ota',
  'Good evening': 'Osiibire ota',
  // tabs
  'Today': 'Erizooba',
  'Animals': 'Ebitungwa',
  'Money': 'Sente',
  'Alerts': 'Okuraburwa',
  'Farm': 'Faamu',
  // today
  'EMERGENCY - call a vet now': "AKABI - teera esimu omushaho w'ebitungwa hati",
  'All done for today': 'Byona byahwa erizooba',
  'Coming up this week': 'Ebirikwija wiiki egi',
  'Task': 'Omurimo',
  'DONE': 'KYAKORWA',
  'Done + take photo': 'Kyakorwa + kwata ekishushani',
  'Skip / already done': 'Rekyera / kikakorwa',
  'Record': 'Handiika',
  'cows to milk': "ente z'okukama",
  'layers': "enkoko z'amagi",
  "Today's milk": "Amate g'erizooba",
  "Today's eggs": "Amagi g'erizooba",
  'Late by': 'Kyakyerereirwe',
  'days': 'ebiro',
  'day': 'eizooba',
  'New task': 'Omurimo omuhyaka',
  'What needs doing?': 'Niki ekirikwetengyesa kukorwa?',
  'Saved': 'Kyabiikwa',
  'Saved on this phone - will send when there is internet':
      "Kyabiikwa omu simu - nikiija kwohererezibwa obu haraabe hariho intaneeti",
  'Offline - showing saved data': 'Tihariho intaneeti - nituyoreka ebyabiikirwe',
  'changes waiting to send': 'ebihindukire nibirindiire kwohererezibwa',
  'Send now': 'Ohereza hati',
  // animals
  'Add animal': 'Yongyeraho ekitungwa',
  'Report sick': 'Ranga endwara',
  'Emergency': 'Akabi',
  'Add a record': 'Handiika ekyakozirwe',
  'Coming up': 'Ebirikwija',
  'History': 'Ebyabaireho',
  'Expected dates': 'Ebiro ebirikutegyerezibwa',
  'Reminders updated': 'Ebyokwijukya byahindurwa',
  'Save': 'Biika',
  'Cancel': 'Reka',
  'Delete': 'Gyamu',
  'Change date': 'Hindura ebiro',
  'No animals yet. Tap + to add.': 'Tihariho bitungwa. Nyiga + kwongyeraho.',
  // money
  'Money in': 'Sente ezaataahire',
  'Money out': 'Sente ezaashohwire',
  'Profit': 'Amagoba',
  'Loss': 'Okufeerwa',
  // alerts
  'No disease alerts in your district': "Tihariho kuraburwa kw'endwara omu disitirikiti yaawe",
  'My sick-animal reports': "Amaranga gangye g'ebitungwa ebirwaire",
  'Waiting for a vet': "Nikirindiire omushaho w'ebitungwa",
  // farm
  'Workers': 'Abakozi',
  'Vets who can see my records': 'Abashaho abarikureeba ebihandiiko byangye',
  'Share with a vet': "Gabana n'omushaho w'ebitungwa",
  'Work done this week': 'Emirimu eyakozirwe wiiki egi',
  // records + photos
  'Records': 'Ebihandiiko',
  'Farm records': 'Ebihandiiko bya faamu',
  'Disease alerts': "Okuraburwa kw'endwara",
  'Animals now': 'Ebitungwa ebiriho',
  'Births': 'Okuzaara',
  'Death records': "Ebihandiiko by'okufa",
  'Report sick animal': 'Ranga ekitungwa ekirwaire',
  'Disease signs to watch for': "Obumanyiso bw'endwara",
  'Add photo': 'Teeraho ekishushani',
  'Change photo': 'Hindura ekishushani',
  'Take photo': 'Kwata ekishushani',
  'Choose from gallery': 'Torana omu bishushani',
};
