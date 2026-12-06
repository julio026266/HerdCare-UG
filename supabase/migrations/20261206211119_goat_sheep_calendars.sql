-- Goat and sheep calendars and breeding predictions, from the Ugandan goat manuals:
--   Kabirizi, Goat Production Manual (April 2023)          -> "Kabirizi 2023"
--   NAADS, Goats (2015)                                     -> "NAADS 2015"
--   Katali Benda, Goat Rearing for Wealth (annual calendar) -> "Katali Benda"
-- with ages for kid vaccines checked against the ICAR-IVRI schedule (2025) and the
-- Fieldvet Africa goat vaccination chart. Sheep follow the same plan (the sources are
-- written for goats; the Fieldvet chart covers both), without CCPP, which is a goat disease.

-- 1. Templates can be for one sex only, and adult routines can wait until the animal is old enough.
alter table public.schedule_templates
  add column if not exists sex text check (sex in ('female', 'male')),
  add column if not exists min_age_days integer check (min_age_days >= 0);

comment on column public.schedule_templates.sex is 'Only for animals of this sex (null = all).';
comment on column public.schedule_templates.min_age_days is
  'For base=added: not due before the animal is this many days old (when its birth date is known).';

-- 2. Default schedule: sex filter, minimum age, and no kid/lamb plan for an adult added without a birth date.
create or replace function private.create_default_schedule()
returns trigger
language plpgsql
set search_path to ''
as $function$
declare
  t record;
  due date;
  young_stock boolean := new.species in ('Goat', 'Sheep');
begin
  for t in select * from public.schedule_templates where species = new.species loop
    if t.sex is not null and new.sex is not null and t.sex <> new.sex then
      continue;
    end if;
    if t.base = 'birth' then
      -- Goats and sheep: the kid/lamb plan needs a real birth date (an adult added without one skips it).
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

-- 3. Engine tasks can carry advice (shown on the Today list).
drop function if exists private.engine_task(public.animals, text, text, text, date, text);
create function private.engine_task(a public.animals, k text, ttl text, typ text, due date,
                                    prod text default null, nt text default null)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
begin
  if due is null or due < current_date - 7 then return; end if;
  if exists (select 1 from public.tasks
             where animal_id = a.id and engine_key = k and status <> 'pending' and due_date = due) then
    return;
  end if;
  insert into public.tasks (farm_id, animal_id, title, task_type, product, due_date, source, engine_key, notes)
  values (a.farm_id, a.id, ttl, typ, prod, due, 'engine', k, nt);
end;
$function$;
revoke all on function private.engine_task(public.animals, text, text, text, date, text, text) from public;

-- 4. Breeding predictions: goats and sheep get steaming up, a pre-kidding clostridial booster,
--    a get-ready reminder, flushing before the next mating, and advice on each task.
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
  young text;   -- kid / lamb
  birthing text; -- kidding / lambing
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
        end);
    end if;
    if b.dry_off_days is not null then
      perform private.engine_task(a, 'dry_off', 'Dry off ' || a.tag || ' (stop milking before calving)', 'dry_off',
        due - b.dry_off_days);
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
      end);
  else
    due := null;
    if last_birth is not null then
      if b.wean_days is not null and last_wean is null then
        perform private.engine_task(a, 'wean', 'Wean the young of ' || a.tag, 'weaning', last_birth + b.wean_days, null,
          case when small_rum then
            'Wean at 3-4 months (dairy ' || young || 's from 6 weeks if well grown). Deworm the mother and the '
            || young || 's at weaning. Keep feeding the weaners well for 5 more weeks.'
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
        last_birth + b.rebreed_after_birth_days);
    end if;
  end if;

  update public.animals set due_date = due where id = a.id and due_date is distinct from due;
end;
$function$;

-- 5. The calendars. {y} = kid/lamb, {m} = doe/ewe, {s} = buck/ram, {b} = kidding/lambing.
delete from public.schedule_templates where species in ('Goat', 'Sheep');

with plan (sp_only, base, offset_days, recur_days, min_age_days, sex, task_type, title, product, note, reference) as (values
  -- From birth
  (null, 'birth', 0, null, null, null, 'check', 'Newborn {y} care: navel and colostrum', null,
   'Dip the navel in iodine and repeat after 12 hours. The {y} must suckle colostrum within 30 minutes (at least within 2 hours): help weak {y}s and check the teats are not blocked.',
   'Kabirizi 2023 (6); NAADS 2015 (4.7)'),
  (null, 'birth', 1, null, null, null, 'other', 'Vitamin E + selenium for the {y} (where white muscle disease occurs)', 'Vitamin E + selenium',
   'Given at 1-2 days old where {y}s are born stiff or weak from white muscle disease. Ask your vet if your area needs it.',
   'Kabirizi 2023 (9)'),
  ('Goat', 'birth', 7, null, null, null, 'other', 'Disbud the kid (if you dehorn)', null,
   'Dehorning is best done in the first 2 weeks, cleanly, by a trained person.',
   'Kabirizi 2023 (6)'),
  (null, 'birth', 14, null, null, null, 'feeding', 'Start the {y} on leaves, hay and creep feed', null,
   'From week 2 give leafy fodder to nibble (it builds the rumen) and a little concentrate, with clean water always. No urea or cottonseed cake for young {y}s.',
   'Kabirizi 2023 (6); NAADS 2015 (4.8); Katali Benda'),
  (null, 'birth', 14, null, null, 'male', 'other', 'Castrate if not kept for breeding (by 3 weeks)', null,
   'Use a rubber ring (elastrator) or burdizzo with clean hands and tools. Keep only the best males for breeding.',
   'NAADS 2015 (7.6); Kabirizi 2023 (6)'),
  (null, 'birth', 30, null, null, null, 'other', 'Coccidiostat course (7 days)', 'Coccidiostat',
   'Young stock of 1-6 months are at risk of coccidiosis (pasty or bloody diarrhoea, most often at 5-8 weeks). Give a 7-day course as your vet advises.',
   'Katali Benda; Goat disease review'),
  (null, 'birth', 42, null, null, null, 'vaccination', 'Clostridial vaccine - first dose (enterotoxaemia, tetanus)', 'Clostridial vaccine',
   'If the mother was vaccinated before {b}, your vet may start a little later. Booster 3-4 weeks after this dose.',
   'Fieldvet chart (4-6 weeks); ICAR-IVRI 2025; Katali Benda'),
  (null, 'birth', 56, null, null, null, 'deworming', 'Deworm the {y}', 'Dewormer',
   '{Y}s join the flock at 8-10 weeks: deworm them first.',
   'NAADS 2015 (4.8)'),
  (null, 'birth', 70, null, null, null, 'vaccination', 'Clostridial vaccine - booster', 'Clostridial vaccine',
   'Then twice a year with the adults.',
   'Fieldvet chart (10-12 weeks); ICAR-IVRI 2025; Katali Benda'),
  (null, 'birth', 90, null, null, null, 'check', 'Separate young males and females', null,
   'From 3 months keep young females away from males until mature: a female mated before 8 months stops growing and gives weak young.',
   'NAADS 2015 (4.9)'),
  (null, 'birth', 120, null, null, null, 'vaccination', 'PPR vaccine - first dose', 'PPR vaccine',
   'From 4 months old. Then with the adults every year.',
   'ICAR-IVRI 2025; Katali Benda'),
  (null, 'birth', 300, null, null, 'female', 'check', 'Ready for first mating?', null,
   'Mate her when at least 10 months old, with 2 hard teeth and well grown (never before 8 months). Flush her (better feed) from 2 weeks before mating. Mate in the rainy season when feed is plenty.',
   'Kabirizi 2023 (6); NAADS 2015 (4.9); Katali Benda'),
  (null, 'birth', 365, null, null, 'male', 'check', '{S} can start serving', null,
   'From 1 year about 10 females a month, 25 at 2 years, 40 from 3 years. Feed him well for 8 weeks before mating. Replace him before he mates his own daughters; cull at 7-8 years.',
   'Kabirizi 2023 (6); Katali Benda; NAADS 2015 (4.9)'),
  -- Every adult, all year (start 2 weeks after the animal is added, or when it is old enough)
  (null, 'added', 14, 90, 146, null, 'deworming', 'Deworm', 'Dewormer',
   'Every 3 months; one dose 3 weeks after the rains start matters most. Change dewormer type when a vet''s faecal test shows it is not working.',
   'Katali Benda; NAADS 2015 (7.7); Kabirizi 2023 (9)'),
  (null, 'added', 14, 182, 252, null, 'vaccination', 'Clostridial vaccine (enterotoxaemia)', 'Clostridial vaccine',
   'Twice a year. Pregnant females also get one about 3 weeks before {b}.',
   'Katali Benda; ICAR-IVRI 2025'),
  (null, 'added', 14, 365, 485, null, 'vaccination', 'PPR vaccine', 'PPR vaccine',
   'Once a year (some vets use 3 years with the newer vaccine: follow your district vet).',
   'Katali Benda; ICAR-IVRI 2025'),
  (null, 'added', 21, 365, 120, null, 'vaccination', 'Pasteurellosis (pneumonia) vaccine', 'Pasteurella vaccine',
   'Once a year; for breeding females give it before {b}.',
   'Katali Benda; Fieldvet chart'),
  (null, 'added', 28, 365, 120, null, 'vaccination', 'FMD vaccine', 'FMD vaccine',
   'Once a year, or as the district vet directs during outbreaks.',
   'Katali Benda; ICAR-IVRI 2025 (6-monthly)'),
  ('Goat', 'added', 35, 1095, 120, null, 'vaccination', 'CCPP vaccine', 'CCPP vaccine',
   'Contagious caprine pleuropneumonia: once every 3 years.',
   'Katali Benda'),
  (null, 'added', 7, 14, null, null, 'washing', 'Spray or dip against ticks', 'Acaricide',
   'Every 1-2 weeks depending on the ticks (weekly when there are many). Mix as the label says and change acaricide type when a dip-wash test shows resistance.',
   'NAADS 2015 (6.2); Katali Benda'),
  (null, 'added', 30, 90, 120, null, 'check', 'Check hooves and trim if overgrown', null,
   'Overgrown hooves cause lameness and make it hard to mate. Trim, then stand the feet in copper sulphate or formalin footbath.',
   'NAADS 2015 (7.4); Katali Benda')
)
insert into public.schedule_templates
  (species, task_type, title, product, base, offset_days, recur_days, min_age_days, sex, note, reference)
select s.species, p.task_type,
       replace(replace(replace(replace(replace(p.title, '{Y}', s.y_cap), '{y}', s.y), '{m}', s.m), '{s}', s.s), '{S}', s.s_cap),
       p.product, p.base, p.offset_days, p.recur_days, p.min_age_days, p.sex,
       replace(replace(replace(replace(replace(replace(p.note, '{Y}', s.y_cap), '{y}', s.y), '{m}', s.m), '{s}', s.s), '{S}', s.s_cap), '{b}', s.b),
       p.reference
from plan p
cross join (values ('Goat', 'kid', 'Kid', 'doe', 'buck', 'Buck', 'kidding'),
                   ('Sheep', 'lamb', 'Lamb', 'ewe', 'ram', 'Ram', 'lambing')) s(species, y, y_cap, m, s, s_cap, b)
where p.sp_only is null or p.sp_only = s.species;
