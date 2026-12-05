"""MAAIF Poultry Training Manual for Extension Workers in Uganda (2019) -> schedule_templates rows.
Day = the day number shown in the app (Day 1 = hatch day). Stored offset = day - 1. Week n of the manual tables -> day n*7.
"""
SRC_L = "MAAIF Poultry Manual 2019, Table 29 (commercial layers)"
SRC_B = "MAAIF Poultry Manual 2019, Table 30 and 4.5 (commercial broilers)"
SRC_I = "MAAIF Poultry Manual 2019, 4.6 (improved breeds)"
SRC_LC = "MAAIF Poultry Manual 2019, 4.7 (local chicken)"
SRC_T = "MAAIF Poultry Manual 2019, 4.8 (turkeys)"
SRC_D = "MAAIF Poultry Manual 2019, 4.9 (ducks)"
SRC_G = "MAAIF Poultry Manual 2019, 4.10 (guinea fowl)"
V, W, F, C, O = 'vaccination', 'deworming', 'feeding', 'check', 'other'
rows = []
def add(sp, typ, title, product, day, note, src, recur=None):
    rows.append((sp, typ, title, product, day, recur, note, src))

# ---------- Broilers (Table 30; 4.5)
B = 'Broilers'
add(B, C, "Check chicks: Marek's vaccine given at the hatchery?", "Marek's", 0,
    "Marek's vaccine is given at day old in the hatchery. Ask the supplier. Check chick quality and crops the morning after arrival.", SRC_B)
add(B, V, 'Newcastle vaccine (NCD Lasota)', 'NCD Lasota', 7, 'In drinking water or eye drop.', SRC_B)
add(B, V, 'Gumboro vaccine (1st)', 'Gumboro (IBD)', 14, 'In drinking water or eye drop.', SRC_B)
add(B, C, 'Brooding ends: give more space', None, 14, 'After 2 weeks of brooding give 25 chicks per square metre; 10 birds per square metre at 5-6 weeks.', SRC_B)
add(B, F, 'Change to broiler grower pellets (if using pellets)', 'Broiler grower', 15,
    'On pellets: starter crumble weeks 1-2, grower weeks 3-4, finisher from week 5. On mash: broiler starter until 4 weeks.', SRC_B)
add(B, V, 'Gumboro vaccine (2nd)', 'Gumboro (IBD)', 21, 'In drinking water or eye drop.', SRC_B)
add(B, V, 'Infectious bronchitis + Newcastle vaccine (IB/ND)', 'IB/ND', 28, 'In drinking water or eye drop.', SRC_B)
add(B, F, 'Change to broiler finisher', 'Broiler finisher', 29, 'Broiler finisher (20% crude protein) from 4 weeks to market.', SRC_B)
for d, mash, pel in [(7, 150, 160), (14, 375, 435), (21, 705, 760), (28, 1140, 1290), (35, 1600, 1750), (42, 2000, None)]:
    t = f'Weigh 10% of birds: target {mash} g on mash' + (f', {pel} g on pellets' if pel else '')
    add(B, C, t, None, d, 'Weigh birds from the four corners of the house and compare the average with the target.', SRC_B)
add(B, C, 'Ready for market from 5 weeks on pellets (about 1.75 kg)', None, 35, 'On mash, birds reach about 2 kg at 6 weeks.', SRC_B)

# ---------- Layers (Table 29), plus feeding from Tables 25-26 and weight target from 4.4.3
L = 'Layers'
lv = [  # (week, type, title, product, note)
 (1, V, 'Newcastle vaccine (NCD Lasota)', 'NCD Lasota', 'In drinking water or eye drop.'),
 (2, V, 'Gumboro vaccine (1st)', 'Gumboro (IBD)', 'In drinking water or eye drop.'),
 (3, V, 'Gumboro vaccine (2nd)', 'Gumboro (IBD)', 'In drinking water or eye drop.'),
 (4, V, 'Infectious bronchitis + Newcastle vaccine (IB/ND)', 'IB/ND', 'In drinking water or eye drop.'),
 (6, V, 'Fowl pox vaccine', 'Fowl pox', 'Wing stab.'),
 (8, W, 'Deworm and give vitamins', 'Dewormer + vitamins', 'In drinking water.'),
 (8, V, 'Fowl typhoid vaccine', 'Fowl typhoid', 'Intramuscular injection.'),
 (9, V, 'Newcastle vaccine (NCD Lasota)', 'NCD Lasota', 'By injection, as in the MAAIF table.'),
 (10, V, 'Fowl pox vaccine (2nd)', 'Fowl pox', 'Injection / wing web.'),
 (11, V, 'Fowl cholera vaccine, and 2nd beak trimming', 'Fowl cholera', 'Subcutaneous injection. MAAIF: do not vaccinate during stress such as beak trimming, so do them on different days.'),
 (14, V, 'Infectious bronchitis vaccine (IB)', 'IB', 'In drinking water or eye drop.'),
 (16, W, 'Deworm and give vitamins', 'Dewormer + vitamins', 'In drinking water.'),
 (17, V, 'Newcastle vaccine (NCD Lasota)', 'NCD Lasota', 'In drinking water.'),
 (18, V, 'Fowl cholera vaccine, vitamins and bird count', 'Fowl cholera', 'Vitamins in water; vaccine subcutaneous.'),
 (19, C, 'Laboratory check of immunity (blood test)', None, 'Ask your vet to take samples.'),
 (27, W, 'Deworm after peak lay', 'Dewormer', 'In drinking water (weeks 26-28).'),
 (34, W, 'Deworm and give vitamins', 'Dewormer + vitamins', 'In drinking water.'),
 (38, W, 'Deworm and give vitamins', 'Dewormer + vitamins', 'In drinking water.'),
 (41, V, 'Infectious bronchitis vaccine (IB)', 'IB', 'In drinking water.'),
 (42, V, 'Newcastle vaccine (NCD Lasota)', 'NCD Lasota', 'In drinking water.'),
 (43, W, 'Deworm and give vitamins', 'Dewormer + vitamins', 'In drinking water.'),
 (47, V, 'Infectious bronchitis vaccine (IB)', 'IB', 'In drinking water.'),
 (48, V, 'Newcastle vaccine (NCD Lasota)', 'NCD Lasota', 'In drinking water.'),
 (51, C, 'Vitamins and bird count', None, 'Vitamins in drinking water.'),
 (52, W, 'Deworm and give vitamins', 'Dewormer + vitamins', 'In drinking water.'),
 (53, V, 'Infectious bronchitis vaccine (IB)', 'IB', 'In drinking water.'),
 (54, V, 'Newcastle vaccine (NCD Lasota)', 'NCD Lasota', 'In drinking water.'),
 (58, V, 'Infectious bronchitis vaccine (IB)', 'IB', 'In drinking water.'),
 (59, V, 'Newcastle vaccine (NCD Lasota)', 'NCD Lasota', 'In drinking water.'),
 (59, W, 'Deworm and give vitamins', 'Dewormer + vitamins', 'In drinking water.'),
 (63, C, 'Vitamins and bird count', None, 'Vitamins in drinking water.'),
 (67, W, 'Deworm and give vitamins', 'Dewormer + vitamins', 'In drinking water.'),
 (71, C, 'Vitamins and bird count', None, 'Vitamins in drinking water.'),
 (79, C, 'Bird count', None, ''),
 (80, C, 'End of lay: plan to sell the flock', None, 'Off laying at 80 weeks.'),
]
for wk, t, title, prod, note in lv:
    add(L, t, title, prod, wk * 7, note, SRC_L)
add(L, O, 'Beak trimming (debeaking)', None, 15, 'Around week 2 (MAAIF: not on a vaccination day, as beak trimming stresses birds).', SRC_L)
add(L, F, 'Change to grower mash', 'Grower mash', 70, 'Chick and duck mash 0-10 weeks, grower mash 10-17 weeks.', "MAAIF Poultry Manual 2019, Tables 25-26")
add(L, F, 'Change to pre-layer feed', 'Pre-layer', 119, 'Weeks 17-19: pre-layer has more calcium than grower mash.', "MAAIF Poultry Manual 2019, Table 26")
add(L, C, 'Weigh 10% of birds: target 1450-1500 g by end of week 18', None, 126,
    'If below target, add midnight feeding (10 pm to midnight). Do not increase day length if birds weigh below 1250 g.', "MAAIF Poultry Manual 2019, 4.4.3 and 4.4.6")
add(L, F, 'Change to layer mash when 2% of hens are laying', 'Layer mash', 133, 'About week 19-20. Mature layers eat 125-135 g a day and drink 300-350 ml.', "MAAIF Poultry Manual 2019, 4.4.3 and Table 26")
add(L, C, 'Lighting: start adding light (14 hours at week 17)', None, 119,
    'Week 17: 14 hours; week 18: 14.5 hours, then add half an hour a week up to 16 hours by week 21. Never reduce day length after lay starts.', "MAAIF Poultry Manual 2019, Table 27")

# ---------- Improved chicken (Kuroiler, Sasso, Rainbow Rooster): as layers; meat birds stop at 4 weeks (4.6.1)
I = 'Improved chicken'
add(I, V, 'Newcastle vaccine (NCD Lasota)', 'NCD Lasota', 7, 'In drinking water or eye drop.', SRC_I)
add(I, V, 'Gumboro vaccine (1st)', 'Gumboro (IBD)', 14, 'In drinking water or eye drop.', SRC_I)
add(I, V, 'Gumboro vaccine (2nd)', 'Gumboro (IBD)', 21, 'In drinking water or eye drop.', SRC_I)
add(I, V, 'Infectious bronchitis + Newcastle vaccine (IB/ND)', 'IB/ND', 28, 'In drinking water or eye drop.', SRC_I)
add(I, F, 'Change feed: broiler finisher (for meat) or layer grower (for eggs)', None, 28,
    'Meat: broiler starter to 25-28 days, then finisher (about 1.3 kg at 42-45 days). Eggs: layer chick diet 28-30 days, then layer grower.', SRC_I)
add(I, C, 'Kept for eggs? Continue the layer vaccines', None, 28,
    'Meat birds: vaccinations stop at 4 weeks. Egg birds: follow the layer programme (fowl pox week 6, fowl typhoid week 8, Newcastle week 9...). See the poultry guide.', SRC_I)
for d, g in [(42, 1300), (56, 2000), (70, 2500)]:
    add(I, C, f'Weigh 10% of birds (meat birds): target about {g} g', None, d, 'Targets on broiler starter then finisher.', "MAAIF Poultry Manual 2019, Table 34")

# ---------- Local chicken (4.7)
LC = 'Local chicken'
add(LC, V, 'Newcastle vaccine (first week)', 'Newcastle', 7, 'Within the first week after hatching.', SRC_LC)
add(LC, C, 'Plan fowl pox, Marek\'s and infectious bronchitis vaccines with your vet', None, 7,
    'MAAIF advises these vaccines for local chicken; your vet will give the timing for your area.', SRC_LC)
add(LC, C, 'Take the hen away; brood the chicks', None, 14, 'Chicks stay with the broody hen for two weeks. Feed chick mash; vitamins in water.', SRC_LC)
add(LC, V, 'Newcastle vaccine (6 weeks)', 'Newcastle', 42, '', SRC_LC)
add(LC, W, 'Deworm (monthly from 2 months)', 'Dewormer', 60, 'Use a good dewormer every month after 2 months of age.', SRC_LC, recur=30)
add(LC, C, 'Separate the cockerels', None, 70, 'At 8-12 weeks, so they grow faster and reach market weight at 18-20 weeks.', SRC_LC)
add(LC, V, 'Newcastle vaccine (3 months)', 'Newcastle', 90, '', SRC_LC)
add(LC, C, 'Prepare laying nests: pullets start laying at about 5 months', None, 140, '', SRC_LC)
add(LC, V, 'Newcastle vaccine (adults, twice a year)', 'Newcastle', 272, 'Adult birds: twice a year.', SRC_LC, recur=182)

# ---------- Turkeys (4.8): management; vaccines planned with the vet
T = 'Turkey'
add(T, C, 'Help poults eat and drink', None, 0,
    'Dip each beak in water; tap feeders; boiled egg 1 per 10 poults and milk 100 ml per litre of water for 15 days. Brood at 35°C (95°F), lower about 3°C (5°F) a week.', SRC_T)
add(T, C, 'Plan turkey vaccines with your vet (Newcastle, fowl pox; fowl cholera for breeders)', None, 7,
    'MAAIF: vaccination against the common diseases plus good biosecurity is a must.', SRC_T)
add(T, C, 'Heat can end at 4 weeks if poults are well feathered', None, 28, 'Poults have poor feather cover: some need heat until 6-8 weeks.', SRC_T)
add(T, F, 'Change to turkey grower 1', 'Turkey grower 1', 56, 'Starter 0-8 weeks, grower 1 8-16 weeks, grower 2 16-20 weeks, finisher 20-24 weeks.', SRC_T)
add(T, F, 'Change to turkey grower 2', 'Turkey grower 2', 112, '', SRC_T)
add(T, F, 'Change to turkey finisher', 'Turkey finisher', 140, '', SRC_T)
add(T, C, 'Breeders: hens start laying at 24-28 weeks; give nests', None, 168, 'Nests 45 x 45 x 60 cm. One tom for 5 hens (1 for 3 in large types). Eggs hatch in 28 days.', SRC_T)

# ---------- Ducks (4.9)
D = 'Duck'
add(D, C, 'Plan duck vaccines with your vet', None, 7,
    'MAAIF: vaccination against the common diseases applies to ducks too. Keep ducks apart from chickens and turkeys.', SRC_D)
add(D, F, 'Change to duck grower', 'Duck grower', 14, 'Duck starter (22% protein) for 2 weeks, then grower (16%). Ducks prefer wet mash or pellets.', SRC_D)
add(D, C, 'Stop heating ducklings', None, 28, 'Start at 29-35°C and lower 3°C every 4-7 days until about 4 weeks.', SRC_D)
add(D, C, 'Laying starts at about 6 months: give nests', None, 168, 'One nest (30 x 30 x 35 cm) for every 3 ducks. One drake for 4-6 ducks.', SRC_D)

# ---------- Guinea fowl (4.10)
G = 'Guinea fowl'
add(G, C, 'Plan guinea fowl vaccines with your vet', None, 7, 'Guinea fowl get Newcastle, fowl pox, coryza and fowl typhoid (MAAIF Table 47).', SRC_G)
add(G, F, 'Change keet feed to 18-20% protein', None, 35, 'Starter crumble with 24-28% protein for the first 5 weeks, then 18-20% for 3 weeks.', SRC_G)
add(G, C, 'Keets can leave the brooder box (6-8 weeks)', None, 49, 'Keep keets warm and out of morning dew. Brood at 35°C (95°F), lower about 3°C (5°F) a week.', SRC_G)

if __name__ == '__main__':
    def q(v):
        if v is None: return 'null'
        if isinstance(v, int): return str(v)
        return "'" + str(v).replace("'", "''") + "'"
    vals = ",\n".join(f"  ({q(sp)}, {q(t)}, {q(title)}, {q(p)}, 'birth', {max(d - 1, 0)}, {q(r)}, {q(n or None)}, {q(s)})"
                      for sp, t, title, p, d, r, n, s in rows)
    print(f"-- {len(rows)} rows")
    open('poultry_templates.sql', 'w').write(
        "insert into public.schedule_templates (species, task_type, title, product, base, offset_days, recur_days, note, reference) values\n" + vals + ";\n")
    from collections import Counter
    print(Counter(r[0] for r in rows))
