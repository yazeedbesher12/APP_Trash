alter table public.bins
  alter column alert_threshold_percent set default 90;

create or replace function private.sync_high_fill_alert_from_bin()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  existing_alert_id uuid;
  existing_alert_status text;
begin
  select a.id, a.status
  into existing_alert_id, existing_alert_status
  from public.alerts a
  where a.bin_id = new.id
    and a.alert_type = 'high_fill'
  order by (a.status = 'active') desc, a.created_at desc
  limit 1;

  if new.is_active
     and new.current_fill_percent > new.alert_threshold_percent then
    if existing_alert_id is null then
      insert into public.alerts (
        device_id,
        bin_id,
        alert_type,
        severity,
        message_key,
        details,
        status,
        idempotency_key
      ) values (
        new.device_id,
        new.id,
        'high_fill',
        'critical',
        'alerts.high_fill',
        jsonb_build_object(
          'bin_number', new.bin_number,
          'fill_percent', new.current_fill_percent,
          'threshold_percent', new.alert_threshold_percent
        ),
        'active',
        'auto-high-fill-bin-' || new.bin_number
      )
      returning id into existing_alert_id;
    else
      update public.alerts
      set severity = 'critical',
          message_key = 'alerts.high_fill',
          details = jsonb_build_object(
            'bin_number', new.bin_number,
            'fill_percent', new.current_fill_percent,
            'threshold_percent', new.alert_threshold_percent
          ),
          status = 'active',
          resolved_at = null,
          created_at = case
            when existing_alert_status = 'resolved' then now()
            else created_at
          end,
          acknowledged_at = case
            when existing_alert_status = 'resolved' then null
            else acknowledged_at
          end,
          acknowledged_by = case
            when existing_alert_status = 'resolved' then null
            else acknowledged_by
          end
      where id = existing_alert_id;
    end if;

    update public.alerts
    set status = 'resolved',
        resolved_at = now()
    where bin_id = new.id
      and alert_type = 'high_fill'
      and status = 'active'
      and id <> existing_alert_id;
  else
    update public.alerts
    set status = 'resolved',
        resolved_at = now(),
        details = jsonb_build_object(
          'bin_number', new.bin_number,
          'fill_percent', new.current_fill_percent,
          'threshold_percent', new.alert_threshold_percent
        )
    where bin_id = new.id
      and alert_type = 'high_fill'
      and status = 'active';
  end if;

  return new;
end;
$$;

revoke all on function private.sync_high_fill_alert_from_bin()
  from public, anon, authenticated;
grant execute on function private.sync_high_fill_alert_from_bin()
  to service_role;

drop trigger if exists bins_sync_high_fill_alert on public.bins;
create trigger bins_sync_high_fill_alert
after insert or update of current_fill_percent, alert_threshold_percent, is_active
on public.bins
for each row execute function private.sync_high_fill_alert_from_bin();

-- WISBIN mobile alerts become active only above 90 percent. Updating the
-- threshold also backfills existing bins and refreshes stale alert details.
update public.bins
set alert_threshold_percent = 90
where alert_threshold_percent is distinct from 90;
