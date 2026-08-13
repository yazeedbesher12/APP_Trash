-- Simplify administrator authorization for this single-admin installation.
-- Auth credentials remain exclusively in auth.users.

alter table public.profiles
  add column is_active boolean not null default true;

drop index if exists public.profiles_active_admin_idx;

create unique index profiles_single_active_administrator_idx
  on public.profiles ((is_active))
  where is_active;

create or replace function private.is_active_administrator()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.profiles p
    join auth.users u on u.id = p.id
    where p.id = (select auth.uid())
      and p.is_active
  );
$$;

alter table public.profiles
  drop column full_name,
  drop column role,
  drop column account_status;
