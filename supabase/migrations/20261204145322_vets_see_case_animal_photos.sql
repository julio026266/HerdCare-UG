-- Animal photos live at '<farm id>/animals/<animal id>.jpg'.
-- A vet may see the photo of an animal they can already see (open case, their case, or shared farm).
create function private.vet_can_see_animal_photo(path text) returns boolean
language plpgsql stable security definer set search_path = '' as $$
declare
  parts text[] := string_to_array(path, '/');
  animal text;
begin
  if array_length(parts, 1) <> 3 or parts[2] <> 'animals' then
    return false;
  end if;
  animal := split_part(parts[3], '.', 1);
  if animal !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    return false;
  end if;
  return private.vet_can_see_animal(animal::uuid);
end;
$$;
revoke all on function private.vet_can_see_animal_photo(text) from public;
grant execute on function private.vet_can_see_animal_photo(text) to authenticated;

alter policy "Farm photos: members, admin and approved vets read" on storage.objects
  using (bucket_id = 'farm-photos' and (private.can_access_farm_path(name)
         or (select private.is_admin()) or private.vet_can_see_farm_path(name)
         or private.vet_can_see_animal_photo(name)));
