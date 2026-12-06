-- Vaccination reminders follow the farm's records.
-- When a farmer records a vaccination, deworming, iron injection or spraying on an animal (instead of
-- ticking the reminder), the matching pending reminder is closed and the next one in the series is
-- counted from the date it was actually given. Records made by ticking a reminder link back to it.

alter table public.animal_records
  add column if not exists task_id uuid references public.tasks (id) on delete set null;
create index if not exists animal_records_task_id_idx on public.animal_records (task_id);
comment on column public.animal_records.task_id is 'The reminder this record completed, if any.';

-- 1. Ticking a reminder DONE: log it (linked to the task) and plan the next one.
--    When the reminder was closed by a record, do not log it twice and count from the record's date.
create or replace function private.task_followup()
returns trigger
language plpgsql
set search_path to ''
as $function$
declare
  by_record boolean := current_setting('herdcare.closed_by_record', true) = new.id::text;
  given_on date := coalesce(nullif(current_setting('herdcare.given_on', true), '')::date, current_date);
begin
  if old.status = 'pending' and new.status <> 'pending' then
    if new.status = 'done' and new.animal_id is not null and not by_record
       and new.task_type in ('vaccination', 'deworming', 'iron_injection', 'washing', 'weaning', 'dry_off') then
      insert into public.animal_records (farm_id, animal_id, record_type, product, notes, task_id)
      values (new.farm_id, new.animal_id, new.task_type, new.product, 'Done from task: ' || new.title, new.id);
    end if;
    if new.recur_days is not null then
      insert into public.tasks (farm_id, animal_id, title, task_type, product, due_date, recur_days, assigned_to, source, notes)
      values (new.farm_id, new.animal_id, new.title, new.task_type, new.product,
              greatest(case when by_record then given_on else current_date end + new.recur_days, current_date),
              new.recur_days, new.assigned_to, new.source, new.notes);
    end if;
  end if;
  return new;
end;
$function$;

-- 2. A record of a vaccine (or deworming, iron, spraying) closes the reminder it matches.
create or replace function private.record_closes_task()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  t public.tasks;
  p text := nullif(btrim(lower(new.product)), '');
begin
  if new.task_id is not null or new.animal_id is null
     or new.record_type not in ('vaccination', 'deworming', 'iron_injection', 'washing') then
    return new;
  end if;

  -- The pending reminder of the same kind for this animal, due from 60 days before to 30 days after
  -- the date given. With a product name, prefer the reminder whose title or product matches it.
  select * into t
  from public.tasks k
  where k.animal_id = new.animal_id
    and k.status = 'pending'
    and k.task_type = new.record_type
    and k.due_date between new.record_date - 60 and new.record_date + 30
    and (p is null
         or lower(coalesce(k.product, '')) like '%' || p || '%'
         or lower(k.title) like '%' || p || '%'
         or (k.product is not null and p like '%' || lower(k.product) || '%')
         or new.record_type <> 'vaccination')
  order by
    (p is not null and (lower(coalesce(k.product, '')) like '%' || p || '%' or lower(k.title) like '%' || p || '%')) desc,
    abs(k.due_date - new.record_date),
    k.due_date
  limit 1;

  if not found then return new; end if;

  perform set_config('herdcare.closed_by_record', t.id::text, true);
  perform set_config('herdcare.given_on', new.record_date::text, true);
  update public.tasks set status = 'done' where id = t.id;
  perform set_config('herdcare.closed_by_record', '', true);
  perform set_config('herdcare.given_on', '', true);

  new.task_id := t.id;
  return new;
end;
$function$;
revoke all on function private.record_closes_task() from public;

drop trigger if exists animal_records_close_task on public.animal_records;
create trigger animal_records_close_task
  before insert on public.animal_records
  for each row execute function private.record_closes_task();
