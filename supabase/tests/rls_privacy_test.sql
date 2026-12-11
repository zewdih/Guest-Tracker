-- =====================================================================
--  RLS & PRIVACY TESTS (pgTAP)
--  "Are the doors locked for the right people?"
-- =====================================================================
begin;
select plan(13);

-- ----- SCHEMA: member_feed exposes NO guest details -----

select ok(
  not exists(
    select 1 from information_schema.columns
    where table_schema = 'public'
      and table_name = 'member_feed'
      and column_name = 'full_name'
  ),
  'member_feed does not expose full_name'
);

select ok(
  not exists(
    select 1 from information_schema.columns
    where table_schema = 'public'
      and table_name = 'member_feed'
      and column_name = 'phone'
  ),
  'member_feed does not expose phone'
);

select ok(
  not exists(
    select 1 from information_schema.columns
    where table_schema = 'public'
      and table_name = 'member_feed'
      and column_name = 'guest_id'
  ),
  'member_feed does not expose guest_id'
);

-- ----- SCHEMA: lobby_feed() return type has no guest PII -----

select ok(
  not exists(
    select 1 from information_schema.routines r
    join information_schema.parameters p on p.specific_name = r.specific_name
    where r.routine_schema = 'public'
      and r.routine_name = 'lobby_feed'
      and p.parameter_name in ('full_name', 'phone', 'guest_id')
      and p.parameter_mode = 'OUT'
  ),
  'lobby_feed() does not return guest PII columns'
);

-- ----- RLS: tables are protected -----

select ok(
  exists(
    select 1 from pg_tables
    where schemaname = 'public' and tablename = 'guests' and rowsecurity = true
  ),
  'RLS is enabled on guests table'
);

select ok(
  exists(
    select 1 from pg_tables
    where schemaname = 'public' and tablename = 'visits' and rowsecurity = true
  ),
  'RLS is enabled on visits table'
);

select ok(
  exists(
    select 1 from pg_tables
    where schemaname = 'public' and tablename = 'bookings' and rowsecurity = true
  ),
  'RLS is enabled on bookings table'
);

select ok(
  exists(
    select 1 from pg_tables
    where schemaname = 'public' and tablename = 'profiles' and rowsecurity = true
  ),
  'RLS is enabled on profiles table'
);

-- ----- POLICIES: guests + visits are manager-only -----

select ok(
  exists(
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'guests'
      and policyname = 'managers only - guests'
  ),
  'guests table has manager-only policy'
);

-- ----- ROLES: a client cannot make itself a manager -----

insert into auth.users (id, email)
values ('00000000-0000-0000-0000-0000000000aa', 'someone@example.com'),
       ('00000000-0000-0000-0000-0000000000bb', 'zewditu9@gmail.com');

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000aa","role":"authenticated"}';
insert into public.profiles (id, display_name, role)
values ('00000000-0000-0000-0000-0000000000aa', 'Someone', 'manager');

set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000bb","role":"authenticated"}';
insert into public.profiles (id, display_name)
values ('00000000-0000-0000-0000-0000000000bb', 'Manager');
reset role;

select is(
  (select role from public.profiles where id = '00000000-0000-0000-0000-0000000000aa'),
  'member',
  'a client asking for manager is saved as member'
);

select is(
  (select role from public.profiles where id = '00000000-0000-0000-0000-0000000000bb'),
  'manager',
  'the manager email is still promoted'
);

select ok(
  not has_function_privilege('anon', 'public.lookup_active_visit(text)', 'execute'),
  'anon cannot call lookup_active_visit()'
);

select ok(
  not has_function_privilege('anon', 'public.confirm_checkout(text)', 'execute'),
  'anon cannot call confirm_checkout()'
);

select * from finish();
rollback;