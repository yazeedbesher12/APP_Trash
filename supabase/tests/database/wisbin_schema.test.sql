begin;
select plan(15);

select is(
  (
    select string_agg(column_name, ',' order by ordinal_position)
    from information_schema.columns
    where table_schema = 'public' and table_name = 'profiles'
  ),
  'id,created_at,updated_at,is_active',
  'profiles contains only the single-administrator authorization fields'
);

select is(
  (
    select count(*)::integer
    from pg_indexes
    where schemaname = 'public'
      and tablename = 'profiles'
      and indexname = 'profiles_single_active_administrator_idx'
      and indexdef like '%WHERE is_active%'
  ),
  1,
  'at most one active administrator profile is enforced'
);

select ok(
  (
    select pg_get_functiondef(p.oid) like '%p.is_active%'
      and pg_get_functiondef(p.oid) not like '%account_status%'
      and pg_get_functiondef(p.oid) not like '%p.role%'
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'private' and p.proname = 'is_active_administrator'
  ),
  'administrator authorization uses only the active matching profile'
);

insert into public.devices (id, device_code, display_name)
values ('90000000-0000-4000-8000-000000000001', 'TEST_DEVICE_001', 'Test device');

select is(
  (select count(*)::integer from public.bins where device_id = '90000000-0000-4000-8000-000000000001'),
  4,
  'a new device receives exactly four bins'
);

select is(
  (select string_agg(waste_type, ',' order by bin_number) from public.bins where device_id = '90000000-0000-4000-8000-000000000001'),
  'metal,plastic,paper,other',
  'canonical category order is enforced'
);

select throws_ok(
  $$insert into public.bins (device_id, bin_number, waste_type)
    values ('90000000-0000-4000-8000-000000000001', 1, 'plastic')$$,
  '23514', null,
  'category-to-bin mismatches are rejected'
);

select throws_ok(
  $$insert into public.bins (device_id, bin_number, waste_type)
    values ('90000000-0000-4000-8000-000000000001', 4, 'glass')$$,
  '23514', null,
  'glass is rejected as a category'
);

insert into public.waste_events (
  device_id, destination_bin_id, waste_type, ai_confidence,
  classification_result, operation_status, succeeded, classified_at,
  operation_started_at, operation_completed_at, idempotency_key
) select
  '90000000-0000-4000-8000-000000000001', id, 'metal', 0.95,
  'classified', 'completed', true, now(), now(), now(), 'test-event-idempotency-001'
from public.bins
where device_id = '90000000-0000-4000-8000-000000000001' and bin_number = 1;

select lives_ok(
  $$select 1 from public.waste_events where idempotency_key = 'test-event-idempotency-001'$$,
  'a valid canonical waste event is accepted'
);

select throws_ok(
  $$insert into public.waste_events (
      device_id, destination_bin_id, waste_type, ai_confidence,
      classification_result, operation_status, succeeded, classified_at,
      operation_started_at, operation_completed_at, idempotency_key
    ) select
      '90000000-0000-4000-8000-000000000001', id, 'metal', 0.90,
      'classified', 'completed', true, now(), now(), now(), 'test-event-idempotency-001'
    from public.bins
    where device_id = '90000000-0000-4000-8000-000000000001' and bin_number = 1$$,
  '23505', null,
  'waste-event idempotency keys cannot be duplicated'
);

select throws_ok(
  $$insert into public.waste_events (
      device_id, destination_bin_id, waste_type, ai_confidence,
      classification_result, operation_status, succeeded, classified_at,
      idempotency_key
    ) select
      '90000000-0000-4000-8000-000000000001', id, 'metal', 0.90,
      'classified', 'completed', true, now(), 'test-event-no-hardware-completion'
    from public.bins
    where device_id = '90000000-0000-4000-8000-000000000001' and bin_number = 1$$,
  '23514', null,
  'success requires a completed hardware workflow'
);

select throws_ok(
  $$insert into public.waste_events (
      device_id, destination_bin_id, waste_type, ai_confidence,
      classification_result, operation_status, succeeded, classified_at,
      operation_started_at, operation_completed_at, idempotency_key
    ) select
      '90000000-0000-4000-8000-000000000001', id, 'plastic', 0.90,
      'classified', 'completed', true, now(), now(), now(), 'test-event-wrong-bin'
    from public.bins
    where device_id = '90000000-0000-4000-8000-000000000001' and bin_number = 1$$,
  '23514', null,
  'waste events cannot target a bin for another category'
);

insert into public.device_commands (
  device_id, command_type, parameters, status, request_id,
  created_at, expires_at, completed_at
) values (
  '90000000-0000-4000-8000-000000000001', 'return_home', '{}',
  'succeeded', 'test-command-idempotency-001', now() - interval '2 minutes',
  now() - interval '1 minute', now() - interval '90 seconds'
);

select throws_ok(
  $$insert into public.device_commands (
      device_id, command_type, parameters, status, request_id,
      created_at, expires_at, completed_at
    ) values (
      '90000000-0000-4000-8000-000000000001', 'return_home', '{}',
      'succeeded', 'test-command-idempotency-001', now() - interval '2 minutes',
      now() - interval '1 minute', now() - interval '90 seconds'
    )$$,
  '23505', null,
  'command request ids cannot be duplicated per device'
);

select throws_ok(
  $$insert into public.device_commands (
      device_id, command_type, parameters, status, request_id,
      created_at, expires_at, completed_at
    ) values (
      '90000000-0000-4000-8000-000000000001', 'move_to_bin', '{"bin_number":5}',
      'failed', 'test-command-invalid-bin-001', now() - interval '2 minutes',
      now() - interval '1 minute', now() - interval '90 seconds'
    )$$,
  '23514', null,
  'invalid command parameters are rejected'
);

select ok(
  not exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and (qual = 'true' or with_check = 'true')
  ),
  'no application policy grants broad true access'
);

select is(
  (select count(*)::integer from pg_policies where schemaname = 'public'),
  9,
  'only the reviewed administrator policies exist'
);

select is(
  (
    select count(*)::integer
    from pg_class c
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and c.relname in (
        'profiles', 'devices', 'bins', 'waste_events', 'bin_readings',
        'alerts', 'device_commands', 'device_credentials', 'device_api_requests'
      )
      and c.relrowsecurity
  ),
  9,
  'RLS is enabled on every application and device-security table'
);

select * from finish();
rollback;
