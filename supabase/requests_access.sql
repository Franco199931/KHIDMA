-- KHIDMA: secure discovery and claiming of matching service requests
-- Run this file in Supabase SQL Editor after the existing schema.sql and auth_setup.sql.
-- Re-running is safe: policies are dropped and recreated.

drop policy if exists "requests_participants_read" on public.service_requests;
create policy "requests_participants_read" on public.service_requests
for select to authenticated
using (
  customer_id = auth.uid()
  or artisan_id = auth.uid()
  or (
    artisan_id is null
    and status = 'new'
    and exists (
      select 1
      from public.artisan_profiles ap
      where ap.user_id = auth.uid()
        and ap.is_active = true
        and lower(trim(ap.city)) = lower(trim(service_requests.city))
        and lower(trim(ap.profession)) = lower(trim(service_requests.service))
    )
  )
);

drop policy if exists "requests_assigned_artisan_update" on public.service_requests;
create policy "requests_assigned_artisan_update" on public.service_requests
for update to authenticated
using (
  artisan_id = auth.uid()
  or (
    artisan_id is null
    and status = 'new'
    and exists (
      select 1
      from public.artisan_profiles ap
      where ap.user_id = auth.uid()
        and ap.is_active = true
        and lower(trim(ap.city)) = lower(trim(service_requests.city))
        and lower(trim(ap.profession)) = lower(trim(service_requests.service))
    )
  )
)
with check (
  artisan_id = auth.uid()
  and exists (
    select 1
    from public.artisan_profiles ap
    where ap.user_id = auth.uid()
      and ap.is_active = true
      and lower(trim(ap.city)) = lower(trim(service_requests.city))
      and lower(trim(ap.profession)) = lower(trim(service_requests.service))
  )
);

grant update (artisan_id, status, updated_at) on public.service_requests to authenticated;
