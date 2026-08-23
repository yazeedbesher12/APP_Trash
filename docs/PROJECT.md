# WISBIN architecture

## Runtime composition

`AppConfig` selects `mock` or `supabase` using `--dart-define`. Riverpod provides the selected authentication service and repository. `AuthGate` restores the Supabase session, fetches the caller's RLS-protected active administrator profile, and displays the application only when both checks pass.

`WisbinDataController` owns one repository subscription, debounces Realtime events, reloads one immutable snapshot, and disposes its subscription. Screens share loading, empty, error, offline, retry, and pull-to-refresh behavior. Stored category strings are converted into `WasteType` and localized only in the presentation layer.

## Repositories

- `MockWisbinRepository`: deterministic development data, acknowledgement, command validation/idempotency, and an in-process update stream.
- `SupabaseWisbinRepository`: loads device status, bins, waste events, readings, active alerts, and commands; acknowledges alerts; securely marks physically emptied bins; creates allowlisted commands; and subscribes once to Realtime changes.

Business validation for category routing and device command parameters lives in the domain layer rather than widgets.

## Database schema

The versioned migration creates:

- `profiles`: one-to-one with `auth.users`; administrator role and active/suspended/disabled status.
- `devices`: code, display name, operational state, heartbeat, versions, error, and activation.
- `bins`: four per device, created automatically by trigger, with canonical category, fill/threshold, readings, emptying, and activation state.
- `waste_events`: destination, category, confidence, classification/operation state, hardware completion/error, timestamps, and device-scoped idempotency.
- `bin_readings`: sensor status, percentage, timestamp, and bin-scoped idempotency.
- `alerts`: device/optional bin, type, severity, localization message key, structured details, lifecycle, acknowledgement, and idempotency.
- `device_commands`: five allowlisted types, validated JSON, six lifecycle states, requester, expiry/claim/run/completion timestamps, result/error, and device-scoped request idempotency.
- `device_credentials`: SHA-256 device token digests only; unavailable to Flutter.
- `device_api_requests`: protected request audit used for rate limiting.
- `alert_push_outbox`: protected, service-only records for one asynchronous push attempt per alert activation.

UUID primary keys, indexed foreign keys, partial/composite indexes, `timestamptz`, check constraints, safe update triggers, immutable command fields, and legal status transitions are enforced in PostgreSQL. A device insert automatically creates all four bins. A waste-event trigger verifies device, bin, category, and canonical number together.

## RLS and privileges

Every application/security table enables and forces RLS. Data API grants are explicit:

- `anon` receives no table access.
- `authenticated` may select dashboard tables only when `private.is_active_administrator()` succeeds.
- Administrators receive column-limited alert acknowledgement and command insertion privileges with matching RLS checks.
- No client role may insert or update device telemetry, credentials, device state, bins, readings, or events.
- No client role may create/update profiles, so self-promotion is impossible.
- `service_role` has the required table privileges and bypasses RLS only inside trusted Edge runtime code.

The administrator helper is a `security definer` function in the unexposed `private` schema with an empty search path, avoiding recursive profile RLS and search-path attacks. There are no `using (true)` authenticated policies.

## Realtime

`devices`, `bins`, `waste_events`, `alerts`, and `device_commands` use full replica identity and are added idempotently to `supabase_realtime`. Flutter uses one channel and converts notifications into a debounced repository refresh, preventing duplicate listeners and maintaining one consistent snapshot.

## Secure device API

The six device functions are `device-heartbeat`, `ingest-waste-event`, `update-bin-level`, `ingest-alert`, `poll-device-commands`, and `report-command-result`. JWT gateway verification is explicitly disabled because the Pi is not a Supabase user. Replacement authentication is mandatory and centralized in `_shared/device_auth.ts`:

1. Validate method, JSON content type, size, fields, and headers.
2. Resolve an active device by its restricted code.
3. Hash the presented token with SHA-256 and compare against the stored digest using constant-work comparison.
4. Enforce a protected database-backed per-minute request limit.
5. Execute bounded-time queries with server-only administrator access.

Functions never return secrets or stack traces. Device-scoped filters prevent cross-device command access. Inserts use unique idempotency keys. Polling claims only unexpired queued commands through a conditional update, providing at-most-once claim semantics under concurrent polling. PostgreSQL rechecks expiry and legal lifecycle transitions.

`mark-bin-emptied` is a separate administrator-facing function. It requires a valid Supabase user JWT and an active administrator profile, then calls a service-role-only, security-invoker PostgreSQL function. The database operation locks the selected active bin and atomically records a zero-percent reading, updates the bin's emptying timestamps, and resolves its high-fill alert through the existing alert synchronization trigger. Repeated idempotency keys do not create duplicate readings.

Active, unacknowledged alerts are also inserted idempotently into `alert_push_outbox`. An asynchronous `pg_net` trigger calls `send-alert-notification`; the Edge Function validates a constant-time shared-secret header, mints a short-lived Google OAuth token from hosted Firebase service-account secrets, and sends a bilingual high-priority message to `wisbin_admin_alerts`. The app opens the Alerts tab when the notification is tapped. Push delivery never blocks the database alert transaction, and no Firebase private credential is exposed to Flutter or authenticated database clients.

Detailed request payloads are in `docs/DEVICE_API.md`.

## Theme and localization

Flutter ARB files provide English and Arabic content. Arabic remains RTL, English LTR, and the top control ordering remains visually fixed. Theme and locale are Riverpod-managed and persisted. Supabase state/error/auth text is localized through the same ARB pipeline.

## Deployment boundary

Local files may be created and checked without approval. `db push`, seed application, Edge deployment, secret updates, and other remote mutations require explicit confirmation. Project Ref: `oleqimlnnkaskphzjyew`.
