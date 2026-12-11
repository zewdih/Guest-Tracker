-- Use California time (not UTC) for every "is this stay over?" check.

-- ---------------------------------------------------------------------
-- House clock: today's date in California time. The database runs on UTC,
-- whose date rolls over at 4pm Pacific, so current_date made tomorrow's
-- stay look "finished" the evening before. Mirrors submit_booking's check.
-- ---------------------------------------------------------------------
create or replace function public.house_today()
returns date
language sql
stable
set search_path = public
as $$
  select (now() at time zone 'America/Los_Angeles')::date;
$$;

grant execute on function public.house_today() to anon, authenticated;

create or replace function public.blocked_dates()
returns table (blocked_date date)
language sql
security definer
stable
set search_path = public
as $$
  select distinct d::date as blocked_date
  from public.bookings b
    cross join lateral generate_series(b.arrival_date, b.departure_date, '1 day'::interval) d
    left join public.visits v on b.visit_id = v.id
  where b.status = 'confirmed'
    and b.departure_date >= public.house_today()
    and (b.visit_id is null or v.closed_at is null);
$$;

create or replace function public.lookup_bookings(p_email text)
returns table (
  id uuid,
  guest_name text,
  arrival_date date,
  departure_date date,
  nights int
)
language sql
security definer
stable
set search_path = public
as $$
  select id, guest_name, arrival_date, departure_date, nights
  from public.bookings
  where lower(booker_email) = lower(trim(p_email))
    and status = 'confirmed'
    and departure_date >= public.house_today()
  order by arrival_date;
$$;

create or replace function public.cleaning_bookings(p_email text)
returns table (
  booking_id      uuid,
  guest_name      text,
  arrival_date    date,
  end_date        date,
  clean_by        date,
  cleaned_at      timestamptz,
  cleaning_status text          -- null (none yet) / submitted / approved / sent_back
)
language sql
security definer
stable
set search_path = public
as $$
  select s.booking_id, s.guest_name, s.arrival_date, s.end_date, s.clean_by, c.cleaned_at, c.status
  from public.guest_room_stays() s
    left join public.cleanings c on c.booking_id = s.booking_id
  where lower(s.booker_email) = lower(trim(p_email))
    and s.end_date <= public.house_today()
    and s.end_date >= public.house_today() - 14
  order by s.end_date desc;
$$;

create or replace function public.can_upload_cleaning(p_folder text)
returns boolean
language plpgsql
security definer
stable
set search_path = public
as $$
begin
  return exists (
    select 1 from public.guest_room_stays() s
    where s.booking_id = p_folder::uuid
      and s.end_date <= public.house_today()
      and s.end_date >= public.house_today() - 14
  );
exception when invalid_text_representation then
  return false;
end;
$$;

create or replace function public.submit_cleaning(p_booking_id uuid, p_email text, p_photo_path text)
returns json
language plpgsql
security definer
set search_path = public
as $$
declare
  v_stay record;
begin
  select * into v_stay from public.guest_room_stays() s
  where s.booking_id = p_booking_id
    and lower(s.booker_email) = lower(trim(p_email));

  if not found then
    raise exception 'Booking not found for that email.';
  end if;
  if v_stay.end_date > public.house_today() then
    raise exception 'You can log the cleaning once your guest has left.';
  end if;
  if v_stay.end_date < public.house_today() - 14 then
    raise exception 'This stay is too old to log a cleaning for.';
  end if;
  if p_photo_path is null or split_part(p_photo_path, '/', 1) <> p_booking_id::text
     or not exists (select 1 from storage.objects
                    where bucket_id = 'cleaning-photos' and name = p_photo_path) then
    raise exception 'Please add a photo of the cleaned room.';
  end if;
  if exists (select 1 from public.cleanings
             where booking_id = p_booking_id and status = 'approved') then
    raise exception 'This cleaning was already approved. Thanks!';
  end if;

  insert into public.cleanings (booking_id, host_name, photo_path)
  values (p_booking_id, v_stay.booker_name, p_photo_path)
  on conflict (booking_id) do update
    set photo_path = excluded.photo_path, cleaned_at = now(),
        status = 'submitted', reviewed_at = null;

  return json_build_object('ok', true);
end;
$$;

create or replace function public.guest_room_cleanings()
returns json
language sql
security definer
stable
set search_path = public
as $$
  select json_build_object(
    'recent', coalesce((
      select json_agg(r order by r.cleaned_at desc) from (
        select c.host_name, c.photo_path, c.cleaned_at
        from public.cleanings c
        where c.status = 'approved'
        order by c.cleaned_at desc
        limit 5
      ) r
    ), '[]'::json),
    -- Only the MOST RECENT finished stay decides the room's status: if its
    -- cleaning is approved the room is ready, even if an older stay's
    -- cleaning is still open (that's for the HM's Cleanings tab, not public).
    'pending', (
      select json_build_object('end_date', latest.end_date, 'clean_by', latest.clean_by,
                               'submitted', coalesce(latest.status = 'submitted', false),
                               'submitted_at', case when latest.status = 'submitted' then latest.cleaned_at end)
      from (
        select s.end_date, s.clean_by, c.status, c.cleaned_at
        from public.guest_room_stays() s
          left join public.cleanings c on c.booking_id = s.booking_id
        where s.end_date <= public.house_today()
          and s.end_date >= public.house_today() - 14
        order by s.end_date desc
        limit 1
      ) latest
      where coalesce(latest.status, '') <> 'approved'
    )
  );
$$;

create or replace function public.cleaning_overview()
returns table (
  booking_id   uuid,
  host_name    text,
  guest_name   text,
  arrival_date date,
  end_date     date,
  clean_by     date,
  cleaned_at   timestamptz,
  photo_path   text,
  status       text,
  reviewed_at  timestamptz
)
language plpgsql
security definer
stable
set search_path = public
as $$
begin
  if not public.is_manager() then
    raise exception 'Managers only.';
  end if;
  return query
    select s.booking_id, s.booker_name, s.guest_name, s.arrival_date, s.end_date,
           s.clean_by, c.cleaned_at, c.photo_path, c.status, c.reviewed_at
    from public.guest_room_stays() s
      left join public.cleanings c on c.booking_id = s.booking_id
    where s.end_date <= public.house_today()
      and s.end_date >= public.house_today() - 30
    order by s.end_date desc;
end;
$$;
