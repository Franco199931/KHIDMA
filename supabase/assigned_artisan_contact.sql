-- KHIDMA: expose assigned artisan contact details only to the customer who owns an accepted request.
-- Run this migration in Supabase SQL Editor. It does not expose profiles to other users.

create or replace function public.get_my_assigned_artisan_contacts()
returns table (
  request_id uuid,
  artisan_name text,
  artisan_phone text,
  artisan_profession text
)
language sql
stable
security definer
set search_path = pg_catalog, public
as $$
  select
    sr.id,
    p.full_name,
    p.phone,
    ap.profession
  from public.service_requests sr
  join public.profiles p on p.id = sr.artisan_id
  left join public.artisan_profiles ap on ap.user_id = sr.artisan_id
  where sr.customer_id = auth.uid()
    and sr.status = 'accepted'
    and sr.artisan_id is not null;
$$;

revoke all on function public.get_my_assigned_artisan_contacts() from public, anon;
grant execute on function public.get_my_assigned_artisan_contacts() to authenticated;
