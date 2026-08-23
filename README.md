# WISBIN Admin

WISBIN Admin is a bilingual Flutter dashboard backed by Supabase Auth, PostgreSQL, Realtime, and secured Edge Functions for a Raspberry Pi sorting controller. The existing Material 3 design, Arabic RTL layout, English LTR layout, and persisted theme/language preferences remain intact.

## Fixed waste routing

| Bin | Stored value | English | العربية |
| --- | --- | --- | --- |
| 1 | `metal` | Metal | معدن |
| 2 | `plastic` | Plastic | بلاستيك |
| 3 | `paper` | Paper | ورق |
| 4 | `other` | Other | أخرى |

Glass is never a standalone category. Flutter centralizes this rule in `WasteTypeBinMapping`; PostgreSQL constraints/triggers and Edge validation independently enforce the same boundary.

## Flutter configuration

Configuration uses compile-time `--dart-define` values. Real keys are not read from tracked files.

Mock mode opens the dashboard directly with deterministic local data. Set
`MOCK_AUTO_LOGIN=false` when testing the login screen:

```powershell
flutter run -d edge --dart-define=REPOSITORY_MODE=mock
```

Supabase mode:

```powershell
flutter run -d edge `
  --dart-define=REPOSITORY_MODE=supabase `
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_SUPABASE_PUBLISHABLE_KEY
```

Only a publishable key belongs in Flutter. Supabase mode shows a localized configuration error if either required value is missing or malformed.
Supabase mode always requires an active administrator session. After the first
successful login, `supabase_flutter` persists and restores that session so later
launches open the dashboard directly until logout or session expiry.

## Supabase CLI workflow

Node.js and the Supabase CLI are required. The remote project is linked with the exact Project Ref:

```powershell
npx supabase login
npx supabase link --project-ref oleqimlnnkaskphzjyew
npx supabase db push --dry-run --include-seed
```

After reviewing the dry run and obtaining explicit deployment approval:

```powershell
npx supabase db push --include-seed
npx supabase functions deploy
```

The seed creates one development device, its canonical four bins, valid events/readings, alerts, and completed command examples. It contains no users, passwords, token hashes, or production secrets.

## Local database verification

With Docker daemon running:

```powershell
npx supabase start
npx supabase db reset
npx supabase test db supabase/tests/database
npx supabase db lint --local --schema public,private --fail-on error
```

Edge validation can run without Docker:

```powershell
npx -y deno test supabase/functions/_shared/validation_test.ts
```

## First administrator bootstrap

There is no public registration UI. In the Supabase Dashboard:

1. Disable public email sign-up for the production project.
2. Create or invite the administrator under Authentication → Users using a strong password communicated outside the repository.
3. Copy that Auth user's UUID.
4. In SQL Editor, while signed in as a trusted project owner, insert the profile:

```sql
insert into public.profiles (id, is_active)
values ('AUTH_USER_UUID', true);
```

An Auth session without this active administrator profile is immediately signed out by Flutter, and RLS returns no application data. Do not create credentials or passwords in SQL.

## Marking a physical bin as emptied

In the mobile app, open **Bins**, tap the bin that was physically emptied, choose **Mark as emptied**, and confirm. The authenticated administrator Edge Function atomically sets the level to `0%`, updates `last_emptied_at`, creates one idempotent zero-percent reading, and resolves that bin's active high-fill alert. Flutter never receives direct telemetry-write privileges.

## Android alert notifications

The installed Android app subscribes to the Firebase topic `wisbin_admin_alerts`. Supabase queues a push whenever an alert becomes active and unacknowledged, then `pg_net` invokes the protected `send-alert-notification` Edge Function. The function authenticates the database webhook with a server-only shared secret and sends a high-priority bilingual FCM HTTP v1 message. Neither Firebase private keys nor webhook secrets are stored in Flutter.

Provision this backend from the repository root:

```powershell
.\scripts\provision-firebase-notifications.ps1
```

Download the service-account JSON from Firebase Console only when prompted, provide its local path, and delete or archive it in secure credential storage afterward. Never paste it into chat or commit it. This is a backend-only deployment; an Android APK already containing Firebase Messaging does not need rebuilding. The app must have been opened once, have notification permission, and have network access before the topic can receive messages.

## Raspberry Pi device credential bootstrap

Generate a high-entropy token on a trusted provisioning machine and save it directly to a protected file rather than terminal history. Transfer that file securely to the Pi and restrict its permissions. Compute its SHA-256 digest locally and insert only the lowercase digest into `public.device_credentials` for the device UUID. Never insert or log the original token in Supabase.

Device calls use these headers:

```text
content-type: application/json
x-device-code: WISBIN_DEVICE_CODE
x-device-token: DEVICE_TOKEN_FROM_SECURE_PI_STORAGE
```

See `docs/DEVICE_API.md` for payloads and lifecycle details.

## Troubleshooting

- Invalid login: verify the Auth user, then confirm a matching active `profiles` row exists.
- Empty dashboard with a valid session: inspect RLS and confirm the profile role/status; do not weaken policies.
- Realtime not updating: verify the five tables are in `supabase_realtime`, then reconnect or pull to refresh.
- `permission denied`: verify explicit Data API grants and RLS separately; both are required.
- Supabase configuration screen: pass all three Flutter defines and use a publishable—not secret—key.
- CLI cannot connect locally: start Docker daemon before `supabase start`.
- Device `401`: verify code, token file, stored hash, activation, and revocation status without logging the token.
- Device `429`: respect the one-minute rate window and back off.
- Offline UI: pull to refresh after network recovery; the last successful snapshot remains visible.

## Flutter verification

```powershell
flutter gen-l10n
dart format .
flutter analyze
flutter test
```
