-- Tests for location-based vet allocation. Runs in one transaction and rolls everything back.
-- Run with: psql "$DB_URL" -f supabase/tests/vet_allocation_test.sql   (or paste into the SQL editor)
begin;

create table public.__t (n serial, name text, ok boolean);
grant insert, select on public.__t to authenticated;
grant usage on sequence public.__t_n_seq to authenticated;

-- People: 1 farmer, vets in Bushenyi (2 approved, 1 pending, 1 away), Mbarara (covers Bushenyi), Gulu.
insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, raw_app_meta_data, created_at, updated_at) values
 ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'farmer@t.ug', '{"role":"farmer","full_name":"Farmer","district":"bushenyi"}', '{}', now(), now()),
 ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'v1@t.ug', '{"role":"vet","full_name":"Vet One","district":"Bushenyi"}', '{}', now(), now()),
 ('00000000-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'v2@t.ug', '{"role":"vet","full_name":"Vet Two","district":"Bushenyi"}', '{}', now(), now()),
 ('00000000-0000-0000-0000-0000000000a3', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'v3@t.ug', '{"role":"vet","full_name":"Vet Mbarara","district":"Mbarara"}', '{}', now(), now()),
 ('00000000-0000-0000-0000-0000000000a4', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'v4@t.ug', '{"role":"vet","full_name":"Vet Gulu","district":"gulu"}', '{}', now(), now()),
 ('00000000-0000-0000-0000-0000000000a5', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'v5@t.ug', '{"role":"vet","full_name":"Vet Pending","district":"Bushenyi"}', '{}', now(), now()),
 ('00000000-0000-0000-0000-0000000000a6', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'v6@t.ug', '{"role":"vet","full_name":"Vet Away","district":"Bushenyi"}', '{}', now(), now());

update public.profiles set vet_status = 'approved'
 where id in ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a2',
              '00000000-0000-0000-0000-0000000000a3', '00000000-0000-0000-0000-0000000000a4',
              '00000000-0000-0000-0000-0000000000a6');
update public.profiles set service_districts = '{bushenyi, Nowhere}' where id = '00000000-0000-0000-0000-0000000000a3';
update public.profiles set available = false where id = '00000000-0000-0000-0000-0000000000a6';

insert into public.__t (name, ok) select 'district names are matched to the list (gulu -> Gulu)',
  (select district from public.profiles where id = '00000000-0000-0000-0000-0000000000a4') = 'Gulu';
insert into public.__t (name, ok) select 'unknown covered districts are dropped',
  (select service_districts from public.profiles where id = '00000000-0000-0000-0000-0000000000a3') = '{Bushenyi}';

do $$ begin
  insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, raw_app_meta_data, created_at, updated_at)
  values ('00000000-0000-0000-0000-0000000000a9', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
          'v9@t.ug', '{"role":"vet","full_name":"No district"}', '{}', now(), now());
  insert into public.__t (name, ok) values ('a vet cannot sign up without a district', false);
exception when others then
  insert into public.__t (name, ok) values ('a vet cannot sign up without a district', true);
end $$;

-- Farmer creates a farm and animals ---------------------------------------------------------
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f1","role":"authenticated"}', true);

do $$ begin
  insert into public.farms (id, owner_id, name, district) values
    ('00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000f1', 'Bad farm', 'Atlantis');
  insert into public.__t (name, ok) values ('a farm needs a real district', false);
exception when others then
  insert into public.__t (name, ok) values ('a farm needs a real district', true);
end $$;

insert into public.farms (id, owner_id, name, district, village) values
  ('00000000-0000-0000-0000-0000000000b2', '00000000-0000-0000-0000-0000000000f1', 'Test farm', ' bushenyi ', 'Kyabugimbi');
insert into public.__t (name, ok) select 'farm district saved as Bushenyi',
  (select district from public.farms where id = '00000000-0000-0000-0000-0000000000b2') = 'Bushenyi';

insert into public.animals (id, farm_id, owner_id, species, tag) values
  ('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000000b2', '00000000-0000-0000-0000-0000000000f1', 'Cattle', 'C1'),
  ('00000000-0000-0000-0000-0000000000c2', '00000000-0000-0000-0000-0000000000b2', '00000000-0000-0000-0000-0000000000f1', 'Goat', 'G1');

insert into public.cases (id, animal_id, signs, reporter_id, status) values
  ('00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-0000000000c1', 'not eating', '00000000-0000-0000-0000-0000000000f1', 'open');
insert into public.cases (id, animal_id, signs, reporter_id, status, is_emergency) values
  ('00000000-0000-0000-0000-0000000000d2', '00000000-0000-0000-0000-0000000000c2', 'collapsed', '00000000-0000-0000-0000-0000000000f1', 'open', true);

insert into public.__t (name, ok) select 'case 1 goes to an approved, available Bushenyi vet',
  (select assigned_vet_id in ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a2')
          and assignment = 'district' and district = 'Bushenyi' and farm_id = '00000000-0000-0000-0000-0000000000b2'
     from public.cases where id = '00000000-0000-0000-0000-0000000000d1');
insert into public.__t (name, ok) select 'case 2 goes to the other Bushenyi vet (fewest open cases)',
  (select count(distinct assigned_vet_id) = 2 from public.cases);
insert into public.__t (name, ok) select 'farmer sees which vet the case went to',
  (select count(*) = 2 from public.cases c join public.profiles p on p.id = c.assigned_vet_id);

-- Remember who got case 1
create temp table who on commit drop as
  select assigned_vet_id as first_vet,
         case when assigned_vet_id = '00000000-0000-0000-0000-0000000000a1'
              then '00000000-0000-0000-0000-0000000000a2'::uuid
              else '00000000-0000-0000-0000-0000000000a1'::uuid end as second_vet
    from public.cases where id = '00000000-0000-0000-0000-0000000000d1';
grant select on who to authenticated;

with u as (update public.cases set assigned_vet_id = null where id = '00000000-0000-0000-0000-0000000000d1' returning 1)
insert into public.__t (name, ok) select 'farmer cannot reroute a case', (select count(*) = 0 from u);

-- Gulu vet ------------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a4","role":"authenticated"}', true);
insert into public.__t (name, ok) select 'Gulu vet does not see Bushenyi cases', (select count(*) = 0 from public.cases);

-- The other Bushenyi vet cannot see or take case 1 ----------------------------------------
select set_config('request.jwt.claims', json_build_object('sub', (select second_vet from who), 'role', 'authenticated')::text, true);
insert into public.__t (name, ok) select 'other vet does not see case 1',
  (select count(*) = 0 from public.cases where id = '00000000-0000-0000-0000-0000000000d1');
with u as (update public.cases set vet_id = (select second_vet from who), status = 'taken'
            where id = '00000000-0000-0000-0000-0000000000d1' returning 1)
insert into public.__t (name, ok) select 'other vet cannot take case 1', (select count(*) = 0 from u);

do $$ begin
  perform public.decline_case('00000000-0000-0000-0000-0000000000d1');
  insert into public.__t (name, ok) values ('only the assigned vet can decline', false);
exception when others then
  insert into public.__t (name, ok) values ('only the assigned vet can decline', true);
end $$;

-- Assigned vet declines: goes to the other Bushenyi vet, then Mbarara (covers Bushenyi), then everyone
select set_config('request.jwt.claims', json_build_object('sub', (select first_vet from who), 'role', 'authenticated')::text, true);
insert into public.__t (name, ok) select 'assigned vet sees case 1',
  (select count(*) = 1 from public.cases where id = '00000000-0000-0000-0000-0000000000d1');
do $$ begin
  update public.cases set assigned_vet_id = '00000000-0000-0000-0000-0000000000a4'
   where id = '00000000-0000-0000-0000-0000000000d1';
  insert into public.__t (name, ok) values ('assigned vet cannot hand the case to a vet of their choice', false);
exception when others then
  insert into public.__t (name, ok) values ('assigned vet cannot hand the case to a vet of their choice', true);
end $$;
select public.decline_case('00000000-0000-0000-0000-0000000000d1');

reset role;
insert into public.__t (name, ok) select 'declined case goes to the other Bushenyi vet',
  (select assigned_vet_id = (select second_vet from who) and assignment = 'district'
     from public.cases where id = '00000000-0000-0000-0000-0000000000d1');
set local role authenticated;

select set_config('request.jwt.claims', json_build_object('sub', (select second_vet from who), 'role', 'authenticated')::text, true);
select public.decline_case('00000000-0000-0000-0000-0000000000d1');
reset role;
insert into public.__t (name, ok) select 'next it goes to the Mbarara vet who covers Bushenyi',
  (select assigned_vet_id = '00000000-0000-0000-0000-0000000000a3' and assignment = 'service_area'
     from public.cases where id = '00000000-0000-0000-0000-0000000000d1');
set local role authenticated;

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a3","role":"authenticated"}', true);
select public.decline_case('00000000-0000-0000-0000-0000000000d1');
reset role;
insert into public.__t (name, ok) select 'with no Western vet left, the case is open to all vets',
  (select assigned_vet_id is null and assignment = 'none'
     from public.cases where id = '00000000-0000-0000-0000-0000000000d1');
set local role authenticated;

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a4","role":"authenticated"}', true);
insert into public.__t (name, ok) select 'now the Gulu vet sees it',
  (select count(*) = 1 from public.cases where id = '00000000-0000-0000-0000-0000000000d1');
with u as (update public.cases set vet_id = '00000000-0000-0000-0000-0000000000a4', status = 'taken'
            where id = '00000000-0000-0000-0000-0000000000d1' returning 1)
insert into public.__t (name, ok) select 'and can take it', (select count(*) = 1 from u);

-- Pending vet sees nothing
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a5","role":"authenticated"}', true);
insert into public.__t (name, ok) select 'a vet waiting for approval sees no cases', (select count(*) = 0 from public.cases);

-- Unanswered emergency moves on after 15 minutes
reset role;
update public.cases set assigned_at = now() - interval '20 minutes' where id = '00000000-0000-0000-0000-0000000000d2';
create temp table before2 on commit drop as select assigned_vet_id from public.cases where id = '00000000-0000-0000-0000-0000000000d2';
select private.reassign_waiting_cases();
insert into public.__t (name, ok) select 'unanswered emergency moves to the next vet after 15 minutes',
  (select c.assigned_vet_id is distinct from b.assigned_vet_id and b.assigned_vet_id = any (c.declined_by)
     from public.cases c, before2 b where c.id = '00000000-0000-0000-0000-0000000000d2');
insert into public.__t (name, ok) select 'the reassignment job is scheduled every 5 minutes',
  exists (select 1 from cron.job where jobname = 'herdcare-reassign-cases' and schedule = '*/5 * * * *');

select (select count(*) filter (where ok) from public.__t) || ' of ' || (select count(*) from public.__t) || ' passed' as summary,
       json_agg(json_build_object('n', n, 'ok', ok, 'test', name) order by n) as results
  from public.__t;

rollback;
