-- The app counts the hatch day as Day 1, so "day 7" in the MAAIF tables is 6 days after hatching.
update public.schedule_templates
   set offset_days = offset_days - 1
 where species in ('Broilers', 'Layers', 'Improved chicken', 'Local chicken', 'Turkey', 'Duck', 'Guinea fowl')
   and base = 'birth'
   and offset_days > 0;
