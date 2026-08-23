create extension if not exists pg_net with schema extensions;

create table public.alert_push_outbox (
  id uuid primary key default gen_random_uuid(),
  alert_id uuid not null references public.alerts(id) on delete cascade,
  alert_created_at timestamptz not null,
  payload jsonb not null
    check (jsonb_typeof(payload) = 'object' and octet_length(payload::text) <= 16384),
  webhook_request_id bigint,
  webhook_requested_at timestamptz,
  last_error_code text check (last_error_code is null or char_length(last_error_code) <= 32),
  created_at timestamptz not null default now(),
  constraint alert_push_outbox_alert_activation_key
    unique (alert_id, alert_created_at)
);

create index alert_push_outbox_pending_idx
  on public.alert_push_outbox (created_at)
  where webhook_request_id is null;

alter table public.alert_push_outbox enable row level security;
alter table public.alert_push_outbox force row level security;

revoke all on public.alert_push_outbox from public, anon, authenticated;
grant select, insert, update, delete on public.alert_push_outbox to service_role;

create or replace function private.enqueue_active_alert_push()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_bin_number smallint;
  v_fill_percent numeric;
begin
  if new.status <> 'active' or new.acknowledged_at is not null then
    return new;
  end if;
  if tg_op = 'UPDATE'
     and old.status = 'active'
     and old.acknowledged_at is null
     and old.created_at = new.created_at then
    return new;
  end if;

  if new.bin_id is not null then
    select b.bin_number, b.current_fill_percent
    into v_bin_number, v_fill_percent
    from public.bins b
    where b.id = new.bin_id;
  end if;

  insert into public.alert_push_outbox (
    alert_id,
    alert_created_at,
    payload
  ) values (
    new.id,
    new.created_at,
    jsonb_build_object(
      'delivery_id', gen_random_uuid(),
      'alert_id', new.id,
      'alert_type', new.alert_type,
      'severity', new.severity,
      'message_key', new.message_key,
      'bin_number', v_bin_number,
      'fill_percent', v_fill_percent
    )
  ) on conflict (alert_id, alert_created_at) do nothing;

  return new;
end;
$$;

revoke all on function private.enqueue_active_alert_push()
  from public, anon, authenticated;
grant execute on function private.enqueue_active_alert_push() to service_role;

create trigger alerts_enqueue_push
after insert or update of status, acknowledged_at, created_at
on public.alerts
for each row execute function private.enqueue_active_alert_push();

create or replace function private.dispatch_alert_push()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_url text;
  v_secret text;
  v_request_id bigint;
begin
  select decrypted_secret into v_url
  from vault.decrypted_secrets
  where name = 'firebase_alert_webhook_url';

  select decrypted_secret into v_secret
  from vault.decrypted_secrets
  where name = 'firebase_alert_webhook_secret';

  if v_url is null or v_secret is null then
    update public.alert_push_outbox
    set last_error_code = 'configuration_missing'
    where id = new.id;
    return new;
  end if;

  select net.http_post(
    url := v_url,
    headers := jsonb_build_object(
      'content-type', 'application/json',
      'x-wisbin-webhook-secret', v_secret
    ),
    body := new.payload,
    timeout_milliseconds := 10000
  ) into v_request_id;

  update public.alert_push_outbox
  set webhook_request_id = v_request_id,
      webhook_requested_at = now(),
      last_error_code = null
  where id = new.id;
  return new;
exception
  when others then
    update public.alert_push_outbox
    set last_error_code = sqlstate
    where id = new.id;
    return new;
end;
$$;

revoke all on function private.dispatch_alert_push()
  from public, anon, authenticated;
grant execute on function private.dispatch_alert_push() to service_role;

create trigger alert_push_outbox_dispatch
after insert on public.alert_push_outbox
for each row execute function private.dispatch_alert_push();

-- Queue every currently active, unacknowledged alert once after the webhook
-- configuration is provisioned. The unique constraint prevents duplicates.
insert into public.alert_push_outbox (alert_id, alert_created_at, payload)
select
  a.id,
  a.created_at,
  jsonb_build_object(
    'delivery_id', gen_random_uuid(),
    'alert_id', a.id,
    'alert_type', a.alert_type,
    'severity', a.severity,
    'message_key', a.message_key,
    'bin_number', b.bin_number,
    'fill_percent', b.current_fill_percent
  )
from public.alerts a
left join public.bins b on b.id = a.bin_id
where a.status = 'active'
  and a.acknowledged_at is null
on conflict (alert_id, alert_created_at) do nothing;
