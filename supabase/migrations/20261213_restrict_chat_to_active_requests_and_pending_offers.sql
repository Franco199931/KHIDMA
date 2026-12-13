-- Restrict new artisan offers to pending status; only the customer RPC can accept an offer.
drop policy if exists offers_assigned_artisan_insert on public.service_request_offers;
create policy offers_assigned_artisan_insert
on public.service_request_offers
for insert
to authenticated
with check (
  status = 'pending'
  and artisan_id = (select auth.uid())
  and exists (
    select 1 from public.service_requests r
    where r.id = service_request_offers.request_id
      and r.artisan_id = (select auth.uid())
      and r.status = 'accepted'
  )
  and exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.role = 'artisan'
  )
);

-- Match database chat permissions to the UI: only participants of accepted/completed requests.
drop policy if exists messages_participants_read on public.service_request_messages;
create policy messages_participants_read
on public.service_request_messages
for select
to authenticated
using (
  exists (
    select 1 from public.service_requests r
    where r.id = service_request_messages.request_id
      and r.status in ('accepted', 'completed')
      and (
        r.customer_id = (select auth.uid())
        or r.artisan_id = (select auth.uid())
      )
  )
);

drop policy if exists messages_participants_send on public.service_request_messages;
create policy messages_participants_send
on public.service_request_messages
for insert
to authenticated
with check (
  sender_id = (select auth.uid())
  and exists (
    select 1 from public.service_requests r
    where r.id = service_request_messages.request_id
      and r.status in ('accepted', 'completed')
      and (
        r.customer_id = (select auth.uid())
        or r.artisan_id = (select auth.uid())
      )
      and r.artisan_id is not null
  )
);
