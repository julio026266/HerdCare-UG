# HerdCare UG

A Flutter app that connects livestock farmers in Uganda with veterinarians.

- **Farmers** keep animal records, log births and deaths, and report sick animals.
- **Veterinarians** sign up, wait for approval, then take and resolve farmers' cases.
- **Admins** (hidden login: tap the start screen 9 times quickly) approve vets and assign cases.

The backend is [Supabase](https://supabase.com) (project `frhfutoahxoxvgbahymj`).

## Run the app

This repository holds the app code (`lib/`, `pubspec.yaml`) and the database
migrations (`supabase/migrations/`). Generate the platform folders once, then run:

```bash
flutter create . --project-name herdcare --platforms android,ios,web
flutter pub get
flutter run
```

`flutter create .` keeps the existing `lib/main.dart` and `pubspec.yaml`.

For Android release builds, make sure `android/app/src/main/AndroidManifest.xml`
contains:

```xml
<uses-permission android:name="android.permission.INTERNET"/>
```

## Database

The schema is in `supabase/migrations/` and is already applied to the Supabase project.
To work with it from your computer:

```bash
npx supabase login
npx supabase link --project-ref frhfutoahxoxvgbahymj
npx supabase migration list
```

Tables: `profiles`, `animals`, `cases`, `animal_events`, plus a private
`animal-photos` storage bucket. Row level security is on for every table.

### Making the first admin

Sign up in the app as a farmer, then run this in the Supabase SQL Editor:

```sql
update profiles set role = 'admin'
where id = (select id from auth.users where email = 'your@email.com');
```

## Keys

`lib/main.dart` contains the Supabase **publishable** key, which is safe to ship in
an app. Never commit the `service_role` / secret key or your database password.
