-- Private schema for helper functions (not exposed through the Data API)
create schema if not exists private;
grant usage on schema private to authenticated;

create type public.user_role as enum ('admin', 'vet', 'farmer');

-- ---------------------------------------------------------------- tables
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  role public.user_role not null default 'farmer',
  full_name text,
  phone text,
  district text,
  vet_status text check (vet_status in ('pending', 'approved', 'rejected')),
  license_number text,
  education text,
  experience_years int check (experience_years >= 0),
  created_at timestamptz not null default now()
);

create table public.animals (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  species text not null check (species in ('Cattle', 'Goat', 'Sheep', 'Pig', 'Poultry')),
  tag text not null default 'No tag',
  flock_size int not null default 1 check (flock_size > 0),
  photo_path text,
  created_at timestamptz not null default now()
);

create table public.cases (
  id uuid primary key default gen_random_uuid(),
  farmer_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  animal_id uuid not null references public.animals(id) on delete cascade,
  signs text not null,
  status text not null default 'open' check (status in ('open', 'taken', 'resolved')),
  vet_id uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.animal_events (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  animal_id uuid references public.animals(id) on delete set null,
  event_type text not null check (event_type in ('birth', 'death')),
  count int not null default 1 check (count > 0),
  event_date date not null default current_date,
  notes text,
  created_at timestamptz not null default now()
);

create index animals_owner_id_idx on public.animals(owner_id);
create index cases_farmer_id_idx on public.cases(farmer_id);
create index cases_vet_id_idx on public.cases(vet_id);
create index cases_animal_id_idx on public.cases(animal_id);
create index cases_status_idx on public.cases(status);
create index animal_events_owner_id_idx on public.animal_events(owner_id);
create index animal_events_animal_id_idx on public.animal_events(animal_id);

-- ---------------------------------------------------------------- helpers
create function private.is_admin() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.profiles
    where id = (select auth.uid()) and role = 'admin'
  );
$$;

create function private.is_approved_vet() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.profiles
    where id = (select auth.uid()) and role = 'vet' and vet_status = 'approved'
  );
$$;

revoke all on function private.is_admin() from public;
revoke all on function private.is_approved_vet() from public;
grant execute on function private.is_admin() to authenticated;
grant execute on function private.is_approved_vet() to authenticated;

-- New sign-ups get a profile. Only 'vet' or 'farmer' can be chosen; never admin.
create function private.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  r public.user_role;
begin
  r := case when new.raw_user_meta_data ->> 'role' = 'vet'
            then 'vet'::public.user_role
            else 'farmer'::public.user_role end;
  insert into public.profiles (id, role, full_name, phone, district, vet_status)
  values (
    new.id, r,
    new.raw_user_meta_data ->> 'full_name',
    new.raw_user_meta_data ->> 'phone',
    new.raw_user_meta_data ->> 'district',
    case when r = 'vet' then 'pending' end
  );
  return new;
end;
$$;
revoke all on function private.handle_new_user() from public;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function private.handle_new_user();

-- Users cannot change their own role or approval status.
create function private.guard_profile_update() returns trigger
language plpgsql set search_path = '' as $$
begin
  if current_user = 'authenticated' and not private.is_admin() then
    if new.role is distinct from old.role
       or new.vet_status is distinct from old.vet_status
       or new.id is distinct from old.id then
      raise exception 'Only an admin can change role or approval status';
    end if;
  end if;
  return new;
end;
$$;

create trigger profiles_guard
  before update on public.profiles
  for each row execute function private.guard_profile_update();

-- Vets may only take/resolve cases; they cannot rewrite the farmer's report.
create function private.guard_case_update() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  if current_user = 'authenticated' and not private.is_admin() then
    if new.farmer_id is distinct from old.farmer_id
       or new.animal_id is distinct from old.animal_id
       or new.signs is distinct from old.signs
       or new.created_at is distinct from old.created_at then
      raise exception 'Only the case status and assigned vet can be changed';
    end if;
  end if;
  return new;
end;
$$;

create trigger cases_guard
  before update on public.cases
  for each row execute function private.guard_case_update();

-- ---------------------------------------------------------------- RLS
alter table public.profiles enable row level security;
alter table public.animals enable row level security;
alter table public.cases enable row level security;
alter table public.animal_events enable row level security;

-- profiles
create policy "Read own, admin reads all, approved vets read farmers"
  on public.profiles for select to authenticated
  using (
    id = (select auth.uid())
    or (select private.is_admin())
    or (role = 'farmer' and (select private.is_approved_vet()))
  );

create policy "Users update own profile"
  on public.profiles for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

create policy "Admins update any profile"
  on public.profiles for update to authenticated
  using ((select private.is_admin()))
  with check ((select private.is_admin()));

-- animals
create policy "Owner, admin and approved vets read animals"
  on public.animals for select to authenticated
  using (
    owner_id = (select auth.uid())
    or (select private.is_admin())
    or (select private.is_approved_vet())
  );

create policy "Owner adds animals"
  on public.animals for insert to authenticated
  with check (owner_id = (select auth.uid()));

create policy "Owner updates animals"
  on public.animals for update to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

create policy "Owner deletes animals"
  on public.animals for delete to authenticated
  using (owner_id = (select auth.uid()));

-- cases
create policy "Farmer, admin, and vets read relevant cases"
  on public.cases for select to authenticated
  using (
    farmer_id = (select auth.uid())
    or (select private.is_admin())
    or ((select private.is_approved_vet())
        and (status = 'open' or vet_id = (select auth.uid())))
  );

create policy "Farmer reports a sick animal they own"
  on public.cases for insert to authenticated
  with check (
    farmer_id = (select auth.uid())
    and status = 'open'
    and vet_id is null
    and exists (
      select 1 from public.animals a
      where a.id = animal_id and a.owner_id = (select auth.uid())
    )
  );

create policy "Approved vets take open cases or update their own"
  on public.cases for update to authenticated
  using (
    (select private.is_approved_vet())
    and (status = 'open' or vet_id = (select auth.uid()))
  )
  with check (
    (select private.is_approved_vet())
    and vet_id = (select auth.uid())
  );

create policy "Admins update any case"
  on public.cases for update to authenticated
  using ((select private.is_admin()))
  with check ((select private.is_admin()));

create policy "Farmer withdraws own open case"
  on public.cases for delete to authenticated
  using (farmer_id = (select auth.uid()) and status = 'open');

-- animal_events
create policy "Owner, admin and approved vets read events"
  on public.animal_events for select to authenticated
  using (
    owner_id = (select auth.uid())
    or (select private.is_admin())
    or (select private.is_approved_vet())
  );

create policy "Owner adds events"
  on public.animal_events for insert to authenticated
  with check (owner_id = (select auth.uid()));

create policy "Owner updates events"
  on public.animal_events for update to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

create policy "Owner deletes events"
  on public.animal_events for delete to authenticated
  using (owner_id = (select auth.uid()));

-- ---------------------------------------------------------------- Data API access
-- Signed-in users only; nothing for anonymous visitors.
revoke all on public.profiles, public.animals, public.cases, public.animal_events from anon;
grant select, update on public.profiles to authenticated;
grant select, insert, update, delete on public.animals, public.cases, public.animal_events to authenticated;

-- ---------------------------------------------------------------- photo storage
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('animal-photos', 'animal-photos', false, 5242880,
        array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;

create policy "Animal photos: owner, admin and approved vets read"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'animal-photos'
    and ((storage.foldername(name))[1] = (select auth.uid())::text
         or (select private.is_admin())
         or (select private.is_approved_vet()))
  );

create policy "Animal photos: owner uploads to own folder"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'animal-photos'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

create policy "Animal photos: owner replaces own files"
  on storage.objects for update to authenticated
  using (bucket_id = 'animal-photos' and (storage.foldername(name))[1] = (select auth.uid())::text)
  with check (bucket_id = 'animal-photos' and (storage.foldername(name))[1] = (select auth.uid())::text);

create policy "Animal photos: owner deletes own files"
  on storage.objects for delete to authenticated
  using (bucket_id = 'animal-photos' and (storage.foldername(name))[1] = (select auth.uid())::text);
