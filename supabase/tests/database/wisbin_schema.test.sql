begin;
select plan(28);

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

select is(
  (select min(alert_threshold_percent)::integer from public.bins where device_id = '90000000-0000-4000-8000-000000000001'),
  90,
  'new bins use the 90 percent mobile alert threshold'
);

update public.bins
set current_fill_percent = 91
where device_id = '90000000-0000-4000-8000-000000000001'
  and bin_number = 1;

select is(
  (select (details ->> 'fill_percent')::integer from public.alerts where device_id = '90000000-0000-4000-8000-000000000001' and bin_id = (select id from public.bins where device_id = '90000000-0000-4000-8000-000000000001' and bin_number = 1) and alert_type = 'high_fill' and status = 'active'),
  91,
  'a bin above 90 receives a current active high-fill alert'
);

update public.bins
set current_fill_percent = 95
where device_id = '90000000-0000-4000-8000-000000000001'
  and bin_number = 2;

select is(
  (select count(*)::integer from public.alerts where device_id = '90000000-0000-4000-8000-000000000001' and alert_type = 'high_fill' and status = 'active'),
  2,
  'multiple bins above 90 each keep an active mobile alert'
);

select is(
  (select count(*)::integer from public.alert_push_outbox),
  2,
  'each newly active alert queues one push delivery'
);

update public.bins
set current_fill_percent = 90
where device_id = '90000000-0000-4000-8000-000000000001'
  and bin_number = 1;

select is(
  (select count(*)::integer from public.alerts where device_id = '90000000-0000-4000-8000-000000000001' and alert_type = 'high_fill' and status = 'active'),
  1,
  'an alert resolves when its bin returns to 90 percent'
);

update public.bins
set current_fill_percent = 96
where device_id = '90000000-0000-4000-8000-000000000001'
  and bin_number = 2;

select is(
  (select count(*)::integer from public.alerts where device_id = '90000000-0000-4000-8000-000000000001' and bin_id = (select id from public.bins where device_id = '90000000-0000-4000-8000-000000000001' and bin_number = 2) and alert_type = 'high_fill'),
  1,
  'updating a high bin refreshes its alert without creating a duplicate'
);

select is(
  (select count(*)::integer from public.alert_push_outbox),
  2,
  'refreshing an already-active alert does not queue duplicate push delivery'
);

select lives_ok(
  $$select * from public.mark_bin_emptied(
    '90000000-0000-4000-8000-000000000001',
    (select id from public.bins where device_id = '90000000-0000-4000-8000-000000000001' and bin_number = 2),
    'test-empty-bin-idempotency-001'
  )$$,
  'the trusted empty-bin operation succeeds for an active bin'
);

select ok(
  (select current_fill_percent = 0 and last_emptied_at is not null
   from public.bins
   where device_id = '90000000-0000-4000-8000-000000000001' and bin_number = 2),
  'emptying a bin resets its level and records when it was emptied'
);

select is(
  (select count(*)::integer
   from public.bin_readings
   where bin_id = (select id from public.bins where device_id = '90000000-0000-4000-8000-000000000001' and bin_number = 2)
     and idempotency_key = 'test-empty-bin-idempotency-001'
     and fill_percent = 0),
  1,
  'emptying a bin creates one zero-percent reading'
);

select is(
  (select count(*)::integer
   from public.alerts
   where device_id = '90000000-0000-4000-8000-000000000001'
     and bin_id = (select id from public.bins where device_id = '90000000-0000-4000-8000-000000000001' and bin_number = 2)
     and alert_type = 'high_fill'
     and status = 'active'),
  0,
  'emptying a bin resolves its active high-fill alert'
);

do $$
begin
  perform * from public.mark_bin_emptied(
    '90000000-0000-4000-8000-000000000001',
    (select id from public.bins where device_id = '90000000-0000-4000-8000-000000000001' and bin_number = 2),
    'test-empty-bin-idempotency-001'
  );
end;
$$;

select is(
  (select count(*)::integer
   from public.bin_readings
   where bin_id = (select id from public.bins where device_id = '90000000-0000-4000-8000-000000000001' and bin_number = 2)
     and idempotency_key = 'test-empty-bin-idempotency-001'),
  1,
  'repeating an empty-bin request does not duplicate its reading'
);

update public.bins
set current_fill_percent = 91
where device_id = '90000000-0000-4000-8000-000000000001'
  and bin_number = 2;

select is(
  (select count(*)::integer
   from public.alert_push_outbox
   where alert_id = (
     select id from public.alerts
     where device_id = '90000000-0000-4000-8000-000000000001'
       and bin_id = (select id from public.bins where device_id = '90000000-0000-4000-8000-000000000001' and bin_number = 2)
       and alert_type = 'high_fill'
   )),
  2,
  'reactivating a resolved alert queues a new push delivery'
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
        'alerts', 'device_commands', 'device_credentials', 'device_api_requests',
        'alert_push_outbox'
      )
      and c.relrowsecurity
  ),
  10,
  'RLS is enabled on every application and device-security table'
);

select * from finish();
rollback;
