// Numbers from the MAAIF Poultry Training Manual for Extension Workers in Uganda (2019).
// Used for the "This week" card on poultry flocks and in the poultry guide.

const maaifSource = 'MAAIF Poultry Training Manual for Extension Workers in Uganda (2019)';

/// Poultry kinds the app keeps as flocks.
const poultrySpecies = ['Broilers', 'Layers', 'Local chicken', 'Improved chicken', 'Turkey', 'Duck', 'Guinea fowl', 'Poultry'];

/// Table 8: brooder temperature by week (°C at chick level, °C in the house).
const brooderTemp = {1: ('33-35', '30-32'), 2: ('30-32', '27-29'), 3: ('27-29', '21-23'), 4: ('24-26', '21-23')};

/// Table 31 (broilers, weeks 1-6) and Table 9 / Table 26 (layers): water ml per bird per day.
const broilerWater = {1: '40-50', 2: '60-80', 3: '100-120', 4: '140-160', 5: '180-200', 6: '210-230'};

/// Table 26: layers and pullets by week: (feed g/bird/day, water ml/bird/day, average weight g, feed).
const layerWeeks = {
  1: (11, '20-30', 60, 'Chick and duck mash'),
  2: (17, '40-50', 120, 'Chick and duck mash'),
  3: (25, '50-60', 190, 'Chick and duck mash'),
  4: (32, '60-70', 275, 'Chick and duck mash'),
  5: (37, '70-80', 360, 'Chick and duck mash'),
  6: (42, '80-100', 450, 'Chick and duck mash'),
  7: (46, '100-120', 540, 'Chick and duck mash'),
  8: (50, '120-130', 630, 'Chick and duck mash'),
  9: (54, '130-140', 720, 'Chick and duck mash'),
  10: (58, '150-160', 810, 'Grower mash'),
  11: (61, '160-165', 900, 'Grower mash'),
  12: (64, '165-170', 1000, 'Grower mash'),
  13: (67, '170-175', 1095, 'Grower mash'),
  14: (70, '175-180', 1180, 'Grower mash'),
  15: (73, '180-190', 1265, 'Grower mash'),
  16: (76, '190-195', 1350, 'Grower mash'),
  17: (80, '195-200', 1425, 'Pre-layer'),
  18: (87, '205-210', 1475, 'Pre-layer'),
  19: (90, '210-220', 1500, 'Pre-layer, then layer mash at 2% lay'),
  20: (95, '220-230', 1565, 'Layer mash'),
};

/// Tables 32 and 33: broilers per 100 birds: (feed kg/day, feed, end-of-week weight g).
const broilerPellets = {
  1: (2.3, 'Starter crumble', 160),
  2: (5.4, 'Starter crumble', 435),
  3: (8.0, 'Grower pellets', 760),
  4: (12.7, 'Grower pellets', 1290),
  5: (13.5, 'Finisher pellets', 1750),
};
const broilerMash = {
  1: (2.0, 'Broiler starter', 150),
  2: (4.29, 'Broiler starter', 375),
  3: (8.14, 'Broiler starter', 705),
  4: (12.57, 'Broiler starter', 1140),
  5: (16.0, 'Broiler finisher', 1600),
  6: (17.42, 'Broiler finisher', 2000),
};

/// Table 34: improved breeds for meat: (feed g/bird/day, average weight g, feed).
const improvedMeat = {
  1: (15, 134, 'Broiler starter'),
  2: (29, 238, 'Broiler starter'),
  3: (47, 393, 'Broiler starter'),
  4: (78, 540, 'Broiler starter'),
  5: (104, 1200, 'Broiler finisher'),
  6: (122, 1300, 'Broiler finisher'),
  7: (144, 1850, 'Broiler finisher'),
  8: (150, 2000, 'Broiler finisher'),
  9: (162, 2400, 'Broiler finisher'),
  10: (178, 2500, 'Broiler finisher'),
};

/// Table 27: layer lighting by week (hours of light).
String? layerLight(int week) => switch (week) {
      1 || 2 => '23 hours for 2-3 days, then 22 hours',
      3 => '19 hours',
      4 => '18 hours',
      5 => '17 hours',
      6 => '16 hours',
      7 => '14 hours',
      >= 8 && <= 16 => 'Natural day length (12 hours)',
      17 => '14 hours',
      18 => '14.5 hours',
      >= 19 && <= 21 => 'Add half an hour a week, up to 16 hours by week 21',
      _ => '16 hours; never reduce day length during lay',
    };

/// One line of advice for the flock's current week.
class WeekLine {
  final String label;
  final String value;
  const WeekLine(this.label, this.value);
}

/// What the manual says for this flock this week. [day] counts the hatch day as Day 1.
List<WeekLine> thisWeek(String species, int day, int birds) {
  final week = ((day - 1) ~/ 7) + 1;
  final out = <WeekLine>[];
  String n(num v) => v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);
  final heat = brooderTemp[week];
  final chickens = ['Broilers', 'Layers', 'Improved chicken', 'Local chicken', 'Poultry'];
  if (heat != null && chickens.contains(species)) {
    out.add(WeekLine('Brooder heat', '${heat.$1}°C at chick level, ${heat.$2}°C in the house'));
  }
  switch (species) {
    case 'Broilers':
      final w = broilerWater[week];
      if (w != null) out.add(WeekLine('Water', '$w ml per bird a day'));
      final m = broilerMash[week];
      final p = broilerPellets[week];
      if (m != null) {
        out.add(WeekLine('Feed (mash)',
            '${m.$2}: ${n(m.$1 * birds / 100)} kg a day for $birds birds; target ${m.$3} g at end of week'));
      }
      if (p != null) {
        out.add(WeekLine('Feed (pellets)',
            '${p.$2}: ${n(p.$1 * birds / 100)} kg a day for $birds birds; target ${p.$3} g at end of week'));
      }
      if (week <= 2) out.add(const WeekLine('Space', 'In the brooder; after 2 weeks 25 chicks per m²'));
      if (week >= 5) out.add(const WeekLine('Space', '10 birds per m²'));
    case 'Layers':
      final l = layerWeeks[week > 20 ? 20 : week];
      if (l != null) {
        out.add(WeekLine('Feed', '${l.$4}: ${l.$1} g per bird a day (${n(l.$1 * birds / 1000)} kg for $birds birds)'));
        out.add(WeekLine('Water', '${l.$2} ml per bird a day'));
        if (week <= 20) out.add(WeekLine('Target weight', '${l.$3} g'));
      }
      if (week > 20) out.add(const WeekLine('Laying hens', 'Eat 125-135 g and drink 300-350 ml a day'));
      final light = layerLight(week);
      if (light != null) out.add(WeekLine('Light', light));
    case 'Improved chicken':
      final m = improvedMeat[week];
      if (m != null) {
        out.add(WeekLine('Meat birds: feed', '${m.$3}: ${m.$1} g per bird a day (${n(m.$1 * birds / 1000)} kg for $birds birds)'));
        out.add(WeekLine('Meat birds: target weight', '${m.$2} g'));
      } else {
        out.add(const WeekLine('Egg birds', 'Feed and care as for layers'));
      }
    case 'Local chicken':
      if (week <= 8) out.add(const WeekLine('Feed', 'Chick mash up to 2 months (about 2 kg per chick in total)'));
      if (week <= 2) out.add(const WeekLine('Chicks', 'Keep with the broody hen for 2 weeks; vitamins in water'));
      if (week > 8 && week <= 22) {
        out.add(const WeekLine('Growers', 'Separate cockerels at 8-12 weeks; 10 growers per m² at night'));
      }
      if (week > 20) out.add(const WeekLine('Breeding hens', '100 g of layers mash per bird a day, plus scavenging'));
    case 'Turkey':
      if (week <= 4) out.add(WeekLine('Brooder heat', '${35 - (week - 1) * 3}°C (${95 - (week - 1) * 5}°F)'));
      if (week <= 2) out.add(const WeekLine('Poults', 'Help them eat and drink: shallow water, boiled egg 1 per 10 poults'));
      out.add(WeekLine('Feed', week <= 8 ? 'Turkey starter (28-30% protein)' : week <= 16 ? 'Turkey grower 1' : week <= 20 ? 'Turkey grower 2' : week <= 24 ? 'Turkey finisher' : 'Breeder ration'));
      if (week <= 5) {
        out.add(const WeekLine('Space', '8 m² per 100 poults'));
      } else if (week <= 10) {
        out.add(const WeekLine('Space', '12 m² per 100 birds'));
      } else if (week <= 15) {
        out.add(const WeekLine('Space', '25 m² per 100 birds'));
      } else {
        out.add(const WeekLine('Space', '40 m² per 100 birds to slaughter'));
      }
    case 'Duck':
      if (week <= 4) out.add(const WeekLine('Brooder heat', 'Start 29-35°C, lower 3°C every 4-7 days; no heat after 4 weeks'));
      out.add(WeekLine('Feed', week <= 2 ? 'Duck starter (22% protein), wet mash or pellets' : 'Duck grower (16% protein)'));
      out.add(const WeekLine('Water', 'Deep enough for ducks to dip their whole head'));
    case 'Guinea fowl':
      if (week <= 8) out.add(WeekLine('Keets', 'Brooder box at ${35 - (week - 1) * 3 < 21 ? 21 : 35 - (week - 1) * 3}°C; keep out of dew'));
      out.add(WeekLine('Feed', week <= 5 ? 'Starter crumble, 24-28% protein' : week <= 8 ? 'Feed with 18-20% protein' : 'Chicken feed, about 1 kg a day per 6 guineas, plus foraging'));
  }
  return out;
}
