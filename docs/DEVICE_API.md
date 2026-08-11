# WISBIN device API

All endpoints use `POST`, `application/json`, `x-device-code`, and `x-device-token`. The base URL is `https://PROJECT_REF.supabase.co/functions/v1`. Tokens must be read from secure Pi storage and never logged. Retry network/5xx failures with exponential backoff; reuse the same idempotency key for a logical operation.

## Endpoints

### `device-heartbeat`

```json
{"state":"online","firmware_version":"1.0.0","gateway_version":"1.0.0","last_known_error":null}
```

States: `online`, `offline`, `busy`, `maintenance`, `error`.

### `ingest-waste-event`

```json
{
  "waste_type":"metal",
  "ai_confidence":0.98,
  "classification_result":"classified",
  "operation_status":"completed",
  "succeeded":true,
  "classified_at":"2026-08-11T12:00:00Z",
  "operation_started_at":"2026-08-11T12:00:01Z",
  "operation_completed_at":"2026-08-11T12:00:05Z",
  "idempotency_key":"event-unique-id-001"
}
```

The function derives the destination from the shared canonical mapping; the Pi does not choose an arbitrary bin. Success requires a completed hardware workflow and no hardware error.

### `update-bin-level`

```json
{"bin_number":1,"fill_percent":42,"sensor_status":"ok","reading_at":"2026-08-11T12:00:00Z","idempotency_key":"reading-unique-id-001"}
```

### `ingest-alert`

```json
{"alert_type":"high_fill","severity":"warning","message_key":"alerts.high_fill","bin_number":4,"details":{"fill_percent":84},"idempotency_key":"alert-unique-id-001"}
```

### `poll-device-commands`

Request body is `{}`. The response contains either `"command": null` or one atomically claimed, unexpired command belonging to the authenticated device. Never execute a command after its `expires_at` value.

### `report-command-result`

Running:

```json
{"command_id":"COMMAND_UUID","status":"running"}
```

Final:

```json
{"command_id":"COMMAND_UUID","status":"succeeded","result_details":{"position":"home"}}
```

Failures require a bounded `error_message`. Legal progressions are claimed → running → succeeded/failed, or claimed → succeeded/failed.

## Command allowlist

- `return_home`: `{}`
- `move_to_bin`: `{"bin_number":1}` through `4`
- `run_dc_motor`: `{"duration_ms":1}` through `30000`
- `restart_controller`: `{}`
- `emergency_stop`: `{}`

Unknown fields, oversized JSON, invalid ranges, unsupported categories, cross-device identifiers, duplicates, and invalid transitions are rejected with non-sensitive JSON errors.
