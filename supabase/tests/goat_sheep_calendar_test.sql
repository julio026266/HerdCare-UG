-- Tests for the goat and sheep calendars and breeding predictions. One transaction, rolled back.
-- Run with: psql "$DB_URL" -f supabase/tests/goat_sheep_calendar_test.sql   (or paste into the SQL editor)
begin;

create table public.__t (n serial, name text, ok boolean);

insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, raw_app_meta_data, created_at, updated_at) values
 ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
  'farmer@t.ug', '{"role":"farmer","full_name":"Farmer","district":"Bushenyi"}', '{}', now(), now());
insert into public.farms (id, owner_id, name, district)
values ('00000000-0000-0000-0000-00000000fa01', '00000000-0000-0000-0000-0000000000f1', 'Test farm', 'Bushenyi');

-- Animals
insert into public.animals (id, farm_id, species, tag, sex, birth_date) values
 ('00000000-0000-0000-0000-0000000a0001', '00000000-0000-0000-0000-00000000fa01', 'Goat',  'KID-F',  'female', current_date),
 ('00000000-0000-0000-0000-0000000a0002', '00000000-0000-0000-0000-00000000fa01', 'Goat',  'KID-M',  'male',   current_date - 5),
 ('00000000-0000-0000-0000-0000000a0003', '00000000-0000-0000-0000-00000000fa01', 'Goat',  'DOE-NB', 'female', null),
 ('00000000-0000-0000-0000-0000000a0004', '00000000-0000-0000-0000-00000000fa01', 'Goat',  'DOE-3Y', 'female', current_date - 1100),
 ('00000000-0000-0000-0000-0000000a0005', '00000000-0000-0000-0000-00000000fa01', 'Sheep', 'LAMB-F', 'female', current_date),
 ('00000000-0000-0000-0000-0000000a0006', '00000000-0000-0000-0000-00000000fa01', 'Sheep', 'EWE-1',  'female', current_date - 800),
 ('00000000-0000-0000-0000-0000000a0007', '00000000-0000-0000-0000-00000000fa01', 'Goat',  'DOE-2',  'female', current_date - 900),
 ('00000000-0000-0000-0000-0000000a0008', '00000000-0000-0000-0000-00000000fa01', 'Cattle','COW-1',  'female', current_date - 900);
insert into public.animals (id, farm_id, species, tag, flock_size) values
 ('00000000-0000-0000-0000-0000000a0009', '00000000-0000-0000-0000-00000000fa01', 'Broilers', 'BR-1', 100);

create temp view tk as
  select a.tag, t.title, t.task_type, t.due_date, t.recur_days, t.notes, t.source, t.engine_key, t.status
  from public.tasks t join public.animals a on a.id = t.animal_id
  where a.farm_id = '00000000-0000-0000-0000-00000000fa01';

-- Templates
insert into public.__t (name, ok) select 'goat calendar has 21 lines, sheep 19',
  (select count(*) from public.schedule_templates where species = 'Goat') = 21
  and (select count(*) from public.schedule_templates where species = 'Sheep') = 19;
insert into public.__t (name, ok) select 'no placeholders left in titles or notes',
  not exists (select 1 from public.schedule_templates where species in ('Goat','Sheep') and (title || coalesce(note,'')) ~ '\{');
insert into public.__t (name, ok) select 'every goat/sheep line names its source',
  not exists (select 1 from public.schedule_templates where species in ('Goat','Sheep') and coalesce(reference,'') = '');

-- Female kid born today
insert into public.__t (name, ok) select 'kid: newborn care due today',
  exists (select 1 from tk where tag = 'KID-F' and title like 'Newborn kid care%' and due_date = current_date);
insert into public.__t (name, ok) select 'kid: clostridial first dose at 6 weeks, booster at 10 weeks',
  exists (select 1 from tk where tag = 'KID-F' and title like 'Clostridial vaccine - first%' and due_date = current_date + 42)
  and exists (select 1 from tk where tag = 'KID-F' and title = 'Clostridial vaccine - booster' and due_date = current_date + 70);
insert into public.__t (name, ok) select 'kid: PPR at 4 months, deworm at 8 weeks',
  exists (select 1 from tk where tag = 'KID-F' and title = 'PPR vaccine - first dose' and due_date = current_date + 120)
  and exists (select 1 from tk where tag = 'KID-F' and title = 'Deworm the kid' and due_date = current_date + 56);
insert into public.__t (name, ok) select 'female kid: first-mating check, no castration, no buck line',
  exists (select 1 from tk where tag = 'KID-F' and title = 'Ready for first mating?' and due_date = current_date + 300)
  and not exists (select 1 from tk where tag = 'KID-F' and (title like 'Castrate%' or title like 'Buck%'));
insert into public.__t (name, ok) select 'kid: adult routines wait until old enough (deworm 146 d, PPR 485 d)',
  exists (select 1 from tk where tag = 'KID-F' and title = 'Deworm' and due_date = current_date + 146 and recur_days = 90)
  and exists (select 1 from tk where tag = 'KID-F' and title = 'PPR vaccine' and due_date = current_date + 485 and recur_days = 365);
insert into public.__t (name, ok) select 'kid: tick control starts in a week, every 2 weeks',
  exists (select 1 from tk where tag = 'KID-F' and title = 'Spray or dip against ticks' and due_date = current_date + 7 and recur_days = 14);
insert into public.__t (name, ok) select 'template tasks carry their advice note',
  not exists (select 1 from tk where tag = 'KID-F' and source = 'template' and coalesce(notes,'') = '');

-- Male kid added 5 days late
insert into public.__t (name, ok) select 'kid added 5 days late: newborn care moved to today',
  exists (select 1 from tk where tag = 'KID-M' and title like 'Newborn kid care%' and due_date = current_date);
insert into public.__t (name, ok) select 'male kid: castrate by 3 weeks, buck line at 1 year, no first-mating line',
  exists (select 1 from tk where tag = 'KID-M' and title like 'Castrate%' and due_date = current_date - 5 + 14)
  and exists (select 1 from tk where tag = 'KID-M' and title = 'Buck can start serving' and due_date = current_date - 5 + 365)
  and not exists (select 1 from tk where tag = 'KID-M' and title = 'Ready for first mating?');

-- Adults
insert into public.__t (name, ok) select 'adult added without birth date: no kid plan, adult routines from 2 weeks',
  not exists (select 1 from tk where tag = 'DOE-NB' and title like '%kid%')
  and exists (select 1 from tk where tag = 'DOE-NB' and title = 'Deworm' and due_date = current_date + 14)
  and exists (select 1 from tk where tag = 'DOE-NB' and title = 'CCPP vaccine' and recur_days = 1095);
insert into public.__t (name, ok) select '3-year-old doe: no kid plan, all 8 adult routines',
  (select count(*) from tk where tag = 'DOE-3Y') = 8;

-- Sheep
insert into public.__t (name, ok) select 'lamb: lamb wording, no disbud, no CCPP',
  exists (select 1 from tk where tag = 'LAMB-F' and title like 'Newborn lamb care%')
  and not exists (select 1 from tk where tag = 'LAMB-F' and (title like 'Disbud%' or title like 'CCPP%' or title like '%kid%'));

-- Other species unchanged
insert into public.__t (name, ok) select 'cattle get their 8 adult routines (cattle calendar)',
  (select count(*) from tk where tag = 'COW-1' and source = 'template') = 8;
insert into public.__t (name, ok) select 'broiler flock without hatch date still gets its calendar',
  (select count(*) from tk where tag = 'BR-1' and source = 'template') > 0;

-- Breeding predictions: doe mated 100 days ago
insert into public.animal_records (farm_id, animal_id, record_type, record_date)
values ('00000000-0000-0000-0000-00000000fa01', '00000000-0000-0000-0000-0000000a0004', 'pregnancy', current_date - 100);
insert into public.__t (name, ok) select 'mated doe: due 150 days after mating',
  (select due_date from public.animals where tag = 'DOE-3Y' and farm_id = '00000000-0000-0000-0000-00000000fa01') = current_date + 50
  and exists (select 1 from tk where tag = 'DOE-3Y' and engine_key = 'birth_due' and due_date = current_date + 50 and notes like '%144-152%');
insert into public.__t (name, ok) select 'mated doe: steam up 6 weeks before, clostridial 3 weeks before, get ready 5 days before',
  exists (select 1 from tk where tag = 'DOE-3Y' and engine_key = 'steam_up' and due_date = current_date + 8 and task_type = 'feeding')
  and exists (select 1 from tk where tag = 'DOE-3Y' and engine_key = 'prebirth_clostridial' and due_date = current_date + 29 and task_type = 'vaccination')
  and exists (select 1 from tk where tag = 'DOE-3Y' and engine_key = 'birth_ready' and due_date = current_date + 45 and notes like '%3 hours%');
insert into public.__t (name, ok) select 'mated doe: old pregnancy check (day 21) not created',
  not exists (select 1 from tk where tag = 'DOE-3Y' and engine_key = 'heat_check');

-- Recently mated doe: pregnancy check 21 days after mating, with advice
insert into public.animal_records (farm_id, animal_id, record_type, record_date)
values ('00000000-0000-0000-0000-00000000fa01', '00000000-0000-0000-0000-0000000a0007', 'pregnancy', current_date - 3);
insert into public.__t (name, ok) select 'just-mated doe: heat check at day 21 with advice',
  exists (select 1 from tk where tag = 'DOE-2' and engine_key = 'heat_check' and due_date = current_date + 18 and notes like '%18-21 days%');

-- The doe kids: weaning, flushing and next heat
insert into public.animal_records (farm_id, animal_id, record_type, record_date)
values ('00000000-0000-0000-0000-00000000fa01', '00000000-0000-0000-0000-0000000a0004', 'birth', current_date - 10);
insert into public.__t (name, ok) select 'after kidding: pregnancy tasks gone, due date cleared',
  (select due_date from public.animals where tag = 'DOE-3Y' and farm_id = '00000000-0000-0000-0000-00000000fa01') is null
  and not exists (select 1 from tk where tag = 'DOE-3Y' and engine_key in ('steam_up', 'birth_due', 'birth_ready') and status = 'pending');
insert into public.__t (name, ok) select 'after kidding: wean at 90 days with deworming advice',
  exists (select 1 from tk where tag = 'DOE-3Y' and engine_key = 'wean' and due_date = current_date + 80 and notes like '%Deworm%');
insert into public.__t (name, ok) select 'after kidding: flush 2 weeks before the next mating, heat watch at 60 days',
  exists (select 1 from tk where tag = 'DOE-3Y' and engine_key = 'flush' and due_date = current_date + 36)
  and exists (select 1 from tk where tag = 'DOE-3Y' and engine_key = 'heat' and due_date = current_date + 50);

-- Sheep pregnancy
insert into public.animal_records (farm_id, animal_id, record_type, record_date)
values ('00000000-0000-0000-0000-00000000fa01', '00000000-0000-0000-0000-0000000a0006', 'pregnancy', current_date - 10);
insert into public.__t (name, ok) select 'mated ewe: due 147 days after mating, lambing wording',
  (select due_date from public.animals where tag = 'EWE-1' and farm_id = '00000000-0000-0000-0000-00000000fa01') = current_date + 137
  and exists (select 1 from tk where tag = 'EWE-1' and engine_key = 'prebirth_clostridial' and title like '%before lambing')
  and exists (select 1 from tk where tag = 'EWE-1' and engine_key = 'heat_check' and due_date = current_date + 7 and notes like '%ewe%');

-- A done vaccination is logged and repeats
update public.tasks set status = 'done'
 where animal_id = '00000000-0000-0000-0000-0000000a0003' and title = 'PPR vaccine' and status = 'pending';
insert into public.__t (name, ok) select 'done PPR is recorded and the next one is due in a year',
  exists (select 1 from public.animal_records where animal_id = '00000000-0000-0000-0000-0000000a0003' and record_type = 'vaccination')
  and exists (select 1 from tk where tag = 'DOE-NB' and title = 'PPR vaccine' and status = 'pending' and due_date = current_date + 365);

select n, ok, name from public.__t order by n;
rollback;
