-- KHIDMA email/password authentication profile bootstrap.
-- Run once in Supabase SQL Editor after schema.sql has been applied.

create or replace function public.handle_new_khidma_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  user_role text;
  user_name text;
  user_phone text;
begin
  user_role := coalesce(new.raw_user_meta_data ->> 'role', 'customer');
  if user_role not in ('customer', 'artisan') then
    user_role := 'customer';
  end if;

  user_name := nullif(trim(coalesce(new.raw_user_meta_data ->> 'full_name', '')), '');
  if user_name is null then
    user_name := split_part(coalesce(new.email, 'KHIDMA user'), '@', 1);
  end if;
  user_phone := nullif(trim(coalesce(new.raw_user_meta_data ->> 'phone', '')), '');

  insert into public.profiles (id, full_name, phone, role)
  values (new.id, user_name, user_phone, user_role)
  on conflict (id) do nothing;

  if user_role = 'artisan' then
    insert into public.artisan_profiles (user_id, profession, city, bio, is_active)
    values (
      new.id,
      coalesce(nullif(trim(new.raw_user_meta_data ->> 'profession'), ''), 'غير محدد'),
      coalesce(nullif(trim(new.raw_user_meta_data ->> 'city'), ''), 'غير محددة'),
      nullif(trim(coalesce(new.raw_user_meta_data ->> 'bio', '')), ''),
      false
    )
    on conflict (user_id) do nothing;
  end if;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created_khidma on auth.users;
create trigger on_auth_user_created_khidma
after insert on auth.users
for each row execute function public.handle_new_khidma_user();

-- Function is invoked by the auth.users trigger only.
revoke all on function public.handle_new_khidma_user() from public, anon, authenticated;
