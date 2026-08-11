# WISBIN implementation rules

## Product invariants

- English (`en`, LTR) and Arabic (`ar`, RTL) use Flutter ARB localization. Put all user-facing copy in `lib/l10n/app_*.arb`; do not hardcode copy in widgets.
- Light, dark, and system themes are Riverpod-managed and persisted with SharedPreferences. Preserve readable Material 3 contrast.
- WISBIN has exactly four categories: Bin 1 Metal, Bin 2 Plastic, Bin 3 Paper, Bin 4 Other.
- `WasteType` and `WasteTypeBinMapping` in `lib/domain/waste.dart` are Flutter's only mapping source. PostgreSQL and the shared Edge validation module must enforce the identical invariant.
- Never introduce Glass as a standalone category. Upstream Glass input belongs to Other.
- Deterministic samples and seeds must use the canonical bin for every event.

## Supabase and secrets

- Flutter receives only `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY`, via `--dart-define`. Never add service-role/secret keys, database passwords, administrator passwords, access tokens, or Raspberry Pi device tokens to Flutter or tracked files.
- Keep real `.env` files ignored. Commit placeholder `.env.example` files only.
- The remote Project Ref is exactly `oleqimlnnkaskphzjyew`. Never substitute a dashboard URL in CLI commands.
- Retain both repository modes: `MockWisbinRepository` for local UI development and `SupabaseWisbinRepository` for real data.
- All public application tables require RLS and explicit least-privilege grants. Device telemetry is server-trusted only when written by authenticated Edge Functions.
- Device-facing functions use custom `x-device-code` and `x-device-token` authentication. `verify_jwt = false` is acceptable only with the shared token-hash validation layer intact.
- Do not run `supabase db push`, deploy functions, reset a remote database, or perform another remote mutation without explicit user confirmation.

## Verification

After relevant changes run:

```text
flutter gen-l10n
dart format .
flutter analyze
flutter test
npx deno check <each Edge Function entrypoint>
npx deno test supabase/functions/_shared/validation_test.ts
```

When Docker is running, also run `npx supabase db reset`, `npx supabase test db`, and `npx supabase db lint --local`.
