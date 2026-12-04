-- =============================================================== Sprint 1: predictive date engine
-- Biology per species. Admins can edit these numbers in the Table Editor.
create table public.species_biology (
  species text primary key,
  gestation_days int,            -- service -> birth
  heat_cycle_days int,           -- heat -> next heat
  dry_off_days int,              -- dry off this many days before birth (dairy cattle)
  wean_days int,                 -- birth -> weaning
  rebreed_after_birth_days int,  -- birth -> watch for heat / serve again
  heat_after_wean_days int       -- weaning -> heat (sows)
);
insert into public.species_biology values
  ('Cattle', 283, 21, 60, 90, 60, null),
  ('Goat',   150, 21, null, 90, 60, null),
  ('Sheep',  147, 17, null, 90, 60, null),
  ('Pig',    114, 21, null, 28, null, 5),
  ('Rabbit',  31, null, null, 35, 14, null),
  ('Dog',     63, null, null, 56, null, null),
  ('Cat',     65, null, null, 56, null, null);

alter table public.species_biology enable row level security;
create policy "Signed-in users read biology" on public.species_biology for select to authenticated using (true);
create policy "Admins add biology" on public.species_biology for insert to authenticated with check ((select private.is_admin()));
create policy "Admins update biology" on public.species_biology for update to authenticated
  using ((select private.is_admin())) with check ((select private.is_admin()));
revoke all on public.species_biology from anon;
grant select, insert, update on public.species_biology to authenticated;

-- Tasks know where they came from; engine tasks are rebuilt whenever events change.
alter table public.tasks
  add column source text not null default 'manual' check (source in ('manual', 'template', 'engine')),
  add column engine_key text;
create index tasks_engine_pending_idx on public.tasks(animal_id, engine_key) where source = 'engine';

alter table public.tasks drop constraint tasks_task_type_check;
alter table public.tasks add constraint tasks_task_type_check check (task_type in ('vaccination', 'deworming',
  'milking', 'feeding', 'birth_due', 'check', 'iron_injection', 'weaning', 'washing', 'heat_check',
  'heat_watch', 'dry_off', 'other'));

alter table public.animal_records drop constraint animal_records_record_type_check;
alter table public.animal_records add constraint animal_records_record_type_check check (record_type in ('milk',
  'eggs', 'weight', 'feed', 'mortality', 'pregnancy', 'birth', 'death', 'vaccination', 'deworming',
  'treatment', 'weaning', 'iron_injection', 'washing', 'heat', 'dry_off', 'note'));

create function private.engine_task(a public.animals, k text, ttl text, typ text, due date, prod text default null)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if due is null or due < current_date - 7 then return; end if;
  -- already done or skipped for this same date: don't bring it back
  if exists (select 1 from public.tasks
             where animal_id = a.id and engine_key = k and status <> 'pending' and due_date = due) then
    return;
  end if;
  insert into public.tasks (farm_id, animal_id, title, task_type, product, due_date, source, engine_key)
  values (a.farm_id, a.id, ttl, typ, prod, due, 'engine', k);
end;
$$;

-- Rebuilds one animal's predicted dates from its recorded events.
create function private.recalc_animal(p_animal uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  a public.animals;
  b public.species_biology;
  last_birth date;
  last_service date;
  last_heat date;
  last_wean date;
  due date;
  d date;
begin
  select * into a from public.animals where id = p_animal;
  if not found then return; end if;

  delete from public.tasks where animal_id = a.id and source = 'engine' and status = 'pending';

  if a.status <> 'active' then
    update public.animals set due_date = null where id = a.id and due_date is not null;
    return;
  end if;

  -- Poultry milestones (from hatch date)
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

  -- Seen on heat after being served = not pregnant
  if last_service is not null and last_heat is not null and last_heat > last_service then
    last_service := null;
  end if;

  if last_service is not null and b.gestation_days is not null then
    due := last_service + b.gestation_days;
    if b.heat_cycle_days is not null then
      perform private.engine_task(a, 'heat_check',
        'Pregnancy check: watch ' || a.tag || ' for heat (on heat = not pregnant)', 'heat_check',
        last_service + b.heat_cycle_days);
    end if;
    if b.dry_off_days is not null then
      perform private.engine_task(a, 'dry_off', 'Dry off ' || a.tag || ' (stop milking before calving)', 'dry_off',
        due - b.dry_off_days);
    end if;
    perform private.engine_task(a, 'birth_due', 'Due to give birth: ' || a.tag, 'birth_due', due);
  else
    due := null;
    if last_birth is not null then
      if b.wean_days is not null and last_wean is null then
        perform private.engine_task(a, 'wean', 'Wean the young of ' || a.tag, 'weaning', last_birth + b.wean_days);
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
      perform private.engine_task(a, 'heat', 'Expected on heat: ' || a.tag || ' - serve / AI', 'heat_watch', d);
    elsif last_wean is not null and b.heat_after_wean_days is not null then
      perform private.engine_task(a, 'heat', 'Back on heat after weaning: ' || a.tag || ' - serve', 'heat_watch',
        last_wean + b.heat_after_wean_days);
    elsif last_birth is not null and b.rebreed_after_birth_days is not null then
      perform private.engine_task(a, 'heat', 'Watch ' || a.tag || ' for heat - ready to serve again', 'heat_watch',
        last_birth + b.rebreed_after_birth_days);
    end if;
  end if;

  update public.animals set due_date = due where id = a.id and due_date is distinct from due;
end;
$$;

create function private.trg_recalc_from_record() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op in ('UPDATE', 'DELETE') and old.animal_id is not null
     and old.record_type in ('pregnancy', 'birth', 'heat', 'weaning') then
    perform private.recalc_animal(old.animal_id);
  end if;
  if tg_op in ('INSERT', 'UPDATE') and new.animal_id is not null
     and new.record_type in ('pregnancy', 'birth', 'heat', 'weaning')
     and (tg_op = 'INSERT' or new.animal_id is distinct from old.animal_id or new.record_date is distinct from old.record_date
          or new.record_type is distinct from old.record_type) then
    perform private.recalc_animal(new.animal_id);
  end if;
  return null;
end;
$$;
create trigger animal_records_recalc
  after insert or update or delete on public.animal_records
  for each row execute function private.trg_recalc_from_record();

create function private.trg_recalc_from_animal() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform private.recalc_animal(new.id);
  return null;
end;
$$;
create trigger animals_recalc
  after insert or update of birth_date, sex, species, status on public.animals
  for each row execute function private.trg_recalc_from_animal();

-- Birth / pregnancy handling now lives in the engine; keep treatment follow-up and deaths.
create or replace function private.record_followup() returns trigger
language plpgsql set search_path = '' as $$
declare
  a public.animals;
begin
  if new.animal_id is null then return new; end if;
  select * into a from public.animals where id = new.animal_id;
  if not found then return new; end if;
  if new.record_type = 'treatment' then
    insert into public.tasks (farm_id, animal_id, title, task_type, due_date)
    values (a.farm_id, a.id, 'Check ' || a.tag || ': is the animal eating and better?', 'check', new.record_date + 3);
  elsif new.record_type = 'death' and a.species not in ('Broilers', 'Layers', 'Poultry') then
    update public.animals set status = 'dead' where id = a.id;
    update public.tasks set status = 'skipped', recur_days = null where animal_id = a.id and status = 'pending';
  end if;
  return new;
end;
$$;

create or replace function private.create_default_schedule() returns trigger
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
    insert into public.tasks (farm_id, animal_id, title, task_type, product, due_date, recur_days, source)
    values (new.farm_id, new.id, t.title, t.task_type, t.product, due, t.recur_days, 'template');
  end loop;
  return new;
end;
$$;

create or replace function private.task_followup() returns trigger
language plpgsql set search_path = '' as $$
begin
  if old.status = 'pending' and new.status <> 'pending' then
    if new.status = 'done' and new.animal_id is not null
       and new.task_type in ('vaccination', 'deworming', 'iron_injection', 'washing', 'weaning', 'dry_off') then
      insert into public.animal_records (farm_id, animal_id, record_type, product, notes)
      values (new.farm_id, new.animal_id, new.task_type, new.product, 'Done from task: ' || new.title);
    end if;
    if new.recur_days is not null then
      insert into public.tasks (farm_id, animal_id, title, task_type, product, due_date, recur_days, assigned_to, source)
      values (new.farm_id, new.animal_id, new.title, new.task_type, new.product,
              current_date + new.recur_days, new.recur_days, new.assigned_to, new.source);
    end if;
  end if;
  return new;
end;
$$;

revoke all on function private.engine_task(public.animals, text, text, text, date, text),
  private.recalc_animal(uuid), private.trg_recalc_from_record(), private.trg_recalc_from_animal() from public;

-- =============================================================== Sprint 4: vet sharing
create table public.vet_shares (
  farm_id uuid not null references public.farms(id) on delete cascade,
  vet_id uuid not null references public.profiles(id) on delete cascade,
  shared_by uuid default auth.uid() references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  primary key (farm_id, vet_id)
);
create index vet_shares_vet_id_idx on public.vet_shares(vet_id);
create index vet_shares_shared_by_idx on public.vet_shares(shared_by);

create function private.is_approved_vet_id(p uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.profiles where id = p and role = 'vet' and vet_status = 'approved');
$$;

create function private.vet_has_farm_share(f uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select private.is_approved_vet()
     and exists (select 1 from public.vet_shares where farm_id = f and vet_id = (select auth.uid()));
$$;

-- A vet sees an animal when its farm is shared with them, or it has an open case or a case of theirs.
create function private.vet_can_see_animal(a uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select private.is_approved_vet() and (
    exists (select 1 from public.animals x join public.vet_shares s on s.farm_id = x.farm_id
            where x.id = a and s.vet_id = (select auth.uid()))
    or exists (select 1 from public.cases c
               where c.animal_id = a and (c.status = 'open' or c.vet_id = (select auth.uid())))
  );
$$;

create function private.vet_can_see_farm(f uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select private.is_approved_vet() and (
    exists (select 1 from public.vet_shares where farm_id = f and vet_id = (select auth.uid()))
    or exists (select 1 from public.cases c join public.animals x on x.id = c.animal_id
               where x.farm_id = f and (c.status = 'open' or c.vet_id = (select auth.uid())))
  );
$$;

create function private.vet_can_see_farm_path(path text) returns boolean
language plpgsql stable security definer set search_path = '' as $$
declare first text := split_part(path, '/', 1);
begin
  if first !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    return false;
  end if;
  return private.vet_has_farm_share(first::uuid);
end;
$$;

revoke all on function private.is_approved_vet_id(uuid), private.vet_has_farm_share(uuid),
  private.vet_can_see_animal(uuid), private.vet_can_see_farm(uuid), private.vet_can_see_farm_path(text) from public;
grant execute on function private.is_approved_vet_id(uuid), private.vet_has_farm_share(uuid),
  private.vet_can_see_animal(uuid), private.vet_can_see_farm(uuid), private.vet_can_see_farm_path(text) to authenticated;

alter table public.vet_shares enable row level security;
create policy "Farm owner, the vet and admins read shares" on public.vet_shares for select to authenticated
  using (private.owns_farm(farm_id) or vet_id = (select auth.uid()) or (select private.is_admin()));
create policy "Farm owner shares with an approved vet" on public.vet_shares for insert to authenticated
  with check (private.owns_farm(farm_id) and private.is_approved_vet_id(vet_id) and shared_by = (select auth.uid()));
create policy "Farm owner or the vet ends a share" on public.vet_shares for delete to authenticated
  using (private.owns_farm(farm_id) or vet_id = (select auth.uid()));
revoke all on public.vet_shares from anon;
grant select, insert, delete on public.vet_shares to authenticated;

-- Vets no longer see every farm: only shared farms and animals with cases.
alter policy "Members, admin and approved vets read farms" on public.farms
  using (owner_id = (select auth.uid()) or private.can_access_farm(id) or (select private.is_admin())
         or private.vet_can_see_farm(id));
alter policy "Farm members, admin and approved vets read animals" on public.animals
  using (private.can_access_farm(farm_id) or (select private.is_admin()) or private.vet_can_see_animal(id));
alter policy "Farm members, admin and approved vets read records" on public.animal_records
  using (private.can_access_farm(farm_id) or (select private.is_admin())
         or private.vet_has_farm_share(farm_id)
         or (animal_id is not null and private.vet_can_see_animal(animal_id)));
alter policy "Farm photos: members, admin and approved vets read" on storage.objects
  using (bucket_id = 'farm-photos' and (private.can_access_farm_path(name)
         or (select private.is_admin()) or private.vet_can_see_farm_path(name)));

-- Alerts can name the species they affect (for vet filters)
alter table public.disease_alerts add column species text;
