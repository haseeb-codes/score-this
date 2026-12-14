-- Allow guest/anonymous runs beyond 5 to persist seamlessly without hard-blocking storage,
-- and move run counter increments to an AFTER INSERT trigger so ON CONFLICT DO UPDATE
-- upserts (e.g. re-syncs) are idempotent and never double-count.

alter table public.user_devices
  drop constraint if exists user_devices_guest_runs_within_limit_check;

create or replace function private.enforce_decision_request_rules()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_profile record;
  v_device record;
  v_is_gmail_signed_in boolean;
begin
  select p.id, p.email, p.is_anonymous
  into v_profile
  from public.profiles p
  where p.id = new.user_id;

  if not found then
    raise exception 'User profile not found for user_id %.', new.user_id
      using errcode = '23503';
  end if;

  select d.id, d.user_id, d.guest_runs_used, d.free_run_limit, d.total_runs_count
  into v_device
  from public.user_devices d
  where d.id = new.device_id
  for update;

  if not found then
    raise exception 'Registered device % not found. Register device before running a decision.', new.device_id
      using errcode = '23503';
  end if;

  if v_device.user_id is not null and v_device.user_id <> new.user_id then
    raise exception 'Device % is not linked to the requesting user.', new.device_id
      using errcode = '42501';
  end if;

  v_is_gmail_signed_in := (not v_profile.is_anonymous) and v_profile.email is not null;

  if not v_is_gmail_signed_in then
    new.is_guest_run := true;
    new.user_email := null;
  else
    new.is_guest_run := false;
    new.user_email := lower(trim(v_profile.email));
  end if;

  new.run_number_for_device := v_device.total_runs_count + 1;
  if new.api_status = 'succeeded' and new.completed_at is null then
    new.completed_at := now();
  end if;

  return new;
end;
$$;

create or replace function private.increment_decision_request_counters()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform set_config('app.internal_write', 'true', true);

  update public.user_devices
  set
    user_id = new.user_id,
    user_email = coalesce(new.user_email, user_email),
    guest_runs_used = case
      when new.is_guest_run and new.api_status = 'succeeded'
        then guest_runs_used + 1
      else guest_runs_used
    end,
    total_runs_count = total_runs_count + 1,
    last_seen_at = now()
  where id = new.device_id;

  update public.profiles
  set
    total_decision_runs = case
      when new.api_status = 'succeeded' then total_decision_runs + 1
      else total_decision_runs
    end,
    last_seen_at = now()
  where id = new.user_id;

  perform set_config('app.internal_write', 'false', true);

  return null;
end;
$$;

drop trigger if exists decision_requests_after_insert on public.decision_requests;
create trigger decision_requests_after_insert
  after insert on public.decision_requests
  for each row execute function private.increment_decision_request_counters();
