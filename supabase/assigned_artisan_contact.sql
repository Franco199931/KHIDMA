-- KHIDMA: customer-only assigned artisan information.
-- Phone numbers remain private; communication stays inside KHIDMA.

drop function if exists public.get_my_assigned_artisan_contacts();

create or replace function public.get_my_assigned_artisan_info()
returns table (
  request_id uuid,
  artisan_name text,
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
    ap.profession
  from public.service_requests sr
  join public.profiles p on p.id = sr.artisan_id
  left join public.artisan_profiles ap on ap.user_id = sr.artisan_id
  where sr.customer_id = auth.uid()
    and sr.status in ('accepted', 'completed')
    and sr.artisan_id is not null;
$$;

revoke all on function public.get_my_assigned_artisan_info() from public, anon;
grant execute on function public.get_my_assigned_artisan_info() to authenticated;
