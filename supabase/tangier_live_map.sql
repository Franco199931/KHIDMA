-- KHIDMA live artisan map — Tangier only
-- Run this file in Supabase SQL Editor after schema.sql and auth_setup.sql.

create table if not exists public.artisan_presence (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  latitude double precision,
  longitude double precision,
  is_online boolean not null default false,
  updated_at timestamptz not null default now(),
  constraint artisan_presence_latitude_range check (latitude is null or latitude between 35.65 and 35.90),
  constraint artisan_presence_longitude_range check (longitude is null or longitude between -6.05 and -5.65),
  constraint artisan_presence_coordinate_pair check ((latitude is null) = (longitude is null))
);

alter table public.artisan_presence enable row level security;
revoke all on public.artisan_presence from anon, authenticated;
grant select, insert, update on public.artisan_presence to authenticated;
drop policy if exists "artisan_presence_select_self" on public.artisan_presence;
create policy "artisan_presence_select_self" on public.artisan_presence
for select to authenticated
using (user_id = auth.uid());

drop policy if exists "artisan_presence_insert_self" on public.artisan_presence;
create policy "artisan_presence_insert_self" on public.artisan_presence
for insert to authenticated
with check (
  user_id = auth.uid()
  and exists (
    select 1 from public.profiles p
    join public.artisan_profiles a on a.user_id = p.id
    where p.id = auth.uid() and p.role = 'artisan'
      and a.is_active = true
      and lower(trim(a.city)) in ('طنجة','tanger','tangier')
  )
);
drop policy if exists "artisan_presence_update_self" on public.artisan_presence;
create policy "artisan_presence_update_self" on public.artisan_presence
for update to authenticated
using (user_id = auth.uid())
with check (
  user_id = auth.uid()
  and exists (
    select 1 from public.profiles p
    join public.artisan_profiles a on a.user_id = p.id
    where p.id = auth.uid() and p.role = 'artisan'
      and a.is_active = true
      and lower(trim(a.city)) in ('طنجة','tanger','tangier')
  )
);

create or replace function public.get_online_artisans_tangier()
returns table (
  artisan_id uuid,
  full_name text,
  profession text,
  latitude double precision,
  longitude double precision,
  last_seen timestamptz
)
language plpgsql
security definer
set search_path = public
as $$
begin
  if not exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.role = 'customer'
  ) then
    raise exception 'Customer account required to view live artisan locations.';
  end if;

  return query
  select p.id, p.full_name, a.profession, ap.latitude, ap.longitude, ap.updated_at
  from public.artisan_presence ap
  join public.profiles p on p.id = ap.user_id
  join public.artisan_profiles a on a.user_id = p.id
  where p.role = 'artisan'
    and a.is_active = true
    and lower(trim(a.city)) in ('طنجة','tanger','tangier')
    and ap.is_online = true
    and ap.updated_at > now() - interval '2 minutes'
    and ap.latitude between 35.65 and 35.90
    and ap.longitude between -6.05 and -5.65;
end;
$$;

revoke all on function public.get_online_artisans_tangier() from public, anon;
grant execute on function public.get_online_artisans_tangier() to authenticated;
