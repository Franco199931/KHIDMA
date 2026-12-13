-- Extend KHIDMA private messaging, welcome notifications and owner deletion to artisan accounts.
create or replace function public.admin_send_customer_message(
  p_customer_id uuid, p_title text, p_body text
) returns uuid
language plpgsql security definer set search_path=public as $$
declare v_id uuid;
begin
  if auth.uid() is null or not public.is_khidma_admin() then raise exception 'Admin access required'; end if;
  if p_title is null or length(trim(p_title)) not between 1 and 140
     or p_body is null or length(trim(p_body)) not between 1 and 3000 then raise exception 'Invalid message'; end if;
  if not exists(select 1 from public.profiles where id=p_customer_id and role in ('customer','artisan')) then raise exception 'Account not found'; end if;
  insert into public.khidma_notifications(recipient_id,created_by,title,body,kind)
  values(p_customer_id,auth.uid(),trim(p_title),trim(p_body),'admin') returning id into v_id;
  return v_id;
end; $$;
revoke all on function public.admin_send_customer_message(uuid,text,text) from public,anon;
grant execute on function public.admin_send_customer_message(uuid,text,text) to authenticated;

create or replace function public.delete_khidma_customer(p_customer_id uuid)
returns boolean language plpgsql security definer set search_path=public,auth as $$
declare v_role text;
begin
  if auth.uid() is null or not public.is_khidma_owner() then raise exception 'Owner access required'; end if;
  if p_customer_id=auth.uid() then raise exception 'Cannot delete the current account'; end if;
  select role into v_role from public.profiles where id=p_customer_id and role in ('customer','artisan');
  if v_role is null then raise exception 'Account not found'; end if;
  delete from public.service_request_messages where sender_id=p_customer_id;
  if v_role='customer' then
    delete from public.service_requests where customer_id=p_customer_id;
  else
    delete from public.service_request_offers where artisan_id=p_customer_id;
    -- Requests remain in customer history; the artisan_id FK sets the deleted artisan to NULL.
  end if;
  delete from auth.users where id=p_customer_id;
  if not found then raise exception 'Account deletion failed'; end if;
  return true;
end; $$;
revoke all on function public.delete_khidma_customer(uuid) from public,anon;
grant execute on function public.delete_khidma_customer(uuid) to authenticated;

create or replace function public.create_khidma_welcome_notification()
returns trigger language plpgsql security definer set search_path=public as $$
begin
  if new.role in ('customer','artisan') then
    insert into public.khidma_notifications(recipient_id,title,body,kind)
    values(new.id,'مرحبا بك في KHIDMA 👋',
      case when new.role='artisan'
        then 'مرحبا بك في عائلة KHIDMA! شكراً لانضمامك إلينا. تم استلام حسابك، وسيتم مراجعته من طرف الإدارة قبل ظهوره للزبائن. نتمنى لك بداية موفقة ومليئة بالنجاح! 💙'
        else 'مرحبا بك معنا! شكراً لثقتك في KHIDMA. تقدر دابا تكتشف الخدمات والمهنيين، وتقدم طلبك بسهولة. فريق KHIDMA ديما هنا لمساعدتك. نتمنّاو ليك تجربة موفقة! 💙'
      end,'welcome');
  end if;
  return new;
end; $$;
revoke all on function public.create_khidma_welcome_notification() from public,anon,authenticated;
