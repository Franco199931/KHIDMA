-- KHIDMA / Supabase Phase 3
-- Run this file in Supabase SQL Editor. Safe baseline with Row Level Security.

create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null,
  phone text,
  role text not null check (role in ('customer', 'artisan')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.artisan_profiles (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  profession text not null,
  city text not null,
  bio text,
  starting_price numeric(10,2),
  is_active boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.service_requests (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.profiles(id) on delete restrict,
  artisan_id uuid references public.profiles(id) on delete set null,
  service text not null,
  city text not null,
  address text not null,
  phone text not null,
  preferred_time text,
  details text not null,
  status text not null default 'new'
    check (status in ('new', 'accepted', 'rejected', 'completed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists service_requests_customer_idx
  on public.service_requests(customer_id, created_at desc);
create index if not exists service_requests_artisan_idx
  on public.service_requests(artisan_id, created_at desc);
create index if not exists artisan_profiles_discovery_idx
  on public.artisan_profiles(city, profession) where is_active = true;

alter table public.profiles enable row level security;
alter table public.artisan_profiles enable row level security;
alter table public.service_requests enable row level security;

-- A user can read and edit only their own private profile.
drop policy if exists "profile_read_self" on public.profiles;
create policy "profile_read_self" on public.profiles
  for select to authenticated using (id = auth.uid());
drop policy if exists "profile_insert_self" on public.profiles;
create policy "profile_insert_self" on public.profiles
  for insert to authenticated with check (id = auth.uid());
drop policy if exists "profile_update_self" on public.profiles;
create policy "profile_update_self" on public.profiles
  for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

-- Only active public artisan cards are discoverable.
drop policy if exists "artisan_profiles_public_active" on public.artisan_profiles;
create policy "artisan_profiles_public_active" on public.artisan_profiles
  for select to anon, authenticated using (is_active = true or user_id = auth.uid());
drop policy if exists "artisan_profiles_insert_self" on public.artisan_profiles;
create policy "artisan_profiles_insert_self" on public.artisan_profiles
  for insert to authenticated with check (
    user_id = auth.uid()
    and is_active = false
    and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'artisan')
  );
drop policy if exists "artisan_profiles_update_self" on public.artisan_profiles;
create policy "artisan_profiles_update_self" on public.artisan_profiles
  for update to authenticated using (user_id = auth.uid())
  with check (user_id = auth.uid() and is_active = false);

-- Customers create requests for themselves; only the customer and assigned artisan can read.
drop policy if exists "requests_customer_create" on public.service_requests;
create policy "requests_customer_create" on public.service_requests
  for insert to authenticated with check (
    customer_id = auth.uid()
    and status = 'new'
    and (artisan_id is null or exists (
      select 1 from public.profiles a where a.id = artisan_id and a.role = 'artisan'
    ))
    and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'customer')
  );
drop policy if exists "requests_participants_read" on public.service_requests;
create policy "requests_participants_read" on public.service_requests
  for select to authenticated using (
    customer_id = auth.uid() or artisan_id = auth.uid()
  );
drop policy if exists "requests_assigned_artisan_update" on public.service_requests;
create policy "requests_assigned_artisan_update" on public.service_requests
  for update to authenticated using (
    artisan_id = auth.uid()
    and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'artisan')
  ) with check (artisan_id = auth.uid());

-- Prevent clients from changing ownership or request details through table grants.
revoke all on public.service_requests from anon, authenticated;
grant select, insert on public.service_requests to authenticated;
grant update (status, updated_at) on public.service_requests to authenticated;
grant select on public.artisan_profiles to anon, authenticated;
grant insert on public.artisan_profiles to authenticated;
grant update (profession, city, bio, starting_price) on public.artisan_profiles to authenticated;
grant select, insert on public.profiles to authenticated;
grant update (full_name, phone) on public.profiles to authenticated;

-- Keep updated_at current for edited rows.
create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists profiles_set_updated_at on public.profiles;
create trigger profiles_set_updated_at before update on public.profiles
for each row execute function public.set_updated_at();

drop trigger if exists artisan_profiles_set_updated_at on public.artisan_profiles;
create trigger artisan_profiles_set_updated_at before update on public.artisan_profiles
for each row execute function public.set_updated_at();

drop trigger if exists service_requests_set_updated_at on public.service_requests;
create trigger service_requests_set_updated_at before update on public.service_requests
for each row execute function public.set_updated_at();

-- NOTE: create the matching profiles row after signup from a trusted signup flow.
-- Never put the Supabase service_role key in browser code.
