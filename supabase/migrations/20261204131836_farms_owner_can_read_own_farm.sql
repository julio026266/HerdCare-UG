alter policy "Members, admin and approved vets read farms" on public.farms
  using (
    owner_id = (select auth.uid())
    or private.can_access_farm(id)
    or (select private.is_admin())
    or (select private.is_approved_vet())
  );
