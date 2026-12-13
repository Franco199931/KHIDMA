create or replace function public.guard_khidma_service_request_update()
returns trigger
language plpgsql
set search_path = pg_catalog, public, auth
as $function$
declare
  v_user_id uuid := auth.uid();
begin
  if public.is_khidma_admin() then
    return new;
  end if;

  if v_user_id is null then
    raise exception 'Authentication required to update a service request.';
  end if;

  if old.customer_id = v_user_id
     and old.status = 'new'
     and old.artisan_id is null then
    if (to_jsonb(new) - array['phone','address','preferred_time','details','updated_at'])
       is distinct from
       (to_jsonb(old) - array['phone','address','preferred_time','details','updated_at']) then
      raise exception 'Customers may only edit contact and service details before an artisan accepts the request.';
    end if;
    return new;
  end if;

  if old.customer_id = v_user_id
     and old.status = 'accepted'
     and old.artisan_id is not null then
    if (to_jsonb(new) - array['agreed_price_mad','accepted_offer_id','updated_at'])
       is distinct from
       (to_jsonb(old) - array['agreed_price_mad','accepted_offer_id','updated_at']) then
      raise exception 'Customers may only accept a valid price offer after assignment.';
    end if;
    return new;
  end if;

  if old.artisan_id is null
     and old.status = 'new'
     and new.artisan_id = v_user_id
     and new.status = 'accepted' then
    if (to_jsonb(new) - array['artisan_id','status','updated_at'])
       is distinct from
       (to_jsonb(old) - array['artisan_id','status','updated_at']) then
      raise exception 'Artisans cannot change customer request details when claiming a request.';
    end if;
    return new;
  end if;

  if old.artisan_id = v_user_id
     and old.status = 'accepted'
     and new.artisan_id = v_user_id
     and new.status = 'completed' then
    if (to_jsonb(new) - array['status','updated_at'])
       is distinct from
       (to_jsonb(old) - array['status','updated_at']) then
      raise exception 'Artisans may only mark an accepted request as completed.';
    end if;
    return new;
  end if;

  raise exception 'This account is not allowed to make this service request change.';
end;
$function$;

drop trigger if exists service_requests_guard_participant_updates on public.service_requests;
create trigger service_requests_guard_participant_updates
before update on public.service_requests
for each row execute function public.guard_khidma_service_request_update();

drop policy if exists requests_assigned_artisan_update on public.service_requests;
create policy requests_assigned_artisan_update
on public.service_requests
for update
to authenticated
using (
  (
    artisan_id = (select auth.uid())
    and status = 'accepted'
  )
  or
  (
    artisan_id is null
    and status = 'new'
    and exists (
      select 1
      from public.artisan_profiles ap
      where ap.user_id = (select auth.uid())
        and ap.is_active = true
        and lower(trim(ap.city)) = lower(trim(service_requests.city))
        and lower(trim(ap.profession)) = lower(trim(service_requests.service))
    )
  )
)
with check (
  artisan_id = (select auth.uid())
  and status in ('accepted','completed')
  and exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role = 'artisan'
  )
);
