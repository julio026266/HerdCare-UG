-- Production records (no money): each record belongs to a livestock enterprise.
alter table public.animal_records
  add column enterprise text
  check (enterprise in ('cattle', 'goats', 'sheep', 'poultry', 'pigs', 'rabbits', 'pets'));

-- Fill the enterprise from the animal's species when the app does not send one.
create or replace function private.set_record_enterprise()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if new.enterprise is null and new.animal_id is not null then
    select case a.species
             when 'Cattle' then 'cattle'
             when 'Goat' then 'goats'
             when 'Sheep' then 'sheep'
             when 'Broilers' then 'poultry'
             when 'Layers' then 'poultry'
             when 'Poultry' then 'poultry'
             when 'Pig' then 'pigs'
             when 'Rabbit' then 'rabbits'
             when 'Dog' then 'pets'
             when 'Cat' then 'pets'
           end
      into new.enterprise
      from public.animals a
     where a.id = new.animal_id;
  end if;
  if new.enterprise is null then
    new.enterprise := case new.record_type when 'milk' then 'cattle' when 'eggs' then 'poultry' end;
  end if;
  return new;
end;
$$;

revoke all on function private.set_record_enterprise() from public;

create trigger animal_records_enterprise
  before insert or update of animal_id, enterprise on public.animal_records
  for each row execute function private.set_record_enterprise();

-- Existing rows
update public.animal_records r
   set enterprise = null
 where r.enterprise is null;

create index animal_records_farm_enterprise_date_idx
  on public.animal_records (farm_id, enterprise, record_date);
