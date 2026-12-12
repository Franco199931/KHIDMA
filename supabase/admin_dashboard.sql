-- KHIDMA secure admin dashboard and owner-controlled partner access.
-- Run once in Supabase SQL Editor after schema.sql, auth_setup.sql,
-- requests_access.sql and artisan_reviews.sql.

create table if not exists public.khidma_admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  access_level text not null check (access_level in ('owner', 'partner')),
  granted_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

alter table public.khidma_admins enable row level security;
revoke all on public.khidma_admins from anon, authenticated;

create or replace function public.is_khidma_admin()
returns boolean
language sql stable security definer
set search_path = public
set row_security = off
as $$
  select exists (
    select 1 from public.khidma_admins
    where user_id = auth.uid()
  );
$$;

create or replace function public.is_khidma_owner()
returns boolean
language sql stable security definer
set search_path = public
set row_security = off
as $$
  select exists (
    select 1 from public.khidma_admins
    where user_id = auth.uid() and access_level = 'owner'
  );
$$;

revoke all on function public.is_khidma_admin() from public, anon;
revoke all on function public.is_khidma_owner() from public, anon;
grant execute on function public.is_khidma_admin() to authenticated;
grant execute on function public.is_khidma_owner() to authenticated;

-- Bootstrap the one permanent owner account. This deliberately fails if the
-- account has not registered yet; create that account first, then rerun.
do $$
declare owner_id uuid;
begin
  select id into owner_id
  from auth.users
  where lower(email) = lower('omarrouas25@gmail.com')
  limit 1;

  if owner_id is null then
    raise exception 'KHIDMA owner account not found. Register omarrouas25@gmail.com first, then rerun this script.';
  end if;

  insert into public.khidma_admins(user_id, access_level, granted_by)
  values (owner_id, 'owner', owner_id)
  on conflict (user_id) do update set access_level = 'owner';
end $$;

-- Only admins can read all profiles; the owner controls partner access.
drop policy if exists "khidma_admin_read_profiles" on public.profiles;
create policy "khidma_admin_read_profiles" on public.profiles
for select to authenticated using (public.is_khidma_admin());

drop policy if exists "khidma_admin_read_artisans" on public.artisan_profiles;
create policy "khidma_admin_read_artisans" on public.artisan_profiles
for select to authenticated using (public.is_khidma_admin());

drop policy if exists "khidma_admin_manage_artisans" on public.artisan_profiles;
create policy "khidma_admin_manage_artisans" on public.artisan_profiles
for update to authenticated
using (public.is_khidma_admin())
with check (public.is_khidma_admin());

grant update (is_active) on public.artisan_profiles to authenticated;

drop policy if exists "khidma_admin_read_all_requests" on public.service_requests;
create policy "khidma_admin_read_all_requests" on public.service_requests
for select to authenticated using (public.is_khidma_admin());

drop policy if exists "khidma_admin_update_requests" on public.service_requests;
create policy "khidma_admin_update_requests" on public.service_requests
for update to authenticated
using (public.is_khidma_admin())
with check (public.is_khidma_admin());
grant update (artisan_id, status, updated_at) on public.service_requests to authenticated;

drop policy if exists "khidma_admin_read_reviews" on public.artisan_reviews;
create policy "khidma_admin_read_reviews" on public.artisan_reviews
for select to authenticated using (public.is_khidma_admin());
grant select on public.artisan_reviews to authenticated;

create or replace function public.list_khidma_partners()
returns table(user_id uuid, email text, access_level text, created_at timestamptz)
language plpgsql stable security definer
set search_path = public, auth
set row_security = off
as $$
begin
  if not public.is_khidma_owner() then
    raise exception 'Only the KHIDMA owner can manage partner access.';
  end if;

  return query
  select a.user_id, u.email::text, a.access_level, a.created_at
  from public.khidma_admins a
  join auth.users u on u.id = a.user_id
  order by case when a.access_level = 'owner' then 0 else 1 end, a.created_at;
end;
$$;

create or replace function public.grant_khidma_partner(p_email text)
returns void
language plpgsql security definer
set search_path = public, auth
set row_security = off
as $$
declare target_id uuid;
begin
  if not public.is_khidma_owner() then
    raise exception 'Only the KHIDMA owner can grant partner access.';
  end if;

  if p_email is null or length(trim(p_email)) < 5 then
    raise exception 'Enter a valid account email.';
  end if;

  select id into target_id
  from auth.users
  where lower(email) = lower(trim(p_email))
  limit 1;

  if target_id is null then
    raise exception 'No KHIDMA account found for this email. The partner must register first.';
  end if;

  if exists (select 1 from public.khidma_admins where user_id = target_id and access_level = 'owner') then
    raise exception 'The owner account cannot be changed.';
  end if;

  insert into public.khidma_admins(user_id, access_level, granted_by)
  values (target_id, 'partner', auth.uid())
  on conflict (user_id) do update
  set access_level = 'partner', granted_by = auth.uid();
end;
$$;

create or replace function public.revoke_khidma_partner(p_user_id uuid)
returns void
language plpgsql security definer
set search_path = public
set row_security = off
as $$
begin
  if not public.is_khidma_owner() then
    raise exception 'Only the KHIDMA owner can revoke partner access.';
  end if;

  delete from public.khidma_admins
  where user_id = p_user_id and access_level = 'partner';
end;
$$;

revoke all on function public.list_khidma_partners() from public, anon;
revoke all on function public.grant_khidma_partner(text) from public, anon;
revoke all on function public.revoke_khidma_partner(uuid) from public, anon;
grant execute on function public.list_khidma_partners() to authenticated;
grant execute on function public.grant_khidma_partner(text) to authenticated;
grant execute on function public.revoke_khidma_partner(uuid) to authenticated;

-- Admin role is stored separately from customer/artisan profile roles.
-- Only the owner can grant or revoke partner access; partners cannot promote others.
