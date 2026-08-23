-- Atomically record a physical bin emptying requested by the administrator.
-- Only the service role used inside the authenticated Edge Function can call it.
create or replace function public.mark_bin_emptied(
  p_device_id uuid,
  p_bin_id uuid,
  p_idempotency_key text
)
returns table (
  bin_id uuid,
  fill_percent numeric,
  emptied_at timestamptz,
  duplicate boolean
)
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_bin_id uuid;
  v_reading_id uuid;
  v_existing_fill numeric;
  v_emptied_at timestamptz := now();
begin
  if char_length(p_idempotency_key) not between 8 and 128
     or p_idempotency_key !~ '^[A-Za-z0-9._:-]+$' then
    raise exception 'Invalid idempotency key' using errcode = '22023';
  end if;

  select b.id
  into v_bin_id
  from public.bins b
  where b.id = p_bin_id
    and b.device_id = p_device_id
    and b.is_active
  for update;

  if v_bin_id is null then
    raise exception 'Active bin not found' using errcode = 'P0002';
  end if;

  insert into public.bin_readings (
    bin_id,
    fill_percent,
    sensor_status,
    reading_at,
    idempotency_key
  ) values (
    v_bin_id,
    0,
    'ok',
    v_emptied_at,
    p_idempotency_key
  )
  on conflict (bin_id, idempotency_key) do nothing
  returning id into v_reading_id;

  if v_reading_id is null then
    select r.fill_percent, r.reading_at
    into v_existing_fill, v_emptied_at
    from public.bin_readings r
    where r.bin_id = v_bin_id
      and r.idempotency_key = p_idempotency_key;

    if v_existing_fill is distinct from 0 then
      raise exception 'Idempotency key belongs to another reading'
        using errcode = '23505';
    end if;
  end if;

  update public.bins
  set current_fill_percent = 0,
      last_emptied_at = v_emptied_at,
      last_reading_at = v_emptied_at
  where id = v_bin_id;

  return query
  select v_bin_id, 0::numeric, v_emptied_at, v_reading_id is null;
end;
$$;

revoke all on function public.mark_bin_emptied(uuid, uuid, text)
  from public, anon, authenticated;
grant execute on function public.mark_bin_emptied(uuid, uuid, text)
  to service_role;
