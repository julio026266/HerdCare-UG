drop policy "Read own, admin reads all, approved vets read farmers" on public.profiles;

create policy "Read own, admin all, vets read farmers, everyone reads approved vets"
  on public.profiles for select to authenticated
  using (
    id = (select auth.uid())
    or (select private.is_admin())
    or (role = 'farmer' and (select private.is_approved_vet()))
    or (role = 'vet' and vet_status = 'approved')
  );
