-- Cattle health calendar and breeding predictions, from:
--   MAAIF, Guidelines for Infection Prevention and Appropriate Antimicrobial Use in the Animal
--     Sector: Cattle (2021)                                              -> "MAAIF Cattle IPC 2021"
--   MAAIF, Case Definitions for Priority Animal Diseases in Uganda (2024) -> "MAAIF Case Definitions"
--   Goopy & Gakige (eds.), Smallholder Dairy Farmer Training Manual, ILRI Manual 24 (2016)
--                                                                         -> "ILRI Manual 24"
-- Calf vaccine ages follow ILRI Manual 24 (ch. 6, p. 61); MAAIF leaves the vaccine programme to
-- the farm's vet (IPC 2.8), so every vaccine note says to follow the district vet.

-- 1. Default schedule: cattle now get a calf plan too (needs the date of birth, like goats and sheep).
create or replace function private.create_default_schedule()
returns trigger
language plpgsql
set search_path to ''
as $function$
declare
  t record;
  due date;
  young_stock boolean := new.species in ('Goat', 'Sheep', 'Cattle');
begin
  for t in select * from public.schedule_templates where species = new.species loop
    if t.sex is not null and new.sex is not null and t.sex <> new.sex then
      continue;
    end if;
    if t.base = 'birth' then
      -- Cattle, goats and sheep: the young-stock plan needs a real birth date (an adult added without one skips it).
      if young_stock and new.birth_date is null then continue; end if;
      due := coalesce(new.birth_date, current_date) + t.offset_days;
      -- Missed by a week or less (animal added a few days late): still do it, today.
      if young_stock and t.recur_days is null and due < current_date and due >= current_date - 7 then
        due := current_date;
      end if;
    else
      due := current_date + t.offset_days;
      if t.min_age_days is not null and new.birth_date is not null then
        due := greatest(due, new.birth_date + t.min_age_days);
      end if;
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
$function$;

-- 2. Breeding predictions: cattle get a vet pregnancy test, steaming up, a calving pen reminder and
--    advice on every task (heat signs and the AM/PM rule, dry off, calving, weaning, serving again).
--    Goats, sheep, pigs and poultry are unchanged.
create or replace function private.recalc_animal(p_animal uuid)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
declare
  a public.animals;
  b public.species_biology;
  last_birth date;
  last_service date;
  last_heat date;
  last_wean date;
  due date;
  d date;
  small_rum boolean;
  cow boolean;
  young text;   -- kid / lamb
  birthing text; -- kidding / lambing
  cow_heat text := 'Signs: stands still when mounted (standing heat lasts 6-18 hours), mounts others, clear mucus, '
    || 'restless, bellowing, swollen vulva, less milk. Watch 3 times a day for about 20 minutes. '
    || 'AM/PM rule: on heat in the morning - serve or AI that afternoon; on heat in the afternoon - next morning.';
begin
  select * into a from public.animals where id = p_animal;
  if not found then return; end if;

  delete from public.tasks where animal_id = a.id and source = 'engine' and status = 'pending';

  if a.status <> 'active' then
    update public.animals set due_date = null where id = a.id and due_date is not null;
    return;
  end if;

  if a.species = 'Broilers' and a.birth_date is not null then
    perform private.engine_task(a, 'finisher', 'Switch to finisher feed (day 22)', 'feeding', a.birth_date + 21);
    perform private.engine_task(a, 'market', 'Weigh birds - market weight from day 35', 'check', a.birth_date + 34);
  elsif a.species in ('Layers', 'Poultry') and a.birth_date is not null then
    perform private.engine_task(a, 'layers_mash', 'Switch to layers mash (week 18)', 'feeding', a.birth_date + 126);
    perform private.engine_task(a, 'point_of_lay', 'First eggs expected (week 20) - start egg records', 'check', a.birth_date + 140);
  end if;

  select * into b from public.species_biology where species = a.species;
  if not found or a.sex = 'male' then
    update public.animals set due_date = null where id = a.id and due_date is not null;
    return;
  end if;

  small_rum := a.species in ('Goat', 'Sheep');
  cow := a.species = 'Cattle';
  young := case a.species when 'Sheep' then 'lamb' else 'kid' end;
  birthing := case a.species when 'Sheep' then 'lambing' else 'kidding' end;

  select max(record_date) into last_birth from public.animal_records
    where animal_id = a.id and record_type = 'birth';
  select max(record_date) into last_service from public.animal_records
    where animal_id = a.id and record_type = 'pregnancy' and (last_birth is null or record_date > last_birth);
  select max(record_date) into last_heat from public.animal_records
    where animal_id = a.id and record_type = 'heat';
  if last_birth is not null then
    select max(record_date) into last_wean from public.animal_records
      where animal_id = a.id and record_type = 'weaning' and record_date >= last_birth;
  end if;

  if last_service is not null and last_heat is not null and last_heat > last_service then
    last_service := null;
  end if;

  if last_service is not null and b.gestation_days is not null then
    due := last_service + b.gestation_days;
    if b.heat_cycle_days is not null then
      perform private.engine_task(a, 'heat_check',
        'Pregnancy check: watch ' || a.tag || ' for heat (on heat = not pregnant)', 'heat_check',
        last_service + b.heat_cycle_days, null,
        case when small_rum then
          'A pregnant ' || case a.species when 'Sheep' then 'ewe' else 'doe' end
          || ' does not come on heat again. Heat signs 18-21 days after mating mean she did not conceive: mate her again.'
             when cow then
          'A cow that did not conceive comes back on heat 18-24 days after service: serve or AI her again. ' || cow_heat
        end);
    end if;
    if cow then
      perform private.engine_task(a, 'preg_test', 'Pregnancy test (PD) by a vet: ' || a.tag, 'check',
        last_service + 49, null,
        '6-8 weeks after service, for a cow that has not come back on heat. A cow found empty needs a vet check and a new service.');
    end if;
    if b.dry_off_days is not null then
      perform private.engine_task(a, 'dry_off', 'Dry off ' || a.tag || ' (stop milking before calving)', 'dry_off',
        due - b.dry_off_days, null,
        case when cow then
          'Stop milking about 60 days before calving so she rebuilds for the next lactation. '
          || 'Check the udder in the first 2-3 weeks of the dry period and the last 2-3 weeks before calving (mastitis).'
        end);
    end if;
    if cow then
      perform private.engine_task(a, 'steam_up',
        'Steam up ' || a.tag || ': start concentrates 4 weeks before calving', 'feeding', due - 28, null,
        'Concentrates from about 4 weeks before calving feed the calf''s last growth and prepare her for milking. '
        || 'Minerals and clean water always.');
      perform private.engine_task(a, 'birth_ready',
        'Get ready: move ' || a.tag || ' to a clean calving pen', 'check', due - 14, null,
        '1-2 weeks before calving: clean, dry pen with bedding; iodine for the navel. Calving can come 7 days either side of the date. '
        || 'Call a vet if she strains for long with no calf, or the afterbirth has not come out by the next day - never pull it.');
    end if;
    if small_rum then
      perform private.engine_task(a, 'steam_up',
        'Steam up ' || a.tag || ': extra feed for the last 6 weeks of pregnancy', 'feeding', due - 42, null,
        'Most of the ' || young || '''s growth happens in the last weeks. Give more good feed (legumes, concentrates, minerals). '
        || 'Stop milking her 6-8 weeks before ' || birthing || '. Keep her away from fighting animals and from females that aborted.');
      perform private.engine_task(a, 'prebirth_clostridial',
        'Clostridial booster for ' || a.tag || ' before ' || birthing, 'vaccination', due - 21, 'Clostridial vaccine',
        'Vaccinating the mother about 3 weeks before ' || birthing || ' protects the young through colostrum. '
        || 'Where white muscle disease occurs, vitamin E + selenium 3-4 weeks before ' || birthing || '. Ask your vet.');
      perform private.engine_task(a, 'birth_ready',
        'Get ready: ' || a.tag || ' may start ' || birthing || ' from now', 'check', due - 5, null,
        'Clean dry pen with bedding, iodine and clean cloths. Signs: big firm udder, softened hips, restless, mucus. '
        || 'Get help if no ' || young || ' 3 hours after labour starts. Do not pull the afterbirth - call a vet if it does not come out.');
    end if;
    perform private.engine_task(a, 'birth_due', 'Due to give birth: ' || a.tag, 'birth_due', due, null,
      case when small_rum then
        case a.species when 'Sheep' then 'About 5 months (about 147 days) after mating'
          else 'About 5 months after mating (144-152 days)' end
        || '; twins can come a few days early. Dip the navel in iodine; colostrum within 30 minutes.'
           when cow then
        'About 283 days after service (7 days either side). Dip the calf''s navel in iodine; '
        || 'colostrum in the first hour - at least 3 litres within 2 hours.'
      end);
  else
    due := null;
    if last_birth is not null then
      if b.wean_days is not null and last_wean is null then
        perform private.engine_task(a, 'wean', 'Wean the young of ' || a.tag, 'weaning', last_birth + b.wean_days, null,
          case when small_rum then
            'Wean at 3-4 months (dairy ' || young || 's from 6 weeks if well grown). Deworm the mother and the '
            || young || 's at weaning. Keep feeding the weaners well for 5 more weeks.'
               when cow then
            'Dairy calves: wean at about 12 weeks, when about twice the birth weight (about 80 kg) and eating about 1 kg '
            || 'of dry feed a day. Cut milk from twice a day to once, then every other day. Beef and local calves often suckle longer.'
          end);
      end if;
      if a.species = 'Pig' then
        perform private.engine_task(a, 'iron', 'Iron injection for piglets of ' || a.tag, 'iron_injection',
          last_birth + 2, 'Iron dextran');
      end if;
    end if;

    if last_heat is not null and b.heat_cycle_days is not null and (last_birth is null or last_heat > last_birth) then
      d := last_heat + b.heat_cycle_days;
      while d < current_date - 2 loop
        d := d + b.heat_cycle_days;
      end loop;
      perform private.engine_task(a, 'heat', 'Expected on heat: ' || a.tag || ' - serve / AI', 'heat_watch', d, null,
        case when small_rum then
          'Signs: restless, bleating, tail wagging, swollen red vulva, clear mucus, mounting others. '
          || 'Let her run with the male for 2-3 days from the first signs.'
             when cow then cow_heat
        end);
    elsif last_wean is not null and b.heat_after_wean_days is not null then
      perform private.engine_task(a, 'heat', 'Back on heat after weaning: ' || a.tag || ' - serve', 'heat_watch',
        last_wean + b.heat_after_wean_days);
    elsif last_birth is not null and b.rebreed_after_birth_days is not null then
      if small_rum then
        perform private.engine_task(a, 'flush', 'Flush ' || a.tag || ': better feed 2 weeks before mating', 'feeding',
          last_birth + b.rebreed_after_birth_days - 14, null,
          'Better feeding from 2 weeks before mating raises twinning; keep it up 2 weeks after mating to reduce early losses.');
      end if;
      perform private.engine_task(a, 'heat', 'Watch ' || a.tag || ' for heat - ready to serve again', 'heat_watch',
        last_birth + b.rebreed_after_birth_days, null,
        case when cow then
          'Serve or AI 50-75 days after calving for a calf every year. No heat by 60 days after calving: ask a vet to examine her. '
          || cow_heat
        end);
    end if;
  end if;

  update public.animals set due_date = due where id = a.id and due_date is distinct from due;
end;
$function$;

-- 3. The cattle calendar (replaces the 3 starter lines: deworm, FMD, lumpy skin).
delete from public.schedule_templates where species = 'Cattle';

insert into public.schedule_templates
  (species, base, offset_days, recur_days, min_age_days, sex, task_type, title, product, note, reference)
values
  -- From birth (needs the date of birth)
  ('Cattle', 'birth', 0, null, null, null, 'check', 'Newborn calf care: navel and colostrum', null,
   'Dip the navel in iodine at birth and check it in week 1. Colostrum in the first hour: at least 3 litres within 2 hours '
   || 'and 4 litres within 6 hours (it stops protecting after 24 hours). Use colostrum from your own herd only. '
   || 'Feed the calf at least twice a day for the first 28 days; clean water always.',
   'MAAIF Cattle IPC 2021 (2.16, 2.2.5); ILRI Manual 24 (9.1)'),
  ('Cattle', 'birth', 4, null, null, null, 'feeding', 'Calf milk: about 4-5 litres a day', null,
   'About 10% of body weight a day, at body temperature, in 2 feeds; clean buckets. Offer soft good hay or grass and calf '
   || 'starter from week 1-2 to build the rumen. Scours: 5 spoons of sugar and 1 spoon of salt in 2 litres of water, '
   || '500 ml 4 times a day, and call your vet.',
   'ILRI Manual 24 (9.1.8, 6)'),
  ('Cattle', 'birth', 30, null, null, null, 'vaccination', 'FMD vaccine - calf first dose', 'FMD vaccine',
   'From 1 month, booster 1 month later, then with the adults. Calves of vaccinated cows may start later: follow your district vet.',
   'ILRI Manual 24 (6, p. 61)'),
  ('Cattle', 'birth', 30, null, null, null, 'vaccination', 'Lumpy skin vaccine - calf', 'Lumpy skin disease vaccine',
   'From 1 month, then once a year with the adults.',
   'ILRI Manual 24 (6, p. 61); MAAIF Case Definitions (LSD endemic in Uganda)'),
  ('Cattle', 'birth', 30, null, null, null, 'vaccination', 'East Coast fever immunisation (ITM)', 'ECF vaccine (ITM)',
   'Once in a lifetime, from 1 month, given only by a trained vet (infection-and-treatment method). Ask your district vet '
   || 'whether ITM is available; keep spraying against ticks either way.',
   'ILRI Manual 24 (6, p. 61)'),
  ('Cattle', 'birth', 60, null, null, null, 'vaccination', 'FMD vaccine - calf booster', 'FMD vaccine',
   'One month after the first dose.',
   'ILRI Manual 24 (6, p. 61)'),
  ('Cattle', 'birth', 60, null, null, null, 'deworming', 'Deworm the calf', 'Dewormer',
   'Start at 2 months, then every 3-4 months until about 2 years.',
   'ILRI Manual 24 (6, p. 64)'),
  ('Cattle', 'birth', 84, null, null, null, 'check', 'Weaning check (dairy calves, 12 weeks)', null,
   'Wean when about twice the birth weight (about 80 kg), eating about 1 kg of dry feed a day, and healthy. Cut milk from '
   || 'twice a day to once, then every other day. Beef and local calves often stay with the mother longer.',
   'ILRI Manual 24 (9.1.9)'),
  ('Cattle', 'birth', 90, null, null, null, 'vaccination', 'Anthrax and black quarter vaccine - calf', 'Anthrax + blackquarter vaccine',
   'From 3 months, then once a year. Black quarter hits well-grown calves under 1 year hardest.',
   'ILRI Manual 24 (6, p. 61); MAAIF Case Definitions'),
  ('Cattle', 'birth', 90, null, null, 'female', 'vaccination', 'Brucellosis vaccine (S19) - heifer calf', 'Brucella S19 vaccine',
   'Heifer calves of 3-8 months, once in a lifetime, given by a vet. Brucellosis causes abortion and spreads to people: '
   || 'boil milk and handle aborted calves with gloves.',
   'ILRI Manual 24 (6, p. 61); MAAIF Case Definitions'),
  ('Cattle', 'birth', 450, null, null, 'female', 'check', 'Heifer: big enough to serve?', null,
   'Serve on size, not age. Aim for 500-700 g growth a day; weigh her with a heart-girth tape. Feed concentrate at about '
   || '1% of body weight (12-14% protein with legume forage, 15-16% with grass).',
   'ILRI Manual 24 (9.2)'),
  -- Every animal, all year (start 1-4 weeks after the animal is added, or when it is old enough)
  ('Cattle', 'added', 14, 90, 150, null, 'deworming', 'Deworm', 'Dewormer',
   'Every 3-4 months for young stock up to 2 years; deworm before and after the rainy season. Ask your vet which '
   || 'dewormer and how often for adult cows.',
   'ILRI Manual 24 (6, p. 64); MAAIF Cattle IPC 2021 (2.9)'),
  ('Cattle', 'added', 14, 182, 240, null, 'vaccination', 'FMD vaccine', 'FMD vaccine',
   'Every 6 months (every 4 months with the 4-strain vaccine where your vet uses it), and whenever the district vet '
   || 'calls a campaign. During an outbreak no cattle move in or out.',
   'ILRI Manual 24 (6, p. 61)'),
  ('Cattle', 'added', 14, 365, 395, null, 'vaccination', 'Lumpy skin vaccine', 'Lumpy skin disease vaccine',
   'Once a year. Control biting flies and mosquitoes; isolate cattle with skin lumps.',
   'ILRI Manual 24 (6, p. 61); MAAIF Case Definitions'),
  ('Cattle', 'added', 21, 365, 455, null, 'vaccination', 'Anthrax and black quarter vaccine', 'Anthrax + blackquarter vaccine',
   'Once a year. Never open or eat an animal that died suddenly: report it and bury or burn it.',
   'ILRI Manual 24 (6, p. 61); MAAIF Case Definitions'),
  ('Cattle', 'added', 28, 365, 30, null, 'vaccination', 'CBPP vaccine (where the vet advises)', 'CBPP vaccine',
   'Once a year in areas with contagious bovine pleuropneumonia, usually in government campaigns. Report cattle with '
   || 'cough, fast breathing and an arched back.',
   'ILRI Manual 24 (6, p. 61); MAAIF Case Definitions'),
  ('Cattle', 'added', 3, 7, null, null, 'washing', 'Spray or dip against ticks', 'Acaricide',
   'Every 5-7 days (twice a week for exotic cattle where East Coast fever is common; every 3 weeks only where blue ticks '
   || 'are the main problem). Spray before 9 am; mix exactly as the label says; wet the ears, tail, udder and between the '
   || 'legs. Change acaricide group when a vet test shows the ticks resist it.',
   'ILRI Manual 24 (6, p. 64-65); MAAIF Cattle IPC 2021 (2.9)'),
  ('Cattle', 'added', 7, 14, 180, null, 'check', 'Foot care: clean feet and footbath', null,
   'Clean and disinfect the feet every 1-2 weeks (3 times a week during a foot rot outbreak). Change the footbath '
   || 'after 150-200 cows. Lame cattle: look between the claws for a foul smell or pus.',
   'MAAIF Cattle IPC 2021 (2.10); MAAIF Case Definitions (foot rot)'),
  ('Cattle', 'added', 30, 30, 730, 'female', 'check', 'Mastitis test (CMT) for cows in milk', null,
   'Skip when she is dry. Test each quarter with the California Mastitis Test. Every milking: clean hands, one towel per '
   || 'cow, strip the first milk from each quarter, milk the front teats first, dip teats after, and keep her standing '
   || 'for an hour. Milk from treated cows stays out of sale for the withdrawal time on the label.',
   'MAAIF Case Definitions (mastitis); ILRI Manual 24 (7); MAAIF Cattle IPC 2021 (2.13, 3.6)');
