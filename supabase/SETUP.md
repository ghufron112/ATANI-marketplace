# Supabase setup for ATANI

## 1. Create the cloud database

Create a Supabase project, then run `migrations/20261007000000_atani_marketplace.sql` in the Supabase SQL Editor. It creates the profiles, products, addresses, orders, and order-items tables, row-level security policies, and the public product-photo bucket. New Google-authenticated users receive a buyer profile automatically.

## 2. Configure Google sign-in

In Google Auth Platform, create an OAuth Web client. Add the deployed ATANI web origin and local development origin to Authorized JavaScript origins. Add the Supabase Auth callback URL shown in Authentication → Sign In / Providers → Google to Authorized redirect URIs. In Supabase, enable Google and enter that client ID and client secret. Add the ATANI web origin and `io.atani.app://login-callback` to the Supabase redirect URL allow list.

For Android, add the app's SHA-1 certificate fingerprint in Google Auth Platform / Firebase project settings as required by Google sign-in. The Android deep link is configured in `android/app/src/main/AndroidManifest.xml`.

## 3. Configure the Flutter build

Copy `supabase.env.example.json` to the ignored local file `supabase.env.json`, then replace its values with the project's Project URL and publishable key. Run:

```powershell
flutter run --dart-define-from-file=supabase.env.json
```

Use the same `--dart-define-from-file` option when building web or Android. Do not put a database password, service-role key, or Google client secret in this file or the Flutter app.

## 4. Promote the admin account

Sign in once with the admin's Google account. Find its UUID in Authentication → Users, then run this SQL with that exact UUID:

```sql
update public.profiles
set role = 'admin'
where id = 'PASTE-ADMIN-AUTH-USER-UUID-HERE';
```

The Flutter app intentionally does not let a user assign themselves the admin role.

## Notes

Without `supabase.env.json` values, the app keeps its local demo mode and the Google button reports that cloud configuration is missing. The Supabase project and Google OAuth client must be created in their dashboards; this workspace does not have credentials to create or configure those external resources.
