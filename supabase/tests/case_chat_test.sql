-- Tests for case details and the farmer-vet chat. One transaction, everything rolled back.
-- Run with: psql "$DB_URL" -f supabase/tests/case_chat_test.sql   (or paste into the SQL editor)
begin;
create table public.__t (n serial, name text, ok boolean);
grant insert, select on public.__t to authenticated;
grant usage on sequence public.__t_n_seq to authenticated;

insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, raw_app_meta_data, created_at, updated_at) values
 ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'owner@t.ug', '{"role":"farmer","full_name":"Owner","district":"Bushenyi","farm_name":"Test farm","village":"Kyabugimbi"}', '{}', now(), now()),
 ('00000000-0000-0000-0000-0000000000f2', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'worker@t.ug', '{"role":"farmer","full_name":"Worker","district":"Bushenyi"}', '{}', now(), now()),
 ('00000000-0000-0000-0000-0000000000f3', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'stranger@t.ug', '{"role":"farmer","full_name":"Stranger","district":"Bushenyi"}', '{}', now(), now()),
 ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'v1@t.ug', '{"role":"vet","full_name":"Vet One","district":"Bushenyi"}', '{}', now(), now()),
 ('00000000-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'v2@t.ug', '{"role":"vet","full_name":"Vet Two","district":"Bushenyi"}', '{}', now(), now());
update public.profiles set vet_status = 'approved' where role = 'vet';
update public.profiles set available = false where id = '00000000-0000-0000-0000-0000000000a2'; -- Vet One gets the case
insert into public.farm_workers (farm_id, worker_id) select id, '00000000-0000-0000-0000-0000000000f2' from public.farms where owner_id = '00000000-0000-0000-0000-0000000000f1';
insert into public.animals (id, farm_id, owner_id, species, tag)
  select '00000000-0000-0000-0000-0000000000c1', id, owner_id, 'Cattle', 'C1' from public.farms where owner_id = '00000000-0000-0000-0000-0000000000f1';

-- Worker reports with details
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f2","role":"authenticated"}', true);
insert into public.cases (id, animal_id, signs, reporter_id, status, symptoms, started, animals_affected, treatment_given)
values ('00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-0000000000c1', 'Not eating', '00000000-0000-0000-0000-0000000000f2', 'open',
        '{Fever,"Not eating"}', '1-2 days', 1, 'Gave dewormer yesterday');
insert into public.case_messages (case_id, kind, body) values ('00000000-0000-0000-0000-0000000000d1', 'text', 'She is lying down a lot');
insert into public.__t (name, ok) select 'worker who reported can send a message', true;
insert into public.case_messages (case_id, kind, media_path, duration_seconds) values ('00000000-0000-0000-0000-0000000000d1', 'audio', '00000000-0000-0000-0000-0000000000d1/voice1.m4a', 12);
insert into public.__t (name, ok) select 'and a voice note in the case folder', true;
do $$ begin
  insert into public.case_messages (case_id, kind, media_path) values ('00000000-0000-0000-0000-0000000000d1', 'image', 'someone-else/x.jpg');
  insert into public.__t (name, ok) values ('media must be in the case''s own folder', false);
exception when others then insert into public.__t (name, ok) values ('media must be in the case''s own folder', true); end $$;
do $$ begin
  insert into public.case_messages (case_id, kind, body) values ('00000000-0000-0000-0000-0000000000d1', 'text', '   ');
  insert into public.__t (name, ok) values ('empty text messages are refused', false);
exception when others then insert into public.__t (name, ok) values ('empty text messages are refused', true); end $$;
do $$ begin
  insert into public.case_messages (case_id, sender_id, kind, body) values ('00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-0000000000a1', 'text', 'fake');
  insert into public.__t (name, ok) values ('nobody can send as someone else', false);
exception when others then insert into public.__t (name, ok) values ('nobody can send as someone else', true); end $$;

-- Owner reads it
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f1","role":"authenticated"}', true);
insert into public.__t (name, ok) select 'farm owner reads the chat', (select count(*) = 2 from public.case_messages);
insert into public.__t (name, ok) select 'farm owner may open the voice note file', private.can_access_case_path('00000000-0000-0000-0000-0000000000d1/voice1.m4a');

-- Stranger
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f3","role":"authenticated"}', true);
insert into public.__t (name, ok) select 'another farmer cannot read it', (select count(*) = 0 from public.case_messages);
insert into public.__t (name, ok) select 'or open its files', not private.can_access_case_path('00000000-0000-0000-0000-0000000000d1/voice1.m4a');
do $$ begin
  insert into public.case_messages (case_id, kind, body) values ('00000000-0000-0000-0000-0000000000d1', 'text', 'hi');
  insert into public.__t (name, ok) values ('or write in it', false);
exception when others then insert into public.__t (name, ok) values ('or write in it', true); end $$;

-- Assigned vet
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);
insert into public.__t (name, ok) select 'assigned vet sees the farmer''s details',
  (select symptoms = '{Fever,"Not eating"}' and started = '1-2 days' and treatment_given like 'Gave dewormer%' from public.cases where id = '00000000-0000-0000-0000-0000000000d1');
insert into public.__t (name, ok) select 'assigned vet reads the chat before accepting', (select count(*) = 2 from public.case_messages);
insert into public.case_messages (case_id, kind, body) values ('00000000-0000-0000-0000-0000000000d1', 'text', 'Take her temperature please');
insert into public.__t (name, ok) select 'and replies', true;
do $$ begin
  update public.cases set symptoms = '{}' where id = '00000000-0000-0000-0000-0000000000d1';
  insert into public.__t (name, ok) values ('vet cannot change the farmer''s report', false);
exception when others then insert into public.__t (name, ok) values ('vet cannot change the farmer''s report', true); end $$;

-- Other vet (not assigned)
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}', true);
insert into public.__t (name, ok) select 'a vet not on the case cannot read the chat', (select count(*) = 0 from public.case_messages);

-- Vet One passes on: Vet Two gets the case and the chat; Vet One loses it
reset role;
update public.profiles set available = true where id = '00000000-0000-0000-0000-0000000000a2';
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);
select public.decline_case('00000000-0000-0000-0000-0000000000d1');
insert into public.__t (name, ok) select 'after passing on, the vet no longer sees the chat', (select count(*) = 0 from public.case_messages);
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}', true);
insert into public.__t (name, ok) select 'the next vet sees the whole conversation', (select count(*) = 3 from public.case_messages);

reset role;
insert into public.__t (name, ok) select 'case shows the latest message time and sender',
  (select last_message_at is not null and last_message_by = '00000000-0000-0000-0000-0000000000a1' from public.cases where id = '00000000-0000-0000-0000-0000000000d1');
insert into public.__t (name, ok) select 'messages are live (realtime)',
  exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and tablename = 'case_messages');
insert into public.__t (name, ok) select 'media bucket is private', (select not public from storage.buckets where id = 'case-media');

select (select count(*) filter (where ok) from public.__t) || ' of ' || (select count(*) from public.__t) || ' passed' as summary,
       json_agg(json_build_object('n', n, 'ok', ok, 'test', name) order by n) as results from public.__t;
rollback;
