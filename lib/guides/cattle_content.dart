// Cattle knowledge for farmers and vets, summarised from:
//   MAAIF, Guidelines for Infection Prevention and Appropriate Antimicrobial Use in the Animal
//     Sector: Cattle (2021)                       - biosecurity, housing, calves, milking, medicines
//   MAAIF, Case Definitions for Priority Animal Diseases in Uganda (2024) - disease signs
//   Goopy & Gakige (eds.), Smallholder Dairy Farmer Training Manual, ILRI Manual 24 (2016)
//                                                 - feeding, water, breeding, calving, calves,
//                                                   vaccines, deworming, tick control, records
// The same calendar is in the database (schedule_templates, migration 20261212150000).
import 'package:flutter/material.dart';

import 'goat_sheep_content.dart' show BreedingEvent, LifeStage;
import 'poultry_guide_content.dart';

const cattleSources =
    'MAAIF Cattle IPC Guidelines (2021); MAAIF Case Definitions for Priority Animal Diseases (2024); '
    'ILRI Smallholder Dairy Farmer Training Manual (2016)';

/// Cattle breeding numbers (same as species_biology in the database; 283 days +/- 7, ILRI Manual 24).
class CattleBiology {
  static const gestation = 283;
  static const gestationMin = 276;
  static const gestationMax = 290;
  static const heatCycle = 21; // 18-24 days
  static const dryOff = 60; // days before calving
  static const steamUp = 28; // days before calving
  static const calvingPen = 14;
  static const pregnancyTest = 49; // 6-8 weeks after service
  static const weanDays = 90;
  static const rebreedDays = 60; // watch for heat; serve 50-75 days after calving
}

/// Everything that follows a service (natural or AI) on [served], in date order.
List<BreedingEvent> cattleBreedingPlan(DateTime served) {
  DateTime at(int days) => served.add(Duration(days: days));
  const due = CattleBiology.gestation;
  final events = [
    BreedingEvent(at(18), 'Pregnancy check: watch for heat',
        'Heat 18-24 days after service means she did not conceive: serve or AI her again.', Icons.visibility_outlined),
    BreedingEvent(at(CattleBiology.pregnancyTest), 'Pregnancy test (PD) by a vet',
        '6-8 weeks after service, if she has not come back on heat.', Icons.medical_services_outlined),
    BreedingEvent(at(due - CattleBiology.dryOff), 'Dry off: stop milking',
        'About 60 days before calving. Check the udder in the first 2-3 weeks of the dry period.', Icons.water_drop_outlined),
    BreedingEvent(at(due - CattleBiology.steamUp), 'Steam up: start concentrates',
        'About 4 weeks before calving: for the calf\'s last growth, colostrum and the coming milk.', Icons.grain),
    BreedingEvent(at(due - CattleBiology.calvingPen), 'Move to a clean calving pen',
        '1-2 weeks before calving: dry bedding, iodine for the navel. Watch her closely.', Icons.home_outlined),
    BreedingEvent(at(CattleBiology.gestationMin), 'Earliest normal calving', 'Calving can come 7 days before the due date.',
        Icons.event_outlined),
    BreedingEvent(at(due), 'Due to calve',
        'Dip the navel in iodine; colostrum in the first hour - at least 3 litres within 2 hours.',
        Icons.child_friendly_outlined,
        key: true),
    BreedingEvent(at(CattleBiology.gestationMax), 'Latest normal date', 'Past this date, ask a vet to examine her.',
        Icons.report_outlined),
    BreedingEvent(at(due + 30), 'Calf vaccines start (1 month)', 'FMD, lumpy skin, and ECF immunisation where your vet offers it.',
        Icons.vaccines_outlined),
    BreedingEvent(at(due + 50), 'Serve or AI again from now (50-75 days)',
        'A calf every year: she should be pregnant again about 90 days after calving. No heat by 60 days: call a vet.',
        Icons.favorite_border),
    BreedingEvent(at(due + 84), 'Wean dairy calf (about 12 weeks)', 'About 80 kg and eating about 1 kg of dry feed a day.',
        Icons.child_care_outlined,
        key: true),
  ];
  events.sort((a, c) => a.date.compareTo(c.date));
  return events;
}

/// Where a cow, heifer, calf or bull is in life, for the stage card on its page.
LifeStage cattleLifeStage(int ageDays, {String? sex}) {
  if (ageDays < 14) {
    return const LifeStage('Newborn calf (first 2 weeks)', [
      'Colostrum in the first hour: at least 3 litres within 2 hours, 4 litres within 6 hours.',
      'Iodine on the navel at birth; check it in the first week. Dry, clean, draught-free pen.',
      'Feed at least twice a day; clean water always. Calves under 2 weeks are the most at risk: watch for scours.',
    ]);
  }
  if (ageDays < 84) {
    return const LifeStage('Young calf (2-12 weeks)', [
      'Milk about 10% of body weight a day (4-5 litres) at body temperature, in clean buckets.',
      'Soft good hay or grass and calf starter from week 1-2 to build the rumen.',
      'Vaccines from 1 month (FMD, lumpy skin; ECF where offered). Deworm at 2 months.',
    ]);
  }
  if (ageDays < 180) {
    return LifeStage('Weaner (3-6 months)', [
      'Dairy calves wean at about 12 weeks: about 80 kg and eating about 1 kg of dry feed a day.',
      'Anthrax and black quarter vaccine from 3 months.',
      if (sex != 'male') 'Brucellosis (S19) vaccine for heifer calves at 3-8 months, by a vet.',
    ]);
  }
  final adultAt = sex == 'male' ? 365 : 450;
  if (ageDays < adultAt) {
    return LifeStage(sex == 'male' ? 'Young bull (6-12 months)' : 'Heifer (6-15 months)', [
      'Aim for 500-700 g growth a day; weigh with a heart-girth tape.',
      'Deworm every 3-4 months until 2 years; spray against ticks every 5-7 days.',
      if (sex == 'male') 'Keep young bulls away from heifers until they are wanted for breeding.'
      else 'Serve her on size, not age. Concentrate about 1% of body weight a day.',
    ]);
  }
  return LifeStage(sex == 'male' ? 'Breeding bull' : 'Adult cow', [
    'Spray or dip every 5-7 days; clean feet every 1-2 weeks; deworm before and after the rains.',
    'Vaccines: FMD every 6 months; lumpy skin, anthrax/black quarter and CBPP (where advised) yearly.',
    if (sex == 'male') 'Check his feet, legs and condition before the breeding season.'
    else 'Record heat and service dates: the app then predicts the pregnancy test, dry off, steaming up and calving.',
  ]);
}

/// Text for a pregnant cow (from her due date).
String cattlePregnancyStage(int daysToDue) {
  if (daysToDue < -7) return 'Past the due date by ${-daysToDue} days: ask a vet to examine her.';
  if (daysToDue <= 7) return 'Can calve any day now. Watch her closely in the calving pen.';
  if (daysToDue <= CattleBiology.calvingPen) return 'Last 2 weeks: clean calving pen, iodine and clean cloths ready.';
  if (daysToDue <= CattleBiology.steamUp) return 'Last 4 weeks: steaming up with concentrates; minerals and water.';
  if (daysToDue <= CattleBiology.dryOff) return 'Dry period: no milking. Good feed; check the udder for mastitis.';
  if (daysToDue <= CattleBiology.gestation - CattleBiology.pregnancyTest) {
    return 'Mid pregnancy: good feed, calm handling. Dry off 60 days before calving.';
  }
  return 'Early pregnancy: watch for heat at 18-24 days; vet pregnancy test at 6-8 weeks.';
}

const cattleGuide = <GuideSection>[
  GuideSection('breeds', 'Cattle in Uganda', 'Local, dairy and beef breeds and crosses', Icons.pets, [
    GText('Choose cattle for your purpose (milk, beef or both), your feed and your disease risks. Local breeds are hardy and '
        'resist ticks and heat; exotic dairy breeds give much more milk but need good feed, clean water, housing and strict '
        'tick control.'),
    GTable(['Breed', 'Kept for', 'Notes'], [
      ['Ankole (long-horned)', 'Milk, beef', 'South-west and west; hardy on grass; little milk without better feed'],
      ['East African Zebu (Nganda, Karamojong, Teso)', 'Beef, draught, milk', 'Small and hardy; resist heat and many tick-borne diseases'],
      ['Boran', 'Beef', 'Large zebu beef breed; good on range'],
      ['Friesian (Holstein)', 'Milk', 'Most milk of all breeds when well fed; needs zero-grazing or very good pasture, shade and strict tick control'],
      ['Jersey', 'Milk', 'Smaller; rich milk; copes with heat better than Friesian'],
      ['Crosses (e.g. Friesian x Ankole)', 'Milk', 'More milk than local cattle and hardier than pure exotics'],
    ]),
    GNote('Exotic and crossbred cattle catch East Coast fever easily: they need ticks controlled every week.'),
  ]),
  GuideSection('housing', 'Housing and manure', 'Space, cleaning, calf and calving pens', Icons.house_outlined, [
    GBullets([
      'About 3 m² of floor per animal; dry floor, good drainage, good air without strong draughts, shade and a waterproof roof.',
      'Remove dung from the house at least once a day.',
      'Separate pens for calves, sick animals (isolation) and calving. Clean and disinfect the calving pen between cows.',
      'Feed and water troughs high enough that cattle cannot dung in them; clean them often.',
      'Rats, flies and birds carry disease: store feed in closed containers and control pests.',
    ]),
    GHeading('Manure and slurry'),
    GBullets([
      'Store slurry at least 4 weeks before spreading; manure pits should hold at least 4 months of manure.',
      'Keep cattle off pasture for at least 60 days after manure is spread on it.',
      'Keep manure away from wells, streams and feed stores.',
    ]),
  ]),
  GuideSection('feeding', 'Feeding and water', 'Dry matter, protein, concentrates, water per day', Icons.grass, [
    GBullets([
      'A milking cow needs dry feed (dry matter) of at least 3% of her body weight a day: 18 kg for a 600 kg cow; '
          'about 4% for cows giving over 30 litres.',
      'Fodder varies a lot: banana stems are about 5% dry matter, hay about 90%. Wet feeds fill the cow without feeding her.',
      'Protein should be 15-18% of the ration for milking cows (legumes such as lablab, calliandra, desmodium; cakes).',
      'Each extra 1 kg of concentrate should give about 1.5-2 litres more milk. It only pays if 1.5 litres of milk is worth more than 1 kg of concentrate.',
      'Mineral lick or mineral mix every day; change feeds slowly over a week.',
    ]),
    GTable(['Animal', 'Water a day'], [
      ['Calf 1-4 months', '5-15 litres'],
      ['Heifer 5-24 months', '15-40 litres'],
      ['Dry cow', '35-50 litres'],
      ['Cow giving 14 litres of milk', '65-85 litres'],
      ['Cow giving 23 litres', '85-105 litres'],
      ['Cow giving 36 litres', '115-140 litres'],
    ], caption: 'Clean water always (ILRI Manual 24, Table 1.3.4)'),
  ]),
  GuideSection('breeding', 'Heat, service and AI', 'Heat signs, AM/PM rule, pregnancy dates', Icons.favorite_border, [
    GHeading('Signs of heat'),
    GBullets([
      'Standing heat: she stands still when other cattle mount her - the surest sign. It lasts 6-18 hours.',
      'Before and after: mounting others, restless, bellowing, swollen red vulva, clear stringy mucus, less milk.',
      'Heat comes back every 18-24 days (21 on average) if she is not pregnant.',
      'Watch 3 times a day for about 20 minutes each, early morning and evening included. Write down every heat.',
    ]),
    GHeading('When to serve or AI'),
    GBullets([
      'AM/PM rule: on heat in the morning - serve or AI that afternoon. On heat in the afternoon - the next morning.',
      'First service after calving: 50-75 days. Aim for a calf every year: pregnant again about 90 days after calving.',
      'No heat within about 60 days of calving: ask a vet to examine her.',
      'Heifers: serve on size, not age. Grow them at 500-700 g a day and weigh with a heart-girth tape.',
    ]),
    GHeading('Pregnancy'),
    GBullets([
      'About 283 days (280 +/- 7) from service to calving.',
      'Heat 18-24 days after service means she is not pregnant.',
      'Pregnancy test (PD) by a vet 6-8 weeks after service for cows that did not come back on heat.',
    ]),
    GPlanner('Cattle'),
  ]),
  GuideSection('calving', 'Dry period and calving', 'Dry off, steaming up, calving pen', Icons.child_friendly_outlined, [
    GTable(['When', 'What to do'], [
      ['60 days before', 'Dry off: stop milking. Check the udder in the first 2-3 weeks of the dry period.'],
      ['4 weeks before', 'Steam up: start concentrates; minerals; clean water.'],
      ['1-2 weeks before', 'Move her to a clean, dry calving pen with bedding.'],
      ['Last 2-3 weeks', 'Check the udder again for heat, swelling or clots (mastitis).'],
      ['Calving', 'Iodine on the calf\'s navel; colostrum in the first hour.'],
    ]),
    GBullets([
      'Calving can come 7 days either side of the due date.',
      'Call a vet if she strains for a long time with no calf, if the calf is coming the wrong way, or if the afterbirth has not come out by the next day. Never pull the afterbirth.',
      'Late-term abortion, retained afterbirth and weak calves can be brucellosis, which spreads to people: wear gloves, bury the aborted calf and afterbirth, call the vet.',
    ]),
  ]),
  GuideSection('calves', 'Calf rearing and weaning', 'Colostrum, milk feeding, scours, weaning', Icons.child_care_outlined, [
    GHeading('Colostrum - the first hours'),
    GBullets([
      'First feed in the first hour: at least 3 litres within 2 hours, and 4 litres within 6 hours.',
      'The calf takes in less and less protection from 6 hours, and none after 24-36 hours.',
      'Use colostrum only from cows in your own herd (bought colostrum can bring disease).',
      'Dip the navel in iodine at birth; check it in the first week for swelling (navel ill).',
    ]),
    GHeading('If there is no colostrum (ILRI recipe)'),
    GText('3 litres of cow\'s milk, 1.5 litres of water, 5 beaten eggs, 25 ml cod liver oil and 75 g glucose (dextrose). '
        'Real colostrum is always better.'),
    GHeading('Milk feeding'),
    GBullets([
      'Milk at about 10% of body weight a day - 4-5 litres - at body temperature (38°C), the same amount and warmth every day.',
      'At least 2 feeds a day for the first 28 days; clean water always.',
      'Soft, good hay mixed with legumes, and calf starter, from week 1-2 to build the rumen.',
      'Wash buckets after every feed. Calves under 2 weeks are the most at risk.',
    ]),
    GHeading('Scours (diarrhoea)'),
    GText('Keep giving milk. Between milk feeds give a home-made drink: 5 tablespoons of sugar (or honey) and 1 tablespoon of salt in 2 litres of clean water, '
        '500 ml four times a day. Call your vet if there is blood, the calf stops drinking or cannot stand.'),
    GHeading('Weaning'),
    GBullets([
      'Dairy calves: usually at 12 weeks (from 6-8 weeks at the earliest), when about twice the birth weight (about 80 kg), eating about 1 kg of dry feed a day, and healthy.',
      'Cut the milk from twice a day to once a day, then to every other day.',
      'Do not castrate, dehorn or move calves at the same time as weaning: one stress at a time.',
    ]),
    GTable(['Age', 'What to do'], [
      ['Birth', 'Iodine on the navel; colostrum in the first hour'],
      ['Day 1-28', 'Milk at least twice a day; water always'],
      ['Week 1-2', 'Hay or soft grass and calf starter'],
      ['1 month', 'FMD and lumpy skin vaccines; ECF immunisation where offered'],
      ['2 months', 'FMD booster; first deworming'],
      ['3 months', 'Wean dairy calves; anthrax and black quarter vaccine'],
      ['3-8 months', 'Brucellosis S19 vaccine for heifer calves (by a vet)'],
    ], caption: 'The calf\'s first months'),
  ]),
  GuideSection('milking', 'Milking and mastitis', 'Clean milking, CMT test, treated milk', Icons.water_drop_outlined, [
    GHeading('Every milking'),
    GBullets([
      'Wash and dry your hands. Clean the udder with one towel per cow.',
      'Strip the first milk from each quarter into a cup and look for clots, blood or watery milk.',
      'Let the milk come down (about 7 minutes after cleaning), then milk the front teats first, then the back.',
      'Dip the teats after milking and keep her standing for an hour (feed her) so the teats close before she lies down.',
      'Milk cows with mastitis last. Wash milking cans and buckets every day; service a milking machine at least once a year.',
    ]),
    GHeading('Mastitis'),
    GBullets([
      'Clinical mastitis: hot, swollen, painful quarter; clots, pus or blood in the milk; less milk.',
      'Hidden (subclinical) mastitis shows no signs: test each quarter with the California Mastitis Test (CMT) - the app reminds you every month.',
      'Treat only with what your vet prescribes, finish the course, and keep the milk out of sale for the whole withdrawal time on the label.',
      'Check the udder in the first 2-3 weeks of the dry period and in the last 2-3 weeks before calving.',
    ]),
  ]),
  GuideSection('health', 'Health checks', 'Healthy and sick signs, isolation', Icons.monitor_heart_outlined, [
    GText('Look at every animal every morning: eating, chewing the cud, dung, breathing, walking, milk.'),
    GTable(['Healthy', 'Sick'], [
      ['Eats well and chews the cud', 'Stops eating and chewing the cud'],
      ['Bright eyes, wet nose', 'Dull, tears, discharge from eyes or nose'],
      ['Shiny coat', 'Rough coat, losing condition'],
      ['Walks normally with the herd', 'Lame, stands apart, arched back'],
      ['Normal dung and urine', 'Diarrhoea, blood, dark red or brown urine'],
      ['Normal milk', 'Sudden drop in milk'],
      ['Body temperature about 38.5°C', 'Fever (over 39.5°C)'],
    ]),
    GBullets([
      'Feel the lymph nodes in front of the shoulder: swollen nodes with fever suggest East Coast fever.',
      'Look at the gums and inside of the eyelids: pale or yellow means blood loss, worms or a tick-borne disease.',
      'Isolate a sick animal at once and report it in the app: your vet gets the details and can chat with you.',
    ]),
  ]),
  GuideSection('diseases', 'Common diseases', 'Signs and prevention (MAAIF case definitions)', Icons.coronavirus_outlined, [
    GNote('A guide only: a vet confirms the disease and the treatment. Report quickly when several animals fall sick or die suddenly. '
        'Diseases marked (people) spread to humans.'),
    GHeading('Spread between cattle (report to the district vet)'),
    GTable(['Disease', 'Main signs', 'Prevention and control'], [
      ['Foot and mouth disease (FMD)', 'Fever, blisters on mouth, tongue, teats and feet; drooling; lameness; milk drop',
        'Vaccinate every 6 months or in campaigns; no movement in or out during outbreaks; report'],
      ['Lumpy skin disease', 'Firm lumps all over the skin, swollen lymph nodes, fever, milk drop, swollen joints',
        'Yearly vaccine; control biting flies and mosquitoes; isolate; report'],
      ['CBPP (contagious bovine pleuropneumonia)', 'Fever over 40°C, fast difficult breathing, dry cough, arched back, stands apart',
        'Vaccinate in CBPP areas; quarantine new cattle; report'],
      ['Anthrax (people)', 'Sudden death, high fever, trembling, blood from nose, mouth and anus',
        'Yearly vaccine; never open, skin or eat the carcass; bury deep or burn; report at once'],
      ['Black quarter', 'Lameness, fever, crackling swelling in heavy muscles; well-grown calves under 1 year',
        'Yearly vaccine from 3 months'],
      ['Brucellosis (people)', 'Abortion late in pregnancy, retained afterbirth, weak calves, less milk; swollen testicles in bulls',
        'S19 vaccine for heifer calves; test new stock; gloves at calving and abortions; boil milk'],
      ['Bovine tuberculosis (people)', 'Long-lasting cough, weight loss, fever that comes and goes, big lymph nodes',
        'Test and remove reactors; boil milk; inspected meat'],
      ['Rabies (people)', 'Drooling, aggression or dullness, bellowing, paralysis, death',
        'Vaccinate dogs; do not put your hand in the mouth; report; a bitten person goes to hospital at once'],
      ['Rift Valley fever (people)', 'Fever, bloody diarrhoea, many abortions, deaths of young calves',
        'Mosquito control; vaccinate in outbreak areas; gloves for abortions; report'],
    ]),
    GHeading('Spread by ticks and flies'),
    GTable(['Disease', 'Main signs', 'Prevention and control'], [
      ['East Coast fever (ECF)', 'High fever, big lymph nodes in front of the shoulder and below the ear, tears, cloudy eyes, nasal discharge, stops eating, fast breathing',
        'Spray or dip every 5-7 days (twice a week for exotic cattle); ITM immunisation; treat early'],
      ['Anaplasmosis (gall sickness)', 'High fever, constipation, pale or yellow gums, rough coat, weakness',
        'Tick control; treat early'],
      ['Babesiosis (redwater)', 'Dark red or brown urine, high fever, pale gums',
        'Tick control; treat early'],
      ['Heartwater', 'Fever, walking in circles, high stepping, difficult breathing, sudden death',
        'Control bont ticks (Amblyomma); treat early'],
      ['Trypanosomiasis (nagana)', 'Fever on and off, swollen lymph nodes, anaemia, abortion, less milk, losing condition',
        'Tsetse traps and pour-ons in tsetse areas; treatment by a vet'],
    ]),
    GHeading('Farm diseases'),
    GTable(['Disease', 'Main signs', 'Prevention and control'], [
      ['Mastitis', 'Hot, painful udder; clots, pus or blood in milk; less milk', 'Clean milking; CMT test monthly; treat early; withdrawal time'],
      ['Foot rot', 'Lameness, pus and foul smell between the claws, swelling', 'Footbath every 1-2 weeks; dry floors and paths'],
      ['Pink eye', 'Squinting, tears, cloudy or red eye, ulcer on the eye', 'Fly control; isolate; treat early'],
      ['Calf scours, coccidiosis, salmonellosis', 'Diarrhoea (may be bloody or foul-smelling), weakness, dehydration',
        'Colostrum; clean pens and buckets; rehydrate; call the vet'],
      ['Worms', 'Weight loss, pale gums, rough coat, diarrhoea, pot belly in calves', 'Deworm calves every 3-4 months; before and after the rains'],
      ['Mange', 'Hair loss, thick itchy crusty skin, rubbing', 'Spray; treat the whole herd'],
      ['Johne\'s disease', 'Long-lasting foul diarrhoea that does not respond to treatment, weight loss', 'Buy from clean herds; colostrum from own herd; cull'],
      ['Lantana or senecio poisoning', 'Red, peeling skin on white parts (muzzle, teats) after sun; jaundice', 'Clear these plants from pasture; shade'],
      ['Wooden tongue / lumpy jaw', 'Hard swollen tongue, drooling food; or hard jaw swelling with pus', 'Vet treatment; avoid thorny, coarse feed'],
      ['Leptospirosis (people)', 'Fever, bloody urine, jaundice, abortion, weak calves', 'Rat control; clean water; gloves'],
    ]),
  ]),
  GuideSection('ticks', 'Ticks and tick control', 'Spraying, dipping and acaricide resistance', Icons.bug_report_outlined, [
    GText('Ticks spread East Coast fever, anaplasmosis, redwater and heartwater, the biggest killers of cattle in Uganda, '
        'especially of exotic and crossbred cattle.'),
    GBullets([
      'Plunge dip every 5-7 days. Exotic cattle in ECF areas: twice a week. Where blue ticks are the only problem, every 3 weeks can be enough - ask your vet.',
      'Spray before 9 am, when it is cool. Mix the acaricide exactly as the label says: too weak breeds resistant ticks.',
      'Wet the whole animal: inside the ears, the tail brush, under the tail, the udder or scrotum, between the legs.',
      'Spray or dip animals before moving them, and new cattle before they join the herd.',
      'Many farms in south-western Uganda now have ticks that resist acaricides. If ticks survive good spraying, ask your vet for a resistance test and change to a different acaricide group - do not just mix stronger.',
      'Wear gloves, boots and a mask when mixing; keep dip wash away from water sources.',
    ]),
  ]),
  GuideSection('calendar', 'Vaccination and health calendar', 'Calf plan, every year, each pregnancy', Icons.calendar_month, [
    GCalendar('Cattle'),
    GTable(['When', 'What'], [
      ['Every 5-7 days', 'Spray or dip against ticks'],
      ['Every 1-2 weeks', 'Clean feet; footbath'],
      ['Every month', 'CMT mastitis test for cows in milk'],
      ['Every 3-4 months', 'Deworm young stock up to 2 years; adults before and after the rains'],
      ['Every 6 months', 'FMD vaccine (or as the district vet directs)'],
      ['Once a year', 'Lumpy skin; anthrax and black quarter; CBPP where advised'],
      ['Once in a lifetime', 'ECF immunisation (ITM) from 1 month; brucellosis S19 for heifers at 3-8 months'],
    ], caption: 'Health calendar (ILRI Manual 24, ch. 6)'),
    GNote('MAAIF asks every farm to agree its vaccine programme with its vet. Ages and intervals here follow ILRI Manual 24; '
        'follow your district vet, government campaigns and the vaccine maker\'s instructions for your area.'),
  ]),
  GuideSection('biosecurity', 'Biosecurity and medicines', 'Quarantine, safe drug use, dead animals', Icons.shield_outlined, [
    GHeading('Keep disease out'),
    GBullets([
      'Keep new cattle apart for at least one month, in a building or paddock away from your herd. Spray them before they join.',
      'Buy from healthy herds with a health certificate and movement permit where needed.',
      'Separate sick animals at once. Work with calves and healthy animals first, sick ones last.',
      'Visitors and dealers: boots or footbath, hand washing; no outside vehicles near the cattle.',
      'Do not share needles, syringes or tools with other farms without cleaning them.',
    ]),
    GHeading('Using medicines safely'),
    GBullets([
      'Use antibiotics only when a vet prescribes them, at the dose on the label, for the whole course. Never use them to make cattle grow.',
      'Keep milk and meat from treated animals out of sale for the full withdrawal time on the label.',
      'Store medicines as the label says (vaccines and many drugs in a fridge at 2-8°C); throw away expired drugs safely.',
      'Record every treatment: animal, drug, dose, batch, date and withdrawal time. Keep records for at least 5 years.',
    ]),
    GHeading('Dead animals'),
    GBullets([
      'Do not open, skin or eat an animal that died suddenly (anthrax). Call the vet.',
      'Burn or bury quickly, with at least 4 feet (1.2 m) of soil over the carcass.',
    ]),
  ]),
  GuideSection('records', 'Records', 'What to write down for each animal', Icons.assignment_outlined, [
    GBullets([
      'For each animal: tag, birth date, mother and father (or AI bull), heats, services, calvings.',
      'Vaccinations (name and batch), treatments (drug and amount), and withdrawal times.',
      'Daily milk per cow and the feed used. In this app: Production tab for milk and feed; the animal\'s page for everything else.',
    ]),
    GTable(['Measure', 'Target'], [
      ['Calving interval', 'About 1 year (12-13 months)'],
      ['Days to first service after calving', '50-75 days'],
      ['Pregnant again after calving', 'About 90 days'],
      ['Heifer growth', '500-700 g a day'],
      ['Weaning (dairy)', 'About 12 weeks, about 80 kg'],
    ]),
  ]),
];
