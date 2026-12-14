-- =============================================================================
-- Ensure every user-owned Supabase table is directly traceable by Gmail
-- =============================================================================

-- 1. Add user_email to decision_template_questions and decision_question_outcomes
alter table public.decision_template_questions
  add column if not exists user_email text
    check (user_email is null or user_email = lower(trim(user_email)));

alter table public.decision_question_outcomes
  add column if not exists user_email text
    check (user_email is null or user_email = lower(trim(user_email)));

-- 2. Partial indexes for fast Gmail lookups across all user-data tables
create index if not exists decision_templates_user_email_idx
  on public.decision_templates (user_email, updated_at desc)
  where user_email is not null;

create index if not exists decision_template_questions_user_email_idx
  on public.decision_template_questions (user_email)
  where user_email is not null;

create index if not exists decision_question_outcomes_user_email_idx
  on public.decision_question_outcomes (user_email, created_at desc)
  where user_email is not null;

-- 3. Keep user_devices.user_email synced with verified profile email on INSERT & UPDATE
create or replace function private.protect_user_device_columns()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_profile_email text;
begin
  if coalesce(current_setting('app.internal_write', true), 'false') <> 'true'
     and current_setting('role', true) in ('authenticated', 'anon') then
    select case when not p.is_anonymous then p.email else null end
    into v_profile_email
    from public.profiles p
    where p.id = new.user_id;

    if tg_op = 'INSERT' then
      new.guest_runs_used := 0;
      new.free_run_limit := 5;
      new.total_runs_count := 0;
      new.user_email := v_profile_email;
    elsif tg_op = 'UPDATE' then
      new.device_installation_id := old.device_installation_id;
      new.guest_runs_used := old.guest_runs_used;
      new.free_run_limit := old.free_run_limit;
      new.total_runs_count := old.total_runs_count;
      new.user_email := coalesce(v_profile_email, old.user_email);
      new.first_seen_at := old.first_seen_at;
    end if;
  end if;
  return new;
end;
$$;

-- 4. Keep decision_templates.user_email synced on EVERY INSERT or UPDATE (prevents spoof/stale null)
create or replace function private.sync_template_user_email()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_email text;
begin
  if coalesce(current_setting('app.internal_write', true), 'false') <> 'true' then
    select case when not p.is_anonymous then p.email else null end
    into v_email
    from public.profiles p
    where p.id = new.user_id;
    new.user_email := v_email;
  end if;
  return new;
end;
$$;

drop trigger if exists decision_templates_sync_email on public.decision_templates;
create trigger decision_templates_sync_email
  before insert or update on public.decision_templates
  for each row execute function private.sync_template_user_email();

-- 5. Sync decision_template_questions.user_email automatically from verified profile/parent
create or replace function private.validate_template_question_owner()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_template record;
  v_profile_email text;
begin
  select t.user_id, t.user_email
  into v_template
  from public.decision_templates t
  where t.id = new.template_id;

  if not found then
    raise exception 'Parent decision_template % does not exist.', new.template_id
      using errcode = '23503';
  end if;

  if v_template.user_id <> new.user_id then
    raise exception 'Question user_id must match parent decision_template user_id.'
      using errcode = '42501';
  end if;

  if coalesce(current_setting('app.internal_write', true), 'false') <> 'true' then
    select case when not p.is_anonymous then p.email else null end
    into v_profile_email
    from public.profiles p
    where p.id = new.user_id;

    new.user_email := coalesce(v_profile_email, v_template.user_email);
  end if;

  return new;
end;
$$;

-- 6. Keep decision_requests.user_email refreshed on UPDATE if user now has verified Gmail
create or replace function private.handle_decision_request_update()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_profile_email text;
begin
  if coalesce(current_setting('app.internal_write', true), 'false') <> 'true'
     and current_setting('role', true) in ('authenticated', 'anon') then
    select case when not p.is_anonymous then p.email else null end
    into v_profile_email
    from public.profiles p
    where p.id = old.user_id;

    new.user_id := old.user_id;
    new.user_email := coalesce(v_profile_email, old.user_email);
    new.device_id := old.device_id;
    new.is_guest_run := old.is_guest_run;
    new.run_number_for_device := old.run_number_for_device;
    new.requested_at := old.requested_at;
  end if;

  if old.api_status <> 'succeeded' and new.api_status = 'succeeded' then
    if new.completed_at is null then
      new.completed_at := now();
    end if;

    perform set_config('app.internal_write', 'true', true);

    if new.is_guest_run then
      update public.user_devices
      set guest_runs_used = guest_runs_used + 1,
          last_seen_at = now()
      where id = new.device_id;
    end if;

    update public.profiles
    set total_decision_runs = total_decision_runs + 1,
        last_seen_at = now()
    where id = new.user_id;

    perform set_config('app.internal_write', 'false', true);
  end if;

  return new;
end;
$$;

-- 7. Sync decision_question_outcomes.user_email automatically from verified profile/parent
create or replace function private.validate_question_outcome_owner()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_request record;
  v_profile_email text;
begin
  select r.user_id, r.user_email
  into v_request
  from public.decision_requests r
  where r.id = new.request_id;

  if not found then
    raise exception 'Parent decision_request % does not exist.', new.request_id
      using errcode = '23503';
  end if;

  if v_request.user_id <> new.user_id then
    raise exception 'Outcome user_id must match parent decision_request user_id.'
      using errcode = '42501';
  end if;

  if coalesce(current_setting('app.internal_write', true), 'false') <> 'true' then
    select case when not p.is_anonymous then p.email else null end
    into v_profile_email
    from public.profiles p
    where p.id = new.user_id;

    new.user_email := coalesce(v_profile_email, v_request.user_email);
  end if;

  return new;
end;
$$;

-- 8. Backfill user_email across ALL 5 user-data tables when auth.users links/updates Gmail
create or replace function private.handle_auth_user_sync()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_email text;
  v_is_anon boolean;
  v_provider text;
  v_display_name text;
  v_avatar_url text;
begin
  v_email := nullif(lower(trim(coalesce(new.email, ''))), '');
  v_is_anon := coalesce(new.is_anonymous, true) or (v_email is null);
  v_provider := case
    when v_is_anon then 'anonymous'
    else 'google'
  end;
  v_display_name := nullif(
    trim(
      coalesce(
        new.raw_user_meta_data ->> 'full_name',
        new.raw_user_meta_data ->> 'name',
        ''
      )
    ),
    ''
  );
  v_avatar_url := nullif(
    trim(
      coalesce(
        new.raw_user_meta_data ->> 'avatar_url',
        new.raw_user_meta_data ->> 'picture',
        ''
      )
    ),
    ''
  );

  perform set_config('app.internal_write', 'true', true);

  insert into public.profiles (
    id,
    email,
    auth_provider,
    is_anonymous,
    display_name,
    avatar_url,
    last_seen_at
  )
  values (
    new.id,
    v_email,
    v_provider,
    v_is_anon,
    v_display_name,
    v_avatar_url,
    now()
  )
  on conflict (id) do update
  set
    email = coalesce(excluded.email, public.profiles.email),
    auth_provider = excluded.auth_provider,
    is_anonymous = excluded.is_anonymous,
    display_name = coalesce(excluded.display_name, public.profiles.display_name),
    avatar_url = coalesce(excluded.avatar_url, public.profiles.avatar_url),
    last_seen_at = now();

  if v_email is not null and not v_is_anon then
    update public.user_devices
    set user_email = v_email
    where user_id = new.id
      and user_email is distinct from v_email;

    update public.decision_templates
    set user_email = v_email
    where user_id = new.id
      and user_email is distinct from v_email;

    update public.decision_template_questions
    set user_email = v_email
    where user_id = new.id
      and user_email is distinct from v_email;

    update public.decision_requests
    set user_email = v_email
    where user_id = new.id
      and user_email is distinct from v_email;

    update public.decision_question_outcomes
    set user_email = v_email
    where user_id = new.id
      and user_email is distinct from v_email;
  end if;

  perform set_config('app.internal_write', 'false', true);
  return new;
end;
$$;

-- 9. Update claim_device_history to propagate Gmail across ALL 5 user-data tables
create or replace function public.claim_device_history(
  p_device_installation_id text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid;
  v_profile record;
  v_device record;
  v_requests_claimed integer := 0;
  v_templates_claimed integer := 0;
begin
  v_uid := (select auth.uid());
  if v_uid is null then
    raise exception 'Authentication required.' using errcode = '42501';
  end if;

  if p_device_installation_id is null or length(trim(p_device_installation_id)) < 16 then
    raise exception 'High-entropy device_installation_id (min 16 chars) is required.'
      using errcode = '22023';
  end if;

  select p.id, p.email, p.is_anonymous
  into v_profile
  from public.profiles p
  where p.id = v_uid;

  if not found or v_profile.is_anonymous or v_profile.email is null then
    raise exception 'A permanent Gmail/Google sign-in is required to claim device history.'
      using errcode = '42501';
  end if;

  select d.id, d.user_id
  into v_device
  from public.user_devices d
  where d.device_installation_id = trim(p_device_installation_id)
  for update;

  if not found then
    return jsonb_build_object(
      'claimed_requests', 0,
      'claimed_templates', 0,
      'linked_email', v_profile.email
    );
  end if;

  perform set_config('app.internal_write', 'true', true);

  with claimed as (
    update public.decision_requests dr
    set
      user_id = v_uid,
      user_email = v_profile.email
    from public.profiles old_p
    where dr.device_id = v_device.id
      and dr.user_id = old_p.id
      and (old_p.is_anonymous = true or dr.user_id = v_uid)
      and not exists (
        select 1
        from public.decision_requests dup
        where dup.user_id = v_uid
          and dup.client_request_id = dr.client_request_id
          and dup.id <> dr.id
      )
    returning dr.id
  )
  select count(*) into v_requests_claimed from claimed;

  update public.decision_question_outcomes dqo
  set
    user_id = dr.user_id,
    user_email = dr.user_email
  from public.decision_requests dr
  where dqo.request_id = dr.id
    and dr.device_id = v_device.id
    and (dqo.user_id <> dr.user_id or dqo.user_email is distinct from dr.user_email);

  if v_device.user_id is not null and v_device.user_id <> v_uid then
    with claimed_t as (
      update public.decision_templates dt
      set
        user_id = v_uid,
        user_email = v_profile.email
      from public.profiles old_p
      where dt.user_id = v_device.user_id
        and old_p.id = dt.user_id
        and old_p.is_anonymous = true
        and not exists (
          select 1
          from public.decision_templates dup
          where dup.user_id = v_uid
            and dup.client_template_id = dt.client_template_id
            and dup.id <> dt.id
        )
      returning dt.id
    )
    select count(*) into v_templates_claimed from claimed_t;
  end if;

  update public.decision_templates
  set user_email = v_profile.email
  where user_id = v_uid
    and user_email is distinct from v_profile.email;

  update public.decision_template_questions dtq
  set
    user_id = dt.user_id,
    user_email = dt.user_email
  from public.decision_templates dt
  where dtq.template_id = dt.id
    and dt.user_id = v_uid
    and (dtq.user_id <> dt.user_id or dtq.user_email is distinct from dt.user_email);

  update public.decision_question_outcomes
  set user_email = v_profile.email
  where user_id = v_uid
    and user_email is distinct from v_profile.email;

  update public.user_devices
  set
    user_id = v_uid,
    user_email = v_profile.email,
    last_seen_at = now()
  where id = v_device.id;

  perform set_config('app.internal_write', 'false', true);

  return jsonb_build_object(
    'device_id', v_device.id,
    'claimed_requests', v_requests_claimed,
    'claimed_templates', v_templates_claimed,
    'linked_email', v_profile.email
  );
end;
$$;

-- 10. Backfill any existing rows for permanent Gmail users
do $$
begin
  perform set_config('app.internal_write', 'true', true);

  update public.user_devices d
  set user_email = p.email
  from public.profiles p
  where d.user_id = p.id
    and not p.is_anonymous
    and p.email is not null
    and d.user_email is distinct from p.email;

  update public.decision_templates t
  set user_email = p.email
  from public.profiles p
  where t.user_id = p.id
    and not p.is_anonymous
    and p.email is not null
    and t.user_email is distinct from p.email;

  update public.decision_template_questions q
  set user_email = p.email
  from public.profiles p
  where q.user_id = p.id
    and not p.is_anonymous
    and p.email is not null
    and q.user_email is distinct from p.email;

  update public.decision_requests r
  set user_email = p.email
  from public.profiles p
  where r.user_id = p.id
    and not p.is_anonymous
    and p.email is not null
    and r.user_email is distinct from p.email;

  update public.decision_question_outcomes o
  set user_email = p.email
  from public.profiles p
  where o.user_id = p.id
    and not p.is_anonymous
    and p.email is not null
    and o.user_email is distinct from p.email;

  perform set_config('app.internal_write', 'false', true);
end $$;

-- 11. Security-invoker convenience view for tracing all Gmail-linked activity
create or replace view public.user_gmail_activity
  with (security_invoker = true) as
select
  p.email as user_email,
  p.id as user_id,
  p.display_name,
  p.total_decision_runs,
  p.last_seen_at,
  (select count(*) from public.user_devices d where d.user_id = p.id) as device_count,
  (select count(*) from public.decision_templates t where t.user_id = p.id) as template_count,
  (select count(*) from public.decision_requests r where r.user_id = p.id) as request_count,
  (select count(*) from public.decision_requests r where r.user_id = p.id and r.has_image) as image_request_count,
  (select count(*) from public.decision_question_outcomes o where o.user_id = p.id) as question_outcome_count
from public.profiles p
where not p.is_anonymous
  and p.email is not null;

revoke all on public.user_gmail_activity from public, anon;
grant select on public.user_gmail_activity to authenticated;
