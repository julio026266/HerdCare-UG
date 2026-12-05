-- Location-based vet allocation.
-- Farms and vets choose a district from the official list. A sick-animal report or emergency is
-- assigned automatically to an approved, available vet: same district first, then a vet who
-- covers that district, then the same region; the vet with the fewest open cases goes first.
-- The vet accepts (Handle) or declines; declined or unanswered cases move to the next vet
-- (emergencies after 15 minutes, other cases after 12 hours). With no vet left, the case is
-- open to every approved vet, as before.

-- 1. Districts --------------------------------------------------------------------------
create table public.districts (
  name text primary key,
  region text not null check (region in ('Central', 'Eastern', 'Northern', 'Western'))
);
alter table public.districts enable row level security;
create policy "Anyone reads districts" on public.districts for select to anon, authenticated using (true);
create policy "Admins add districts" on public.districts for insert to authenticated
  with check ((select private.is_admin()));
create policy "Admins edit districts" on public.districts for update to authenticated
  using ((select private.is_admin())) with check ((select private.is_admin()));
create policy "Admins remove districts" on public.districts for delete to authenticated
  using ((select private.is_admin()));
grant select on public.districts to anon, authenticated;
grant insert, update, delete on public.districts to authenticated;

insert into public.districts (name, region) values
  ('Abim', 'Northern'),
  ('Adjumani', 'Northern'),
  ('Agago', 'Northern'),
  ('Alebtong', 'Northern'),
  ('Amolatar', 'Northern'),
  ('Amudat', 'Northern'),
  ('Amuria', 'Eastern'),
  ('Amuru', 'Northern'),
  ('Apac', 'Northern'),
  ('Arua', 'Northern'),
  ('Budaka', 'Eastern'),
  ('Bududa', 'Eastern'),
  ('Bugiri', 'Eastern'),
  ('Bugweri', 'Eastern'),
  ('Buhweju', 'Western'),
  ('Buikwe', 'Central'),
  ('Bukedea', 'Eastern'),
  ('Bukomansimbi', 'Central'),
  ('Bukwo', 'Eastern'),
  ('Bulambuli', 'Eastern'),
  ('Buliisa', 'Western'),
  ('Bundibugyo', 'Western'),
  ('Bunyangabu', 'Western'),
  ('Bushenyi', 'Western'),
  ('Busia', 'Eastern'),
  ('Butaleja', 'Eastern'),
  ('Butambala', 'Central'),
  ('Butebo', 'Eastern'),
  ('Buvuma', 'Central'),
  ('Buyende', 'Eastern'),
  ('Dokolo', 'Northern'),
  ('Gomba', 'Central'),
  ('Gulu', 'Northern'),
  ('Hoima', 'Western'),
  ('Ibanda', 'Western'),
  ('Iganga', 'Eastern'),
  ('Isingiro', 'Western'),
  ('Jinja', 'Eastern'),
  ('Kaabong', 'Northern'),
  ('Kabale', 'Western'),
  ('Kabarole', 'Western'),
  ('Kaberamaido', 'Eastern'),
  ('Kagadi', 'Western'),
  ('Kakumiro', 'Western'),
  ('Kalaki', 'Eastern'),
  ('Kalangala', 'Central'),
  ('Kaliro', 'Eastern'),
  ('Kalungu', 'Central'),
  ('Kampala', 'Central'),
  ('Kamuli', 'Eastern'),
  ('Kamwenge', 'Western'),
  ('Kanungu', 'Western'),
  ('Kapchorwa', 'Eastern'),
  ('Kapelebyong', 'Eastern'),
  ('Karenga', 'Northern'),
  ('Kasanda', 'Central'),
  ('Kasese', 'Western'),
  ('Katakwi', 'Eastern'),
  ('Kayunga', 'Central'),
  ('Kazo', 'Western'),
  ('Kibaale', 'Western'),
  ('Kiboga', 'Central'),
  ('Kibuku', 'Eastern'),
  ('Kikuube', 'Western'),
  ('Kiruhura', 'Western'),
  ('Kiryandongo', 'Western'),
  ('Kisoro', 'Western'),
  ('Kitagwenda', 'Western'),
  ('Kitgum', 'Northern'),
  ('Koboko', 'Northern'),
  ('Kole', 'Northern'),
  ('Kotido', 'Northern'),
  ('Kumi', 'Eastern'),
  ('Kwania', 'Northern'),
  ('Kween', 'Eastern'),
  ('Kyankwanzi', 'Central'),
  ('Kyegegwa', 'Western'),
  ('Kyenjojo', 'Western'),
  ('Kyotera', 'Central'),
  ('Lamwo', 'Northern'),
  ('Lira', 'Northern'),
  ('Luuka', 'Eastern'),
  ('Luweero', 'Central'),
  ('Lwengo', 'Central'),
  ('Lyantonde', 'Central'),
  ('Madi-Okollo', 'Northern'),
  ('Manafwa', 'Eastern'),
  ('Maracha', 'Northern'),
  ('Masaka', 'Central'),
  ('Masindi', 'Western'),
  ('Mayuge', 'Eastern'),
  ('Mbale', 'Eastern'),
  ('Mbarara', 'Western'),
  ('Mitooma', 'Western'),
  ('Mityana', 'Central'),
  ('Moroto', 'Northern'),
  ('Moyo', 'Northern'),
  ('Mpigi', 'Central'),
  ('Mubende', 'Central'),
  ('Mukono', 'Central'),
  ('Nabilatuk', 'Northern'),
  ('Nakapiripirit', 'Northern'),
  ('Nakaseke', 'Central'),
  ('Nakasongola', 'Central'),
  ('Namayingo', 'Eastern'),
  ('Namisindwa', 'Eastern'),
  ('Namutumba', 'Eastern'),
  ('Napak', 'Northern'),
  ('Nebbi', 'Northern'),
  ('Ngora', 'Eastern'),
  ('Ntoroko', 'Western'),
  ('Ntungamo', 'Western'),
  ('Nwoya', 'Northern'),
  ('Obongi', 'Northern'),
  ('Omoro', 'Northern'),
  ('Otuke', 'Northern'),
  ('Oyam', 'Northern'),
  ('Pader', 'Northern'),
  ('Pakwach', 'Northern'),
  ('Pallisa', 'Eastern'),
  ('Rakai', 'Central'),
  ('Rubanda', 'Western'),
  ('Rubirizi', 'Western'),
  ('Rukiga', 'Western'),
  ('Rukungiri', 'Western'),
  ('Rwampara', 'Western'),
  ('Sembabule', 'Central'),
  ('Serere', 'Eastern'),
  ('Sheema', 'Western'),
  ('Sironko', 'Eastern'),
  ('Soroti', 'Eastern'),
  ('Terego', 'Northern'),
  ('Tororo', 'Eastern'),
  ('Wakiso', 'Central'),
  ('Yumbe', 'Northern'),
  ('Zombo', 'Northern');

create or replace function private.canonical_district(p text)
returns text
language sql
stable
security invoker
set search_path = ''
as $$
  select d.name from public.districts d where lower(d.name) = lower(btrim(p))
$$;

-- 2. Vets: home district, extra districts they cover, available for new cases ------------
alter table public.profiles
  add column service_districts text[] not null default '{}',
  add column available boolean not null default true;

create or replace function private.normalize_profile_districts()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
declare
  d text;
begin
  if new.district is not null and btrim(new.district) = '' then
    new.district := null;
  end if;
  if new.district is not null then
    d := private.canonical_district(new.district);
    if d is null then
      raise exception 'Choose your district from the list (% is not a district of Uganda)', new.district
        using errcode = '22023';
    end if;
    new.district := d;
  end if;
  new.service_districts := coalesce((
    select array_agg(distinct c order by c)
      from unnest(new.service_districts) s
      cross join lateral (select private.canonical_district(s) as c) x
     where x.c is not null and x.c is distinct from new.district), '{}');
  if new.role = 'vet' and new.district is null then
    raise exception 'Vets must choose the district they work in' using errcode = '22023';
  end if;
  return new;
end;
$$;

create trigger profiles_districts
  before insert or update of district, service_districts, role on public.profiles
  for each row execute function private.normalize_profile_districts();

-- 3. Farms: district from the list (required) ---------------------------------------------
create or replace function private.normalize_farm_district()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
declare
  d text := private.canonical_district(new.district);
begin
  if d is null then
    raise exception 'Choose the farm''s district from the list' using errcode = '22023';
  end if;
  new.district := d;
  return new;
end;
$$;

create trigger farms_district
  before insert or update of district on public.farms
  for each row execute function private.normalize_farm_district();

alter table public.farms alter column district set not null;

-- 4. Cases: where they are and who they are assigned to ------------------------------------
alter table public.cases
  add column farm_id uuid references public.farms(id) on delete set null,
  add column district text,
  add column assigned_vet_id uuid references public.profiles(id) on delete set null,
  add column assigned_at timestamptz,
  add column assignment text check (assignment in ('district', 'service_area', 'region', 'admin', 'none')),
  add column declined_by uuid[] not null default '{}';

create index cases_farm_id_idx on public.cases (farm_id);
create index cases_assigned_vet_id_idx on public.cases (assigned_vet_id);
create index cases_open_assigned_at_idx on public.cases (assigned_at) where status = 'open';

-- Best vet for a district: same district, then covering vets, then same region;
-- fewest open cases first, then whoever was assigned longest ago.
create or replace function private.pick_vet(p_district text, p_exclude uuid[], out vet_id uuid, out tier text)
language sql
stable
security definer
set search_path = ''
as $$
  with target as (
    select d.name, d.region from public.districts d where d.name = p_district
  ),
  cand as (
    select p.id,
           case
             when p.district = t.name then 1
             when t.name = any (p.service_districts) then 2
             when pd.region = t.region then 3
           end as t
      from public.profiles p
      cross join target t
      left join public.districts pd on pd.name = p.district
     where p.role = 'vet'
       and p.vet_status = 'approved'
       and p.available
       and p.id <> all (coalesce(p_exclude, '{}'))
  )
  select c.id,
         case c.t when 1 then 'district' when 2 then 'service_area' else 'region' end
    from cand c
   where c.t is not null
   order by c.t,
            (select count(*) from public.cases k
              where k.status in ('open', 'taken')
                and (k.vet_id = c.id or (k.vet_id is null and k.assigned_vet_id = c.id))),
            (select max(k.assigned_at) from public.cases k where k.assigned_vet_id = c.id) nulls first,
            random()
   limit 1
$$;

-- On a new case: copy the farm and district, then assign a vet.
create or replace function private.route_new_case()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v uuid;
  t text;
begin
  select a.farm_id, f.district into new.farm_id, new.district
    from public.animals a
    join public.farms f on f.id = a.farm_id
   where a.id = new.animal_id;
  if new.district is null then
    select p.district into new.district
      from public.profiles p where p.id = coalesce(new.farmer_id, new.reporter_id);
  end if;
  if new.vet_id is null then
    select x.vet_id, x.tier into v, t from private.pick_vet(new.district, new.declined_by) x;
    new.assigned_vet_id := v;
    new.assigned_at := case when v is not null then now() end;
    new.assignment := coalesce(t, 'none');
  else
    new.assignment := 'admin';
  end if;
  return new;
end;
$$;

-- Runs after cases_farmer_from_animal (triggers fire in name order).
create trigger cases_route
  before insert on public.cases
  for each row execute function private.route_new_case();

-- Only admins (or the functions below) change where a case is routed.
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
       or new.declined_by is distinct from old.declined_by then
      raise exception 'Only the case status and the vet handling it can be changed';
    end if;
  end if;
  return new;
end;
$$;

-- 5. Who sees and takes cases -----------------------------------------------------------
-- Vets see open cases assigned to them or not assigned to anyone, and the cases they handle.
alter policy "Farm members, admin and vets read relevant cases" on public.cases
  using (
    (farmer_id = (select auth.uid()))
    or (reporter_id = (select auth.uid()))
    or private.can_access_animal(animal_id)
    or (select private.is_admin())
    or ((select private.is_approved_vet())
        and ((status = 'open' and vet_id is null
              and (assigned_vet_id = (select auth.uid()) or assigned_vet_id is null))
             or vet_id = (select auth.uid())))
  );

alter policy "Approved vets take open cases or update their own" on public.cases
  using (
    (select private.is_approved_vet())
    and ((status = 'open' and vet_id is null
          and (assigned_vet_id = (select auth.uid()) or assigned_vet_id is null))
         or vet_id = (select auth.uid()))
  )
  with check ((select private.is_approved_vet()) and vet_id = (select auth.uid()));

-- 6. Decline: the assigned vet passes the case to the next vet ---------------------------
create or replace function public.decline_case(p_case uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  c public.cases;
  v uuid;
  t text;
begin
  select * into c from public.cases where id = p_case for update;
  if c.id is null or c.status <> 'open' or c.vet_id is not null
     or c.assigned_vet_id is distinct from (select auth.uid()) then
    raise exception 'This case is not waiting for you';
  end if;
  c.declined_by := array_append(c.declined_by, c.assigned_vet_id);
  select x.vet_id, x.tier into v, t from private.pick_vet(c.district, c.declined_by) x;
  update public.cases
     set declined_by = c.declined_by,
         assigned_vet_id = v,
         assigned_at = case when v is not null then now() end,
         assignment = coalesce(t, 'none')
   where id = p_case;
end;
$$;

revoke all on function public.decline_case(uuid) from public, anon;
grant execute on function public.decline_case(uuid) to authenticated;

-- 7. Every 5 minutes: move unanswered cases on, and assign waiting cases when a vet joins --
create or replace function private.reassign_waiting_cases()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  c record;
  v uuid;
  t text;
  ex uuid[];
  n integer := 0;
begin
  for c in
    select k.* from public.cases k
     where k.status = 'open' and k.vet_id is null
       and ((k.assigned_vet_id is not null
             and k.assigned_at < now() - case when k.is_emergency then interval '15 minutes'
                                              else interval '12 hours' end)
            or (k.assigned_vet_id is null and k.assignment = 'none'))
     for update skip locked
  loop
    ex := case when c.assigned_vet_id is not null
               then array_append(c.declined_by, c.assigned_vet_id) else c.declined_by end;
    select x.vet_id, x.tier into v, t from private.pick_vet(c.district, ex) x;
    if v is not null or c.assigned_vet_id is not null then
      update public.cases
         set declined_by = ex,
             assigned_vet_id = v,
             assigned_at = case when v is not null then now() end,
             assignment = coalesce(t, 'none')
       where id = c.id;
      n := n + 1;
    end if;
  end loop;
  return n;
end;
$$;

revoke all on function private.pick_vet(text, uuid[]) from public, anon, authenticated;
revoke all on function private.route_new_case() from public, anon, authenticated;
revoke all on function private.reassign_waiting_cases() from public, anon, authenticated;
revoke all on function private.normalize_profile_districts() from public, anon, authenticated;
revoke all on function private.normalize_farm_district() from public, anon, authenticated;

create extension if not exists pg_cron with schema pg_catalog;
grant usage on schema cron to postgres;
grant all privileges on all tables in schema cron to postgres;

select cron.schedule('herdcare-reassign-cases', '*/5 * * * *', $$select private.reassign_waiting_cases()$$);
