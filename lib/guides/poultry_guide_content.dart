// Poultry knowledge for farmers and vets, summarised from the MAAIF Poultry Training Manual for
// Extension Workers in Uganda (2019). Numbers are as given in the manual.
import 'package:flutter/material.dart';

sealed class GuideBlock {
  const GuideBlock();
}

class GText extends GuideBlock {
  final String text;
  const GText(this.text);
}

class GHeading extends GuideBlock {
  final String text;
  const GHeading(this.text);
}

class GBullets extends GuideBlock {
  final List<String> items;
  const GBullets(this.items);
}

class GTable extends GuideBlock {
  final String? caption;
  final List<String> header;
  final List<List<String>> rows;
  const GTable(this.header, this.rows, {this.caption});
}

class GNote extends GuideBlock {
  final String text;
  const GNote(this.text);
}

/// A link to the vaccination calendar of one kind of poultry.
class GCalendar extends GuideBlock {
  final String species;
  const GCalendar(this.species);
}

/// A link to the goat/sheep breeding planner (pick a mating date, see every date that follows).
class GPlanner extends GuideBlock {
  final String species;
  const GPlanner(this.species);
}

class GuideSection {
  final String id;
  final String title;
  final String summary;
  final IconData icon;
  final List<GuideBlock> blocks;
  const GuideSection(this.id, this.title, this.summary, this.icon, this.blocks);
}

const poultryGuide = <GuideSection>[
  GuideSection('brooding', 'Brooding chicks', 'Heat, water and feed in the first weeks', Icons.thermostat, [
    GText('Chicks cannot keep themselves warm. Good brooding in the first 2-4 weeks decides how well the flock grows.'),
    GTable(['Week', 'At chick level', 'In the house'], [
      ['1', '33-35°C', '30-32°C'],
      ['2', '30-32°C', '27-29°C'],
      ['3', '27-29°C', '21-23°C'],
      ['4', '24-26°C', '21-23°C'],
    ], caption: 'Brooder temperature (MAAIF Table 8)'),
    GBullets([
      'Hang good thermometers just above the litter at key points.',
      'Too cold: chicks crowd under the heat, huddle and chirp loudly; droppings are watery and vents get pasted.',
      'Too hot: chicks lie stretched out, pant, drink a lot and move away from the heat.',
      'Right: chicks spread evenly, eating, drinking and resting. Check them 2 hours after they arrive.',
      'Feel the feet against your neck or cheek: cold feet mean the brooder was not warm enough.',
      'The morning after arrival, feel the crops: at least 95% should be soft and full. Hard crops mean the chicks did not find water; swollen crops mean water but not enough feed.',
      'Ventilate every 4 hours: open the upper curtains for about 10 minutes, then close them, day and night.',
    ]),
    GHeading('Water'),
    GBullets([
      'One font drinker for 50 chicks in the first week, with clean lukewarm water. Chick formula and glucose can be added as the maker advises.',
      'In the first days, add 3-4 drops of liquid paraffin or cooking oil to each font every 2 hours against constipation.',
      'Then move to regular drinkers: trough 2 cm per bird, bell drinker (35 cm) 10-13 per 100 birds, nipples 8-10 birds each.',
      'Hang bell drinkers with the base just above the litter; nipples at chick eye height.',
    ]),
    GTable(['Week', 'Broilers', 'Layers'], [
      ['1', '40-50 ml', '20-30 ml'],
      ['2', '60-80 ml', '40-50 ml'],
      ['3', '100-120 ml', '50-60 ml'],
    ], caption: 'Water per bird a day in the brooder (MAAIF Table 9)'),
    GHeading('Feed'),
    GBullets([
      'Use dust-free crumbs or mash. In week 1 also spread feed on paper or trays: cover 20% of the brooder floor, one tray per 100 chicks.',
      'Feeder space: 5 cm per bird to 14 days, 7.5 cm from 15 to 35 days, 10 cm after (15 cm for improved birds and parent stock).',
      'Keep the feeder lip level with the backs of the birds; raise feeders and drinkers as birds grow.',
    ]),
  ]),
  GuideSection('broilers', 'Commercial broilers', 'Meat birds ready in 5-6 weeks', Icons.set_meal_outlined, [
    GText('Broilers are reared for meat in the shortest time: brooding for 2 weeks, then ready for market at 5-6 weeks. On pellets they can be sold from 5 weeks.'),
    GBullets([
      'Space: after brooding 25 chicks per m²; at 5-6 weeks 10 birds per m².',
      'Feed: broiler starter (23% protein) for 4 weeks; or starter crumbs for 2 weeks then grower pellets for 2 weeks. Then broiler finisher (20% protein) to market.',
      'Fresh water all the time; clean drinkers every day.',
      'Litter 15 cm deep, turned every day so it does not cake or go mouldy. Avoid spilling water.',
      'Weigh 10% of the birds every week, taken from the four corners of the house, and compare the average with the targets below.',
      'Vaccinate against Newcastle, Gumboro and infectious bronchitis (see the calendar).',
      'Ascites (water belly) hits heavy, fast-growing broilers: ventilate well and give pellets in the amounts below, not without limit.',
    ]),
    GCalendar('Broilers'),
    GTable(['Week', 'Feed', 'Kg a day', 'Weight at end'], [
      ['1', 'Starter crumble', '2.3', '160 g'],
      ['2', 'Starter crumble', '5.4', '435 g'],
      ['3', 'Grower', '8.0', '760 g'],
      ['4', 'Grower', '12.7', '1,290 g'],
      ['5', 'Finisher', '13.5', '1,750 g'],
    ], caption: 'Pellets for 100 broilers (MAAIF Table 32): about 293 kg in total'),
    GTable(['Week', 'Feed', 'Kg a day', 'Weight at end'], [
      ['1', 'Starter', '2.0', '150 g'],
      ['2', 'Starter', '4.3', '375 g'],
      ['3', 'Starter', '8.1', '705 g'],
      ['4', 'Starter', '12.6', '1,140 g'],
      ['5', 'Finisher', '16.0', '1,600 g'],
      ['6', 'Finisher', '17.4', '2,000 g'],
    ], caption: 'Mash for 100 broilers (MAAIF Table 33): about 423 kg in total'),
    GTable(['Week', '1', '2', '3', '4', '5', '6'], [
      ['ml', '40-50', '60-80', '100-120', '140-160', '180-200', '210-230'],
    ], caption: 'Water per broiler a day (MAAIF Table 31)'),
  ]),
  GuideSection('layers', 'Commercial layers', 'Pullets to the end of lay at 80 weeks', Icons.egg_outlined, [
    GBullets([
      'Feed: chick and duck mash 0-10 weeks, grower mash 10-17 weeks, pre-layer (more calcium) weeks 17-19, then layer mash when 2% of hens are laying.',
      'Weigh 10% of the birds every week. By the end of week 18 they should weigh 1,450-1,500 g; if they are behind, add midnight feeding between 10 pm and midnight.',
      'Laying hens eat 125-135 g of feed and drink 300-350 ml of water a day.',
      'Birds should never walk more than 1.5 m to feed or water.',
      'Nests in the darker side of the house: one nest for 5 hens. A broody pen of 1 m x 1 m for 2,000 layers.',
      'Beak trimming around week 2 and again at week 11, never on a vaccination day.',
      'Vaccine note: if a killed vaccine is used at weeks 16-18, repeat Newcastle + IB after 6 months; with live Newcastle + IB vaccine repeat every 6 weeks.',
      'Keep a laying flock card: age, eggs a day, eggs a week, deaths, feed eaten and birds culled.',
    ]),
    GCalendar('Layers'),
    GTable(['Week', 'Feed g/day', 'Water ml/day', 'Weight g'], [
      ['1', '11', '20-30', '60'],
      ['2', '17', '40-50', '120'],
      ['4', '32', '60-70', '275'],
      ['6', '42', '80-100', '450'],
      ['8', '50', '120-130', '630'],
      ['10', '58', '150-160', '810'],
      ['12', '64', '165-170', '1,000'],
      ['14', '70', '175-180', '1,180'],
      ['16', '76', '190-195', '1,350'],
      ['18', '87', '205-210', '1,475'],
      ['20-80', '95+', '220-230', '1,565'],
    ], caption: 'Pullets and layers, per bird (MAAIF Table 26, selected weeks)'),
    GHeading('Light'),
    GBullets([
      'Weeks 1-2: 23 hours for 2-3 days, then 22 hours; then 19, 18, 17, 16 and 14 hours in weeks 3-7.',
      'Weeks 8-16: natural day length (12 hours).',
      'Week 17: 14 hours; week 18: 14.5 hours; then add half an hour a week to 16 hours by week 21.',
      'Never increase day length in weeks 8-14, never when birds weigh under 1,250 g, and never reduce it after lay starts.',
      'Without electricity, kerosene lamps can be used.',
    ]),
  ]),
  GuideSection('improved', 'Improved chicken', 'Kuroiler, Sasso, Rainbow Rooster', Icons.trending_up, [
    GText('Dual-purpose birds scavenge like local chicken but grow faster, are tastier and lay more eggs. They grow fastest in the first 6 weeks.'),
    GBullets([
      'Brood like commercial layers.',
      'Space: 9 birds per m² for meat, 18 per m² in "mother units" when grown for sale at 4-5 weeks, 3 per m² for laying.',
      'Meat: broiler starter to 25-28 days (about 1 kg per bird), then finisher: about 1.3 kg at 42-45 days.',
      'Eggs: layer chick diet for 28-30 days, then layer grower. Grower concentrate mixed with maize, broken rice or maize bran is cheaper.',
      'Vaccines as for commercial layers; for meat birds vaccination stops at 4 weeks.',
      'Wet litter, crowding, poor ventilation and too little feeder space start pecking. Beak trimming can be done from 15 days if pecking starts.',
    ]),
    GCalendar('Improved chicken'),
    GTable(['Week', 'Feed g/day', 'Weight g'], [
      ['1', '15', '134'], ['2', '29', '238'], ['3', '47', '393'], ['4', '78', '540'], ['5', '104', '1,200'],
      ['6', '122', '1,300'], ['7', '144', '1,850'], ['8', '150', '2,000'], ['9', '162', '2,400'], ['10', '178', '2,500'],
    ], caption: 'Improved birds for meat, per bird (MAAIF Table 34): broiler starter to week 4, then finisher'),
  ]),
  GuideSection('local', 'Local chicken', 'Free range and homestead flocks', Icons.cottage_outlined, [
    GBullets([
      'Night shelter of local materials, with litter (wood shavings, rice or coffee husks). Separate young and adult birds.',
      'Space: 5 adult birds per m², 10 growers per m². Crowding causes pecking.',
      'Newcastle vaccine in the first week, at 6 weeks, at 3 months, then twice a year for adults. Also vaccinate against fowl pox, Marek\'s and infectious bronchitis.',
      'Deworm every month from 2 months of age. Spray walls, floor and nests against mites and lice.',
      'Feed: chick mash to 2 months (about 2 kg per chick). From 2 to 5 months cockerels eat about 10 kg and pullets about 7 kg. Breeding birds: 100 g of layers mash a day, plus scavenging.',
      'Feeder space: 4 cm per chick, 6 cm per grower, 10 cm per adult.',
      'Chicks stay with the broody hen for 2 weeks. Separate the cockerels at 8-12 weeks: they reach market weight at 18-20 weeks. Pullets start laying at about 5 months.',
    ]),
    GCalendar('Local chicken'),
    GHeading('Extra feed you can grow'),
    GBullets([
      'Maggots: mix blood, offal and cow dung in a big pot one third full of water, open by day and closed at night. After 5-10 days pour in water: the maggots float and can be fed. Keep the pot away from people.',
      'Termites: fill a 10-litre pot with cow dung and straw, sprinkle with water and turn it upside down on sandy soil. Next morning it is full of termites.',
    ]),
    GHeading('Hatching many chicks on one day'),
    GText('Put one boiled, marked egg in each nest to keep hens laying there. Collect the other eggs daily, mark the date in pencil and keep them cool. When several hens go broody, give them the stored eggs on the same day: 10 hens can hatch about 150 chicks together. Do not set eggs that are too small, too big, too round or too pointed.'),
    GHeading('A good laying hen'),
    GBullets(['Healthy and lively.', 'Red comb (brighter when laying).', 'Clean, dry beak and nostrils.']),
  ]),
  GuideSection('turkeys', 'Turkeys', 'Brooding poults, feeds, breeding', Icons.forest_outlined, [
    GBullets([
      'Brood for 0-4 weeks at 6 poults per m², in a 2 m circle of litter with a guard at least 30 cm high. Have the brooder ready 2 days before poults arrive.',
      'Start at 35°C (95°F) and lower about 3°C (5°F) a week. Poults have poor feathers: some need heat for 6-8 weeks.',
      'Poults see poorly and are slow to eat and drink: dip each beak in shallow water, tap the feeder, add marbles, chopped greens or boiled egg. For 15 days give milk (100 ml per litre of water) and one boiled egg per 10 poults.',
      'Expect 6-10% deaths in the first 4 weeks even with good care.',
      'Litter 5 cm deep at first, then 7-10 cm; rake it often.',
      'Feeds: starter (28-30% protein) 0-8 weeks, grower 1 8-16 weeks, grower 2 16-20 weeks, finisher 20-24 weeks, then breeder ration.',
      'Common problems: gape worms, intestinal worms, mites and lice; blackhead, Newcastle, coccidiosis, mycoplasma, fowl cholera (vaccinate breeders) and aspergillosis. Vaccination and good biosecurity are a must.',
    ]),
    GCalendar('Turkey'),
    GTable(['Age', 'Space per 100 birds'], [
      ['0-5 weeks', '8 m²'], ['6-10 weeks', '12 m²'], ['11-15 weeks', '25 m²'], ['15 weeks to slaughter', '40 m²'], ['Breeders on pasture', '200 m²'],
    ], caption: 'Space for turkeys kept indoors (MAAIF Table 36)'),
    GTable(['', ''], [
      ['Start of lay', '24-28 weeks'], ['Eggs a year', '70-100'], ['Egg weight', 'about 85 g'], ['Incubation', '28 days'],
      ['Toms to hens', '1:5 (1:3 for large types)'], ['Poults per hen', '43-63'],
    ], caption: 'Breeding (MAAIF Table 38)'),
    GText('Give breeders nests 45 x 45 x 60 cm. Change toms about every 15 days and rarely keep them for mating after their first year.'),
  ]),
  GuideSection('ducks', 'Ducks', 'Meat and egg ducks', Icons.water, [
    GBullets([
      'Ducks are very tolerant of common poultry diseases, so do not keep them together with chickens or turkeys.',
      'Meat breeds: Muscovy, White Pekin, Aylesbury. Egg breeds: Khaki Campbell, Indian Runner.',
      'Brood for 2-3 weeks, best on raised wire floors (1 m x 2.1 m holds 100 ducklings), dry and warm. Start at 29-35°C and lower 3°C every 4-7 days; no heat needed after about 4 weeks.',
      'Give water all the time, in narrow containers deep enough for ducks to dip their whole head, or their eyes become scaly and they can go blind.',
      'Ducks prefer wet mash or pellets. Starter (22% protein) for 2 weeks, grower (16%) to market, layer feed (17% protein, 3% calcium) for breeders.',
      'About 3 kg of feed makes a dozen eggs, and 3.2 kg makes 1 kg of duck meat.',
      'Laying starts at about 6 months. One nest (30 x 30 x 35 cm) for every 3 ducks; one drake for 4-6 ducks, put together a month before you need fertile eggs.',
      'Eggs hatch in 28 days (Muscovy 35 days). Muscovy crossed with other ducks gives sterile young.',
      'Duck eggs keep about 10 days; chicken eggs about 3 weeks.',
      'Diseases: salmonella, coccidiosis, aspergillosis, botulism, E. coli, fowl cholera, duck pox, duck influenza, duck virus hepatitis and duck plague.',
    ]),
    GCalendar('Duck'),
  ]),
  GuideSection('guinea', 'Guinea fowl', 'Housing, feeding and raising keets', Icons.grass, [
    GBullets([
      'Keep them in a coop with 3-4 square feet (about 0.3 m²) per bird and a perch with about 30 cm per bird. Give a night shelter with light and two doors; clip wings so they do not fly away.',
      'They eat ticks, grasshoppers and small snakes. Penned birds: about 1 kg of chicken feed a day for every 6 guineas; a higher-protein feed raises egg production. They lay for about six months of the year.',
      'Throw some grain in the evening so they come home to roost.',
      'They hide nests in tall grass. Collect eggs in the afternoon and leave about half in the nest.',
      'Keets: keep them in a warm box with solid sides for 6-8 weeks (about 15 keets in a 40 x 70 cm box), on paper towels then wood shavings, not newspaper.',
      'Start keets at 35°C (95°F) and lower about 3°C (5°F) a week until it matches outside. Keep them out of rain and morning dew.',
      'Feed keets starter crumbs with 24-28% protein for 5 weeks, then 18-20% for 3 weeks. Shallow water with marbles so they do not drown.',
    ]),
    GCalendar('Guinea fowl'),
  ]),
  GuideSection('health', 'Signs of disease', 'Healthy and sick birds, common diseases', Icons.health_and_safety_outlined, [
    GHeading('A healthy bird'),
    GBullets([
      'Active, eats and drinks normally, normal droppings and sounds.',
      'Clear nostrils and shiny eyes without discharge or swelling.',
      'Wings close to the body, clean vent, feathers without big bare patches.',
      'Breathes with the beak closed (except in great heat).',
    ]),
    GHeading('Warning signs'),
    GBullets([
      'Dull, sleepy eyes, drooping wings, ruffled feathers.',
      'Not eating; diarrhoea (white, yellow, green or red).',
      'Coughing, strange sounds or movements, swollen head or feet.',
      'Weight loss, fewer eggs, odd shells, sudden deaths.',
    ]),
    GNote('Report sick birds to a vet early. Tell the vet: kind, breed and age of birds; housing, feed and water; growth or laying; vaccines and treatments already given; when signs started and how many birds are sick or dead.'),
    GHeading('Common diseases'),
    GTable(['Disease', 'Signs', 'What to do'], [
      ['Newcastle (all poultry)', 'Many deaths, twisted neck, paralysis, walking backwards, coughing, fewer eggs', 'Vaccinate healthy birds; no treatment; tell the authorities'],
      ['Gumboro (IBD)', 'Birds lie down, tremble, greenish diarrhoea, many deaths in 3 days', 'Vaccinate; disinfect; biosecurity; no treatment'],
      ['Infectious bronchitis', 'Coughing, sneezing, hard breathing; layers: fewer, rough or deformed eggs', 'Vaccinate; disinfection and biosecurity; no treatment'],
      ['Fowl pox', 'Wart-like scabs on head and feet, weakness, not eating', 'Vaccinate; disinfect; treat wounds; vet for secondary infection'],
      ['Fowl typhoid / pullorum', 'White diarrhoea in chicks; yellow-green diarrhoea and many deaths in adults; fewer eggs', 'Vaccinate; test and remove carriers; see a vet'],
      ['Fowl cholera', 'Blue comb, swollen wattles and face, sudden death, diarrhoea', 'Vaccinate; see a vet for treatment'],
      ['Coccidiosis', 'Bloody diarrhoea, weight loss, deaths', 'Coccidiostat in feed; dry litter; vaccinate chicks in the first 3 days; see a vet'],
      ['Infectious coryza', 'Smelly discharge from eyes and nose, swollen face, sneezing', 'Vaccinate; stock coryza-free birds; see a vet'],
      ['Avian influenza', 'Many deaths, swollen purple head, comb and wattles', 'No treatment; tell the authorities at once'],
      ['Marek\'s disease', 'Paralysis, weight loss, tumours', 'Vaccinate at day old in the hatchery; no treatment'],
      ['Worms', 'Weight loss, diarrhoea, poor growth, drooping wings', 'Deworm (every 2 months, monthly for local chicken)'],
      ['Lice, mites, fleas', 'Seen on feathers or around eyes, pale comb, fewer eggs', 'Dust or spray birds and house; dust bath'],
      ['Nutrient shortage', 'Poor growth, weak bones, paralysis; fewer eggs', 'Vitamins in water; minerals (e.g. dicalcium phosphate) in feed'],
    ], caption: 'From MAAIF Table 47. A vet confirms the disease.'),
  ]),
  GuideSection('biosecurity', 'Biosecurity', 'Keep disease out of the farm', Icons.shield_outlined, [
    GText('Biosecurity is the cheapest way to control disease: no vaccine programme works without it.'),
    GBullets([
      'Keep gates and doors closed and locked; no unauthorised visitors; keep a log of who comes in and from where.',
      'Anyone entering changes into farm clothes and gumboots and uses the foot dip before and after each house. Farm clothes never leave the farm.',
      'One person, one house where possible. Make sure visitors have not just come from another poultry farm.',
      'Disinfect vehicles at the gate (tyre dip or spray). Feed drivers stay in the cab while farm staff unload.',
      'Do not borrow equipment from other farms; clean and disinfect anything brought in.',
      'Rats spread Gumboro and salmonella and each eats 20-40 g of feed a day: block holes, clean up spilt feed, use baited traps outside the houses.',
      'Keep wild birds, dogs and cats away. Cover water tanks and close feed stores.',
      'Cut grass short for 20 m around the houses; keep wood shavings indoors.',
      'Raise one flock at a time (all in, all out); clean and disinfect the house between flocks.',
      'Burn dead birds in an incinerator.',
    ]),
  ]),
  GuideSection('vaccines', 'Giving vaccines safely', 'Buying, storing and mixing vaccines', Icons.vaccines_outlined, [
    GBullets([
      'Buy only from a pharmacy or drug shop registered with the National Drug Authority (NDA), with a qualified vet. Keep the receipt with the batch number and expiry date.',
      'Keep the cold chain: carry vaccines in an ice box or flask with ice, and store them at 2-8°C in a dark place.',
      'Do not vaccinate stressed birds (beak trimming, moving, great heat, sickness).',
      'Use clean, non-metal containers and water without chlorine or disinfectant: borehole, good rain or spring water. With tap water, add 25 g of skimmed milk powder to 20 litres and wait 30 minutes.',
      'Remove water for about 1.5 hours before vaccinating (feed can stay). Vaccinate in the cool morning, with as many drinkers as possible.',
      'Use mixed vaccine within 2 hours; the birds should drink it within 1 hour.',
      'Wear gloves; for spray vaccines also a mask and goggles. Wash and shower afterwards.',
      'Never pour leftover vaccine in the poultry house. Add hot water or a disinfectant and pour it in a toilet; put empty bottles in a pit latrine or an incinerator.',
    ]),
    GTable(['Age of birds', 'Water for 1,000 doses'], [
      ['1 week', '8 litres'], ['2 weeks', '15 litres'], ['3 weeks', '20 litres'], ['2 months and above', '40 litres'],
    ], caption: 'Vaccine in drinking water (MAAIF Table 50)'),
    GText('Spray vaccination: mix 1,000 doses in 300 ml of distilled or mineral water, using a sprayer kept only for vaccines.'),
    GHeading('Live or killed vaccine?'),
    GTable(['', 'Live', 'Killed'], [
      ['Whole flock at once', 'Yes', 'Harder'],
      ['Protection starts', 'Fast', 'Slower'],
      ['Protection lasts', 'Shorter', 'Longer, higher'],
      ['During lay', 'No', 'Yes'],
      ['Cost', 'Cheap', 'Expensive'],
    ], caption: 'MAAIF Table 49'),
    GNote('If birds get sick after vaccination, possible causes are poor storage, stress, antibodies from the mother, vaccinating too fast, sick birds, or mould toxins in feed. Talk to your vet.'),
  ]),
];
