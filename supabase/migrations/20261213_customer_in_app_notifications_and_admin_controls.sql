create table if not exists public.khidma_notifications (
  id uuid primary key default gen_random_uuid(),
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  created_by uuid,
  title text not null check (char_length(title) between 1 and 140),
  body text not null check (char_length(body) between 1 and 3000),
  kind text not null default 'admin' check (kind in ('welcome','admin','system')),
  read_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists khidma_notifications_recipient_created_idx
  on public.khidma_notifications(recipient_id, created_at desc);
alter table public.khidma_notifications enable row level security;
revoke all on public.khidma_notifications from anon, authenticated;
grant select, update (read_at) on public.khidma_notifications to authenticated;
drop policy if exists khidma_notifications_read_own on public.khidma_notifications;
create policy khidma_notifications_read_own on public.khidma_notifications
  for select to authenticated using (recipient_id = (select auth.uid()));
drop policy if exists khidma_notifications_admin_read on public.khidma_notifications;
create policy khidma_notifications_admin_read on public.khidma_notifications
  for select to authenticated using ((select public.is_khidma_admin()));
drop policy if exists khidma_notifications_mark_own on public.khidma_notifications;
create policy khidma_notifications_mark_own on public.khidma_notifications
  for update to authenticated using (recipient_id = (select auth.uid()))
  with check (recipient_id = (select auth.uid()));

create or replace function public.admin_send_customer_message(p_customer_id uuid,p_title text,p_body text)
returns uuid language plpgsql security definer set search_path=public as $$
declare v_id uuid;
begin
  if auth.uid() is null or not public.is_khidma_admin() then raise exception 'Admin access required'; end if;
  if p_title is null or length(trim(p_title)) not between 1 and 140 or p_body is null or length(trim(p_body)) not between 1 and 3000 then raise exception 'Invalid message'; end if;
  if not exists(select 1 from public.profiles where id=p_customer_id and role='customer') then raise exception 'Customer account not found'; end if;
  insert into public.khidma_notifications(recipient_id,created_by,title,body,kind)
  values(p_customer_id,auth.uid(),trim(p_title),trim(p_body),'admin') returning id into v_id;
  return v_id;
end; $$;
revoke all on function public.admin_send_customer_message(uuid,text,text) from public,anon;
grant execute on function public.admin_send_customer_message(uuid,text,text) to authenticated;

create or replace function public.delete_khidma_customer(p_customer_id uuid)
returns boolean language plpgsql security definer set search_path=public,auth as $$
begin
  if auth.uid() is null or not public.is_khidma_owner() then raise exception 'Owner access required'; end if;
  if p_customer_id=auth.uid() then raise exception 'Cannot delete the current account'; end if;
  if not exists(select 1 from public.profiles where id=p_customer_id and role='customer') then raise exception 'Customer account not found'; end if;
  delete from public.service_request_messages where sender_id=p_customer_id;
  delete from public.service_requests where customer_id=p_customer_id;
  delete from auth.users where id=p_customer_id;
  if not found then raise exception 'Customer deletion failed'; end if;
  return true;
end; $$;
revoke all on function public.delete_khidma_customer(uuid) from public,anon;
grant execute on function public.delete_khidma_customer(uuid) to authenticated;

create or replace function public.create_khidma_welcome_notification()
returns trigger language plpgsql security definer set search_path=public as $$
begin
  if new.role='customer' then
    insert into public.khidma_notifications(recipient_id,title,body,kind)
    values(new.id,'مرحبا بك في KHIDMA 👋','مرحبا بك معنا! شكراً لثقتك في KHIDMA. تقدر دابا تكتشف الخدمات والمهنيين، وتقدم طلبك بسهولة. فريق KHIDMA ديما هنا لمساعدتك. نتمنّاو ليك تجربة موفقة! 💙','welcome');
  end if;
  return new;
end; $$;
drop trigger if exists khidma_customer_welcome on public.profiles;
create trigger khidma_customer_welcome after insert on public.profiles
for each row execute function public.create_khidma_welcome_notification();
revoke all on function public.create_khidma_welcome_notification() from public, anon, authenticated;

do $$
begin
  if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='khidma_notifications') then
    alter publication supabase_realtime add table public.khidma_notifications;
  end if;
end $$;