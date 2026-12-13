-- KHIDMA mandatory customer booking fields (Phase 1)
-- Run once in Supabase SQL Editor after schema.sql and booking_chat.sql.
-- Enforces required booking data on the database as well as in the browser.

create or replace function public.validate_khidma_service_request()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  local_appointment timestamp;
begin
  if new.phone is null or length(trim(new.phone)) = 0
     or new.phone !~ '^0[5-7][0-9]{8}$' then
    raise exception 'A valid Moroccan phone number is required.';
  end if;

  if new.address is null or length(trim(new.address)) = 0 then
    raise exception 'Service address or neighborhood is required.';
  end if;

  if new.details is null or length(trim(new.details)) = 0 then
    raise exception 'Service description is required.';
  end if;

  if new.scheduled_at is null then
    raise exception 'Service date and appointment time are required.';
  end if;

  if new.scheduled_at <= now() then
    raise exception 'Service appointment must be in the future.';
  end if;

  local_appointment := new.scheduled_at at time zone 'Africa/Casablanca';

  if local_appointment::date < (now() at time zone 'Africa/Casablanca')::date then
    raise exception 'Service date cannot be in the past.';
  end if;

  if extract(minute from local_appointment) <> 0
     or extract(second from local_appointment) <> 0
     or extract(hour from local_appointment) < 9
     or extract(hour from local_appointment) > 18 then
    raise exception 'Appointment time must be an exact hour between 09:00 and 18:00.';
  end if;

  return new;
end;
$$;

drop trigger if exists service_requests_validate_required_fields on public.service_requests;
create trigger service_requests_validate_required_fields
before insert or update of phone, address, details, scheduled_at on public.service_requests
for each row execute function public.validate_khidma_service_request();

-- The customer request form must send phone, address, details and scheduled_at.
-- Existing requests are not modified by this trigger.
