-- KHIDMA access-control update
-- Run once in Supabase SQL Editor after admin_dashboard.sql.
-- Customers may edit only their own unassigned/new request's contact and description fields.
-- Artisans may edit their own professional fields; admins retain management rights.

drop policy if exists "requests_customer_update_own" on public.service_requests;
create policy "requests_customer_update_own" on public.service_requests
for update to authenticated
using (
  customer_id = auth.uid()
  and status = 'new'
  and artisan_id is null
  and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'customer')
)
with check (
  customer_id = auth.uid()
  and status = 'new'
  and artisan_id is null
  and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'customer')
);

grant update (phone, address, preferred_time, details, updated_at)
on public.service_requests to authenticated;

-- Profile fields are editable only by the artisan who owns that profile.
-- is_active remains controlled by admins; the trigger blocks self-activation/deactivation.
drop policy if exists "artisan_profiles_update_self" on public.artisan_profiles;
create policy "artisan_profiles_update_self" on public.artisan_profiles
for update to authenticated
using (
  user_id = auth.uid()
  and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'artisan')
)
with check (
  user_id = auth.uid()
  and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'artisan')
);

create or replace function public.prevent_artisan_self_status_change()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.is_active is distinct from old.is_active
     and not public.is_khidma_admin() then
    raise exception 'Only KHIDMA administrators can change artisan activation status.';
  end if;
  return new;
end;
$;

-- This is a trigger-only function, not a callable API endpoint.
revoke all on function public.prevent_artisan_self_status_change() from public, anon, authenticated;

drop trigger if exists artisan_status_admin_only on public.artisan_profiles;
create trigger artisan_status_admin_only
before update on public.artisan_profiles
for each row execute function public.prevent_artisan_self_status_change();

grant update (profession, city, bio, starting_price)
on public.artisan_profiles to authenticated;
