create table public.farms (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  name text not null,
  district text,
  village text,
  lat double precision,
  lng double precision,
  created_at timestamptz not null default now()
);
create index farms_owner_id_idx on public.farms(owner_id);

create table public.farm_workers (
  farm_id uuid not null references public.farms(id) on delete cascade,
  worker_id uuid not null references public.profiles(id) on delete cascade,
  added_at timestamptz not null default now(),
  primary key (farm_id, worker_id)
);
create index farm_workers_worker_id_idx on public.farm_workers(worker_id);

drop policy "Owner, admin and approved vets read animals" on public.animals;
drop policy "Owner adds animals" on public.animals;
drop policy "Owner updates animals" on public.animals;
drop policy "Owner deletes animals" on public.animals;

alter table public.animals
  add column farm_id uuid not null references public.farms(id) on delete cascade,
  add column breed text,
  add column sex text check (sex in ('female', 'male')),
  add column birth_date date,
  add column due_date date,
  add column status text not null default 'active' check (status in ('active', 'sold', 'dead'));
alter table public.animals drop constraint animals_species_check;
alter table public.animals add constraint animals_species_check check (species in
  ('Cattle', 'Goat', 'Sheep', 'Broilers', 'Layers', 'Poultry', 'Pig', 'Rabbit', 'Dog', 'Cat'));
create index animals_farm_id_idx on public.animals(farm_id);

drop table public.animal_events;

create table public.animal_records (
  id uuid primary key default gen_random_uuid(),
  farm_id uuid not null references public.farms(id) on delete cascade,
  animal_id uuid references public.animals(id) on delete cascade,
  record_type text not null check (record_type in ('milk', 'eggs', 'weight', 'feed', 'mortality',
    'pregnancy', 'birth', 'death', 'vaccination', 'deworming', 'treatment', 'weaning',
    'iron_injection', 'washing', 'note')),
  quantity numeric,
  unit text,
  product text,
  record_date date not null default current_date,
  notes text,
  created_by uuid default auth.uid() references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);
create index animal_records_farm_date_idx on public.animal_records(farm_id, record_date);
create index animal_records_animal_id_idx on public.animal_records(animal_id);
create index animal_records_created_by_idx on public.animal_records(created_by);

create table public.tasks (
  id uuid primary key default gen_random_uuid(),
  farm_id uuid not null references public.farms(id) on delete cascade,
  animal_id uuid references public.animals(id) on delete cascade,
  title text not null,
  task_type text not null default 'other' check (task_type in ('vaccination', 'deworming',
    'milking', 'feeding', 'birth_due', 'check', 'iron_injection', 'weaning', 'washing', 'other')),
  product text,
  due_date date not null default current_date,
  recur_days int check (recur_days > 0),
  status text not null default 'pending' check (status in ('pending', 'done', 'skipped')),
  assigned_to uuid references public.profiles(id) on delete set null,
  done_at timestamptz,
  done_by uuid references public.profiles(id) on delete set null,
  photo_path text,
  created_by uuid default auth.uid() references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);
create index tasks_farm_status_due_idx on public.tasks(farm_id, status, due_date);
create index tasks_animal_id_idx on public.tasks(animal_id);
create index tasks_assigned_to_idx on public.tasks(assigned_to);
create index tasks_done_by_idx on public.tasks(done_by);
create index tasks_created_by_idx on public.tasks(created_by);

create table public.farm_transactions (
  id uuid primary key default gen_random_uuid(),
  farm_id uuid not null references public.farms(id) on delete cascade,
  kind text not null check (kind in ('income', 'expense')),
  category text not null check (category in ('milk', 'eggs', 'animals', 'meat', 'manure',
    'other_income', 'feed', 'drugs', 'vet', 'labour', 'equipment', 'transport', 'other_expense')),
  quantity numeric,
  unit text,
  unit_price numeric,
  amount numeric not null check (amount >= 0),
  tx_date date not null default current_date,
  notes text,
  created_by uuid default auth.uid() references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);
create index farm_transactions_farm_date_idx on public.farm_transactions(farm_id, tx_date);
create index farm_transactions_created_by_idx on public.farm_transactions(created_by);

create table public.disease_alerts (
  id uuid primary key default gen_random_uuid(),
  disease text not null,
  district text not null,
  location text,
  advice text,
  severity text not null default 'warning' check (severity in ('info', 'warning', 'danger')),
  active boolean not null default true,
  expires_at date,
  created_by uuid default auth.uid() references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);
create index disease_alerts_district_idx on public.disease_alerts(district) where active;
create index disease_alerts_created_by_idx on public.disease_alerts(created_by);

create table public.schedule_templates (
  id uuid primary key default gen_random_uuid(),
  species text not null,
  task_type text not null,
  title text not null,
  product text,
  base text not null default 'added' check (base in ('added', 'birth')),
  offset_days int not null default 0,
  recur_days int check (recur_days > 0)
);

insert into public.schedule_templates (species, task_type, title, product, base, offset_days, recur_days) values
  ('Cattle',   'deworming',   'Deworm',                       'Dewormer',                    'added', 14, 90),
  ('Cattle',   'vaccination', 'FMD vaccine',                  'FMD vaccine',                 'added', 14, 180),
  ('Cattle',   'vaccination', 'Lumpy skin vaccine',           'Lumpy skin disease vaccine',  'added', 14, 365),
  ('Goat',     'deworming',   'Deworm',                       'Dewormer',                    'added', 14, 90),
  ('Goat',     'vaccination', 'PPR vaccine',                  'PPR vaccine',                 'added', 14, 1095),
  ('Sheep',    'deworming',   'Deworm',                       'Dewormer',                    'added', 14, 90),
  ('Sheep',    'vaccination', 'PPR vaccine',                  'PPR vaccine',                 'added', 14, 1095),
  ('Broilers', 'vaccination', 'Day 1 vaccine (Marek''s / Newcastle)', 'Marek''s / Newcastle', 'birth', 0, null),
  ('Broilers', 'vaccination', 'Day 7 vaccine (Newcastle + IB)', 'Newcastle + IB',            'birth', 6, null),
  ('Broilers', 'vaccination', 'Day 14 vaccine (Gumboro)',     'Gumboro (IBD)',               'birth', 13, null),
  ('Broilers', 'vaccination', 'Day 21 vaccine (Newcastle booster)', 'Newcastle',             'birth', 20, null),
  ('Layers',   'vaccination', 'Newcastle vaccine',            'Newcastle',                   'added', 14, 90),
  ('Layers',   'deworming',   'Deworm flock',                 'Dewormer',                    'added', 14, 90),
  ('Pig',      'deworming',   'Deworm',                       'Dewormer',                    'added', 14, 90),
  ('Rabbit',   'deworming',   'Deworm',                       'Dewormer',                    'added', 14, 90),
  ('Dog',      'vaccination', 'Rabies vaccine',               'Rabies vaccine',              'added', 14, 365),
  ('Dog',      'deworming',   'Deworm',                       'Dewormer',                    'added', 14, 90),
  ('Dog',      'washing',     'Washing day',                  null,                          'added', 7, 7),
  ('Cat',      'vaccination', 'Rabies vaccine',               'Rabies vaccine',              'added', 14, 365),
  ('Cat',      'deworming',   'Deworm',                       'Dewormer',                    'added', 14, 90);

alter table public.cases
  add column reporter_id uuid default auth.uid() references public.profiles(id) on delete set null,
  add column is_emergency boolean not null default false,
  add column lat double precision,
  add column lng double precision,
  add column location_text text;
create index cases_reporter_id_idx on public.cases(reporter_id);

drop policy "Farmer, admin, and vets read relevant cases" on public.cases;
drop policy "Farmer reports a sick animal they own" on public.cases;
drop policy "Farmer withdraws own open case" on public.cases;

create function private.owns_farm(f uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.farms where id = f and owner_id = (select auth.uid()));
$$;

create function private.can_access_farm(f uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.farms where id = f and owner_id = (select auth.uid()))
      or exists (select 1 from public.farm_workers where farm_id = f and worker_id = (select auth.uid()));
$$;

create function private.can_access_animal(a uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.animals x where x.id = a and private.can_access_farm(x.farm_id));
$$;

create function private.shares_farm_with(p uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.farm_workers fw join public.farms f on f.id = fw.farm_id
    where (f.owner_id = (select auth.uid()) and fw.worker_id = p)
       or (fw.worker_id = (select auth.uid()) and f.owner_id = p)
  );
$$;

create function private.can_access_farm_path(path text) returns boolean
language plpgsql stable security definer set search_path = '' as $$
declare first text := split_part(path, '/', 1);
begin
  if first !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    return false;
  end if;
  return private.can_access_farm(first::uuid);
end;
$$;

revoke all on function private.owns_farm(uuid), private.can_access_farm(uuid),
  private.can_access_animal(uuid), private.shares_farm_with(uuid),
  private.can_access_farm_path(text) from public;
grant execute on function private.owns_farm(uuid), private.can_access_farm(uuid),
  private.can_access_animal(uuid), private.shares_farm_with(uuid),
  private.can_access_farm_path(text) to authenticated;

create function private.animal_owner_from_farm() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  select owner_id into new.owner_id from public.farms where id = new.farm_id;
  if new.owner_id is null then raise exception 'Farm not found'; end if;
  return new;
end;
$$;
create trigger animals_owner_from_farm
  before insert or update of farm_id on public.animals
  for each row execute function private.animal_owner_from_farm();

create function private.create_default_schedule() returns trigger
language plpgsql set search_path = '' as $$
declare
  t record;
  due date;
begin
  for t in select * from public.schedule_templates where species = new.species loop
    if t.base = 'birth' then
      due := coalesce(new.birth_date, current_date) + t.offset_days;
    else
      due := current_date + t.offset_days;
    end if;
    if due < current_date then
      if t.recur_days is null then continue; end if;
      due := current_date;
    end if;
    insert into public.tasks (farm_id, animal_id, title, task_type, product, due_date, recur_days)
    values (new.farm_id, new.id, t.title, t.task_type, t.product, due, t.recur_days);
  end loop;
  return new;
end;
$$;
create trigger animals_default_schedule
  after insert on public.animals
  for each row execute function private.create_default_schedule();

create function private.task_stamp() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.status <> 'pending' and old.status = 'pending' then
    new.done_at := now();
    new.done_by := (select auth.uid());
  end if;
  return new;
end;
$$;
create trigger tasks_stamp
  before update on public.tasks
  for each row execute function private.task_stamp();

create function private.task_followup() returns trigger
language plpgsql set search_path = '' as $$
begin
  if old.status = 'pending' and new.status <> 'pending' then
    if new.status = 'done' and new.animal_id is not null
       and new.task_type in ('vaccination', 'deworming', 'iron_injection', 'washing', 'weaning') then
      insert into public.animal_records (farm_id, animal_id, record_type, product, notes)
      values (new.farm_id, new.animal_id, new.task_type, new.product, 'Done from task: ' || new.title);
    end if;
    if new.recur_days is not null then
      insert into public.tasks (farm_id, animal_id, title, task_type, product, due_date, recur_days, assigned_to)
      values (new.farm_id, new.animal_id, new.title, new.task_type, new.product,
              current_date + new.recur_days, new.recur_days, new.assigned_to);
    end if;
  end if;
  return new;
end;
$$;
create trigger tasks_followup
  after update on public.tasks
  for each row execute function private.task_followup();

create function private.record_followup() returns trigger
language plpgsql set search_path = '' as $$
declare
  a public.animals;
  due date;
begin
  if new.animal_id is null then return new; end if;
  select * into a from public.animals where id = new.animal_id;
  if not found then return new; end if;

  if new.record_type = 'pregnancy' then
    due := new.record_date + case a.species
      when 'Cattle' then 283 when 'Goat' then 150 when 'Sheep' then 147
      when 'Pig' then 114 when 'Rabbit' then 31 when 'Dog' then 63 when 'Cat' then 65 end;
    if due is not null then
      update public.animals set due_date = due where id = a.id;
      insert into public.tasks (farm_id, animal_id, title, task_type, due_date)
      values (a.farm_id, a.id, 'Due to give birth: ' || a.tag, 'birth_due', due);
    end if;
  elsif new.record_type = 'birth' then
    update public.animals set due_date = null where id = a.id;
    update public.tasks set status = 'done'
      where animal_id = a.id and task_type = 'birth_due' and status = 'pending';
    if a.species = 'Pig' then
      insert into public.tasks (farm_id, animal_id, title, task_type, product, due_date)
      values (a.farm_id, a.id, 'Iron injection for piglets of ' || a.tag, 'iron_injection',
              'Iron dextran', new.record_date + 2);
    elsif a.species = 'Rabbit' then
      insert into public.tasks (farm_id, animal_id, title, task_type, due_date)
      values (a.farm_id, a.id, 'Wean kits of ' || a.tag, 'weaning', new.record_date + 35);
    end if;
  elsif new.record_type = 'treatment' then
    insert into public.tasks (farm_id, animal_id, title, task_type, due_date)
    values (a.farm_id, a.id, 'Check ' || a.tag || ': is the animal eating and better?', 'check',
            new.record_date + 3);
  elsif new.record_type = 'death' and a.species not in ('Broilers', 'Layers', 'Poultry') then
    update public.animals set status = 'dead' where id = a.id;
    update public.tasks set status = 'skipped', recur_days = null
      where animal_id = a.id and status = 'pending';
  end if;
  return new;
end;
$$;
create trigger animal_records_followup
  after insert on public.animal_records
  for each row execute function private.record_followup();

create function private.case_farmer_from_animal() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  select owner_id into new.farmer_id from public.animals where id = new.animal_id;
  return new;
end;
$$;
create trigger cases_farmer_from_animal
  before insert on public.cases
  for each row execute function private.case_farmer_from_animal();

create or replace function private.guard_case_update() returns trigger
language plpgsql set search_path = '' as $$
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
       or new.created_at is distinct from old.created_at then
      raise exception 'Only the case status and assigned vet can be changed';
    end if;
  end if;
  return new;
end;
$$;

revoke all on function private.animal_owner_from_farm(), private.create_default_schedule(),
  private.task_stamp(), private.task_followup(), private.record_followup(),
  private.case_farmer_from_animal() from public;

create function public.add_farm_worker(p_farm_id uuid, p_email text) returns json
language plpgsql security definer set search_path = '' as $$
declare
  w uuid;
  nm text;
begin
  if (select auth.uid()) is null then raise exception 'Not signed in'; end if;
  if not exists (select 1 from public.farms where id = p_farm_id and owner_id = (select auth.uid())) then
    raise exception 'Only the farm owner can add workers';
  end if;
  select id into w from auth.users where lower(email) = lower(trim(p_email));
  if w is null then
    raise exception 'No HerdCare account uses that email. Ask the worker to sign up first.';
  end if;
  if w = (select auth.uid()) then raise exception 'You already own this farm'; end if;
  insert into public.farm_workers (farm_id, worker_id) values (p_farm_id, w) on conflict do nothing;
  select full_name into nm from public.profiles where id = w;
  return json_build_object('worker_id', w, 'full_name', nm);
end;
$$;
revoke all on function public.add_farm_worker(uuid, text) from public, anon;
grant execute on function public.add_farm_worker(uuid, text) to authenticated;

alter table public.farms enable row level security;
alter table public.farm_workers enable row level security;
alter table public.animal_records enable row level security;
alter table public.tasks enable row level security;
alter table public.farm_transactions enable row level security;
alter table public.disease_alerts enable row level security;
alter table public.schedule_templates enable row level security;

drop policy "Read own, admin all, vets read farmers, everyone reads approved vets" on public.profiles;
create policy "Read own, admin all, vets read farmers, approved vets, farm co-workers"
  on public.profiles for select to authenticated
  using (
    id = (select auth.uid())
    or (select private.is_admin())
    or (role = 'farmer' and (select private.is_approved_vet()))
    or (role = 'vet' and vet_status = 'approved')
    or private.shares_farm_with(id)
  );

create policy "Members, admin and approved vets read farms" on public.farms for select to authenticated
  using (private.can_access_farm(id) or (select private.is_admin()) or (select private.is_approved_vet()));
create policy "Owner creates farm" on public.farms for insert to authenticated
  with check (owner_id = (select auth.uid()));
create policy "Owner updates farm" on public.farms for update to authenticated
  using (owner_id = (select auth.uid())) with check (owner_id = (select auth.uid()));
create policy "Owner deletes farm" on public.farms for delete to authenticated
  using (owner_id = (select auth.uid()));

create policy "Owner and worker read membership" on public.farm_workers for select to authenticated
  using (worker_id = (select auth.uid()) or private.owns_farm(farm_id));
create policy "Owner removes worker or worker leaves" on public.farm_workers for delete to authenticated
  using (worker_id = (select auth.uid()) or private.owns_farm(farm_id));

create policy "Farm members, admin and approved vets read animals" on public.animals for select to authenticated
  using (private.can_access_farm(farm_id) or (select private.is_admin()) or (select private.is_approved_vet()));
create policy "Farm members add animals" on public.animals for insert to authenticated
  with check (private.can_access_farm(farm_id));
create policy "Farm members update animals" on public.animals for update to authenticated
  using (private.can_access_farm(farm_id)) with check (private.can_access_farm(farm_id));
create policy "Farm owner deletes animals" on public.animals for delete to authenticated
  using (private.owns_farm(farm_id));

create policy "Farm members, admin and approved vets read records" on public.animal_records for select to authenticated
  using (private.can_access_farm(farm_id) or (select private.is_admin()) or (select private.is_approved_vet()));
create policy "Farm members add records" on public.animal_records for insert to authenticated
  with check (
    private.can_access_farm(farm_id)
    and created_by = (select auth.uid())
    and (animal_id is null or exists (
      select 1 from public.animals x where x.id = animal_id and x.farm_id = animal_records.farm_id))
  );
create policy "Owner or author updates records" on public.animal_records for update to authenticated
  using (private.owns_farm(farm_id) or created_by = (select auth.uid()))
  with check (private.can_access_farm(farm_id));
create policy "Owner or author deletes records" on public.animal_records for delete to authenticated
  using (private.owns_farm(farm_id) or created_by = (select auth.uid()));

create policy "Farm members read tasks" on public.tasks for select to authenticated
  using (private.can_access_farm(farm_id));
create policy "Farm members add tasks" on public.tasks for insert to authenticated
  with check (
    private.can_access_farm(farm_id)
    and (animal_id is null or exists (
      select 1 from public.animals x where x.id = animal_id and x.farm_id = tasks.farm_id))
  );
create policy "Farm members update tasks" on public.tasks for update to authenticated
  using (private.can_access_farm(farm_id)) with check (private.can_access_farm(farm_id));
create policy "Farm owner deletes tasks" on public.tasks for delete to authenticated
  using (private.owns_farm(farm_id));

create policy "Owner reads money" on public.farm_transactions for select to authenticated
  using (private.owns_farm(farm_id));
create policy "Owner adds money" on public.farm_transactions for insert to authenticated
  with check (private.owns_farm(farm_id) and created_by = (select auth.uid()));
create policy "Owner updates money" on public.farm_transactions for update to authenticated
  using (private.owns_farm(farm_id)) with check (private.owns_farm(farm_id));
create policy "Owner deletes money" on public.farm_transactions for delete to authenticated
  using (private.owns_farm(farm_id));

create policy "Signed-in users read alerts" on public.disease_alerts for select to authenticated
  using (true);
create policy "Admins and approved vets post alerts" on public.disease_alerts for insert to authenticated
  with check (((select private.is_admin()) or (select private.is_approved_vet())) and created_by = (select auth.uid()));
create policy "Admins or the author update alerts" on public.disease_alerts for update to authenticated
  using ((select private.is_admin()) or (created_by = (select auth.uid()) and (select private.is_approved_vet())))
  with check ((select private.is_admin()) or (created_by = (select auth.uid()) and (select private.is_approved_vet())));
create policy "Admins delete alerts" on public.disease_alerts for delete to authenticated
  using ((select private.is_admin()));

create policy "Signed-in users read templates" on public.schedule_templates for select to authenticated
  using (true);
create policy "Admins add templates" on public.schedule_templates for insert to authenticated
  with check ((select private.is_admin()));
create policy "Admins update templates" on public.schedule_templates for update to authenticated
  using ((select private.is_admin())) with check ((select private.is_admin()));
create policy "Admins delete templates" on public.schedule_templates for delete to authenticated
  using ((select private.is_admin()));

create policy "Farm members, admin and vets read relevant cases" on public.cases for select to authenticated
  using (
    farmer_id = (select auth.uid())
    or reporter_id = (select auth.uid())
    or private.can_access_animal(animal_id)
    or (select private.is_admin())
    or ((select private.is_approved_vet()) and (status = 'open' or vet_id = (select auth.uid())))
  );
create policy "Farm members report sick animals" on public.cases for insert to authenticated
  with check (
    reporter_id = (select auth.uid())
    and status = 'open'
    and vet_id is null
    and private.can_access_animal(animal_id)
  );
create policy "Reporter or owner withdraws open case" on public.cases for delete to authenticated
  using ((reporter_id = (select auth.uid()) or farmer_id = (select auth.uid())) and status = 'open');

revoke all on public.farms, public.farm_workers, public.animal_records, public.tasks,
  public.farm_transactions, public.disease_alerts, public.schedule_templates from anon;
grant select, insert, update, delete on public.farms, public.animal_records, public.tasks,
  public.farm_transactions, public.disease_alerts, public.schedule_templates to authenticated;
grant select, delete on public.farm_workers to authenticated;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('farm-photos', 'farm-photos', false, 5242880, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;

create policy "Farm photos: members, admin and approved vets read" on storage.objects for select to authenticated
  using (bucket_id = 'farm-photos' and (private.can_access_farm_path(name)
         or (select private.is_admin()) or (select private.is_approved_vet())));
create policy "Farm photos: members upload" on storage.objects for insert to authenticated
  with check (bucket_id = 'farm-photos' and private.can_access_farm_path(name));
create policy "Farm photos: members replace" on storage.objects for update to authenticated
  using (bucket_id = 'farm-photos' and private.can_access_farm_path(name))
  with check (bucket_id = 'farm-photos' and private.can_access_farm_path(name));
create policy "Farm photos: members delete" on storage.objects for delete to authenticated
  using (bucket_id = 'farm-photos' and private.can_access_farm_path(name));
