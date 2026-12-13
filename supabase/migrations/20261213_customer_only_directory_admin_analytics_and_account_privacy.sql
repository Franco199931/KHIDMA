-- KHIDMA: customer-only artisan directory, private account registry and admin visit analytics.
create table if not exists public.khidma_site_visits (
  visit_id uuid primary key,
  landing_path text not null default '/',
  visited_at timestamptz not null default now()
);
alter table public.khidma_site_visits enable row level security;
revoke all on public.khidma_site_visits from anon, authenticated;

create or replace function public.track_khidma_visit(p_visit_id uuid, p_landing_path text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if p_visit_id is null then
    raise exception 'visit_id is required';
  end if;
  insert into public.khidma_site_visits(visit_id, landing_path)
  values (p_visit_id, left(coalesce(nullif(trim(p_landing_path), ''), '/'), 200))
  on conflict (visit_id) do nothing;
end;
$$;
revoke all on function public.track_khidma_visit(uuid, text) from public;
grant execute on function public.track_khidma_visit(uuid, text) to anon, authenticated;

create or replace function public.get_public_artisans()
returns table(artisan_id uuid, full_name text, profession text, city text, bio text, starting_price numeric, photo_url text)
language sql
stable
security definer
set search_path = 'pg_catalog', 'public'
as $$
  select ap.user_id, p.full_name, ap.profession, ap.city, ap.bio, ap.starting_price, ap.photo_url
  from public.artisan_profiles ap
  join public.profiles p on p.id = ap.user_id
  where ap.is_active = true
    and p.role = 'artisan'
    and exists (
      select 1 from public.profiles viewer
      where viewer.id = auth.uid() and viewer.role = 'customer'
    )
  order by ap.created_at desc;
$$;
revoke all on function public.get_public_artisans() from public, anon;
grant execute on function public.get_public_artisans() to authenticated;

create or replace function public.get_artisan_review_stats()
returns table(artisan_id uuid, average_rating numeric, review_count bigint)
language sql
stable
security definer
set search_path = 'pg_catalog', 'public'
as $$
  select r.artisan_id, round(avg(r.rating)::numeric, 1), count(*)
  from public.artisan_reviews r
  where exists (
    select 1 from public.profiles viewer
    where viewer.id = auth.uid() and viewer.role = 'customer'
  )
  group by r.artisan_id;
$$;
revoke all on function public.get_artisan_review_stats() from public, anon;
grant execute on function public.get_artisan_review_stats() to authenticated;

create or replace function public.get_khidma_admin_metrics()
returns table(visits_total bigint, accounts_total bigint, customers_total bigint, artisans_total bigint, requests_total bigint)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.is_khidma_admin() then
    raise exception 'Not authorized';
  end if;
  return query
  select
    (select count(*) from public.khidma_site_visits),
    (select count(*) from public.profiles),
    (select count(*) from public.profiles where role = 'customer'),
    (select count(*) from public.profiles where role = 'artisan'),
    (select count(*) from public.service_requests);
end;
$$;
revoke all on function public.get_khidma_admin_metrics() from public, anon;
grant execute on function public.get_khidma_admin_metrics() to authenticated;

create or replace function public.get_khidma_admin_accounts()
returns table(user_id uuid, email text, full_name text, phone text, role text, registered_at timestamptz, profession text, city text, artisan_active boolean)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.is_khidma_admin() then
    raise exception 'Not authorized';
  end if;
  return query
  select p.id, u.email::text, p.full_name, p.phone, p.role, p.created_at,
         ap.profession, ap.city, ap.is_active
  from public.profiles p
  left join auth.users u on u.id = p.id
  left join public.artisan_profiles ap on ap.user_id = p.id
  order by p.created_at desc;
end;
$$;
revoke all on function public.get_khidma_admin_accounts() from public, anon;
grant execute on function public.get_khidma_admin_accounts() to authenticated;

-- The signup trigger creates profiles as its SECURITY DEFINER owner; clients must never insert/choose roles.
revoke insert on public.profiles from authenticated;
