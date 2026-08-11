-- WISBIN core schema. The public schema is exposed through the Data API, so
-- every table uses explicit grants and RLS. Privileged helpers live outside it.

create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated, service_role;

create or replace function private.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create or replace function private.jsonb_has_exact_keys(
  payload jsonb,
  allowed_keys text[]
)
returns boolean
language sql
immutable
strict
set search_path = ''
as $$
  select
    jsonb_typeof(payload) = 'object' and
    not exists (
      select 1 from jsonb_object_keys(payload) as keys(key)
      where not (keys.key = any(allowed_keys))
    ) and
    not exists (
      select 1 from unnest(allowed_keys) as required(required_key)
      where not (payload ? required.required_key)
    );
$$;

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null check (char_length(full_name) between 1 and 120),
  role text not null default 'administrator'
    check (role in ('administrator')),
  account_status text not null default 'active'
    check (account_status in ('active', 'suspended', 'disabled')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.devices (
  id uuid primary key default gen_random_uuid(),
  device_code text not null unique
    check (device_code ~ '^[A-Z0-9][A-Z0-9_-]{2,63}$'),
  display_name text not null check (char_length(display_name) between 1 and 120),
  state text not null default 'offline'
    check (state in ('online', 'offline', 'busy', 'maintenance', 'error')),
  last_heartbeat_at timestamptz,
  firmware_version text check (firmware_version is null or char_length(firmware_version) <= 64),
  gateway_version text check (gateway_version is null or char_length(gateway_version) <= 64),
  last_known_error text check (last_known_error is null or char_length(last_known_error) <= 500),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.bins (
  id uuid primary key default gen_random_uuid(),
  device_id uuid not null references public.devices(id) on delete cascade,
  bin_number smallint not null check (bin_number between 1 and 4),
  waste_type text not null
    check (waste_type in ('metal', 'plastic', 'paper', 'other')),
  current_fill_percent numeric(5,2) not null default 0
    check (current_fill_percent between 0 and 100),
  alert_threshold_percent numeric(5,2) not null default 80
    check (alert_threshold_percent between 0 and 100),
  last_emptied_at timestamptz,
  last_reading_at timestamptz,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint bins_device_number_key unique (device_id, bin_number),
  constraint bins_device_waste_type_key unique (device_id, waste_type),
  constraint bins_canonical_mapping_check check (
    (bin_number = 1 and waste_type = 'metal') or
    (bin_number = 2 and waste_type = 'plastic') or
    (bin_number = 3 and waste_type = 'paper') or
    (bin_number = 4 and waste_type = 'other')
  )
);

create table public.waste_events (
  id uuid primary key default gen_random_uuid(),
  device_id uuid not null references public.devices(id) on delete cascade,
  destination_bin_id uuid not null references public.bins(id) on delete restrict,
  waste_type text not null
    check (waste_type in ('metal', 'plastic', 'paper', 'other')),
  ai_confidence numeric(6,5) not null check (ai_confidence between 0 and 1),
  classification_result text not null
    check (classification_result in ('classified', 'low_confidence', 'fallback')),
  operation_status text not null
    check (operation_status in ('classified', 'routing', 'completed', 'failed')),
  succeeded boolean not null default false,
  hardware_error_code text
    check (hardware_error_code is null or char_length(hardware_error_code) <= 64),
  hardware_error_message text
    check (hardware_error_message is null or char_length(hardware_error_message) <= 500),
  classified_at timestamptz not null,
  operation_started_at timestamptz,
  operation_completed_at timestamptz,
  idempotency_key text not null check (char_length(idempotency_key) between 8 and 128),
  created_at timestamptz not null default now(),
  constraint waste_events_device_idempotency_key unique (device_id, idempotency_key),
  constraint waste_events_success_requires_completion check (
    not succeeded or (
      operation_status = 'completed' and
      operation_completed_at is not null and
      hardware_error_code is null and
      hardware_error_message is null
    )
  ),
  constraint waste_events_completion_order_check check (
    operation_completed_at is null or
    operation_started_at is null or
    operation_completed_at >= operation_started_at
  )
);

create table public.bin_readings (
  id uuid primary key default gen_random_uuid(),
  bin_id uuid not null references public.bins(id) on delete cascade,
  fill_percent numeric(5,2) not null check (fill_percent between 0 and 100),
  sensor_status text not null default 'ok'
    check (sensor_status in ('ok', 'degraded', 'error', 'offline')),
  reading_at timestamptz not null,
  idempotency_key text not null check (char_length(idempotency_key) between 8 and 128),
  created_at timestamptz not null default now(),
  constraint bin_readings_bin_idempotency_key unique (bin_id, idempotency_key)
);

create table public.alerts (
  id uuid primary key default gen_random_uuid(),
  device_id uuid not null references public.devices(id) on delete cascade,
  bin_id uuid references public.bins(id) on delete cascade,
  alert_type text not null check (char_length(alert_type) between 1 and 64),
  severity text not null check (severity in ('info', 'warning', 'critical')),
  message_key text not null check (message_key ~ '^[a-z][a-z0-9_.-]{1,127}$'),
  details jsonb not null default '{}'::jsonb
    check (jsonb_typeof(details) = 'object' and octet_length(details::text) <= 4096),
  status text not null default 'active' check (status in ('active', 'resolved')),
  idempotency_key text not null check (char_length(idempotency_key) between 8 and 128),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  resolved_at timestamptz,
  acknowledged_at timestamptz,
  acknowledged_by uuid references public.profiles(id) on delete set null,
  constraint alerts_device_idempotency_key unique (device_id, idempotency_key),
  constraint alerts_resolved_timestamp_check check (
    (status = 'active' and resolved_at is null) or
    (status = 'resolved' and resolved_at is not null)
  )
);

create table public.device_commands (
  id uuid primary key default gen_random_uuid(),
  device_id uuid not null references public.devices(id) on delete cascade,
  command_type text not null check (
    command_type in (
      'return_home', 'move_to_bin', 'run_dc_motor',
      'restart_controller', 'emergency_stop'
    )
  ),
  parameters jsonb not null default '{}'::jsonb,
  status text not null default 'queued' check (
    status in ('queued', 'claimed', 'running', 'succeeded', 'failed', 'cancelled')
  ),
  requested_by uuid references public.profiles(id) on delete restrict,
  request_id text not null check (char_length(request_id) between 8 and 128),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '5 minutes'),
  claimed_at timestamptz,
  started_at timestamptz,
  completed_at timestamptz,
  result_details jsonb,
  error_message text check (error_message is null or char_length(error_message) <= 500),
  constraint device_commands_device_request_key unique (device_id, request_id),
  constraint device_commands_expiration_check check (expires_at > created_at),
  constraint device_commands_json_check check (
    jsonb_typeof(parameters) = 'object' and
    octet_length(parameters::text) <= 2048 and
    (result_details is null or (
      jsonb_typeof(result_details) = 'object' and
      octet_length(result_details::text) <= 4096
    ))
  ),
  constraint device_commands_parameter_allowlist_check check (
    (command_type in ('return_home', 'restart_controller', 'emergency_stop')
      and parameters = '{}'::jsonb) or
    (command_type = 'move_to_bin'
      and parameters ? 'bin_number'
      and (parameters->>'bin_number') ~ '^[1-4]$'
      and private.jsonb_has_exact_keys(parameters, array['bin_number'])) or
    (command_type = 'run_dc_motor'
      and parameters ? 'duration_ms'
      and (parameters->>'duration_ms') ~ '^[0-9]{1,5}$'
      and (parameters->>'duration_ms')::integer between 1 and 30000
      and private.jsonb_has_exact_keys(parameters, array['duration_ms']))
  ),
  constraint device_commands_lifecycle_check check (
    (status = 'queued' and claimed_at is null and started_at is null and completed_at is null) or
    (status = 'claimed' and claimed_at is not null and started_at is null and completed_at is null) or
    (status = 'running' and claimed_at is not null and started_at is not null and completed_at is null) or
    (status in ('succeeded', 'failed') and completed_at is not null) or
    (status = 'cancelled' and completed_at is not null)
  ),
  constraint device_commands_active_requester_check check (
    status in ('succeeded', 'failed', 'cancelled') or requested_by is not null
  )
);

-- This hash is never returned to Flutter. Edge Functions use service-role access
-- to compare a presented device token with the stored SHA-256 digest.
create table public.device_credentials (
  device_id uuid primary key references public.devices(id) on delete cascade,
  token_sha256 text not null
    check (token_sha256 ~ '^[0-9a-f]{64}$'),
  is_active boolean not null default true,
  rotated_at timestamptz not null default now(),
  revoked_at timestamptz,
  created_at timestamptz not null default now()
);

create table public.device_api_requests (
  id uuid primary key default gen_random_uuid(),
  device_id uuid not null references public.devices(id) on delete cascade,
  endpoint text not null check (char_length(endpoint) between 1 and 64),
  requested_at timestamptz not null default now()
);

create index profiles_active_admin_idx on public.profiles (id)
  where role = 'administrator' and account_status = 'active';
create index bins_device_active_idx on public.bins (device_id, bin_number)
  where is_active;
create index waste_events_device_classified_idx
  on public.waste_events (device_id, classified_at desc);
create index waste_events_destination_bin_idx
  on public.waste_events (destination_bin_id);
create index bin_readings_bin_reading_idx
  on public.bin_readings (bin_id, reading_at desc);
create index alerts_device_active_idx
  on public.alerts (device_id, created_at desc) where status = 'active';
create index alerts_bin_id_idx on public.alerts (bin_id) where bin_id is not null;
create index alerts_acknowledged_by_idx
  on public.alerts (acknowledged_by) where acknowledged_by is not null;
create index device_commands_poll_idx
  on public.device_commands (device_id, created_at)
  where status = 'queued';
create index device_commands_requested_by_idx
  on public.device_commands (requested_by) where requested_by is not null;
create index device_api_requests_rate_idx
  on public.device_api_requests (device_id, requested_at desc);

create trigger profiles_set_updated_at
before update on public.profiles
for each row execute function private.set_updated_at();
create trigger devices_set_updated_at
before update on public.devices
for each row execute function private.set_updated_at();
create trigger bins_set_updated_at
before update on public.bins
for each row execute function private.set_updated_at();
create trigger alerts_set_updated_at
before update on public.alerts
for each row execute function private.set_updated_at();
create trigger device_commands_set_updated_at
before update on public.device_commands
for each row execute function private.set_updated_at();

create or replace function private.create_canonical_bins()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.bins (device_id, bin_number, waste_type)
  values
    (new.id, 1, 'metal'),
    (new.id, 2, 'plastic'),
    (new.id, 3, 'paper'),
    (new.id, 4, 'other');
  return new;
end;
$$;

create trigger devices_create_canonical_bins
after insert on public.devices
for each row execute function private.create_canonical_bins();

create or replace function private.validate_waste_event_bin()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if not exists (
    select 1
    from public.bins b
    where b.id = new.destination_bin_id
      and b.device_id = new.device_id
      and b.waste_type = new.waste_type
      and b.bin_number = case new.waste_type
        when 'metal' then 1 when 'plastic' then 2
        when 'paper' then 3 when 'other' then 4 end
      and b.is_active
  ) then
    raise exception using
      errcode = '23514',
      message = 'waste event destination does not match canonical bin mapping';
  end if;
  return new;
end;
$$;

create trigger waste_events_validate_destination
before insert or update of device_id, destination_bin_id, waste_type
on public.waste_events
for each row execute function private.validate_waste_event_bin();

create or replace function private.validate_alert_bin()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.bin_id is not null and not exists (
    select 1 from public.bins b
    where b.id = new.bin_id and b.device_id = new.device_id
  ) then
    raise exception using errcode = '23514', message = 'alert bin belongs to another device';
  end if;
  return new;
end;
$$;

create trigger alerts_validate_bin
before insert or update of device_id, bin_id on public.alerts
for each row execute function private.validate_alert_bin();

create or replace function private.enforce_command_transition()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if row(new.device_id, new.command_type, new.parameters, new.requested_by, new.request_id, new.created_at, new.expires_at)
     is distinct from
     row(old.device_id, old.command_type, old.parameters, old.requested_by, old.request_id, old.created_at, old.expires_at) then
    raise exception using errcode = '23514', message = 'immutable command fields cannot be changed';
  end if;

  if not (
    (old.status = 'queued' and new.status in ('claimed', 'cancelled')) or
    (old.status = 'claimed' and new.status in ('running', 'succeeded', 'failed')) or
    (old.status = 'running' and new.status in ('succeeded', 'failed'))
  ) then
    raise exception using errcode = '23514', message = 'invalid command status transition';
  end if;

  if old.status = 'queued' and new.status = 'claimed' and old.expires_at <= now() then
    raise exception using errcode = '23514', message = 'expired commands cannot be claimed';
  end if;
  return new;
end;
$$;

create trigger device_commands_validate_transition
before update on public.device_commands
for each row execute function private.enforce_command_transition();

create or replace function private.is_active_administrator()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role = 'administrator'
      and p.account_status = 'active'
  );
$$;

revoke all on function private.is_active_administrator() from public, anon;
revoke all on all functions in schema private from public, anon, authenticated;
grant execute on function private.is_active_administrator() to authenticated;
grant execute on function private.jsonb_has_exact_keys(jsonb, text[]) to authenticated;
grant execute on all functions in schema private to service_role;

alter table public.profiles enable row level security;
alter table public.devices enable row level security;
alter table public.bins enable row level security;
alter table public.waste_events enable row level security;
alter table public.bin_readings enable row level security;
alter table public.alerts enable row level security;
alter table public.device_commands enable row level security;
alter table public.device_credentials enable row level security;
alter table public.device_api_requests enable row level security;

alter table public.profiles force row level security;
alter table public.devices force row level security;
alter table public.bins force row level security;
alter table public.waste_events force row level security;
alter table public.bin_readings force row level security;
alter table public.alerts force row level security;
alter table public.device_commands force row level security;
alter table public.device_credentials force row level security;
alter table public.device_api_requests force row level security;

revoke all on all tables in schema public from anon, authenticated;
grant select, insert, update, delete on public.profiles, public.devices,
  public.bins, public.waste_events, public.bin_readings, public.alerts,
  public.device_commands, public.device_credentials,
  public.device_api_requests to service_role;
grant select on public.profiles, public.devices, public.bins,
  public.waste_events, public.bin_readings, public.alerts,
  public.device_commands to authenticated;
grant update (acknowledged_at, acknowledged_by) on public.alerts to authenticated;
grant insert (
  device_id, command_type, parameters, requested_by, request_id, expires_at
) on public.device_commands to authenticated;

create policy profiles_admin_select on public.profiles
for select to authenticated
using ((select private.is_active_administrator()));

create policy devices_admin_select on public.devices
for select to authenticated
using ((select private.is_active_administrator()));

create policy bins_admin_select on public.bins
for select to authenticated
using ((select private.is_active_administrator()));

create policy waste_events_admin_select on public.waste_events
for select to authenticated
using ((select private.is_active_administrator()));

create policy bin_readings_admin_select on public.bin_readings
for select to authenticated
using ((select private.is_active_administrator()));

create policy alerts_admin_select on public.alerts
for select to authenticated
using ((select private.is_active_administrator()));

create policy alerts_admin_acknowledge on public.alerts
for update to authenticated
using ((select private.is_active_administrator()))
with check (
  (select private.is_active_administrator()) and
  acknowledged_by = (select auth.uid()) and
  acknowledged_at is not null
);

create policy device_commands_admin_select on public.device_commands
for select to authenticated
using ((select private.is_active_administrator()));

create policy device_commands_admin_insert on public.device_commands
for insert to authenticated
with check (
  (select private.is_active_administrator()) and
  requested_by = (select auth.uid()) and
  status = 'queued' and
  expires_at > now()
);

alter table public.devices replica identity full;
alter table public.bins replica identity full;
alter table public.waste_events replica identity full;
alter table public.alerts replica identity full;
alter table public.device_commands replica identity full;

do $$
declare
  table_name text;
begin
  foreach table_name in array array[
    'devices', 'bins', 'waste_events', 'alerts', 'device_commands'
  ]
  loop
    if not exists (
      select 1
      from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = table_name
    ) then
      execute format(
        'alter publication supabase_realtime add table public.%I',
        table_name
      );
    end if;
  end loop;
end;
$$;
