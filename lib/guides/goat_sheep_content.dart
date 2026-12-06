// Goat and sheep knowledge for farmers and vets, summarised from Ugandan goat manuals:
//   Kabirizi J., Goat Production Manual (April 2023)
//   NAADS, Goats (2015)
//   Katali Benda, Goat Rearing for Wealth and Improved Livelihoods
//   Review of goat diseases (bacterial, fungal, parasitic, viral, metabolic)
// with kid vaccine ages checked against the ICAR-IVRI vaccination schedule (2025) and the
// Fieldvet Africa goat vaccination chart. The manuals are written for goats; sheep follow the
// same care, with the differences listed in the "Sheep" section.
import 'package:flutter/material.dart';

import 'poultry_guide_content.dart';

const goatSources = 'Kabirizi Goat Production Manual (2023); NAADS Goats (2015); Katali Benda goat manual';

/// Breeding numbers used by the planner (same as species_biology in the database).
class SmallRuminant {
  final String species;
  final String young; // kid / lamb
  final String mother; // doe / ewe
  final String male; // buck / ram
  final String birthing; // kidding / lambing
  final int gestation; // days, mating to birth
  final int gestationMin;
  final int gestationMax;
  final int heatCycle; // days between heats
  final int weanDays;
  final int rebreedDays; // after birth, watch for heat
  const SmallRuminant(this.species, this.young, this.mother, this.male, this.birthing, this.gestation,
      this.gestationMin, this.gestationMax, this.heatCycle, this.weanDays, this.rebreedDays);
}

const goatBiology = SmallRuminant('Goat', 'kid', 'doe', 'buck', 'kidding', 150, 144, 152, 21, 90, 60);
const sheepBiology = SmallRuminant('Sheep', 'lamb', 'ewe', 'ram', 'lambing', 147, 144, 150, 17, 90, 60);

SmallRuminant smallRuminant(String? species) => species == 'Sheep' ? sheepBiology : goatBiology;

bool isSmallRuminant(String? species) => species == 'Goat' || species == 'Sheep';

/// One predicted date in a pregnancy or after a birth.
class BreedingEvent {
  final DateTime date;
  final String title;
  final String detail;
  final IconData icon;
  final bool key; // the main dates (due date, weaning)
  const BreedingEvent(this.date, this.title, this.detail, this.icon, {this.key = false});
}

/// Everything that follows a mating on [mated], in date order.
List<BreedingEvent> breedingPlan(SmallRuminant b, DateTime mated) {
  DateTime at(int days) => mated.add(Duration(days: days));
  final due = b.gestation;
  final y = b.young;
  final events = [
    BreedingEvent(at(-14), 'Flushing started?',
        'Better feeding from 2 weeks before mating raises twinning; keep it up for 2 weeks after.', Icons.grass),
    BreedingEvent(at(b.heatCycle - 3), 'Pregnancy check: watch for heat',
        'Heat signs ${b.heatCycle - 3}-${b.heatCycle} days after mating mean she did not conceive. Mate her again.',
        Icons.visibility_outlined),
    BreedingEvent(at(14), 'Stop flushing', 'Keep feeding well: early losses are fewer.', Icons.grass),
    BreedingEvent(at(due - 56), 'Stop milking (if milked)', 'Dry her off 6-8 weeks before ${b.birthing}.', Icons.water_drop_outlined),
    BreedingEvent(at(due - 42), 'Steam up: extra feed',
        'The last 6 weeks: most of the $y\'s growth happens now. Legumes, concentrates, minerals.', Icons.grain),
    BreedingEvent(at(due - 21), 'Clostridial booster for the ${b.mother}',
        'About 3 weeks before ${b.birthing}: protects the ${y}s through colostrum. Vitamin E + selenium where white muscle disease occurs.',
        Icons.vaccines_outlined),
    BreedingEvent(at(b.gestationMin), 'Earliest ${b.birthing}',
        'Pen clean and dry, bedding, iodine, clean cloths. Twins often come a few days early.', Icons.home_outlined),
    BreedingEvent(at(due), 'Due to ${b.birthing == 'kidding' ? 'kid' : 'lamb'}',
        'Get help if no $y 3 hours after labour starts. Dip the navel in iodine; colostrum within 30 minutes.',
        Icons.child_friendly_outlined,
        key: true),
    BreedingEvent(at(b.gestationMax), 'Latest normal date', 'Past this date, ask a vet to examine her.', Icons.report_outlined),
    BreedingEvent(at(due + 42), 'First clostridial dose for the ${y}s', 'Booster 4 weeks later.', Icons.vaccines_outlined),
    BreedingEvent(at(due + b.rebreedDays - 14), 'Flush before the next mating', 'Better feed from now.', Icons.grass),
    BreedingEvent(at(due + b.rebreedDays), 'Watch for heat - ready to mate again',
        'Mate when she is in good condition.', Icons.favorite_border),
    BreedingEvent(at(due + b.weanDays), 'Wean the ${y}s (3-4 months)',
        'Deworm the mother and the ${y}s at weaning.', Icons.child_care_outlined,
        key: true),
  ];
  events.sort((a, c) => a.date.compareTo(c.date));
  return events;
}

/// Where a goat or sheep is in life, for the stage card on its page.
class LifeStage {
  final String name;
  final List<String> tips;
  const LifeStage(this.name, this.tips);
}

LifeStage lifeStage(SmallRuminant b, int ageDays, {String? sex}) {
  final y = b.young;
  if (ageDays < 14) {
    return LifeStage('Newborn $y (first 2 weeks)', [
      'Colostrum within 30 minutes of birth; iodine on the navel, again after 12 hours.',
      'Keep with the mother; suckling at least every 4-6 hours. Warm, dry, draught-free pen.',
      if (b.species == 'Goat') 'Disbud in the first 2 weeks if you dehorn.',
    ]);
  }
  if (ageDays < 56) {
    return LifeStage('Young $y (2-8 weeks)', [
      'Fed at least 3 times a day. Leafy fodder and a little creep feed from week 2; clean water always.',
      if (sex != 'female') 'Castrate males not kept for breeding by 3 weeks.',
      'Clostridial vaccine at 6 weeks. Watch for diarrhoea (coccidiosis is common at 5-8 weeks).',
    ]);
  }
  if (ageDays < 120) {
    return LifeStage('Growing $y (2-4 months)', [
      'Deworm before joining the flock (8-10 weeks). Clostridial booster at 10 weeks.',
      'Wean at 3-4 months. Keep weaners on good feed for 5 more weeks.',
      'From 3 months keep young females away from the males.',
    ]);
  }
  final adultAt = sex == 'male' ? 365 : 300;
  if (ageDays < adultAt) {
    return LifeStage('Young stock (4-${sex == 'male' ? 12 : 10} months)', [
      'PPR vaccine from 4 months, then with the adults.',
      'Aim for steady growth (150-160 g a day in improved breeds).',
      if (sex == 'male') 'A ${b.male} starts serving from 1 year.' else 'First mating from 10 months, when well grown (never before 8 months).',
    ]);
  }
  return LifeStage(sex == 'male' ? 'Breeding ${b.male}' : 'Adult ${b.mother}', [
    'Deworm every 3 months; spray or dip every 1-2 weeks; check hooves.',
    'Vaccines: clostridial twice a year; PPR, pasteurellosis and FMD yearly${b.species == 'Goat' ? '; CCPP every 3 years' : ''}.',
    if (sex == 'male') 'Feed him well for 8 weeks before mating. Replace before he mates his own daughters.'
    else 'Record heat and mating dates: the app then predicts ${b.birthing}, steaming up and weaning.',
  ]);
}

/// Text for a pregnant female (from her due date).
String pregnancyStage(SmallRuminant b, int daysToDue) {
  if (daysToDue < 0) return 'Past the due date by ${-daysToDue} days: ask a vet to examine her.';
  if (daysToDue <= b.gestation - b.gestationMin) return 'Can ${b.birthing == 'kidding' ? 'kid' : 'lamb'} any day now. Watch her closely.';
  if (daysToDue <= 21) return 'Last 3 weeks: clostridial booster, clean pen, keep her calm.';
  if (daysToDue <= 42) return 'Last 6 weeks: steam up with extra feed; stop milking.';
  if (daysToDue <= b.gestation - 30) return 'Mid pregnancy: good feed, no rough handling, away from fighting animals.';
  return 'Early pregnancy: keep feeding well. No heat at ${b.heatCycle - 3}-${b.heatCycle} days is a good sign.';
}

const goatSheepGuide = <GuideSection>[
  GuideSection('breeds', 'Breeds in Uganda', 'Local, meat and dairy breeds and crossing', Icons.pets, [
    GText('Choose a breed for your purpose (meat, milk or both) and for your area. Local breeds are hardy; exotic breeds grow faster and give more milk but need better feeding and care.'),
    GTable(['Breed', 'Kept for', 'Adult weight', 'Notes'], [
      ['Mubende', 'Meat, skin', 'Bucks 25-35 kg, does 22-28 kg', 'Largest local breed; central Uganda; glossy black or black-and-white; many twins'],
      ['Kigezi', 'Meat', '25-30 kg', 'South-west and Ankole; long black or black-grey hair'],
      ['Small East African', 'Meat, skin', '25-30 kg', 'Slow growing but hardy; resists heartwater, worms and mange; first kidding about 18 months'],
      ['Karamoja', 'Meat', '-', 'Short white hair; suits dry areas (Kotido, Moroto, Abim, Nakasongola)'],
      ['Boer', 'Meat', 'Bucks 90-160 kg, does 55-90 kg', 'Good mothers; about 1.9 kids per kidding; weaners 25-30 kg'],
      ['Savanna', 'Meat', 'Does 50-100 kg, bucks 90 kg+', 'White, low-input meat goat; takes heat, sun and rain well'],
      ['Saanen', 'Milk', 'Does 63-77 kg, bucks 80-100 kg', 'Over 3 litres a day if well fed; needs shade and cool areas'],
      ['Toggenburg', 'Milk', 'Does 40-55 kg, bucks 60-65 kg', '2-3 litres a day, long lactations'],
      ['Anglo-Nubian', 'Milk and meat', 'Does 50 kg+, bucks 70 kg+', 'Rich milk (4-5% fat); the dairy breed that copes best with heat'],
      ['Alpine', 'Milk', 'Does 60 kg, bucks 65 kg', 'Hardy; twins common'],
    ], caption: 'Common goat breeds (Kabirizi 2023)'),
    GHeading('Crossing local with exotic'),
    GBullets([
      'Exotic x local gives 50% kids. 50% crossed back to the exotic gives 75%; crossed to a local gives 25%.',
      'Crossbreds resist disease better than pure exotic goats.',
      'Do not breed from stunted or unthrifty animals; keep females from good parents.',
    ]),
  ]),
  GuideSection('housing', 'Housing', 'Space, floor, air and the kid pen', Icons.house_outlined, [
    GText('A house protects goats from rain, cold, heat, thieves and predators.'),
    GBullets([
      'Well ventilated and lit, but no strong wind blowing through at the level of the animals.',
      'Dry floor at all times (raised slatted floor or clean bedding), waterproof roof, good drainage, easy to clean.',
      'An exercise yard: about 2 x 5 m for bucks, 1.5 x 4 m for does.',
      'Kid pen: dry, warm, draught-free, slatted floor. A kid box keeps young kids warm at night.',
      'Build with materials that are practical and available locally.',
    ]),
    GTable(['Animal', 'Floor space'], [
      ['Kid', '0.5 m²'],
      ['Doe (not pregnant)', '1.5 m²'],
      ['Pregnant doe', '1.9 m²'],
      ['Buck', '2.8 m²'],
    ], caption: 'Space per animal (Katali Benda)'),
    GText('Dip or spray area: build the dip tank away from the house and water sources, with a soak-away for the used dip wash. A crush about 1.2 m high makes handling safe.'),
  ]),
  GuideSection('feeding', 'Feeding', 'Browse, supplements and strategic feeding', Icons.grass, [
    GText('Goats browse many more plants than cattle or sheep. Most of their feed should come from forage; supplements fill the gaps.'),
    GHeading('Who needs extra feed'),
    GBullets([
      'All goats in the dry season or when pasture is short.',
      'Sick animals.',
      'Pregnant females in the last 6 weeks.',
      'Mothers in the first 4 weeks after giving birth.',
      'Kids before weaning and for 5 weeks after.',
      'Goats being prepared for market.',
    ]),
    GHeading('Good supplements'),
    GBullets([
      'Protein: lablab, leucaena, calliandra, gliricidia (fresh or as hay); sunflower, cotton seed and soya cake.',
      'Energy: maize, rice or wheat bran; goat pellets.',
      'Others: sweet potato vines, banana peels.',
      'Mineral licks and clean water always. Minerals made for sheep do not have enough copper for goats.',
    ]),
    GHeading('Strategic feeding'),
    GBullets([
      'Creep feeding: extra feed for kids before weaning, so they grow faster and the mother is relieved.',
      'Flushing: better feed from 2 weeks before mating raises ovulation; keep it 2 weeks after mating to reduce early losses.',
      'Steaming up: extra feed at the end of pregnancy for kid growth, colostrum and milk.',
      'Buck: sperm takes over 56 days to form, so feed the buck well for 8 weeks before mating.',
    ]),
    GNote('A female underfed in pregnancy gives kids that never reach their full size, however well they are fed later.'),
  ]),
  GuideSection('breeding', 'Breeding and mating', 'Heat signs, mating, pregnancy dates', Icons.favorite_border, [
    GHeading('Signs of heat'),
    GBullets([
      'Restless and bleating; wags her tail fast, sideways and up.',
      'Swollen, reddish vulva with mucus: clear at first, white towards the end of heat.',
      'Urinates often, mounts others and stands to be mounted, stays close to the male.',
      'Heat comes back every 18-21 days (19-24 in some does) if she is not pregnant.',
    ]),
    GHeading('Mating'),
    GBullets([
      'Females: first mating at 8-10 months or older, with 2 hard teeth and good size. Mated earlier, she stops growing and gives weak kids.',
      'Let a female on heat run with the male for 2-3 days from the first signs.',
      'Bucks: from 1 year. About 10 does a month at 1 year, 25 at 2 years, 40 from 3 years. In mass mating one buck to 35-40 does; at most 50 with single mating.',
      'Keep bucks confined and shaded in the day; bring does on heat to them. Give breeding bucks extra feed, water and vet checks.',
      'Plan a mating period of about 45 days, in the rainy season when feed is plenty.',
      'Replace a buck before he mates his own daughters; cull at 7-8 years. Castrate or sell males not needed.',
    ]),
    GHeading('Pregnancy'),
    GBullets([
      'Pregnancy lasts about 5 months: 144-152 days (150 on average).',
      'A pregnant doe does not come on heat again. Heat 18-21 days after mating means she did not conceive.',
      'Keep her away from playful young males and fighting animals, and from does that have aborted.',
      'Feed her well; extra feed in the last 6 weeks. Stop milking 6-8 weeks before kidding.',
      'Clip long hair around the udder and tail before kidding.',
    ]),
    GPlanner('Goat'),
  ]),
  GuideSection('kidding', 'Kidding and newborns', 'Signs of birth, helping, first hours', Icons.child_friendly_outlined, [
    GHeading('Signs she is about to give birth'),
    GBullets([
      'Udder large, firm and tender; fluid comes from the teats when pressed.',
      'The muscles around the hips and tail soften and sink.',
      'Restless, lies down and gets up, may separate from the flock; mucus from the vulva.',
      'Be ready from day 145. Twins often come a few days early.',
    ]),
    GHeading('Helping'),
    GBullets([
      'Most does kid without help. Get help if no kid has come 3 hours after labour starts.',
      'Never pull out a retained afterbirth: call a vet if it does not come out.',
    ]),
    GHeading('The first hours'),
    GBullets([
      'Dip the navel in tincture of iodine (or dilute disinfectant) and repeat after 12 hours.',
      'Colostrum within 30 minutes, at least within 2 hours. After 12-48 hours it no longer protects.',
      'Help weak kids to suckle by guiding the mouth to the teat; check the teats are not blocked.',
      'If the mother has no milk, use another doe as a foster mother, or bottle-feed cow milk.',
      'When many does kid together, make sure every kid gets enough milk: hungry kids die of low blood sugar.',
    ]),
  ]),
  GuideSection('kids', 'Rearing kids and weaning', 'Milk, creep feed, weaning, castration', Icons.child_care_outlined, [
    GHeading('Three ways to rear kids'),
    GBullets([
      'Leave the kid with the mother all the time.',
      'Separate at night only; the kid goes with the mother in the day.',
      'Separate completely and feed milk by bucket or bottle: best for dairy farms, but needs very good hygiene or kids die and grow slowly.',
      'Mark does that reject their kids and find foster mothers.',
    ]),
    GTable(['Age', 'What to do'], [
      ['Day 0-14', 'With the mother; suckling at least every 4-6 hours; kid box at night. Disbud if you dehorn.'],
      ['Week 2-8', 'Fed at least 3 times a day. Leafy fodder from week 2 to build the rumen; concentrate from week 1-2 (no urea or cottonseed). Castrate by 3 weeks.'],
      ['Week 6 and 10', 'Clostridial vaccine and booster.'],
      ['Week 8-10', 'Deworm, then the kids join the flock.'],
      ['Month 1-6', 'Coccidiostat course (7 days) as your vet advises.'],
      ['Month 3-4', 'Wean. Separate young females from males.'],
      ['Month 4', 'PPR vaccine.'],
    ], caption: 'The kid\'s first months'),
    GHeading('Milk feeding (bucket or bottle)'),
    GBullets([
      'Milk at about 10% of body weight a day; from week 2 about 0.2 litre 4 times a day.',
      'Dairy kids can be weaned at about 6 weeks if they weigh at least 7 kg (improved breeds) and have drunk at least 25 litres of milk.',
      'From 2.5 months halve the milk, then wean 2-4 weeks later.',
    ]),
    GHeading('Growth and care'),
    GBullets([
      'Aim for 150-160 g gain a day (about 0.25 kg concentrate a day) so females can conceive at about 7 months in intensive systems.',
      'Most kid deaths happen in the first 3-4 months: weak kids not helped to suckle, poor milk from a thin mother, dirty pens and water.',
      'Wean male kids earlier than females to prevent inbreeding.',
      'Castrate males not kept for breeding within the first 3 weeks (rubber ring or burdizzo, clean tools).',
    ]),
  ]),
  GuideSection('health', 'Health checks', 'Healthy and sick signs, normal temperature', Icons.monitor_heart_outlined, [
    GText('Look at the whole flock every morning.'),
    GTable(['Healthy goat', 'Sick goat'], [
      ['Good appetite', 'Eats little or nothing'],
      ['Chews the cud when resting', 'Stops chewing the cud'],
      ['Shiny coat', 'Rough, standing hair'],
      ['Walks normally', 'Dull, lame or weak'],
      ['Pellet droppings', 'Soft or watery droppings'],
      ['Normal milk', 'Milk drops; loses condition'],
    ]),
    GTable(['', 'Kids', 'Yearlings', 'Adults'], [
      ['Temperature', 'up to 39.0°C', '-', 'about 38.5°C'],
      ['Heart beats a minute', '110-120', '80-120', '70-80'],
      ['Breaths a minute', '12-20', '12-15', '9-12'],
    ], caption: 'Normal signs at rest (Kabirizi 2023)'),
    GBullets([
      'Gums and inside the eyelids should be pink. Pale means worms or blood loss.',
      'Isolate a sick animal and give it special care; let it rejoin only when it eats normally and signs have gone.',
      'Report a sick animal in the app: your vet gets the details and can chat with you.',
    ]),
  ]),
  GuideSection('diseases', 'Common diseases', 'Signs and prevention of the main diseases', Icons.coronavirus_outlined, [
    GNote('A guide only: a vet confirms the disease and the treatment. Report fast when many animals fall sick or die.'),
    GTable(['Disease', 'Main signs', 'Prevention and control'], [
      ['PPR (goat plague)', 'Fever, discharge from eyes and nose, mouth sores, diarrhoea, pneumonia; many deaths', 'Vaccinate yearly; quarantine new animals; report to the district vet'],
      ['CCPP', 'Fever, cough, fast painful breathing, many deaths in goats', 'Vaccinate every 3 years; quarantine new goats'],
      ['Pneumonia (pasteurellosis)', 'Cough, nasal discharge, fast breathing, fever', 'Yearly vaccine; dry, airy, draught-free house; avoid crowding'],
      ['Enterotoxaemia (clostridial)', 'Sudden death, often of the best-fed kids; diarrhoea, convulsions', 'Clostridial vaccine twice a year; change feed slowly'],
      ['Anthrax', 'Sudden death, blood from body openings, carcass does not stiffen', 'Yearly vaccine in outbreak areas; never open or eat the carcass; report'],
      ['Brucellosis', 'Abortion in late pregnancy, retained afterbirth; spreads to people', 'Vaccinate where advised; test new stock; handle abortions with gloves; boil milk'],
      ['FMD', 'Blisters in mouth and feet, lameness, drooling', 'Vaccinate as the district vet directs; movement control'],
      ['Orf (sore mouth)', 'Scabs on lips and mouth; kids cannot suckle', 'Isolate; use live vaccine with care; gloves - it spreads to people'],
      ['Heartwater', 'Fever, nervous signs, paddling, sudden death', 'Tick control by dipping or spraying'],
      ['Coccidiosis', 'Pasty or bloody diarrhoea in kids at 5-8 weeks, weight loss', 'Clean dry pens; coccidiostat course for kids 1-6 months'],
      ['Worms', 'Weight loss, pale gums, bottle jaw, diarrhoea', 'Deworm every 3 months and 3 weeks after the rains start; rotate pasture; faecal tests'],
      ['Liver fluke', 'Weight loss, bottle jaw, anaemia', 'Keep away from swamps; treat every 6 weeks in the wet season where common'],
      ['Ticks, mange, lice', 'Itching, hair loss, wounds, weakness', 'Dip or spray every 1-2 weeks; check dip strength'],
      ['Foot rot', 'Lameness, grazing on knees, smelly hooves', 'Trim hooves; copper sulphate or formalin footbath; dry floors'],
      ['Mastitis', 'Hot, swollen, painful udder; clots in milk', 'Clean milking; good bedding; treat early'],
      ['Bloat', 'Swollen left side, pain, difficult breathing', 'Avoid wet young legumes on an empty stomach; change feed slowly'],
      ['Pregnancy toxaemia', 'Late-pregnant doe dull, stops eating, trembles, goes down', 'Do not let pregnant does get too fat or too thin; extra energy in the last 6 weeks'],
      ['Milk fever', 'Weakness and going down around kidding', 'Enough calcium through pregnancy'],
      ['Abscesses (CLA)', 'Swollen lymph glands that burst with thick pus', 'Isolate; clean tools for castration, tagging and vaccinating'],
      ['White muscle disease', 'Stiff, weak kids that cannot stand', 'Vitamin E + selenium to does 3-4 weeks before kidding and kids at 1-2 days, where it occurs'],
      ['CAE', 'Swollen joints, hard udder, weak hind legs in kids', 'No vaccine: test and separate; feed kids heat-treated milk'],
    ]),
  ]),
  GuideSection('calendar', 'Vaccination and health calendar', 'Kid vaccines, yearly routines, pregnancy', Icons.calendar_month, [
    GCalendar('Goat'),
    GCalendar('Sheep'),
    GTable(['When', 'What'], [
      ['Twice a year', 'Clostridial vaccine (enterotoxaemia, tetanus)'],
      ['Once a year', 'PPR; pasteurellosis (pneumonia); FMD'],
      ['Every 3 years', 'CCPP (goats)'],
      ['Before mating', 'Brucella vaccine for does and bucks, where your vet advises'],
      ['Every 3 months', 'Deworm (use faecal tests to choose the dewormer)'],
      ['Age 1-6 months', 'Coccidiostat course of 7 days'],
      ['Every 1-2 weeks', 'Dip or spray against ticks (weekly when many)'],
      ['When needed', 'Trim hooves; copper sulphate or formalin footbath'],
    ], caption: 'Annual health calendar (Katali Benda, NAADS 2015)'),
    GTable(['Age', 'Vaccine'], [
      ['6 weeks', 'Clostridial, first dose'],
      ['10 weeks', 'Clostridial booster'],
      ['4 months', 'PPR'],
      ['3 weeks before kidding', 'Clostridial booster for the doe (protects the kids)'],
    ], caption: 'Young stock and pregnant females'),
    GNote('Vaccine ages for kids differ between sources: the Fieldvet chart starts clostridial at 4-6 weeks; the ICAR-IVRI schedule (India) starts most vaccines at 3-4 months, or in the first week if the mother was not vaccinated. Follow your district vet and the vaccine maker for your area.'),
  ]),
  GuideSection('biosecurity', 'Biosecurity', 'Keep disease out of the farm', Icons.shield_outlined, [
    GBullets([
      'Good fences keep your animals in and stray stock and wild animals out.',
      'Empty, clean and disinfect pens at least once a year. Clean feed and water troughs often; disinfect borrowed equipment.',
      'Keep the area around pens clear and the grass short, feed in closed containers, drain standing water, control rats.',
      'Buy healthy animals from farms with good health care, with a health certificate if possible. Avoid buying at markets.',
      'Keep new, sick or injured animals in a separate quarantine area for 3 weeks.',
      'Work with the youngest animals first; wash hands before and after; keep separate boots and clothes for the goat house.',
      'Remove manure regularly, with tools not used for feed or bedding.',
      'Call your vet when animals fall sick, die or produce less for no clear reason. Dispose of dead animals quickly.',
      'Discourage unannounced visitors; keep a visitor book, give them boots, and have them accompanied.',
    ]),
  ]),
  GuideSection('records', 'Records and identification', 'Tags, head counts and what to record', Icons.assignment_outlined, [
    GBullets([
      'Identify every animal: ear tags (two in case one tears out), ear tattoo or ear notches.',
      'Count the flock every morning and evening; ask for the skin as evidence of a reported death.',
      'Record matings, kiddings, kids born and weaned, weaning weights, treatments, vaccinations and sales. In this app: open the animal and add a record.',
      'Use records to choose replacement breeding stock from the best performers and their parents.',
    ]),
    GTable(['Measure', 'What it tells you'], [
      ['Age at first mating', 'Are young females well grown?'],
      ['Kidding interval', 'How often each doe gives birth'],
      ['Kids born per kidding', 'Twinning: breed and feeding'],
      ['Kids weaned per doe mated', 'The flock\'s real output'],
      ['Deaths before weaning', 'Kid care, colostrum, hygiene'],
      ['Weaning weight', 'Mothering and creep feeding'],
    ]),
  ]),
  GuideSection('sheep', 'Sheep', 'What is different for sheep', Icons.cloud_outlined, [
    GText('Sheep are cared for much like goats: the same housing, deworming, tick control, biosecurity and records. The differences:'),
    GBullets([
      'Pregnancy is about 147 days (5 months); heat comes about every 17 days.',
      'Sheep graze grass close to the ground rather than browsing, so worms build up faster on short pasture: rotate paddocks.',
      'Lambs get the same calendar as kids: colostrum and iodine at birth, clostridial at 6 and 10 weeks, deworm at 8 weeks, PPR at 4 months.',
      'Where lamb dysentery occurs, the vet may vaccinate ewes before lambing or lambs in the first week.',
      'CCPP is a goat disease: sheep do not need its vaccine.',
    ]),
    GPlanner('Sheep'),
    GNote('The manuals used here are written for goats. Ask your vet about breeds and local disease risks for sheep.'),
  ]),
];
