-- Tests: a vaccination/deworming record closes the matching reminder and moves the next one.
-- One transaction, rolled back. Run with psql or paste into the SQL editor.
begin;

create table public.__t (n serial, name text, ok boolean);
grant insert, select on public.__t to authenticated;
grant usage on sequence public.__t_n_seq to authenticated;

insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, raw_app_meta_data, created_at, updated_at) values
 ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
  'farmer@t.ug', '{"role":"farmer","full_name":"Farmer","district":"Bushenyi"}', '{}', now(), now());
insert into public.farms (id, owner_id, name, district)
values ('00000000-0000-0000-0000-00000000fa01', '00000000-0000-0000-0000-0000000000f1', 'Test farm', 'Bushenyi');
insert into public.animals (id, farm_id, species, tag, sex) values
 ('00000000-0000-0000-0000-0000000a0001', '00000000-0000-0000-0000-00000000fa01', 'Goat', 'G1', 'female'),
 ('00000000-0000-0000-0000-0000000a0002', '00000000-0000-0000-0000-00000000fa01', 'Goat', 'G2', 'female');
insert into public.animals (id, farm_id, species, tag, flock_size, birth_date) values
 ('00000000-0000-0000-0000-0000000a0003', '00000000-0000-0000-0000-00000000fa01', 'Broilers', 'B1', 100, current_date - 6);

create temp view tk as select a.tag, t.* from public.tasks t join public.animals a on a.id = t.animal_id
  where a.farm_id = '00000000-0000-0000-0000-00000000fa01';
create temp view rc as select a.tag, r.* from public.animal_records r join public.animals a on a.id = r.animal_id
  where a.farm_id = '00000000-0000-0000-0000-00000000fa01';

grant select on tk, rc to authenticated;

-- Act as the farmer (row level security on).
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f1","role":"authenticated"}', true);

-- 1. Recording "ppr" today closes the PPR reminder (due in 14 days) and plans the next from today.
insert into public.animal_records (farm_id, animal_id, record_type, product, record_date)
values ('00000000-0000-0000-0000-00000000fa01', '00000000-0000-0000-0000-0000000a0001', 'vaccination', 'ppr', current_date);
insert into public.__t (name, ok) select 'PPR record closes the PPR reminder',
  exists (select 1 from tk where tag = 'G1' and title = 'PPR vaccine' and status = 'done');
insert into public.__t (name, ok) select 'next PPR counted from the vaccination date (1 year)',
  exists (select 1 from tk where tag = 'G1' and title = 'PPR vaccine' and status = 'pending' and due_date = current_date + 365);
insert into public.__t (name, ok) select 'other vaccines stay pending',
  exists (select 1 from tk where tag = 'G1' and title like 'Clostridial%' and status = 'pending' and due_date = current_date + 14);
insert into public.__t (name, ok) select 'record is linked to the reminder, no duplicate record',
  (select count(*) from rc where tag = 'G1' and record_type = 'vaccination') = 1
  and (select task_id from rc where tag = 'G1' and record_type = 'vaccination') =
      (select id from tk where tag = 'G1' and title = 'PPR vaccine' and status = 'done');

-- 2. Deworming given 10 days ago (any dewormer name) closes the deworming reminder; next in 80 days.
insert into public.animal_records (farm_id, animal_id, record_type, product, record_date)
values ('00000000-0000-0000-0000-00000000fa01', '00000000-0000-0000-0000-0000000a0002', 'deworming', 'Albendazole', current_date - 10);
insert into public.__t (name, ok) select 'deworming record closes the reminder; next 3 months after it was given',
  exists (select 1 from tk where tag = 'G2' and title = 'Deworm' and status = 'done')
  and exists (select 1 from tk where tag = 'G2' and title = 'Deworm' and status = 'pending' and due_date = current_date + 80);

-- 3. A vaccine with no matching reminder closes nothing.
insert into public.animal_records (farm_id, animal_id, record_type, product, record_date)
values ('00000000-0000-0000-0000-00000000fa01', '00000000-0000-0000-0000-0000000a0002', 'vaccination', 'rabies', current_date);
insert into public.__t (name, ok) select 'unrelated vaccine closes nothing',
  not exists (select 1 from tk where tag = 'G2' and task_type = 'vaccination' and status = 'done')
  and (select task_id from rc where tag = 'G2' and product = 'rabies') is null;

-- 4. An old record (a year ago) does not close this year's reminder.
insert into public.animal_records (farm_id, animal_id, record_type, product, record_date)
values ('00000000-0000-0000-0000-00000000fa01', '00000000-0000-0000-0000-0000000a0002', 'vaccination', 'PPR', current_date - 365);
insert into public.__t (name, ok) select 'last year''s record leaves this year''s reminder pending',
  exists (select 1 from tk where tag = 'G2' and title = 'PPR vaccine' and status = 'pending' and due_date = current_date + 14);

-- 5. Ticking a reminder DONE still logs one record, linked to it.
update public.tasks set status = 'done'
 where animal_id = '00000000-0000-0000-0000-0000000a0002' and title like 'Clostridial%' and status = 'pending';
insert into public.__t (name, ok) select 'ticking DONE logs one linked record',
  (select count(*) from rc r join tk t on t.id = r.task_id where r.tag = 'G2' and t.title like 'Clostridial%') = 1;

-- 6. Poultry: recording "gumboro" closes the nearest Gumboro reminder only.
insert into public.animal_records (farm_id, animal_id, record_type, product, record_date)
values ('00000000-0000-0000-0000-00000000fa01', '00000000-0000-0000-0000-0000000a0003', 'vaccination', 'Gumboro', current_date);
insert into public.__t (name, ok) select 'Gumboro record closes one Gumboro reminder, the nearest',
  (select count(*) from tk where tag = 'B1' and status = 'done') = 1
  and exists (select 1 from tk where tag = 'B1' and status = 'done' and (lower(title) like '%gumboro%' or lower(coalesce(product,'')) like '%gumboro%'))
  and (select min(abs(due_date - current_date)) from tk where tag = 'B1' and (lower(title) like '%gumboro%' or lower(coalesce(product,'')) like '%gumboro%'))
      = (select abs(due_date - current_date) from tk where tag = 'B1' and status = 'done');

reset role;
select n, ok, name from public.__t order by n;
rollback;
