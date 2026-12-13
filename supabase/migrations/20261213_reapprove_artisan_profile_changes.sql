-- Revoke public self-approval by requiring re-approval after an artisan changes
-- their profession or city. Only KHIDMA admins can directly change is_active.
create or replace function public.prevent_artisan_self_status_change()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_khidma_admin() then
    if new.is_active is distinct from old.is_active then
      raise exception 'Only KHIDMA administrators can change artisan activation status.';
    end if;

    if new.profession is distinct from old.profession
       or new.city is distinct from old.city then
      new.is_active := false;
    end if;
  end if;

  return new;
end;
$$;

revoke all on function public.prevent_artisan_self_status_change() from public, anon, authenticated;
