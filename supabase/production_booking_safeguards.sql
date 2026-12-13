-- KHIDMA production booking safeguards
-- Run AFTER schema.sql, auth_setup.sql, requests_access.sql,
-- booking_chat.sql, mandatory_booking_fields.sql and artisan_reviews.sql.

-- A customer may target one public artisan, but only when profession/city match.
drop policy if exists "requests_customer_create" on public.service_requests;
create policy "requests_customer_create" on public.service_requests
for insert to authenticated
with check (
  customer_id = auth.uid()
  and status = 'new'
  and exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.role = 'customer'
  )
  and (
    artisan_id is null
    or exists (
      select 1
      from public.artisan_profiles ap
      where ap.user_id = artisan_id
        and ap.is_active = true
        and lower(trim(ap.city)) = lower(trim(service_requests.city))
        and lower(trim(ap.profession)) = lower(trim(service_requests.service))
    )
  )
);

-- Any request assigned to an artisan must match that artisan's approved
-- profession, city, and published weekly availability.
create or replace function public.validate_khidma_request_assignment()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  local_appointment timestamp;
  local_day integer;
  local_time time;
begin
  if new.artisan_id is null then
    return new;
  end if;

  if new.scheduled_at is null then
    raise exception 'Choose a service date and time before assigning an artisan.';
  end if;

  if not exists (
    select 1
    from public.profiles p
    join public.artisan_profiles ap on ap.user_id = p.id
    where p.id = new.artisan_id
      and p.role = 'artisan'
      and ap.is_active = true
      and lower(trim(ap.city)) = lower(trim(new.city))
      and lower(trim(ap.profession)) = lower(trim(new.service))
  ) then
    raise exception 'The selected artisan is not active or does not match this service and city.';
  end if;

  local_appointment := new.scheduled_at at time zone 'Africa/Casablanca';
  local_day := extract(dow from local_appointment)::integer;
  local_time := local_appointment::time;

  if not exists (
    select 1
    from public.artisan_availability av
    where av.artisan_id = new.artisan_id
      and av.day_of_week = local_day
      and av.is_available = true
      and local_time >= av.start_time
      and local_time < av.end_time
  ) then
    raise exception 'The selected artisan is not available at this date and time.';
  end if;

  if new.status = 'accepted' and exists (
    select 1
    from public.service_requests r
    where r.id <> new.id
      and r.artisan_id = new.artisan_id
      and r.scheduled_at = new.scheduled_at
      and r.status = 'accepted'
  ) then
    raise exception 'This artisan already has an accepted appointment at that time.';
  end if;

  return new;
end;
$$;

drop trigger if exists service_requests_validate_assignment on public.service_requests;
create trigger service_requests_validate_assignment
before insert or update of artisan_id, scheduled_at, status
on public.service_requests
for each row execute function public.validate_khidma_request_assignment();

-- Prevent two accepted bookings for the same artisan at the exact same time.
create unique index if not exists service_requests_accepted_slot_unique
on public.service_requests(artisan_id, scheduled_at)
where artisan_id is not null and status = 'accepted';

-- At most one accepted price offer per request.
create unique index if not exists service_request_one_accepted_offer
on public.service_request_offers(request_id)
where status = 'accepted';

-- Reviews are enabled only after the artisan marks the request completed.
drop policy if exists "customers_review_accepted_requests" on public.artisan_reviews;
drop policy if exists "customers_review_completed_requests" on public.artisan_reviews;
create policy "customers_review_completed_requests"
on public.artisan_reviews for insert
to authenticated
with check (
  customer_id = auth.uid()
  and exists (
    select 1
    from public.service_requests r
    where r.id = request_id
      and r.customer_id = auth.uid()
      and r.artisan_id = artisan_id
      and r.status = 'completed'
  )
);
