-- Poultry vaccination calendars and management reminders from the MAAIF Poultry Training Manual
-- for Extension Workers in Uganda (2019), and five more kinds of poultry.

-- 1. Templates and tasks carry how-to notes and the source.
alter table public.schedule_templates
  add column note text,
  add column reference text;
alter table public.tasks add column notes text;

-- 2. More poultry enterprises.
alter table public.animals drop constraint animals_species_check;
alter table public.animals add constraint animals_species_check check (species in (
  'Cattle', 'Goat', 'Sheep', 'Broilers', 'Layers', 'Poultry', 'Local chicken', 'Improved chicken',
  'Turkey', 'Duck', 'Guinea fowl', 'Pig', 'Rabbit', 'Dog', 'Cat'));

-- Production records of the new birds belong to the poultry enterprise.
create or replace function private.set_record_enterprise()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if new.enterprise is null and new.animal_id is not null then
    select case
             when a.species = 'Cattle' then 'cattle'
             when a.species = 'Goat' then 'goats'
             when a.species = 'Sheep' then 'sheep'
             when a.species in ('Broilers', 'Layers', 'Poultry', 'Local chicken', 'Improved chicken',
                                'Turkey', 'Duck', 'Guinea fowl') then 'poultry'
             when a.species = 'Pig' then 'pigs'
             when a.species = 'Rabbit' then 'rabbits'
             when a.species in ('Dog', 'Cat') then 'pets'
           end
      into new.enterprise
      from public.animals a
     where a.id = new.animal_id;
  end if;
  if new.enterprise is null then
    new.enterprise := case new.record_type when 'milk' then 'cattle' when 'eggs' then 'poultry' end;
  end if;
  return new;
end;
$$;

-- 3. New flocks get their reminders with the how-to note.
create or replace function private.create_default_schedule()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  t record;
  due date;
begin
  for t in select * from public.schedule_templates where species = new.species loop
    if t.base = 'birth' then
      due := coalesce(new.birth_date, current_date) + t.offset_days;
    else
      due := current_date + t.offset_days;
    end if;
    if due < current_date then
      if t.recur_days is null then continue; end if;
      due := current_date;
    end if;
    insert into public.tasks (farm_id, animal_id, title, task_type, product, due_date, recur_days, source, notes)
    values (new.farm_id, new.id, t.title, t.task_type, t.product, due, t.recur_days, 'template', t.note);
  end loop;
  return new;
end;
$$;

create or replace function private.task_followup()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if old.status = 'pending' and new.status <> 'pending' then
    if new.status = 'done' and new.animal_id is not null
       and new.task_type in ('vaccination', 'deworming', 'iron_injection', 'washing', 'weaning', 'dry_off') then
      insert into public.animal_records (farm_id, animal_id, record_type, product, notes)
      values (new.farm_id, new.animal_id, new.task_type, new.product, 'Done from task: ' || new.title);
    end if;
    if new.recur_days is not null then
      insert into public.tasks (farm_id, animal_id, title, task_type, product, due_date, recur_days, assigned_to, source, notes)
      values (new.farm_id, new.animal_id, new.title, new.task_type, new.product,
              current_date + new.recur_days, new.recur_days, new.assigned_to, new.source, new.notes);
    end if;
  end if;
  return new;
end;
$$;

-- 4. Calendars. Day = days after hatching; week n of the manual's tables = day n x 7.
delete from public.schedule_templates where species in ('Broilers', 'Layers');

insert into public.schedule_templates (species, task_type, title, product, base, offset_days, recur_days, note, reference) values
  ('Broilers', 'check', 'Check chicks: Marek''s vaccine given at the hatchery?', 'Marek''s', 'birth', 0, null, 'Marek''s vaccine is given at day old in the hatchery. Ask the supplier. Check chick quality and crops the morning after arrival.', 'MAAIF Poultry Manual 2019, Table 30 and 4.5 (commercial broilers)'),
  ('Broilers', 'vaccination', 'Newcastle vaccine (NCD Lasota)', 'NCD Lasota', 'birth', 7, null, 'In drinking water or eye drop.', 'MAAIF Poultry Manual 2019, Table 30 and 4.5 (commercial broilers)'),
  ('Broilers', 'vaccination', 'Gumboro vaccine (1st)', 'Gumboro (IBD)', 'birth', 14, null, 'In drinking water or eye drop.', 'MAAIF Poultry Manual 2019, Table 30 and 4.5 (commercial broilers)'),
  ('Broilers', 'check', 'Brooding ends: give more space', null, 'birth', 14, null, 'After 2 weeks of brooding give 25 chicks per square metre; 10 birds per square metre at 5-6 weeks.', 'MAAIF Poultry Manual 2019, Table 30 and 4.5 (commercial broilers)'),
  ('Broilers', 'feeding', 'Change to broiler grower pellets (if using pellets)', 'Broiler grower', 'birth', 15, null, 'On pellets: starter crumble weeks 1-2, grower weeks 3-4, finisher from week 5. On mash: broiler starter until 4 weeks.', 'MAAIF Poultry Manual 2019, Table 30 and 4.5 (commercial broilers)'),
  ('Broilers', 'vaccination', 'Gumboro vaccine (2nd)', 'Gumboro (IBD)', 'birth', 21, null, 'In drinking water or eye drop.', 'MAAIF Poultry Manual 2019, Table 30 and 4.5 (commercial broilers)'),
  ('Broilers', 'vaccination', 'Infectious bronchitis + Newcastle vaccine (IB/ND)', 'IB/ND', 'birth', 28, null, 'In drinking water or eye drop.', 'MAAIF Poultry Manual 2019, Table 30 and 4.5 (commercial broilers)'),
  ('Broilers', 'feeding', 'Change to broiler finisher', 'Broiler finisher', 'birth', 29, null, 'Broiler finisher (20% crude protein) from 4 weeks to market.', 'MAAIF Poultry Manual 2019, Table 30 and 4.5 (commercial broilers)'),
  ('Broilers', 'check', 'Weigh 10% of birds: target 150 g on mash, 160 g on pellets', null, 'birth', 7, null, 'Weigh birds from the four corners of the house and compare the average with the target.', 'MAAIF Poultry Manual 2019, Table 30 and 4.5 (commercial broilers)'),
  ('Broilers', 'check', 'Weigh 10% of birds: target 375 g on mash, 435 g on pellets', null, 'birth', 14, null, 'Weigh birds from the four corners of the house and compare the average with the target.', 'MAAIF Poultry Manual 2019, Table 30 and 4.5 (commercial broilers)'),
  ('Broilers', 'check', 'Weigh 10% of birds: target 705 g on mash, 760 g on pellets', null, 'birth', 21, null, 'Weigh birds from the four corners of the house and compare the average with the target.', 'MAAIF Poultry Manual 2019, Table 30 and 4.5 (commercial broilers)'),
  ('Broilers', 'check', 'Weigh 10% of birds: target 1140 g on mash, 1290 g on pellets', null, 'birth', 28, null, 'Weigh birds from the four corners of the house and compare the average with the target.', 'MAAIF Poultry Manual 2019, Table 30 and 4.5 (commercial broilers)'),
  ('Broilers', 'check', 'Weigh 10% of birds: target 1600 g on mash, 1750 g on pellets', null, 'birth', 35, null, 'Weigh birds from the four corners of the house and compare the average with the target.', 'MAAIF Poultry Manual 2019, Table 30 and 4.5 (commercial broilers)'),
  ('Broilers', 'check', 'Weigh 10% of birds: target 2000 g on mash', null, 'birth', 42, null, 'Weigh birds from the four corners of the house and compare the average with the target.', 'MAAIF Poultry Manual 2019, Table 30 and 4.5 (commercial broilers)'),
  ('Broilers', 'check', 'Ready for market from 5 weeks on pellets (about 1.75 kg)', null, 'birth', 35, null, 'On mash, birds reach about 2 kg at 6 weeks.', 'MAAIF Poultry Manual 2019, Table 30 and 4.5 (commercial broilers)'),
  ('Layers', 'vaccination', 'Newcastle vaccine (NCD Lasota)', 'NCD Lasota', 'birth', 7, null, 'In drinking water or eye drop.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'vaccination', 'Gumboro vaccine (1st)', 'Gumboro (IBD)', 'birth', 14, null, 'In drinking water or eye drop.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'vaccination', 'Gumboro vaccine (2nd)', 'Gumboro (IBD)', 'birth', 21, null, 'In drinking water or eye drop.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'vaccination', 'Infectious bronchitis + Newcastle vaccine (IB/ND)', 'IB/ND', 'birth', 28, null, 'In drinking water or eye drop.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'vaccination', 'Fowl pox vaccine', 'Fowl pox', 'birth', 42, null, 'Wing stab.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'deworming', 'Deworm and give vitamins', 'Dewormer + vitamins', 'birth', 56, null, 'In drinking water.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'vaccination', 'Fowl typhoid vaccine', 'Fowl typhoid', 'birth', 56, null, 'Intramuscular injection.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'vaccination', 'Newcastle vaccine (NCD Lasota)', 'NCD Lasota', 'birth', 63, null, 'By injection, as in the MAAIF table.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'vaccination', 'Fowl pox vaccine (2nd)', 'Fowl pox', 'birth', 70, null, 'Injection / wing web.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'vaccination', 'Fowl cholera vaccine, and 2nd beak trimming', 'Fowl cholera', 'birth', 77, null, 'Subcutaneous injection. MAAIF: do not vaccinate during stress such as beak trimming, so do them on different days.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'vaccination', 'Infectious bronchitis vaccine (IB)', 'IB', 'birth', 98, null, 'In drinking water or eye drop.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'deworming', 'Deworm and give vitamins', 'Dewormer + vitamins', 'birth', 112, null, 'In drinking water.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'vaccination', 'Newcastle vaccine (NCD Lasota)', 'NCD Lasota', 'birth', 119, null, 'In drinking water.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'vaccination', 'Fowl cholera vaccine, vitamins and bird count', 'Fowl cholera', 'birth', 126, null, 'Vitamins in water; vaccine subcutaneous.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'check', 'Laboratory check of immunity (blood test)', null, 'birth', 133, null, 'Ask your vet to take samples.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'deworming', 'Deworm after peak lay', 'Dewormer', 'birth', 189, null, 'In drinking water (weeks 26-28).', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'deworming', 'Deworm and give vitamins', 'Dewormer + vitamins', 'birth', 238, null, 'In drinking water.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'deworming', 'Deworm and give vitamins', 'Dewormer + vitamins', 'birth', 266, null, 'In drinking water.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'vaccination', 'Infectious bronchitis vaccine (IB)', 'IB', 'birth', 287, null, 'In drinking water.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'vaccination', 'Newcastle vaccine (NCD Lasota)', 'NCD Lasota', 'birth', 294, null, 'In drinking water.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'deworming', 'Deworm and give vitamins', 'Dewormer + vitamins', 'birth', 301, null, 'In drinking water.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'vaccination', 'Infectious bronchitis vaccine (IB)', 'IB', 'birth', 329, null, 'In drinking water.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'vaccination', 'Newcastle vaccine (NCD Lasota)', 'NCD Lasota', 'birth', 336, null, 'In drinking water.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'check', 'Vitamins and bird count', null, 'birth', 357, null, 'Vitamins in drinking water.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'deworming', 'Deworm and give vitamins', 'Dewormer + vitamins', 'birth', 364, null, 'In drinking water.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'vaccination', 'Infectious bronchitis vaccine (IB)', 'IB', 'birth', 371, null, 'In drinking water.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'vaccination', 'Newcastle vaccine (NCD Lasota)', 'NCD Lasota', 'birth', 378, null, 'In drinking water.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'vaccination', 'Infectious bronchitis vaccine (IB)', 'IB', 'birth', 406, null, 'In drinking water.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'vaccination', 'Newcastle vaccine (NCD Lasota)', 'NCD Lasota', 'birth', 413, null, 'In drinking water.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'deworming', 'Deworm and give vitamins', 'Dewormer + vitamins', 'birth', 413, null, 'In drinking water.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'check', 'Vitamins and bird count', null, 'birth', 441, null, 'Vitamins in drinking water.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'deworming', 'Deworm and give vitamins', 'Dewormer + vitamins', 'birth', 469, null, 'In drinking water.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'check', 'Vitamins and bird count', null, 'birth', 497, null, 'Vitamins in drinking water.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'check', 'Bird count', null, 'birth', 553, null, null, 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'check', 'End of lay: plan to sell the flock', null, 'birth', 560, null, 'Off laying at 80 weeks.', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'other', 'Beak trimming (debeaking)', null, 'birth', 15, null, 'Around week 2 (MAAIF: not on a vaccination day, as beak trimming stresses birds).', 'MAAIF Poultry Manual 2019, Table 29 (commercial layers)'),
  ('Layers', 'feeding', 'Change to grower mash', 'Grower mash', 'birth', 70, null, 'Chick and duck mash 0-10 weeks, grower mash 10-17 weeks.', 'MAAIF Poultry Manual 2019, Tables 25-26'),
  ('Layers', 'feeding', 'Change to pre-layer feed', 'Pre-layer', 'birth', 119, null, 'Weeks 17-19: pre-layer has more calcium than grower mash.', 'MAAIF Poultry Manual 2019, Table 26'),
  ('Layers', 'check', 'Weigh 10% of birds: target 1450-1500 g by end of week 18', null, 'birth', 126, null, 'If below target, add midnight feeding (10 pm to midnight). Do not increase day length if birds weigh below 1250 g.', 'MAAIF Poultry Manual 2019, 4.4.3 and 4.4.6'),
  ('Layers', 'feeding', 'Change to layer mash when 2% of hens are laying', 'Layer mash', 'birth', 133, null, 'About week 19-20. Mature layers eat 125-135 g a day and drink 300-350 ml.', 'MAAIF Poultry Manual 2019, 4.4.3 and Table 26'),
  ('Layers', 'check', 'Lighting: start adding light (14 hours at week 17)', null, 'birth', 119, null, 'Week 17: 14 hours; week 18: 14.5 hours, then add half an hour a week up to 16 hours by week 21. Never reduce day length after lay starts.', 'MAAIF Poultry Manual 2019, Table 27'),
  ('Improved chicken', 'vaccination', 'Newcastle vaccine (NCD Lasota)', 'NCD Lasota', 'birth', 7, null, 'In drinking water or eye drop.', 'MAAIF Poultry Manual 2019, 4.6 (improved breeds)'),
  ('Improved chicken', 'vaccination', 'Gumboro vaccine (1st)', 'Gumboro (IBD)', 'birth', 14, null, 'In drinking water or eye drop.', 'MAAIF Poultry Manual 2019, 4.6 (improved breeds)'),
  ('Improved chicken', 'vaccination', 'Gumboro vaccine (2nd)', 'Gumboro (IBD)', 'birth', 21, null, 'In drinking water or eye drop.', 'MAAIF Poultry Manual 2019, 4.6 (improved breeds)'),
  ('Improved chicken', 'vaccination', 'Infectious bronchitis + Newcastle vaccine (IB/ND)', 'IB/ND', 'birth', 28, null, 'In drinking water or eye drop.', 'MAAIF Poultry Manual 2019, 4.6 (improved breeds)'),
  ('Improved chicken', 'feeding', 'Change feed: broiler finisher (for meat) or layer grower (for eggs)', null, 'birth', 28, null, 'Meat: broiler starter to 25-28 days, then finisher (about 1.3 kg at 42-45 days). Eggs: layer chick diet 28-30 days, then layer grower.', 'MAAIF Poultry Manual 2019, 4.6 (improved breeds)'),
  ('Improved chicken', 'check', 'Kept for eggs? Continue the layer vaccines', null, 'birth', 28, null, 'Meat birds: vaccinations stop at 4 weeks. Egg birds: follow the layer programme (fowl pox week 6, fowl typhoid week 8, Newcastle week 9...). See the poultry guide.', 'MAAIF Poultry Manual 2019, 4.6 (improved breeds)'),
  ('Improved chicken', 'check', 'Weigh 10% of birds (meat birds): target about 1300 g', null, 'birth', 42, null, 'Targets on broiler starter then finisher.', 'MAAIF Poultry Manual 2019, Table 34'),
  ('Improved chicken', 'check', 'Weigh 10% of birds (meat birds): target about 2000 g', null, 'birth', 56, null, 'Targets on broiler starter then finisher.', 'MAAIF Poultry Manual 2019, Table 34'),
  ('Improved chicken', 'check', 'Weigh 10% of birds (meat birds): target about 2500 g', null, 'birth', 70, null, 'Targets on broiler starter then finisher.', 'MAAIF Poultry Manual 2019, Table 34'),
  ('Local chicken', 'vaccination', 'Newcastle vaccine (first week)', 'Newcastle', 'birth', 7, null, 'Within the first week after hatching.', 'MAAIF Poultry Manual 2019, 4.7 (local chicken)'),
  ('Local chicken', 'check', 'Plan fowl pox, Marek''s and infectious bronchitis vaccines with your vet', null, 'birth', 7, null, 'MAAIF advises these vaccines for local chicken; your vet will give the timing for your area.', 'MAAIF Poultry Manual 2019, 4.7 (local chicken)'),
  ('Local chicken', 'check', 'Take the hen away; brood the chicks', null, 'birth', 14, null, 'Chicks stay with the broody hen for two weeks. Feed chick mash; vitamins in water.', 'MAAIF Poultry Manual 2019, 4.7 (local chicken)'),
  ('Local chicken', 'vaccination', 'Newcastle vaccine (6 weeks)', 'Newcastle', 'birth', 42, null, null, 'MAAIF Poultry Manual 2019, 4.7 (local chicken)'),
  ('Local chicken', 'deworming', 'Deworm (monthly from 2 months)', 'Dewormer', 'birth', 60, 30, 'Use a good dewormer every month after 2 months of age.', 'MAAIF Poultry Manual 2019, 4.7 (local chicken)'),
  ('Local chicken', 'check', 'Separate the cockerels', null, 'birth', 70, null, 'At 8-12 weeks, so they grow faster and reach market weight at 18-20 weeks.', 'MAAIF Poultry Manual 2019, 4.7 (local chicken)'),
  ('Local chicken', 'vaccination', 'Newcastle vaccine (3 months)', 'Newcastle', 'birth', 90, null, null, 'MAAIF Poultry Manual 2019, 4.7 (local chicken)'),
  ('Local chicken', 'check', 'Prepare laying nests: pullets start laying at about 5 months', null, 'birth', 140, null, null, 'MAAIF Poultry Manual 2019, 4.7 (local chicken)'),
  ('Local chicken', 'vaccination', 'Newcastle vaccine (adults, twice a year)', 'Newcastle', 'birth', 272, 182, 'Adult birds: twice a year.', 'MAAIF Poultry Manual 2019, 4.7 (local chicken)'),
  ('Turkey', 'check', 'Help poults eat and drink', null, 'birth', 0, null, 'Dip each beak in water; tap feeders; boiled egg 1 per 10 poults and milk 100 ml per litre of water for 15 days. Brood at 35°C (95°F), lower about 3°C (5°F) a week.', 'MAAIF Poultry Manual 2019, 4.8 (turkeys)'),
  ('Turkey', 'check', 'Plan turkey vaccines with your vet (Newcastle, fowl pox; fowl cholera for breeders)', null, 'birth', 7, null, 'MAAIF: vaccination against the common diseases plus good biosecurity is a must.', 'MAAIF Poultry Manual 2019, 4.8 (turkeys)'),
  ('Turkey', 'check', 'Heat can end at 4 weeks if poults are well feathered', null, 'birth', 28, null, 'Poults have poor feather cover: some need heat until 6-8 weeks.', 'MAAIF Poultry Manual 2019, 4.8 (turkeys)'),
  ('Turkey', 'feeding', 'Change to turkey grower 1', 'Turkey grower 1', 'birth', 56, null, 'Starter 0-8 weeks, grower 1 8-16 weeks, grower 2 16-20 weeks, finisher 20-24 weeks.', 'MAAIF Poultry Manual 2019, 4.8 (turkeys)'),
  ('Turkey', 'feeding', 'Change to turkey grower 2', 'Turkey grower 2', 'birth', 112, null, null, 'MAAIF Poultry Manual 2019, 4.8 (turkeys)'),
  ('Turkey', 'feeding', 'Change to turkey finisher', 'Turkey finisher', 'birth', 140, null, null, 'MAAIF Poultry Manual 2019, 4.8 (turkeys)'),
  ('Turkey', 'check', 'Breeders: hens start laying at 24-28 weeks; give nests', null, 'birth', 168, null, 'Nests 45 x 45 x 60 cm. One tom for 5 hens (1 for 3 in large types). Eggs hatch in 28 days.', 'MAAIF Poultry Manual 2019, 4.8 (turkeys)'),
  ('Duck', 'check', 'Plan duck vaccines with your vet', null, 'birth', 7, null, 'MAAIF: vaccination against the common diseases applies to ducks too. Keep ducks apart from chickens and turkeys.', 'MAAIF Poultry Manual 2019, 4.9 (ducks)'),
  ('Duck', 'feeding', 'Change to duck grower', 'Duck grower', 'birth', 14, null, 'Duck starter (22% protein) for 2 weeks, then grower (16%). Ducks prefer wet mash or pellets.', 'MAAIF Poultry Manual 2019, 4.9 (ducks)'),
  ('Duck', 'check', 'Stop heating ducklings', null, 'birth', 28, null, 'Start at 29-35°C and lower 3°C every 4-7 days until about 4 weeks.', 'MAAIF Poultry Manual 2019, 4.9 (ducks)'),
  ('Duck', 'check', 'Laying starts at about 6 months: give nests', null, 'birth', 168, null, 'One nest (30 x 30 x 35 cm) for every 3 ducks. One drake for 4-6 ducks.', 'MAAIF Poultry Manual 2019, 4.9 (ducks)'),
  ('Guinea fowl', 'check', 'Plan guinea fowl vaccines with your vet', null, 'birth', 7, null, 'Guinea fowl get Newcastle, fowl pox, coryza and fowl typhoid (MAAIF Table 47).', 'MAAIF Poultry Manual 2019, 4.10 (guinea fowl)'),
  ('Guinea fowl', 'feeding', 'Change keet feed to 18-20% protein', null, 'birth', 35, null, 'Starter crumble with 24-28% protein for the first 5 weeks, then 18-20% for 3 weeks.', 'MAAIF Poultry Manual 2019, 4.10 (guinea fowl)'),
  ('Guinea fowl', 'check', 'Keets can leave the brooder box (6-8 weeks)', null, 'birth', 49, null, 'Keep keets warm and out of morning dew. Brood at 35°C (95°F), lower about 3°C (5°F) a week.', 'MAAIF Poultry Manual 2019, 4.10 (guinea fowl)');
