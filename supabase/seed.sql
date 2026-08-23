-- Development-only sample data. No Auth users, passwords, or device tokens.
insert into public.devices (
  id, device_code, display_name, state, last_heartbeat_at,
  firmware_version, gateway_version
) values (
  '10000000-0000-4000-8000-000000000001',
  'WISBIN_DEV_001',
  'WISBIN Development Station',
  'online',
  now() - interval '20 seconds',
  'dev-firmware',
  'dev-gateway'
) on conflict (id) do nothing;

update public.bins
set current_fill_percent = case bin_number
  when 1 then 42 when 2 then 76 when 3 then 58 when 4 then 96 end,
  last_reading_at = now() - interval '2 minutes'
where device_id = '10000000-0000-4000-8000-000000000001';

insert into public.waste_events (
  id, device_id, destination_bin_id, waste_type, ai_confidence,
  classification_result, operation_status, succeeded, classified_at,
  operation_started_at, operation_completed_at, idempotency_key
)
select values_row.id, d.id, b.id, values_row.waste_type,
  values_row.confidence, 'classified', 'completed', true,
  now() - values_row.age, now() - values_row.age,
  now() - values_row.age + interval '4 seconds', values_row.idempotency_key
from public.devices d
cross join (values
  ('20000000-0000-4000-8000-000000000001'::uuid, 'metal', 0.98000, interval '3 minutes', 'seed-event-metal-001'),
  ('20000000-0000-4000-8000-000000000002'::uuid, 'plastic', 0.94000, interval '8 minutes', 'seed-event-plastic-001'),
  ('20000000-0000-4000-8000-000000000003'::uuid, 'paper', 0.91000, interval '14 minutes', 'seed-event-paper-001'),
  ('20000000-0000-4000-8000-000000000004'::uuid, 'other', 0.73000, interval '21 minutes', 'seed-event-other-001'),
  ('20000000-0000-4000-8000-000000000005'::uuid, 'plastic', 0.96000, interval '29 minutes', 'seed-event-plastic-002')
) as values_row(id, waste_type, confidence, age, idempotency_key)
join public.bins b on b.device_id = d.id and b.waste_type = values_row.waste_type
where d.id = '10000000-0000-4000-8000-000000000001'
on conflict (device_id, idempotency_key) do nothing;

insert into public.bin_readings (
  id, bin_id, fill_percent, sensor_status, reading_at, idempotency_key
)
select gen_random_uuid(), b.id, b.current_fill_percent, 'ok',
  coalesce(b.last_reading_at, now()), 'seed-reading-bin-' || b.bin_number
from public.bins b
where b.device_id = '10000000-0000-4000-8000-000000000001'
on conflict (bin_id, idempotency_key) do nothing;

insert into public.alerts (
  id, device_id, bin_id, alert_type, severity, message_key, details,
  status, idempotency_key, acknowledged_at
)
select
  '30000000-0000-4000-8000-000000000001', d.id, b.id,
  'high_fill', 'critical', 'alerts.high_fill',
  jsonb_build_object(
    'fill_percent', 96,
    'bin_number', 4,
    'threshold_percent', 90
  ),
  'active', 'seed-alert-high-fill-001', null
from public.devices d
join public.bins b on b.device_id = d.id and b.bin_number = 4
where d.id = '10000000-0000-4000-8000-000000000001'
on conflict (device_id, idempotency_key) do nothing;

insert into public.alerts (
  id, device_id, alert_type, severity, message_key, details,
  status, idempotency_key, acknowledged_at
) values (
  '30000000-0000-4000-8000-000000000002',
  '10000000-0000-4000-8000-000000000001',
  'low_confidence', 'info', 'alerts.low_confidence',
  '{"confidence": 0.73}'::jsonb, 'active',
  'seed-alert-low-confidence-001', now() - interval '5 minutes'
) on conflict (device_id, idempotency_key) do nothing;

insert into public.device_commands (
  id, device_id, command_type, parameters, status, requested_by,
  request_id, created_at, expires_at, claimed_at, started_at,
  completed_at, result_details
) values
  (
    '40000000-0000-4000-8000-000000000001',
    '10000000-0000-4000-8000-000000000001',
    'return_home', '{}'::jsonb, 'succeeded', null,
    'seed-command-return-home-001', now() - interval '1 hour',
    now() - interval '55 minutes', now() - interval '59 minutes',
    now() - interval '58 minutes', now() - interval '57 minutes',
    '{"position":"home"}'::jsonb
  ),
  (
    '40000000-0000-4000-8000-000000000002',
    '10000000-0000-4000-8000-000000000001',
    'restart_controller', '{}'::jsonb, 'failed', null,
    'seed-command-restart-001', now() - interval '2 hours',
    now() - interval '115 minutes', now() - interval '119 minutes',
    now() - interval '118 minutes', now() - interval '117 minutes',
    '{}'::jsonb
  )
on conflict (device_id, request_id) do nothing;
