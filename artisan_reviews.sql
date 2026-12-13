-- KHIDMA artisan reviews
-- Run this script once in Supabase SQL Editor.

create table if not exists public.artisan_reviews (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null unique references public.service_requests(id) on delete cascade,
  customer_id uuid not null references auth.users(id) on delete cascade,
  artisan_id uuid not null references auth.users(id) on delete cascade,
  rating integer not null check (rating between 1 and 5),
  comment text check (comment is null or char_length(comment) <= 500),
  created_at timestamptz not null default now()
);

alter table public.artisan_reviews enable row level security;

-- Table privileges (RLS policies above still control which rows can be accessed).
grant select, insert on table public.artisan_reviews to authenticated;

drop policy if exists "customers_read_own_artisan_reviews" on public.artisan_reviews;
create policy "customers_read_own_artisan_reviews"
on public.artisan_reviews for select
to authenticated
using (customer_id = auth.uid());

drop policy if exists "customers_review_accepted_requests" on public.artisan_reviews;
create policy "customers_review_accepted_requests"
on public.artisan_reviews for insert
to authenticated
with check (
  customer_id = auth.uid()
  and exists (
    select 1
    from public.service_requests r
    where r.id = request_id
      and r.customer_id = auth.uid()
      and r.artisan_id = artisan_reviews.artisan_id
      and r.status = 'completed'
  )
);

create index if not exists artisan_reviews_artisan_id_idx
on public.artisan_reviews(artisan_id);

create or replace function public.get_artisan_review_stats()
returns table (
  artisan_id uuid,
  average_rating numeric,
  review_count bigint
)
language sql
stable
security definer
set search_path = public
as $$
  select r.artisan_id,
         round(avg(r.rating)::numeric, 1) as average_rating,
         count(*) as review_count
  from public.artisan_reviews r
  group by r.artisan_id;
$$;

revoke all on function public.get_artisan_review_stats() from public;
grant execute on function public.get_artisan_review_stats() to anon, authenticated;
