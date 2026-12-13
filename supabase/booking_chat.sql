-- KHIDMA booking, availability, offers and private chat (Phase 1)
-- Run once in Supabase SQL Editor after schema.sql and existing access-control scripts.
-- Does not expose phone numbers or change existing request ownership rules.

-- 1) Artisan weekly availability. day_of_week: 0=Sunday ... 6=Saturday.
create table if not exists public.artisan_availability (
  id uuid primary key default gen_random_uuid(),
  artisan_id uuid not null references public.profiles(id) on delete cascade,
  day_of_week smallint not null check (day_of_week between 0 and 6),
  start_time time not null,
  end_time time not null,
  is_available boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint artisan_availability_valid_range check (end_time > start_time),
  constraint artisan_availability_unique_slot unique (artisan_id, day_of_week, start_time, end_time)
);

create index if not exists artisan_availability_lookup_idx
  on public.artisan_availability(artisan_id, day_of_week, is_available);

alter table public.artisan_availability enable row level security;

drop policy if exists "availability_public_read_active" on public.artisan_availability;
create policy "availability_public_read_active"
on public.artisan_availability for select to anon, authenticated
using (
  is_available = true
  and exists (
    select 1 from public.artisan_profiles a
    where a.user_id = artisan_id and a.is_active = true
  )
  or artisan_id = auth.uid()
);

drop policy if exists "availability_artisan_insert_self" on public.artisan_availability;
create policy "availability_artisan_insert_self"
on public.artisan_availability for insert to authenticated
with check (
  artisan_id = auth.uid()
  and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'artisan')
  and exists (select 1 from public.artisan_profiles a where a.user_id = auth.uid() and a.is_active = true)
);

drop policy if exists "availability_artisan_update_self" on public.artisan_availability;
create policy "availability_artisan_update_self"
on public.artisan_availability for update to authenticated
using (
  artisan_id = auth.uid()
  and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'artisan')
)
with check (artisan_id = auth.uid());

drop policy if exists "availability_artisan_delete_self" on public.artisan_availability;
create policy "availability_artisan_delete_self"
on public.artisan_availability for delete to authenticated
using (
  artisan_id = auth.uid()
  and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'artisan')
);

grant select on public.artisan_availability to anon, authenticated;
grant insert, update, delete on public.artisan_availability to authenticated;

-- 2) A customer can request a specific date/time.
alter table public.service_requests
  add column if not exists scheduled_at timestamptz;

create index if not exists service_requests_scheduled_idx
  on public.service_requests(artisan_id, scheduled_at)
  where scheduled_at is not null;

-- Customers can set the requested appointment only on their own new/unassigned request.
-- Existing grants are extended for this one new field.
grant update (scheduled_at) on public.service_requests to authenticated;

-- 3) Price offers. The artisan proposes; the customer accepts or declines.
create table if not exists public.service_request_offers (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.service_requests(id) on delete cascade,
  artisan_id uuid not null references public.profiles(id) on delete restrict,
  price_mad numeric(10,2) not null check (price_mad >= 0),
  note text,
  status text not null default 'pending'
    check (status in ('pending', 'accepted', 'declined')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists service_request_offers_request_idx
  on public.service_request_offers(request_id, created_at desc);

alter table public.service_request_offers enable row level security;

drop policy if exists "offers_participants_read" on public.service_request_offers;
create policy "offers_participants_read"
on public.service_request_offers for select to authenticated
using (
  exists (
    select 1 from public.service_requests r
    where r.id = request_id
      and (r.customer_id = auth.uid() or r.artisan_id = auth.uid())
  )
);

drop policy if exists "offers_assigned_artisan_insert" on public.service_request_offers;
create policy "offers_assigned_artisan_insert"
on public.service_request_offers for insert to authenticated
with check (
  artisan_id = auth.uid()
  and exists (
    select 1 from public.service_requests r
    where r.id = request_id and r.artisan_id = auth.uid()
      and r.status = 'accepted'
  )
  and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'artisan')
);

drop policy if exists "offers_customer_decide" on public.service_request_offers;
create policy "offers_customer_decide"
on public.service_request_offers for update to authenticated
using (
  status = 'pending'
  and exists (
    select 1 from public.service_requests r
    where r.id = request_id and r.customer_id = auth.uid()
  )
)
with check (
  status in ('accepted', 'declined')
  and exists (
    select 1 from public.service_requests r
    where r.id = request_id and r.customer_id = auth.uid()
  )
);

grant select, insert on public.service_request_offers to authenticated;
grant update (status, updated_at) on public.service_request_offers to authenticated;

-- 4) Private in-app messages. Only the customer and assigned artisan can read/send.
create table if not exists public.service_request_messages (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.service_requests(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete restrict,
  body text not null check (length(trim(body)) between 1 and 2000),
  created_at timestamptz not null default now()
);

create index if not exists service_request_messages_thread_idx
  on public.service_request_messages(request_id, created_at);

alter table public.service_request_messages enable row level security;

drop policy if exists "messages_participants_read" on public.service_request_messages;
create policy "messages_participants_read"
on public.service_request_messages for select to authenticated
using (
  exists (
    select 1 from public.service_requests r
    where r.id = request_id
      and (r.customer_id = auth.uid() or r.artisan_id = auth.uid())
  )
);

drop policy if exists "messages_participants_send" on public.service_request_messages;
create policy "messages_participants_send"
on public.service_request_messages for insert to authenticated
with check (
  sender_id = auth.uid()
  and exists (
    select 1 from public.service_requests r
    where r.id = request_id
      and (r.customer_id = auth.uid() or r.artisan_id = auth.uid())
      and r.artisan_id is not null
  )
);

grant select, insert on public.service_request_messages to authenticated;

-- updated_at maintenance for availability and offers.
drop trigger if exists artisan_availability_set_updated_at on public.artisan_availability;
create trigger artisan_availability_set_updated_at
before update on public.artisan_availability
for each row execute function public.set_updated_at();

drop trigger if exists service_request_offers_set_updated_at on public.service_request_offers;
create trigger service_request_offers_set_updated_at
before update on public.service_request_offers
for each row execute function public.set_updated_at();

-- Important: phone numbers remain in the existing protected request/contact flow.
-- Never display them in public artisan cards, chat threads, or booking pages.
