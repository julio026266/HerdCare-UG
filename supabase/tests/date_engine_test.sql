-- Unit tests for the predictive date engine (private.recalc_animal).
-- Run in the Supabase SQL Editor. Everything is rolled back at the end;
-- the final error message lists the results ("ALL n TESTS PASSED").
do $$
declare
  u uuid := gen_random_uuid();
  f uuid;
  cow uuid; goat uuid; ewe uuid; sow uuid; doe uuid; bull uuid; br uuid; ly uuid;
  passed int := 0;
  log text := '';
begin
  insert into auth.users (id, instance_id, aud, role, email, raw_user_meta_data, raw_app_meta_data, created_at, updated_at)
  values (u, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'engine-test@t.ug', '{}', '{}', now(), now());
  insert into public.farms (owner_id, name, district) values (u, 'Test farm', 'Lyantonde') returning id into f;

  insert into public.animals (farm_id, species, tag, sex) values (f, 'Cattle', 'COW1', 'female') returning id into cow;
  insert into public.animals (farm_id, species, tag, sex) values (f, 'Goat', 'GOAT1', 'female') returning id into goat;
  insert into public.animals (farm_id, species, tag, sex) values (f, 'Sheep', 'EWE1', 'female') returning id into ewe;
  insert into public.animals (farm_id, species, tag, sex) values (f, 'Pig', 'SOW1', 'female') returning id into sow;
  insert into public.animals (farm_id, species, tag, sex) values (f, 'Rabbit', 'DOE1', 'female') returning id into doe;
  insert into public.animals (farm_id, species, tag, sex) values (f, 'Cattle', 'BULL1', 'male') returning id into bull;
  insert into public.animals (farm_id, species, tag, flock_size, birth_date) values (f, 'Broilers', 'BATCH1', 200, current_date - 5) returning id into br;
  insert into public.animals (farm_id, species, tag, flock_size, birth_date) values (f, 'Layers', 'LAYERS1', 300, current_date - 10) returning id into ly;

  -- ---------------------------------------------------------- gestation + dry-off + pregnancy heat check
  insert into public.animal_records (farm_id, animal_id, record_type, record_date) values (f, cow, 'pregnancy', current_date - 10);
  if (select due_date - current_date from public.animals where id = cow) = 273 then passed := passed + 1;
  else raise exception 'FAIL 1: cow due date should be service + 283 days'; end if;
  if (select due_date - current_date from public.tasks where animal_id = cow and engine_key = 'birth_due' and status = 'pending') = 273 then passed := passed + 1;
  else raise exception 'FAIL 2: birth_due task'; end if;
  if (select due_date - current_date from public.tasks where animal_id = cow and engine_key = 'dry_off' and status = 'pending') = 213 then passed := passed + 1;
  else raise exception 'FAIL 3: dry-off should be 60 days before calving'; end if;
  if (select due_date - current_date from public.tasks where animal_id = cow and engine_key = 'heat_check' and status = 'pending') = 11 then passed := passed + 1;
  else raise exception 'FAIL 4: pregnancy heat check at service + 21'; end if;

  -- ---------------------------------------------------------- gestation shift: late birth
  insert into public.animal_records (farm_id, animal_id, record_type, record_date) values (f, goat, 'pregnancy', current_date - 155);
  if (select due_date - current_date from public.animals where id = goat) = -5 then passed := passed + 1;
  else raise exception 'FAIL 5: goat due 5 days ago'; end if;
  insert into public.animal_records (farm_id, animal_id, record_type, record_date) values (f, goat, 'birth', current_date - 1);
  if (select due_date from public.animals where id = goat) is null then passed := passed + 1;
  else raise exception 'FAIL 6: due date cleared after birth'; end if;
  if not exists (select 1 from public.tasks where animal_id = goat and engine_key in ('birth_due', 'heat_check') and status = 'pending') then passed := passed + 1;
  else raise exception 'FAIL 7: pregnancy tasks removed after birth'; end if;
  if (select due_date - current_date from public.tasks where animal_id = goat and engine_key = 'wean' and status = 'pending') = 89 then passed := passed + 1;
  else raise exception 'FAIL 8: weaning from ACTUAL (late) birth + 90'; end if;
  if (select due_date - current_date from public.tasks where animal_id = goat and engine_key = 'heat' and status = 'pending') = 59 then passed := passed + 1;
  else raise exception 'FAIL 9: rebreed heat watch at birth + 60'; end if;

  -- ---------------------------------------------------------- correcting the birth date moves downstream dates
  update public.animal_records set record_date = current_date - 11 where animal_id = goat and record_type = 'birth';
  if (select due_date - current_date from public.tasks where animal_id = goat and engine_key = 'wean' and status = 'pending') = 79 then passed := passed + 1;
  else raise exception 'FAIL 10: editing birth date should move weaning'; end if;

  -- ---------------------------------------------------------- early weaning
  insert into public.animal_records (farm_id, animal_id, record_type, record_date) values (f, goat, 'weaning', current_date);
  if not exists (select 1 from public.tasks where animal_id = goat and engine_key = 'wean' and status = 'pending') then passed := passed + 1;
  else raise exception 'FAIL 11: wean task removed once weaned'; end if;

  -- ---------------------------------------------------------- heat cycles
  insert into public.animal_records (farm_id, animal_id, record_type, record_date) values (f, ewe, 'heat', current_date - 5);
  if (select due_date - current_date from public.tasks where animal_id = ewe and engine_key = 'heat' and status = 'pending') = 12 then passed := passed + 1;
  else raise exception 'FAIL 12: sheep next heat at heat + 17'; end if;
  delete from public.animal_records where animal_id = ewe;
  insert into public.animal_records (farm_id, animal_id, record_type, record_date) values (f, ewe, 'heat', current_date - 40);
  -- -40 + 17 = -23 (old), + 17 = -6 (old), + 17 = +11
  if (select due_date - current_date from public.tasks where animal_id = ewe and engine_key = 'heat' and status = 'pending') = 11 then passed := passed + 1;
  else raise exception 'FAIL 13: old heat rolls forward by whole cycles'; end if;

  -- served, then seen on heat again = not pregnant
  insert into public.animal_records (farm_id, animal_id, record_type, record_date) values (f, ewe, 'pregnancy', current_date - 3);
  if (select due_date - current_date from public.animals where id = ewe) = 144 then passed := passed + 1;
  else raise exception 'FAIL 14: sheep gestation 147'; end if;
  insert into public.animal_records (farm_id, animal_id, record_type, record_date) values (f, ewe, 'heat', current_date);
  if (select due_date from public.animals where id = ewe) is null
     and (select due_date - current_date from public.tasks where animal_id = ewe and engine_key = 'heat' and status = 'pending') = 17 then passed := passed + 1;
  else raise exception 'FAIL 15: heat after service cancels the pregnancy'; end if;

  -- deleting a service record removes its due date
  delete from public.animal_records where animal_id = ewe and record_type = 'heat' and record_date = current_date;
  if (select due_date - current_date from public.animals where id = ewe) = 144 then passed := passed + 1;
  else raise exception 'FAIL 16: deleting the heat restores the pregnancy'; end if;
  delete from public.animal_records where animal_id = ewe and record_type = 'pregnancy';
  if (select due_date from public.animals where id = ewe) is null then passed := passed + 1;
  else raise exception 'FAIL 17: deleting the service clears the due date'; end if;

  -- ---------------------------------------------------------- pigs: early farrowing, iron, weaning, heat after weaning
  insert into public.animal_records (farm_id, animal_id, record_type, record_date) values (f, sow, 'pregnancy', current_date - 110);
  if (select due_date - current_date from public.animals where id = sow) = 4 then passed := passed + 1;
  else raise exception 'FAIL 18: pig gestation 114'; end if;
  insert into public.animal_records (farm_id, animal_id, record_type, record_date) values (f, sow, 'birth', current_date - 1);
  if (select due_date - current_date from public.tasks where animal_id = sow and engine_key = 'iron' and status = 'pending') = 1 then passed := passed + 1;
  else raise exception 'FAIL 19: iron injection on day 3 of early litter'; end if;
  if (select due_date - current_date from public.tasks where animal_id = sow and engine_key = 'wean' and status = 'pending') = 27 then passed := passed + 1;
  else raise exception 'FAIL 20: piglets wean at 28 days'; end if;
  -- ticking iron DONE must not bring it back
  update public.tasks set status = 'done' where animal_id = sow and engine_key = 'iron' and status = 'pending';
  if not exists (select 1 from public.tasks where animal_id = sow and engine_key = 'iron' and status = 'pending') then passed := passed + 1;
  else raise exception 'FAIL 21: done iron task re-created'; end if;
  -- wean early (from the task): heat 5 days after weaning
  update public.tasks set status = 'done' where animal_id = sow and engine_key = 'wean' and status = 'pending';
  if (select due_date - current_date from public.tasks where animal_id = sow and engine_key = 'heat' and status = 'pending') = 5 then passed := passed + 1;
  else raise exception 'FAIL 22: sow heat 5 days after weaning'; end if;

  -- ---------------------------------------------------------- rabbits: kindling, weaning, re-mating
  insert into public.animal_records (farm_id, animal_id, record_type, record_date) values (f, doe, 'birth', current_date);
  if (select due_date - current_date from public.tasks where animal_id = doe and engine_key = 'wean' and status = 'pending') = 35
     and (select due_date - current_date from public.tasks where animal_id = doe and engine_key = 'heat' and status = 'pending') = 14 then passed := passed + 1;
  else raise exception 'FAIL 23: rabbit weaning 35 days, re-mating 14 days'; end if;

  -- ---------------------------------------------------------- males get no breeding dates
  insert into public.animal_records (farm_id, animal_id, record_type, record_date) values (f, bull, 'pregnancy', current_date);
  if not exists (select 1 from public.tasks where animal_id = bull and source = 'engine') then passed := passed + 1;
  else raise exception 'FAIL 24: no breeding tasks for males'; end if;

  -- ---------------------------------------------------------- poultry milestones
  if (select due_date - current_date from public.tasks where animal_id = br and engine_key = 'finisher' and status = 'pending') = 16
     and (select due_date - current_date from public.tasks where animal_id = br and engine_key = 'market' and status = 'pending') = 29 then passed := passed + 1;
  else raise exception 'FAIL 25: broiler finisher day 22, market day 35'; end if;
  if (select due_date - current_date from public.tasks where animal_id = ly and engine_key = 'layers_mash' and status = 'pending') = 116
     and (select due_date - current_date from public.tasks where animal_id = ly and engine_key = 'point_of_lay' and status = 'pending') = 130 then passed := passed + 1;
  else raise exception 'FAIL 26: layers mash week 18, first eggs week 20'; end if;
  -- changing the hatch date moves milestones
  update public.animals set birth_date = current_date where id = br;
  if (select due_date - current_date from public.tasks where animal_id = br and engine_key = 'market' and status = 'pending') = 34 then passed := passed + 1;
  else raise exception 'FAIL 27: new hatch date moves market day'; end if;

  -- ---------------------------------------------------------- sold animals lose predictions
  update public.animals set status = 'sold' where id = cow;
  if not exists (select 1 from public.tasks where animal_id = cow and source = 'engine' and status = 'pending')
     and (select due_date from public.animals where id = cow) is null then passed := passed + 1;
  else raise exception 'FAIL 28: sold animal keeps no predicted tasks'; end if;

  raise exception 'ALL % TESTS PASSED (everything rolled back)', passed;
end $$;
