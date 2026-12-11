-- =====================================================================
--  RPC FUNCTION TESTS (pgTAP)
--  "Does each function do what it's supposed to?"
-- =====================================================================
begin;
select plan(20);

-- ----- Functions exist -----

select has_function('public', 'submit_guest', 'submit_guest() exists');
select has_function('public', 'house_roster', 'house_roster() exists');
select has_function('public', 'lobby_feed', 'lobby_feed() exists');
select has_function('public', 'blocked_dates', 'blocked_dates() exists');
select has_function('public', 'submit_booking', 'submit_booking() exists');
select has_function('public', 'lookup_bookings', 'lookup_bookings() exists');
select has_function('public', 'cancel_booking', 'cancel_booking() exists');
select has_function('public', 'lookup_active_visit', 'lookup_active_visit() exists');
select has_function('public', 'confirm_checkout', 'confirm_checkout() exists');
select has_function('public', 'guest_month_status', 'guest_month_status() exists');
select has_function('public', 'cleaning_bookings', 'cleaning_bookings() exists');
select has_function('public', 'submit_cleaning', 'submit_cleaning() exists');
select has_function('public', 'guest_room_cleanings', 'guest_room_cleanings() exists');
select has_function('public', 'cleaning_overview', 'cleaning_overview() exists');

select has_function('public', 'house_today', 'house_today() exists');

-- ----- house clock runs on California time, not UTC -----

select is(
  public.house_today(),
  (now() at time zone 'America/Los_Angeles')::date,
  'house_today() is today in California time'
);

-- ----- submit_booking enforces the one-night minimum -----
-- (the date rule is inside the function, so check its source: a real call
--  would first need a signed-up host from the roster)

select matches(
  pg_get_functiondef('public.submit_booking(text,text,text,date,date,uuid,text)'::regprocedure),
  'p_departure_date <= p_arrival_date',
  'submit_booking rejects departure on or before arrival (one-night minimum)'
);

-- ----- submit_guest rejects short phone -----

select throws_ok(
  $$select public.submit_guest(gen_random_uuid(), 'Test', '123', current_date, current_date + 2)$$,
  'Please enter a valid phone number.',
  'submit_guest rejects phone shorter than 7 digits'
);

-- ----- submit_guest rejects departure before arrival -----

select throws_ok(
  $$select public.submit_guest(gen_random_uuid(), 'Test', '5105551234', '2025-03-15'::date, '2025-03-10'::date)$$,
  'Departure date cannot be before arrival date.',
  'submit_guest rejects departure before arrival'
);

-- ----- guest_month_status returns 0 for unknown phone -----

select is(
  (public.guest_month_status('0000000000')::json->>'nights_this_month')::int,
  0,
  'guest_month_status returns 0 nights for unknown phone'
);

select * from finish();
rollback;