-- Tests for the cattle calendar and breeding predictions. One transaction, rolled back.
-- Run with: psql "$DB_URL" -f supabase/tests/cattle_calendar_test.sql   (or paste into the SQL editor)
begin;

create table public.__t (n serial, name text, ok boolean);

insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, raw_app_meta_data, created_at, updated_at) values
 ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
  'farmer@t.ug', '{"role":"farmer","full_name":"Farmer","district":"Bushenyi"}', '{}', now(), now());
insert into public.farms (id, owner_id, name, district)
values ('00000000-0000-0000-0000-00000000fa01', '00000000-0000-0000-0000-0000000000f1', 'Test farm', 'Bushenyi');

insert into public.animals (id, farm_id, species, tag, sex, birth_date) values
 ('00000000-0000-0000-0000-0000000c0001', '00000000-0000-0000-0000-00000000fa01', 'Cattle', 'CALF-F',  'female', current_date),
 ('00000000-0000-0000-0000-0000000c0002', '00000000-0000-0000-0000-00000000fa01', 'Cattle', 'CALF-M',  'male',   current_date - 3),
 ('00000000-0000-0000-0000-0000000c0003', '00000000-0000-0000-0000-00000000fa01', 'Cattle', 'COW-NB',  'female', null),
 ('00000000-0000-0000-0000-0000000c0004', '00000000-0000-0000-0000-00000000fa01', 'Cattle', 'COW-3Y',  'female', current_date - 1100),
 ('00000000-0000-0000-0000-0000000c0005', '00000000-0000-0000-0000-00000000fa01', 'Cattle', 'COW-CALVED', 'female', current_date - 1500),
 ('00000000-0000-0000-0000-0000000c0006', '00000000-0000-0000-0000-00000000fa01', 'Cattle', 'HEIFER-5M', 'female', current_date - 150);

create temp view tk as
  select a.tag, t.title, t.task_type, t.due_date, t.recur_days, t.notes, t.source, t.engine_key, t.status
  from public.tasks t join public.animals a on a.id = t.animal_id
  where a.farm_id = '00000000-0000-0000-0000-00000000fa01';

-- Templates
insert into public.__t (name, ok) select 'cattle calendar has 19 lines',
  (select count(*) from public.schedule_templates where species = 'Cattle') = 19;
insert into public.__t (name, ok) select 'every cattle line has advice and names its source',
  not exists (select 1 from public.schedule_templates
              where species = 'Cattle' and (coalesce(reference, '') = '' or coalesce(note, '') = ''));

-- Female calf born today
insert into public.__t (name, ok) select 'calf: newborn care today, milk feeding on day 4',
  exists (select 1 from tk where tag = 'CALF-F' and title like 'Newborn calf care%' and due_date = current_date)
  and exists (select 1 from tk where tag = 'CALF-F' and title like 'Calf milk%' and due_date = current_date + 4);
insert into public.__t (name, ok) select 'calf: FMD at 1 month and booster at 2 months; LSD and ECF at 1 month',
  exists (select 1 from tk where tag = 'CALF-F' and title = 'FMD vaccine - calf first dose' and due_date = current_date + 30)
  and exists (select 1 from tk where tag = 'CALF-F' and title = 'FMD vaccine - calf booster' and due_date = current_date + 60)
  and exists (select 1 from tk where tag = 'CALF-F' and title = 'Lumpy skin vaccine - calf' and due_date = current_date + 30)
  and exists (select 1 from tk where tag = 'CALF-F' and title like 'East Coast fever%' and due_date = current_date + 30);
insert into public.__t (name, ok) select 'calf: deworm at 2 months, anthrax/BQ at 3 months, weaning check at 12 weeks',
  exists (select 1 from tk where tag = 'CALF-F' and title = 'Deworm the calf' and due_date = current_date + 60)
  and exists (select 1 from tk where tag = 'CALF-F' and title like 'Anthrax and black quarter vaccine - calf' and due_date = current_date + 90)
  and exists (select 1 from tk where tag = 'CALF-F' and title like 'Weaning check%' and due_date = current_date + 84);
insert into public.__t (name, ok) select 'heifer calf: brucellosis S19 at 3 months and size check at 15 months',
  exists (select 1 from tk where tag = 'CALF-F' and title like 'Brucellosis vaccine (S19)%' and due_date = current_date + 90)
  and exists (select 1 from tk where tag = 'CALF-F' and title like 'Heifer: big enough%' and due_date = current_date + 450);
insert into public.__t (name, ok) select 'calf: adult routines wait until old enough (deworm 150 d, FMD 240 d, LSD 395 d, CBPP 30 d)',
  exists (select 1 from tk where tag = 'CALF-F' and title = 'Deworm' and due_date = current_date + 150 and recur_days = 90)
  and exists (select 1 from tk where tag = 'CALF-F' and title = 'FMD vaccine' and due_date = current_date + 240 and recur_days = 182)
  and exists (select 1 from tk where tag = 'CALF-F' and title = 'Lumpy skin vaccine' and due_date = current_date + 395)
  and exists (select 1 from tk where tag = 'CALF-F' and title like 'CBPP%' and due_date = current_date + 30);
insert into public.__t (name, ok) select 'calf: tick spraying from day 3, every week; no mastitis test yet',
  exists (select 1 from tk where tag = 'CALF-F' and title = 'Spray or dip against ticks' and due_date = current_date + 3 and recur_days = 7)
  and exists (select 1 from tk where tag = 'CALF-F' and title like 'Mastitis test%' and due_date = current_date + 730);
insert into public.__t (name, ok) select 'template tasks carry their advice note',
  not exists (select 1 from tk where tag = 'CALF-F' and source = 'template' and coalesce(notes, '') = '');

-- Male calf added 3 days late
insert into public.__t (name, ok) select 'bull calf: newborn care moved to today, no heifer lines',
  exists (select 1 from tk where tag = 'CALF-M' and title like 'Newborn calf care%' and due_date = current_date)
  and not exists (select 1 from tk where tag = 'CALF-M' and (title like 'Brucellosis%' or title like 'Heifer%' or title like 'Mastitis%'));

-- Adult cows
insert into public.__t (name, ok) select 'adult cow without birth date: no calf plan, 8 routines',
  not exists (select 1 from tk where tag = 'COW-NB' and (title like '%calf%' or title like 'Heifer%'))
  and (select count(*) from tk where tag = 'COW-NB' and source = 'template') = 8;
insert into public.__t (name, ok) select '3-year-old cow: 8 routines, mastitis test monthly',
  (select count(*) from tk where tag = 'COW-3Y' and source = 'template') = 8
  and exists (select 1 from tk where tag = 'COW-3Y' and title like 'Mastitis test%' and recur_days = 30);
insert into public.__t (name, ok) select 'heifer added at 5 months: S19 missed window skipped, adult FMD waits to 240 days',
  not exists (select 1 from tk where tag = 'HEIFER-5M' and title like 'Brucellosis%')
  and exists (select 1 from tk where tag = 'HEIFER-5M' and title = 'FMD vaccine' and due_date = current_date + 90);

-- Breeding predictions: cow served 10 days ago
insert into public.animal_records (farm_id, animal_id, record_type, record_date)
values ('00000000-0000-0000-0000-00000000fa01', '00000000-0000-0000-0000-0000000c0004', 'pregnancy', current_date - 10);
insert into public.__t (name, ok) select 'served cow: due 283 days after service',
  (select due_date from public.animals where tag = 'COW-3Y' and farm_id = '00000000-0000-0000-0000-00000000fa01') = current_date + 273;
insert into public.__t (name, ok) select 'served cow: heat check at 21 days with AM/PM advice, vet PD at 49 days',
  exists (select 1 from tk where tag = 'COW-3Y' and engine_key = 'heat_check' and due_date = current_date + 11 and notes like '%AM/PM%')
  and exists (select 1 from tk where tag = 'COW-3Y' and engine_key = 'preg_test' and due_date = current_date + 39);
insert into public.__t (name, ok) select 'served cow: dry off 60 days, steam up 28 days, calving pen 14 days before',
  exists (select 1 from tk where tag = 'COW-3Y' and engine_key = 'dry_off' and due_date = current_date + 213 and notes like '%60 days%')
  and exists (select 1 from tk where tag = 'COW-3Y' and engine_key = 'steam_up' and due_date = current_date + 245)
  and exists (select 1 from tk where tag = 'COW-3Y' and engine_key = 'birth_ready' and due_date = current_date + 259)
  and exists (select 1 from tk where tag = 'COW-3Y' and engine_key = 'birth_due' and due_date = current_date + 273 and notes like '%colostrum%');
insert into public.__t (name, ok) select 'served cow: no goat steps (clostridial booster)',
  not exists (select 1 from tk where tag = 'COW-3Y' and engine_key = 'prebirth_clostridial');

-- Cow that calved 20 days ago
insert into public.animal_records (farm_id, animal_id, record_type, record_date)
values ('00000000-0000-0000-0000-00000000fa01', '00000000-0000-0000-0000-0000000c0005', 'birth', current_date - 20);
insert into public.__t (name, ok) select 'calved cow: wean at 90 days and serve again from 60 days, with advice',
  exists (select 1 from tk where tag = 'COW-CALVED' and engine_key = 'wean' and due_date = current_date + 70 and notes like '%12 weeks%')
  and exists (select 1 from tk where tag = 'COW-CALVED' and engine_key = 'heat' and due_date = current_date + 40 and notes like '%50-75 days%')
  and not exists (select 1 from tk where tag = 'COW-CALVED' and engine_key = 'flush');

-- A recorded vaccine ticks off the reminder
insert into public.animal_records (farm_id, animal_id, record_type, product, record_date)
values ('00000000-0000-0000-0000-00000000fa01', '00000000-0000-0000-0000-0000000c0003', 'vaccination', 'FMD', current_date);
insert into public.__t (name, ok) select 'recorded FMD closes the reminder; next one in 182 days',
  exists (select 1 from tk where tag = 'COW-NB' and title = 'FMD vaccine' and status = 'done')
  and exists (select 1 from tk where tag = 'COW-NB' and title = 'FMD vaccine' and status = 'pending' and due_date = current_date + 182);

select n, ok, name from public.__t order by n;
rollback;
