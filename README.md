# HerdCare UG

A Flutter app that connects livestock farmers, their workers and veterinarians in Uganda.

Three ways in, on the start screen: **Veterinarian**, **My farm**, and a hidden **admin**
login (tap the start screen 9 times quickly). Farm workers sign in through **My farm**
and see the farms their owner added them to.

- **Farm owners** add farms and animals (cattle, goats, sheep, broilers, layers, improved and
  local chicken, turkeys, ducks, guinea fowl, pigs, rabbits, dogs, cats), keep health and
  production records, and add workers.
- **Today screen**: greeting, district disease alerts, cows to milk and litres expected,
  broiler batch day, animals due to give birth, and the day's tasks with one-tap DONE.
- **Health schedules** are created automatically when an animal is added
  (e.g. broiler vaccines on day 1, 7, 14 and 21; the calf plan, tick spraying and FMD for cattle; PPR for
  goats and sheep; rabies for dogs and cats; deworming). Recording a pregnancy sets the
  due date, a birth adds piglet iron injection or rabbit weaning, and a treatment adds a
  "check in 3 days" reminder.
- **Poultry (MAAIF manual)**: vaccination calendars and care reminders from the MAAIF *Poultry
  Training Manual for Extension Workers in Uganda* (2019) for commercial broilers (Table 30),
  commercial layers to 80 weeks (Table 29, with feed changes, lighting and the week-18 weight
  check), improved chicken (Kuroiler, Sasso, Rainbow Rooster), local chicken, turkeys, ducks and
  guinea fowl. Turkeys, ducks and guinea fowl get care reminders and a "plan vaccines with your
  vet" reminder, as the manual gives no dated programme for them. Day 1 is the hatch day; every
  poultry flock needs its hatch date. Each reminder carries how to do it (e.g. "in drinking water
  or eye drop").
  - Each flock's page has a **This week** card: brooder temperature, water and feed per bird
    (and in total for the flock), target weight and lighting for its age, from the manual's tables.
  - **Poultry guide** (Records tab, flock pages, vet dashboard): brooding, broilers, layers,
    improved and local chicken, turkeys, ducks, guinea fowl, signs of disease and a disease table,
    biosecurity, and safe vaccine handling (cold chain, water vaccination, Table 50).
  - The calendars are in the `schedule_templates` table (columns `note`, `reference`), so admins
    can adjust them in Supabase; `tools/poultry_calendar.py` generated them.
- **Goats and sheep (Ugandan goat manuals)**: calendars, breeding predictions and a guide from
  Kabirizi's *Goat Production Manual* (2023), NAADS *Goats* (2015) and the Katali Benda goat
  manual, with kid vaccine ages checked against the ICAR-IVRI schedule (2025) and the Fieldvet
  Africa chart. Sheep follow the same plan (no CCPP, "lamb" and "ewe" wording).
  - **From birth** (needs the date of birth): newborn navel and colostrum care, vitamin E +
    selenium where white muscle disease occurs, disbudding (goats), creep feed from week 2,
    castration by 3 weeks (males only), coccidiostat course, clostridial vaccine at 6 and 10 weeks,
    deworming at 8 weeks, separating the sexes at 3 months, PPR at 4 months, first-mating check
    at 10 months (females) and first service at 1 year (males).
  - **Every adult**: deworm every 3 months, clostridial twice a year, PPR, pasteurellosis and FMD
    yearly, CCPP every 3 years (goats), tick spraying every 2 weeks, hoof checks. Each starts 2
    weeks after the animal is added, or when it is old enough (`min_age_days`). An adult added
    without a birth date gets no kid plan.
  - **Each pregnancy** (from a recorded mating): pregnancy check at 21 days (17 for sheep),
    steaming up 6 weeks before, clostridial booster 3 weeks before, "get ready" from day 145,
    due date, weaning at 90 days with deworming, flushing 2 weeks before the next mating and the
    next heat watch. Every task carries how to do it.
  - The goat or sheep page has a **stage card** (newborn, young, growing, young stock, adult, or
    pregnant with a progress bar and what to do now), with links to its **health calendar**
    (real dates, done or late), the **breeding planner** (pick a mating date, or the date you want
    kids born, and see every date that follows) and the **Goat and sheep guide** (breeds in
    Uganda, housing, feeding, breeding, kidding, kid rearing, health checks, a 21-disease table,
    the calendar, biosecurity, records, sheep). The guide is also on the Records tab and in the
    vet dashboard's guides menu.
- **Cattle (MAAIF and ILRI)**: calendars, breeding predictions and a guide from MAAIF's *Guidelines for
  Infection Prevention and Appropriate Antimicrobial Use: Cattle* (2021), MAAIF's *Case Definitions for Priority
  Animal Diseases in Uganda* (2024) and the ILRI *Smallholder Dairy Farmer Training Manual* (Manual 24, 2016).
  Calf vaccine ages follow ILRI Manual 24; MAAIF leaves the programme to each farm's vet, so every vaccine
  note says to follow the district vet.
  - **From birth** (needs the date of birth): navel and colostrum (3 litres within 2 hours, 4 within 6), calf milk
    (about 4-5 litres a day) and scours drink, FMD at 1 and 2 months, lumpy skin and ECF immunisation (ITM) at
    1 month, deworming at 2 months, weaning check at 12 weeks, anthrax and black quarter at 3 months, brucellosis
    S19 for heifer calves at 3 months and a "big enough to serve?" check at 15 months.
  - **Every animal**: tick spraying every week, foot care every 2 weeks (from 6 months), deworming every 3 months
    (from 5 months), FMD every 6 months (from 8 months), lumpy skin, anthrax/black quarter and CBPP (where the vet
    advises) yearly, and a monthly CMT mastitis test for cows from 2 years. An adult added without a birth date
    gets no calf plan.
  - **Each pregnancy** (from a recorded service or AI): heat check at 21 days with heat signs and the AM/PM rule,
    vet pregnancy test (PD) at 7 weeks, dry off 60 days before, steaming up 4 weeks before, calving pen 2 weeks
    before, due date (283 days), weaning at 90 days, and "serve again" from 60 days (AI at 50-75 days; no heat by
    60 days means a vet check). Every task carries how to do it.
  - The cow's page has a **stage card** (newborn calf, young calf, weaner, heifer or young bull, adult cow or
    breeding bull, or pregnant with a progress bar) with links to its **health calendar**, the **breeding planner**
    (pick a service date or the calving date you want) and the **Cattle guide**: breeds, housing and manure, feeding
    and water, heat and AI, dry period and calving, calf rearing, milking and mastitis, health checks, a disease
    table (24 diseases from the MAAIF case definitions, zoonoses marked), ticks and acaricide resistance, the
    calendar, biosecurity and safe medicine use, and records. The guide is also on the Records tab and in the vet
    dashboard's guides menu.
- **Vaccination reminders on the phone**: every pending vaccination, deworming and iron
  injection becomes a phone notification: the evening before (18:30, "Tomorrow: ..."), the
  morning it is due (07:00 by default, "Today: ..."), and the next morning for anything late.
  They are scheduled on the phone (`lib/reminders.dart`), so they ring with no internet and the
  app closed, and they are rebuilt every time the farm's tasks load. Owners and workers both get
  them. If the app is not opened for a week, a reminder asks the farmer to open it so the
  schedule stays current. Settings (on/off, morning time, evening-before, all tasks) are on the
  Farm tab, with a test button. Signing out removes the phone's reminders.
- **Reminders follow the farm's records**: recording a vaccination, deworming, iron injection or
  spraying on an animal ticks off the matching reminder (same kind, due within 60 days before to
  30 days after the date given; for vaccines the name must match, e.g. "PPR" or "Gumboro"), and
  the next one in the series is counted from the date it was actually given. The animal page
  then shows "Done: ..." and "Next: ...". Ticking a reminder DONE still logs the record, now
  linked to the reminder (`animal_records.task_id`).
- **Workers** see the farm's animals, tasks and production records, tick tasks DONE, can add a
  photo, and record milk, eggs, feed and weights.
- **Emergency** red button sends the case with GPS location to approved vets and lists
  vets to call, nearest district first.
- **Records tab** (from the original design): herd numbers, a 12-month births graph,
  death records, sick-animal reports with the vet handling each, a disease-signs guide,
  a report-sick button and a copyable farm records summary; district disease alerts sit
  beside it.
- **Animal photos**: take or choose a photo on each animal's page. Until a photo is taken, the
  photo space shows the enterprise's icon (cow, goat, sheep, chicken, pig, dog); tapping it
  opens the camera, and the photo picker shows the same icon and the animal's name. Photos
  show in the animal list and in the vet's view of the animal's history (vets only see photos
  of animals they have a case for, or of farms shared with them).
- **Production tab** (replaces Money; amounts only, no prices or profit): pick an enterprise
  by its icon and record per day or per animal/batch:
  - cattle and goats: milk (litres), feed used (kg), average weight (kg)
  - poultry: eggs collected, feed used, average weight, birds died
  - sheep, piggery, rabbits, pets: feed used, average weight
  The month shows totals, litres or eggs per day, egg trays and laying rate, the latest
  weight, a daily graph of milk or eggs, and a production report to copy for an extension
  officer. Owners and workers both record; the Today screen's milk and eggs are included.
- **Veterinarians** sign up with the district they work in (and any other districts they
  cover), wait for approval, accept or pass on the cases assigned to them, see emergencies
  first with the animal's history, call the farmer, open the location in maps, switch
  themselves to "away", and post disease alerts.
- **Admins** (hidden login: tap the start screen 9 times quickly) approve vets, see where
  every case was sent and which districts have no vet, allocate cases, and manage disease
  alerts.

### Farm location and vet allocation

- Everyone picks their **district from the list of Uganda's 135 districts plus Kampala** (table
  `districts`, file `lib/districts.dart`); typed names are matched to the list.
- **Farm owners create their farm while signing up**: farm name, district, village and the
  farm's GPS location (taken by standing on the farm). Workers sign up without a farm and are
  added by the owner. New farms and edits use the same district list.
- **Every sick-animal report and emergency is assigned automatically** to one approved vet who
  is available, in this order: a vet in the farm's district, then a vet who covers that
  district, then a vet in the same region. Among those, the vet with the fewest open cases
  gets it (then whoever was assigned longest ago).
- The vet sees it under **Assigned to you** and taps **Accept** or **Pass on**. Passed-on cases
  go to the next vet. A case nobody answers moves on automatically (**emergencies after 15
  minutes, other reports after 12 hours**; a database job checks every 5 minutes). If no vet
  is left in the area, the case is **open to all vets** and the admin sees the district
  flagged.
- **Reporting a sick animal** is a short form: tick the signs seen (the list fits the kind of
  animal, e.g. drop in milk for cattle, twisted neck for poultry), when it started, how many
  animals are sick, any medicine already given, anything else, plus an optional photo and a
  voice note (in any language). The vet sees all of it on the case.
- **Chat on every case** between the farm (owner, the worker who reported, other workers) and the
  vet: text, voice notes (up to 5 minutes) and photos, updated live, with a red dot for new
  messages. The vet a case is waiting for can read and reply before accepting; a vet who passes
  the case on loses access and the next vet sees the whole conversation. Files are in the
  private `case-media` bucket, readable only by the people on the case. The chat needs
  internet; phone calls do not.
- Farmers see who their report was sent to, whether it was accepted, and a call button; the
  emergency screen shows the assigned vet with a big **Call now** button. The Farm tab lists
  **vets near your farm**.

The backend is [Supabase](https://supabase.com) (project `frhfutoahxoxvgbahymj`).

## Development workflow (sprints)

| Sprint | Deliverable | Done criteria | Status |
|---|---|---|---|
| 1 | Schema + predictive date engine | Unit tests pass for heat cycles, gestation shifts, dry-off, weaning and poultry milestones | Done: `supabase/tests/date_engine_test.sql`, 28/28 passing |
| 2 | Luganda/English, login, home, add animal | User logs in once, stays logged in offline, adds animals/batches and sees generated alerts | Built: language switch, saved login, offline cache and send-later queue (reminders for animals added offline appear after they sync) |
| 3 | Event logging + recalculation UI | Logging an early/late birth or weaning updates downstream reminders on screen | Built: "Expected dates" card, "Reminders updated" summary, long-press a record to change its date or delete it |
| 4 | Vet sharing, vet dashboard, sync | Farmers share records with vets; vets filter by zone/species/urgency and sync offline changes | Built: share/stop sharing per farm, vet filters, shared-farm screen, vet actions queue offline |

### Predictive date engine

The database works out dates from what is recorded for each female animal
(`private.recalc_animal`), using `species_biology` (editable by admins):

| Species | Pregnancy (days) | Heat cycle | Dry-off before birth | Weaning | Serve again after birth |
|---|---|---|---|---|---|
| Cattle | 283 | 21 | 60 | 90 | 60 |
| Goat | 150 | 21 | - | 90 | 60 |
| Sheep | 147 | 17 | - | 90 | 60 |
| Pig | 114 | 21 | - | 28 (heat 5 days after weaning) | - |
| Rabbit | 31 | - | - | 35 | 14 |
| Dog / Cat | 63 / 65 | - | - | 56 | - |

Goats and sheep also get steaming up (6 weeks before birth), a clostridial booster (3 weeks
before), a get-ready reminder (5 days before) and flushing (2 weeks before the next mating).

Poultry milestones come from the hatch date: broilers switch to finisher on day 22 and
are weighed for market from day 35; layers switch to layers mash at week 18 and start
laying around week 20.

Any change to a service, heat, birth or weaning record (new, edited date or deleted)
rebuilds that animal's predicted tasks. Seeing an animal on heat after it was served
cancels the predicted pregnancy.

Run the tests: paste `supabase/tests/date_engine_test.sql` into the Supabase SQL Editor.
It ends with "ALL 28 TESTS PASSED (everything rolled back)".
The cattle calendar has its own test, `supabase/tests/cattle_calendar_test.sql` (19 checks, all `t`).

### Offline

The last data seen on each screen is saved on the phone. Without internet the app shows
that data with a grey "Offline" bar, and changes (task DONE, records, milk, eggs, production,
sick reports, emergencies, vet take/resolve) wait in a queue and are sent in order when
the connection returns ("Send now" also sends them). Photos, adding workers, sharing
with vets and creating farms need internet.

### Who sees what

- Farm owner: everything on their farms.
- Workers: animals, records, production records and tasks of farms they were added to.
- Vets: cases assigned to them, open cases with no vet in their area, cases they took, and
  whole farms the owner shared with them. They cannot reroute a case except by passing it on.
- Admins: everything.

### Language

English, Luganda and Runyankore (switch on the start screen or the translate button).
The Luganda and Runyankore text in `lib/i18n.dart` is a first draft and should be checked
by fluent speakers. Any word without a translation shows in English.

## Look and feel

Defined in `lib/theme.dart`, designed for farmers outdoors on low-cost phones:

- **Fonts:** Atkinson Hyperlegible for all text (made for low vision, so letters and numbers
  can't be confused in bright sun) and Lexend for headings and screen titles. Both are fetched
  once by `google_fonts`, kept on the phone, and the system font is used until then.
- **Colours (farmers):** logo green `#007033` for actions and the Today banner, on a pale mint
  background `#EEF6EF` with content on white cards; selected items `#D2E8D8`; gold `#F2B41C`
  (pale `#FCEFC7`) for "due today"; red `#C62828` only for emergencies; dark green ink `#12261B`.
- **Colours (vets):** violet-blue `#4338CA` for everything about the vet: the vet dashboard
  (violet bar on pale lavender `#F2F2FB`, `AppTheme.vet`), the "Chat" buttons (lavender
  `#ECEBFC`) and the Veterinarian button on the start screen. Farm records stay green.
- **Logo in the background:** very faint behind the start screen (`LogoWatermark`), softly in the
  corner of the green Today banner (`BrandHeader`), and faded above empty lists (`EmptyState`).
  Never behind tasks, doses or records, so they stay easy to read.
- **Animal colours:** cattle brown, poultry gold, pigs pink, goats & sheep green, rabbits
  blue, dogs & cats teal. They are used on lists, task cards and charts, and always shown
  beside the animal's name. Checked with a colour-blindness validator.
- **Logo:** the owner's Herd Care Uganda logo: a round green emblem (#007033) with a cow in front of a goat,
  pig, dog and hen on grass, and the name below. Full logo on the start screen (`HerdCareLogo`); the round
  emblem alone for small spaces (`HerdCareMark`) and the phone app icon (on white). Files in `assets/brand/`.
- **Animal icons:** the owner's round line-art icons, one per livestock enterprise (`assets/brand/species/`):
  cow for cattle, goat, sheep, chicken for poultry (broilers and layers), pig for piggery and dog for pets
  (dogs and cats). Rabbits use a white silhouette in the same green circle until a rabbit icon is made.
  Shown in the animal lists, Today screen, vet lists and the "pick an animal" menus, always beside the name
  (`SpeciesIcon`, `SpeciesBadge`, `SpeciesLabel` in `lib/brand.dart`).
- **App icon:** `assets/icon/`. After `flutter create .`, run `dart run flutter_launcher_icons` once.
- **Charts:** thin bars with rounded tops on a baseline, values only on the highest and
  latest month, tap a bar for its number.

## Code layout

```
lib/main.dart              start screen, login / sign-up, role routing
lib/theme.dart             colours, font, species colours
lib/brand.dart             logo and the enterprise icons
lib/common.dart            shared helpers (formatting, dialogs, GPS, camera, calls)
lib/offline.dart           saved data + send-later queue
lib/reminders.dart         vaccination reminders as phone notifications
lib/i18n.dart              English / Luganda / Runyankore text
lib/districts.dart         Uganda districts and regions (same list as the database)
lib/case_report.dart       report a sick animal (signs, onset, number sick, treatment, photo, voice)
lib/case_chat.dart         farm-vet chat on a case (text, voice notes, photos, live)
lib/voice.dart             record and play voice notes
lib/guides/                poultry guide, vaccination calendar, This week card, MAAIF tables;
                           goat and sheep guide, health calendar, breeding planner, stage card
lib/admin_dashboard.dart
lib/vet_dashboard.dart
lib/farm/farm_home.dart    farm picker and bottom tabs
lib/farm/today_tab.dart    the morning screen
lib/farm/animals_tab.dart  animals list and one animal's records
lib/farm/production_tab.dart  production records per enterprise (no money)
lib/farm/alerts_tab.dart
lib/farm/farm_tab.dart     farm details, location, reminder settings, workers, work done
lib/farm/emergency_screen.dart
```

## Test builds (Android APK)

GitHub builds an installable test app on every push to `main` that changes the app
(`.github/workflows/android-test-build.yml`), and on demand from the **Actions** tab
(**Android test build** > **Run workflow**). It generates the Android project, applies the
Android setup below (`tools/ci/configure_android.py`), makes the app icon, checks the code
(`flutter analyze`), runs the unit tests in `test/` and builds the APK.

Download it from the repo's **Releases** page (pre-release "HerdCare UG test build N") on an
Android phone (Android 7 or newer) and allow installing from your browser when asked. Test builds
are signed with a debug key, so they are for testing, not for the Play Store.

## Run the app

Generate the platform folders once, then run:

```bash
flutter create . --project-name herdcare --platforms android,ios,web
flutter pub get
flutter run
```

`flutter create .` keeps the existing `lib/` files and `pubspec.yaml`.

### Android setup

In `android/app/src/main/AndroidManifest.xml`, directly inside `<manifest>`:

```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
<uses-permission android:name="android.permission.RECORD_AUDIO"/>
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
<queries>
  <intent>
    <action android:name="android.intent.action.DIAL" />
    <data android:scheme="tel" />
  </intent>
  <intent>
    <action android:name="android.intent.action.VIEW" />
    <data android:scheme="https" />
  </intent>
</queries>
```

Inside `<application>` (vaccination reminders, and rescheduling them after the phone restarts):

```xml
<receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
<receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
  <intent-filter>
    <action android:name="android.intent.action.BOOT_COMPLETED"/>
    <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
    <action android:name="android.intent.action.QUICKBOOT_POWERON" />
    <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
  </intent-filter>
</receiver>
```

In `android/app/build.gradle.kts` set `compileSdk = 35` and `minSdk = 24`, and turn on
desugaring (needed by the reminders package):

```kotlin
android {
    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}
dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
```

Reminders use inexact alarms (they may ring a few minutes late), so no exact-alarm permission is
needed.

### iOS setup

In `ios/Runner/Info.plist`:

```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>HerdCare sends your location to the vet in an emergency.</string>
<key>NSCameraUsageDescription</key>
<string>Take photos of your animals and of farm work for the vet.</string>
<key>NSPhotoLibraryUsageDescription</key>
<string>Choose a photo of your animal to send to the vet.</string>
<key>NSMicrophoneUsageDescription</key>
<string>Record voice notes for the vet about a sick animal.</string>
```

In `ios/Runner/AppDelegate.swift`, inside `application(_:didFinishLaunchingWithOptions:)` before
`GeneratedPluginRegistrant.register(with: self)`, so reminders also show while the app is open:

```swift
UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
```

## Database

The schema is in `supabase/migrations/` and is already applied to the Supabase project.

Tables: `profiles`, `farms`, `farm_workers`, `animals`, `animal_records`, `tasks`,
`schedule_templates`, `species_biology`, `districts`, `disease_alerts`, `cases`,
`vet_shares`, `case_messages` (and `farm_transactions`, no longer used by the app), plus private storage
buckets `farm-photos`, `animal-photos` and `case-media`. Row level security is on for every table.

The default health schedules live in `schedule_templates`. Admins can change them in the
Supabase Table Editor (for example the PPR or FMD repeat interval) and new animals will
use the new schedule.

Tests: `supabase/tests/date_engine_test.sql` (date engine) and
`supabase/tests/vet_allocation_test.sql` (23 checks: districts, who gets each case, who can see
and take it, passing on, the 15-minute emergency rule) and `supabase/tests/case_chat_test.sql`
(20 checks: who can read and write each case's chat and files) and
`supabase/tests/record_closes_task_test.sql` (records tick off the matching reminder) and
`supabase/tests/goat_sheep_calendar_test.sql` (26 checks: kid and lamb calendars, sex-only lines,
adult start ages, pregnancy predictions for goats and sheep, other species unchanged). All roll
back what they create.

```bash
npx supabase login
npx supabase link --project-ref frhfutoahxoxvgbahymj
npx supabase migration list
```

### Making the first admin

Sign up in the app, then run this in the Supabase SQL Editor:

```sql
update profiles set role = 'admin'
where id = (select id from auth.users where email = 'your@email.com');
```

## Planned next

Login with phone number (needs an SMS provider in Supabase), admin list of farmers with
suspend/delete, Luganda / Runyankore voice input, finding an animal from a photo of its ear tag, video calls with vets, drug-shop stock, a disease map, and 6am push
reminders.

## Keys

`lib/main.dart` contains the Supabase **publishable** key, which is safe to ship in an app.
Never commit a secret / service_role key or your database password.
