-- Keep new/unassigned customer addresses out of direct artisan table reads.
drop policy if exists requests_participants_read on public.service_requests;
create policy requests_participants_read
on public.service_requests
for select to authenticated
using (customer_id = (select auth.uid()) or artisan_id = (select auth.uid()));

create or replace function public.get_matching_service_requests()
returns table (
  id uuid,
  artisan_id uuid,
  service text,
  city text,
  details text,
  preferred_time text,
  scheduled_at timestamptz,
  status text,
  agreed_price_mad numeric,
  accepted_offer_id uuid,
  created_at timestamptz,
  updated_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null or not exists (
    select 1
    from public.profiles p
    join public.artisan_profiles ap on ap.user_id = p.id
    where p.id = v_user_id
      and p.role = 'artisan'
      and ap.is_active = true
  ) then
    raise exception 'Active artisan account required';
  end if;

  return query
  select r.id, r.artisan_id, r.service, r.city, r.details,
         r.preferred_time, r.scheduled_at, r.status,
         r.agreed_price_mad, r.accepted_offer_id, r.created_at, r.updated_at
  from public.service_requests r
  join public.artisan_profiles ap on ap.user_id = v_user_id
  where r.status = 'new'
    and r.artisan_id is null
    and lower(trim(r.city)) = lower(trim(ap.city))
    and lower(trim(r.service)) = lower(trim(ap.profession))
    and ap.is_active = true
  order by r.created_at desc;
end;
$$;
revoke all on function public.get_matching_service_requests() from public, anon;
grant execute on function public.get_matching_service_requests() to authenticated;
