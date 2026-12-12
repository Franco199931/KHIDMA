-- KHIDMA: public directory of approved artisans.
-- Exposes only professional display fields; private phone numbers stay hidden.
create or replace function public.get_public_artisans()
returns table (
  artisan_id uuid,
  full_name text,
  profession text,
  city text,
  bio text,
  starting_price numeric
)
language sql
stable
security definer
set search_path = pg_catalog, public
as $$
  select
    ap.user_id,
    p.full_name,
    ap.profession,
    ap.city,
    ap.bio,
    ap.starting_price
  from public.artisan_profiles ap
  join public.profiles p on p.id = ap.user_id
  where ap.is_active = true
    and p.role = 'artisan'
  order by ap.created_at desc;
$$;

revoke all on function public.get_public_artisans() from public;
grant execute on function public.get_public_artisans() to anon, authenticated;
