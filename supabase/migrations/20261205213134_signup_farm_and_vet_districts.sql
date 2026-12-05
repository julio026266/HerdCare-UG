-- Sign-up: vets can list extra districts they cover; farm owners create their farm (name,
-- district, village, GPS) in the same step.
create or replace function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  r public.user_role;
  m jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
begin
  r := case when m ->> 'role' = 'vet' then 'vet'::public.user_role else 'farmer'::public.user_role end;
  insert into public.profiles (id, role, full_name, phone, district, vet_status, service_districts)
  values (
    new.id, r,
    m ->> 'full_name',
    m ->> 'phone',
    m ->> 'district',
    case when r = 'vet' then 'pending' end,
    case when r = 'vet' and jsonb_typeof(m -> 'service_districts') = 'array'
         then array(select jsonb_array_elements_text(m -> 'service_districts'))
         else '{}' end
  );
  if r = 'farmer' and nullif(btrim(m ->> 'farm_name'), '') is not null then
    insert into public.farms (owner_id, name, district, village, lat, lng)
    values (
      new.id,
      btrim(m ->> 'farm_name'),
      coalesce(nullif(btrim(m ->> 'farm_district'), ''), m ->> 'district'),
      nullif(btrim(m ->> 'village'), ''),
      case when jsonb_typeof(m -> 'lat') = 'number' then (m ->> 'lat')::double precision end,
      case when jsonb_typeof(m -> 'lng') = 'number' then (m ->> 'lng')::double precision end
    );
  end if;
  return new;
end;
$$;
