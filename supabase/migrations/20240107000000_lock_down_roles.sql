-- A client could pick its own role when creating its profile. Now the
-- database decides: the manager email is a manager, any other signed-in
-- or anonymous client is a member. Service role and SQL editor inserts
-- keep the role they ask for.
create or replace function public.auto_promote_manager()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if exists (select 1 from auth.users
             where id = new.id and lower(email) = 'zewditu9@gmail.com') then
    new.role := 'manager';
  elsif coalesce(auth.role(), '') in ('anon', 'authenticated') then
    new.role := 'member';
  end if;
  return new;
end;
$$;

drop trigger if exists promote_manager on public.profiles;
create trigger promote_manager
  before insert on public.profiles
  for each row execute function public.auto_promote_manager();

-- Unused by the app, and callable by anyone who had a guest's phone number.
revoke execute on function public.lookup_active_visit(text) from public, anon, authenticated;
revoke execute on function public.confirm_checkout(text) from public, anon, authenticated;
