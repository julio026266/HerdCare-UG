-- Case details from the farmer, and a chat (text, voice notes, photos) between the farmer's side
-- and the vet on each case.

-- 1. What the farmer tells the vet when reporting ------------------------------------------
alter table public.cases
  add column symptoms text[] not null default '{}',
  add column started text check (started in ('today', '1-2 days', '3-7 days', 'over a week')),
  add column animals_affected integer check (animals_affected between 1 and 100000),
  add column treatment_given text check (length(treatment_given) <= 1000),
  add column last_message_at timestamptz,
  add column last_message_by uuid references public.profiles(id) on delete set null;

create index cases_last_message_by_idx on public.cases (last_message_by);

-- The farmer's report can't be rewritten by vets (status and the handling vet only).
create or replace function private.guard_case_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  if current_user = 'authenticated' and not private.is_admin() then
    if new.farmer_id is distinct from old.farmer_id
       or new.animal_id is distinct from old.animal_id
       or new.signs is distinct from old.signs
       or new.reporter_id is distinct from old.reporter_id
       or new.is_emergency is distinct from old.is_emergency
       or new.lat is distinct from old.lat
       or new.lng is distinct from old.lng
       or new.created_at is distinct from old.created_at
       or new.farm_id is distinct from old.farm_id
       or new.district is distinct from old.district
       or new.assigned_vet_id is distinct from old.assigned_vet_id
       or new.assigned_at is distinct from old.assigned_at
       or new.assignment is distinct from old.assignment
       or new.declined_by is distinct from old.declined_by
       or new.symptoms is distinct from old.symptoms
       or new.started is distinct from old.started
       or new.animals_affected is distinct from old.animals_affected
       or new.treatment_given is distinct from old.treatment_given
       or new.last_message_at is distinct from old.last_message_at
       or new.last_message_by is distinct from old.last_message_by then
      raise exception 'Only the case status and the vet handling it can be changed';
    end if;
  end if;
  return new;
end;
$$;

-- 2. Who takes part in a case's chat -------------------------------------------------------
-- The farm's people (owner, reporter, workers), the vet handling it, the vet it is waiting for,
-- any approved vet while the case is open to all vets, and admins.
create or replace function private.can_access_case(c uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.cases k
     where k.id = c
       and (k.farmer_id = (select auth.uid())
            or k.reporter_id = (select auth.uid())
            or private.can_access_animal(k.animal_id)
            or k.vet_id = (select auth.uid())
            or (k.status = 'open' and k.vet_id is null and k.assigned_vet_id = (select auth.uid()))
            or (k.status = 'open' and k.vet_id is null and k.assigned_vet_id is null and private.is_approved_vet())
            or private.is_admin())
  )
$$;

-- Storage paths are '<case id>/<file>'.
create or replace function private.can_access_case_path(p text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select case
           when (storage.foldername(p))[1] ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
             then private.can_access_case(((storage.foldername(p))[1])::uuid)
           else false
         end
$$;

-- 3. Messages -------------------------------------------------------------------------------
create table public.case_messages (
  id uuid primary key default gen_random_uuid(),
  case_id uuid not null references public.cases(id) on delete cascade,
  sender_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  kind text not null check (kind in ('text', 'audio', 'image')),
  body text check (length(body) <= 4000),
  media_path text,
  duration_seconds integer check (duration_seconds between 0 and 600),
  created_at timestamptz not null default now(),
  check (coalesce((kind = 'text' and length(btrim(body)) > 0) or (kind in ('audio', 'image') and media_path is not null), false))
);

create index case_messages_case_created_idx on public.case_messages (case_id, created_at);
create index case_messages_sender_id_idx on public.case_messages (sender_id);

alter table public.case_messages enable row level security;

create policy "Case participants read messages" on public.case_messages for select to authenticated
  using (private.can_access_case(case_id));

create policy "Case participants send messages" on public.case_messages for insert to authenticated
  with check (
    sender_id = (select auth.uid())
    and private.can_access_case(case_id)
    and (media_path is null or media_path like case_id::text || '/%')
  );

grant select, insert on public.case_messages to authenticated;
revoke all on public.case_messages from anon;

-- Keep the case's latest-message time, for "new message" badges.
create or replace function private.note_case_message()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.cases
     set last_message_at = new.created_at, last_message_by = new.sender_id
   where id = new.case_id;
  return new;
end;
$$;

create trigger case_messages_note
  after insert on public.case_messages
  for each row execute function private.note_case_message();

revoke all on function private.note_case_message() from public, anon, authenticated;

-- Live updates in the chat screen.
do $$
begin
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    create publication supabase_realtime;
  end if;
end $$;
alter publication supabase_realtime add table public.case_messages;

-- 4. Voice notes and photos ----------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('case-media', 'case-media', false, 10485760,
        array['image/jpeg', 'image/png', 'image/webp',
              'audio/mp4', 'audio/m4a', 'audio/x-m4a', 'audio/aac', 'audio/mpeg', 'audio/ogg',
              'audio/webm', 'audio/wav']);

create policy "Case media: participants read" on storage.objects for select to authenticated
  using (bucket_id = 'case-media' and private.can_access_case_path(name));

create policy "Case media: participants upload" on storage.objects for insert to authenticated
  with check (bucket_id = 'case-media' and private.can_access_case_path(name));
