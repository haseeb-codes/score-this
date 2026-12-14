-- =============================================================================
-- ScoreThis (score-it) Initial Database Schema, Storage Bucket & RLS Policies
-- =============================================================================

-- Private schema for internal SECURITY DEFINER triggers/helpers (not exposed via Data API)
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- Helper: auto-update updated_at column
-- -----------------------------------------------------------------------------
create or replace function private.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- -----------------------------------------------------------------------------
-- 1. public.profiles (1:1 mirror of auth.users — supports anonymous -> Gmail upgrade)
-- -----------------------------------------------------------------------------
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  email text unique,
  auth_provider text not null default 'anonymous'
    check (auth_provider in ('anonymous', 'google')),
  is_anonymous boolean not null default true,
  display_name text,
  avatar_url text,
  total_decision_runs integer not null default 0 check (total_decision_runs >= 0),
  last_seen_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profiles_email_lowercase_check
    check (email is null or email = lower(trim(email))),
  constraint profiles_permanent_has_email_check
    check (is_anonymous = true or (email is not null and length(trim(email)) > 0))
);

create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function private.set_updated_at();

create or replace function private.protect_profile_columns()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if coalesce(current_setting('app.internal_write', true), 'false') <> 'true'
     and current_setting('role', true) in ('authenticated', 'anon') then
    new.email := old.email;
    new.auth_provider := old.auth_provider;
    new.is_anonymous := old.is_anonymous;
    new.total_decision_runs := old.total_decision_runs;
  end if;
  return new;
end;
$$;

create trigger profiles_protect_columns
  before update on public.profiles
  for each row execute function private.protect_profile_columns();

-- -----------------------------------------------------------------------------
-- 2. public.user_devices (device telemetry + 5-free-run guest quota tracking)
-- -----------------------------------------------------------------------------
create table public.user_devices (
  id bigint generated always as identity primary key,
  device_installation_id text not null unique
    check (length(trim(device_installation_id)) >= 8),
  user_id uuid references public.profiles (id) on delete set null,
  user_email text
    check (user_email is null or user_email = lower(trim(user_email))),
  platform text not null default 'unknown'
    check (platform in ('android', 'ios', 'web', 'windows', 'macos', 'linux', 'unknown')),
  os_name text,
  os_version text,
  device_brand text,
  device_manufacturer text,
  device_model text,
  device_name text,
  is_physical_device boolean not null default true,
  app_version text,
  app_build_number text,
  locale text,
  timezone text,
  screen_width_px integer check (screen_width_px is null or screen_width_px > 0),
  screen_height_px integer check (screen_height_px is null or screen_height_px > 0),
  pixel_ratio numeric(5, 2) check (pixel_ratio is null or pixel_ratio > 0),
  network_type text,
  user_agent text,
  extra_metadata jsonb not null default '{}'::jsonb
    check (jsonb_typeof(extra_metadata) = 'object'),
  guest_runs_used integer not null default 0 check (guest_runs_used >= 0),
  free_run_limit integer not null default 5 check (free_run_limit > 0),
  total_runs_count integer not null default 0 check (total_runs_count >= 0),
  first_seen_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint user_devices_guest_runs_within_limit_check
    check (guest_runs_used <= free_run_limit)
);

create index user_devices_user_id_last_seen_idx
  on public.user_devices (user_id, last_seen_at desc);

create index user_devices_user_email_idx
  on public.user_devices (user_email)
  where user_email is not null;

create trigger user_devices_set_updated_at
  before update on public.user_devices
  for each row execute function private.set_updated_at();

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
    if tg_op = 'INSERT' then
      new.guest_runs_used := 0;
      new.free_run_limit := 5;
      new.total_runs_count := 0;
      select p.email into v_profile_email
      from public.profiles p
      where p.id = new.user_id;
      new.user_email := v_profile_email;
    elsif tg_op = 'UPDATE' then
      new.device_installation_id := old.device_installation_id;
      new.guest_runs_used := old.guest_runs_used;
      new.free_run_limit := old.free_run_limit;
      new.total_runs_count := old.total_runs_count;
      new.user_email := old.user_email;
      new.first_seen_at := old.first_seen_at;
    end if;
  end if;
  return new;
end;
$$;

create trigger user_devices_protect_columns
  before insert or update on public.user_devices
  for each row execute function private.protect_user_device_columns();

-- -----------------------------------------------------------------------------
-- 3. public.market_templates (curated/community catalog matching MarketCatalog)
-- -----------------------------------------------------------------------------
create table public.market_templates (
  id bigint generated always as identity primary key,
  slug text not null unique check (length(trim(slug)) > 0),
  author_name text not null,
  author_handle text not null,
  category text not null,
  name text not null check (length(trim(name)) > 0),
  description text not null,
  media_type text not null
    check (media_type in ('text', 'image', 'audio', 'video')),
  tags text[] not null default '{}',
  questions_spec jsonb not null
    check (jsonb_typeof(questions_spec) = 'array' and jsonb_array_length(questions_spec) >= 1),
  uses_count integer not null default 0 check (uses_count >= 0),
  likes_count integer not null default 0 check (likes_count >= 0),
  is_published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index market_templates_published_category_uses_idx
  on public.market_templates (category, uses_count desc)
  where is_published = true;

create trigger market_templates_set_updated_at
  before update on public.market_templates
  for each row execute function private.set_updated_at();

-- -----------------------------------------------------------------------------
-- 4. public.decision_templates & public.decision_template_questions
-- -----------------------------------------------------------------------------
create table public.decision_templates (
  id bigint generated always as identity primary key,
  client_template_id text not null check (length(trim(client_template_id)) > 0),
  user_id uuid not null references public.profiles (id) on delete cascade,
  user_email text
    check (user_email is null or user_email = lower(trim(user_email))),
  name text not null check (length(trim(name)) > 0),
  media_type text not null
    check (media_type in ('text', 'image', 'audio', 'video')),
  source text not null default 'custom'
    check (source in ('custom', 'starter', 'market', 'imported')),
  source_market_slug text,
  is_archived boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint decision_templates_user_client_id_unique
    unique (user_id, client_template_id)
);

create index decision_templates_user_updated_idx
  on public.decision_templates (user_id, updated_at desc)
  where is_archived = false;

create trigger decision_templates_set_updated_at
  before update on public.decision_templates
  for each row execute function private.set_updated_at();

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
    select p.email into v_email
    from public.profiles p
    where p.id = new.user_id;
    new.user_email := v_email;
  end if;
  return new;
end;
$$;

create trigger decision_templates_sync_email
  before insert or update of user_id on public.decision_templates
  for each row execute function private.sync_template_user_email();

create table public.decision_template_questions (
  id bigint generated always as identity primary key,
  template_id bigint not null references public.decision_templates (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  client_question_id text not null check (length(trim(client_question_id)) > 0),
  position integer not null default 0 check (position >= 0),
  title text not null check (length(trim(title)) > 0),
  prompt text not null check (length(trim(prompt)) > 0),
  question_type text not null
    check (question_type in ('true_false', 'multiple_choice', 'score')),
  options jsonb not null default '[]'::jsonb
    check (
      jsonb_typeof(options) = 'array'
      and jsonb_array_length(options) between 2 and 100
    ),
  option_criteria jsonb
    check (option_criteria is null or jsonb_typeof(option_criteria) = 'object'),
  rubric text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint decision_template_questions_template_client_id_unique
    unique (template_id, client_question_id),
  constraint decision_template_questions_template_position_unique
    unique (template_id, position)
);

create index decision_template_questions_user_id_idx
  on public.decision_template_questions (user_id);

create trigger decision_template_questions_set_updated_at
  before update on public.decision_template_questions
  for each row execute function private.set_updated_at();

create or replace function private.validate_template_question_owner()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_template_owner uuid;
begin
  select t.user_id into v_template_owner
  from public.decision_templates t
  where t.id = new.template_id;

  if v_template_owner is null then
    raise exception 'Parent decision_template % does not exist.', new.template_id
      using errcode = '23503';
  end if;

  if v_template_owner <> new.user_id then
    raise exception 'Question user_id must match parent decision_template user_id.'
      using errcode = '42501';
  end if;

  return new;
end;
$$;

create trigger decision_template_questions_validate_owner
  before insert or update on public.decision_template_questions
  for each row execute function private.validate_template_question_owner();

-- -----------------------------------------------------------------------------
-- 5. public.decision_requests (every user request + storage image + Gemini API result)
-- -----------------------------------------------------------------------------
create table public.decision_requests (
  id bigint generated always as identity primary key,
  client_request_id text not null check (length(trim(client_request_id)) > 0),
  user_id uuid not null references public.profiles (id) on delete cascade,
  user_email text
    check (user_email is null or user_email = lower(trim(user_email))),
  device_id bigint not null references public.user_devices (id) on delete restrict,
  template_id bigint references public.decision_templates (id) on delete set null,
  client_template_id text not null check (length(trim(client_template_id)) > 0),
  template_name text not null check (length(trim(template_name)) > 0),

  -- Guest / 5-free-run tracking
  is_guest_run boolean not null default false,
  run_number_for_device integer not null default 1 check (run_number_for_device > 0),

  -- User input
  media_type text not null
    check (media_type in ('text', 'image', 'audio', 'video')),
  input_text text,
  input_summary text,

  -- Supabase Storage bucket image reference (when request contains an image)
  has_image boolean not null default false,
  image_bucket text,
  image_storage_path text,
  image_mime_type text,
  image_size_bytes integer check (image_size_bytes is null or image_size_bytes > 0),
  image_width_px integer check (image_width_px is null or image_width_px > 0),
  image_height_px integer check (image_height_px is null or image_height_px > 0),

  -- Google Gemini Decisions API request & raw response
  api_model text not null default 'gemini-decision-1',
  api_endpoint text not null default 'https://generativelanguage.googleapis.com/v1beta/decisions',
  api_request_payload jsonb not null
    check (jsonb_typeof(api_request_payload) = 'object'),
  api_status text not null default 'succeeded'
    check (api_status in ('pending', 'succeeded', 'failed', 'timeout')),
  api_http_status integer
    check (api_http_status is null or api_http_status between 100 and 599),
  api_latency_ms integer check (api_latency_ms is null or api_latency_ms >= 0),
  api_response_raw jsonb
    check (api_response_raw is null or jsonb_typeof(api_response_raw) = 'object'),
  api_error_message text,

  -- Primary / headline summary for fast history display
  question_count integer not null default 1 check (question_count >= 1),
  primary_question_type text
    check (primary_question_type is null or primary_question_type in ('true_false', 'multiple_choice', 'score')),
  primary_winning_choice text,
  primary_winning_probability double precision
    check (
      primary_winning_probability is null
      or (primary_winning_probability >= 0.0 and primary_winning_probability <= 1.0)
    ),
  primary_confidence double precision
    check (
      primary_confidence is null
      or (primary_confidence >= 0.0 and primary_confidence <= 1.0)
    ),
  headline_summary text,

  requested_at timestamptz not null default now(),
  completed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),

  constraint decision_requests_user_client_id_unique
    unique (user_id, client_request_id),
  constraint decision_requests_guest_or_email_check
    check (
      is_guest_run = true
      or (user_email is not null and length(trim(user_email)) > 0)
    ),
  constraint decision_requests_image_storage_check
    check (
      (has_image = false and image_bucket is null and image_storage_path is null)
      or (
        has_image = true
        and image_bucket = 'decision-media'
        and image_storage_path is not null
        and length(trim(image_storage_path)) > 0
      )
    )
);

-- Indexes for FKs, history timeline, template comparisons, email audits, and storage lookup
create index decision_requests_user_requested_at_idx
  on public.decision_requests (user_id, requested_at desc);

create index decision_requests_user_template_requested_idx
  on public.decision_requests (user_id, client_template_id, requested_at desc);

create index decision_requests_device_id_idx
  on public.decision_requests (device_id, requested_at desc);

create index decision_requests_template_id_idx
  on public.decision_requests (template_id)
  where template_id is not null;

create index decision_requests_user_email_idx
  on public.decision_requests (user_email, requested_at desc)
  where user_email is not null;

create index decision_requests_user_image_path_idx
  on public.decision_requests (user_id, image_storage_path)
  where has_image = true;

create trigger decision_requests_set_updated_at
  before update on public.decision_requests
  for each row execute function private.set_updated_at();

-- -----------------------------------------------------------------------------
-- 6. public.decision_question_outcomes (per-question parsed results from Decisions API)
-- -----------------------------------------------------------------------------
create table public.decision_question_outcomes (
  id bigint generated always as identity primary key,
  request_id bigint not null references public.decision_requests (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  position integer not null default 0 check (position >= 0),
  client_question_id text not null check (length(trim(client_question_id)) > 0),
  api_question_key text not null check (length(trim(api_question_key)) > 0),
  question_title text not null check (length(trim(question_title)) > 0),
  prompt text not null,
  question_type text not null
    check (question_type in ('true_false', 'multiple_choice', 'score')),
  probabilities jsonb not null
    check (jsonb_typeof(probabilities) = 'object'),
  winning_choice text not null,
  winning_probability double precision not null
    check (winning_probability >= 0.0 and winning_probability <= 1.0),
  score double precision,
  confidence double precision
    check (confidence is null or (confidence >= 0.0 and confidence <= 1.0)),
  raw_answer jsonb
    check (raw_answer is null or jsonb_typeof(raw_answer) = 'object'),
  created_at timestamptz not null default now(),
  constraint decision_question_outcomes_request_position_unique
    unique (request_id, position)
);

create index decision_question_outcomes_user_id_idx
  on public.decision_question_outcomes (user_id);

create or replace function private.validate_question_outcome_owner()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_request_owner uuid;
begin
  select r.user_id into v_request_owner
  from public.decision_requests r
  where r.id = new.request_id;

  if v_request_owner is null then
    raise exception 'Parent decision_request % does not exist.', new.request_id
      using errcode = '23503';
  end if;

  if v_request_owner <> new.user_id then
    raise exception 'Outcome user_id must match parent decision_request user_id.'
      using errcode = '42501';
  end if;

  return new;
end;
$$;

create trigger decision_question_outcomes_validate_owner
  before insert or update on public.decision_question_outcomes
  for each row execute function private.validate_question_outcome_owner();

-- -----------------------------------------------------------------------------
-- 7. Triggers: Auth user sync (anonymous -> Gmail backfill) & 5-free-run quota guard
-- -----------------------------------------------------------------------------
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
  v_is_anon := coalesce(new.is_anonymous, v_email is null);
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

  -- When an anonymous user links Gmail (or email changes), link email to every prior record
  if v_email is not null and not v_is_anon then
    update public.user_devices
    set user_email = v_email
    where user_id = new.id
      and user_email is distinct from v_email;

    update public.decision_templates
    set user_email = v_email
    where user_id = new.id
      and user_email is distinct from v_email;

    update public.decision_requests
    set user_email = v_email
    where user_id = new.id
      and user_email is distinct from v_email;
  end if;

  perform set_config('app.internal_write', 'false', true);
  return new;
end;
$$;

drop trigger if exists on_auth_user_synced on auth.users;
create trigger on_auth_user_synced
  after insert or update of email, is_anonymous, raw_app_meta_data, raw_user_meta_data
  on auth.users
  for each row execute function private.handle_auth_user_sync();

-- Backfill any pre-existing auth.users rows into public.profiles
do $$
begin
  perform set_config('app.internal_write', 'true', true);
  insert into public.profiles (id, email, auth_provider, is_anonymous, display_name, avatar_url)
  select
    u.id,
    nullif(lower(trim(coalesce(u.email, ''))), ''),
    case when coalesce(u.is_anonymous, u.email is null) then 'anonymous' else 'google' end,
    coalesce(u.is_anonymous, u.email is null),
    nullif(trim(coalesce(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name', '')), ''),
    nullif(trim(coalesce(u.raw_user_meta_data ->> 'avatar_url', u.raw_user_meta_data ->> 'picture', '')), '')
  from auth.users u
  on conflict (id) do nothing;
  perform set_config('app.internal_write', 'false', true);
end $$;

-- Enforce 5-free-run quota before Gmail login & link verified email on every decision_request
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

  -- Lock the device row to serialize concurrent quota checks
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
    if v_device.guest_runs_used >= v_device.free_run_limit then
      raise exception 'FREE_RUN_LIMIT_REACHED: First % decision runs completed on this device. Please sign in with Gmail to continue.',
        v_device.free_run_limit
        using errcode = 'P0001';
    end if;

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
  where id = v_device.id;

  update public.profiles
  set
    total_decision_runs = case
      when new.api_status = 'succeeded' then total_decision_runs + 1
      else total_decision_runs
    end,
    last_seen_at = now()
  where id = new.user_id;

  perform set_config('app.internal_write', 'false', true);

  return new;
end;
$$;

create trigger decision_requests_before_insert
  before insert on public.decision_requests
  for each row execute function private.enforce_decision_request_rules();

-- Handle pending -> succeeded transitions and protect immutable audit columns on UPDATE
create or replace function private.handle_decision_request_update()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if coalesce(current_setting('app.internal_write', true), 'false') <> 'true'
     and current_setting('role', true) in ('authenticated', 'anon') then
    new.user_id := old.user_id;
    new.user_email := old.user_email;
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

create trigger decision_requests_before_update
  before update on public.decision_requests
  for each row execute function private.handle_decision_request_update();

-- -----------------------------------------------------------------------------
-- 8. Client RPCs (strictly scoped to auth.uid(); revoked from PUBLIC and anon)
-- -----------------------------------------------------------------------------
create or replace function public.upsert_user_device(
  p_device_installation_id text,
  p_platform text default 'unknown',
  p_os_name text default null,
  p_os_version text default null,
  p_device_brand text default null,
  p_device_manufacturer text default null,
  p_device_model text default null,
  p_device_name text default null,
  p_is_physical_device boolean default true,
  p_app_version text default null,
  p_app_build_number text default null,
  p_locale text default null,
  p_timezone text default null,
  p_screen_width_px integer default null,
  p_screen_height_px integer default null,
  p_pixel_ratio numeric default null,
  p_network_type text default null,
  p_user_agent text default null,
  p_extra_metadata jsonb default '{}'::jsonb
)
returns public.user_devices
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid;
  v_profile record;
  v_existing record;
  v_result public.user_devices;
begin
  v_uid := (select auth.uid());
  if v_uid is null then
    raise exception 'Authentication required.' using errcode = '42501';
  end if;

  if p_device_installation_id is null or length(trim(p_device_installation_id)) < 8 then
    raise exception 'device_installation_id must be at least 8 characters.' using errcode = '22023';
  end if;

  select p.id, p.email, p.is_anonymous
  into v_profile
  from public.profiles p
  where p.id = v_uid;

  if not found then
    raise exception 'User profile not found.' using errcode = '23503';
  end if;

  select d.id, d.user_id
  into v_existing
  from public.user_devices d
  where d.device_installation_id = trim(p_device_installation_id)
  for update;

  if found and v_existing.user_id is not null and v_existing.user_id <> v_uid and v_profile.is_anonymous then
    raise exception 'This device is already associated with a signed-in account. Please sign in with Gmail.'
      using errcode = '42501';
  end if;

  perform set_config('app.internal_write', 'true', true);

  insert into public.user_devices (
    device_installation_id,
    user_id,
    user_email,
    platform,
    os_name,
    os_version,
    device_brand,
    device_manufacturer,
    device_model,
    device_name,
    is_physical_device,
    app_version,
    app_build_number,
    locale,
    timezone,
    screen_width_px,
    screen_height_px,
    pixel_ratio,
    network_type,
    user_agent,
    extra_metadata,
    last_seen_at
  )
  values (
    trim(p_device_installation_id),
    v_uid,
    case when not v_profile.is_anonymous then v_profile.email else null end,
    coalesce(nullif(lower(trim(p_platform)), ''), 'unknown'),
    p_os_name,
    p_os_version,
    p_device_brand,
    p_device_manufacturer,
    p_device_model,
    p_device_name,
    coalesce(p_is_physical_device, true),
    p_app_version,
    p_app_build_number,
    p_locale,
    p_timezone,
    p_screen_width_px,
    p_screen_height_px,
    p_pixel_ratio,
    p_network_type,
    p_user_agent,
    coalesce(p_extra_metadata, '{}'::jsonb),
    now()
  )
  on conflict (device_installation_id) do update
  set
    user_id = v_uid,
    user_email = case when not v_profile.is_anonymous then v_profile.email else public.user_devices.user_email end,
    platform = coalesce(excluded.platform, public.user_devices.platform),
    os_name = coalesce(excluded.os_name, public.user_devices.os_name),
    os_version = coalesce(excluded.os_version, public.user_devices.os_version),
    device_brand = coalesce(excluded.device_brand, public.user_devices.device_brand),
    device_manufacturer = coalesce(excluded.device_manufacturer, public.user_devices.device_manufacturer),
    device_model = coalesce(excluded.device_model, public.user_devices.device_model),
    device_name = coalesce(excluded.device_name, public.user_devices.device_name),
    is_physical_device = coalesce(excluded.is_physical_device, public.user_devices.is_physical_device),
    app_version = coalesce(excluded.app_version, public.user_devices.app_version),
    app_build_number = coalesce(excluded.app_build_number, public.user_devices.app_build_number),
    locale = coalesce(excluded.locale, public.user_devices.locale),
    timezone = coalesce(excluded.timezone, public.user_devices.timezone),
    screen_width_px = coalesce(excluded.screen_width_px, public.user_devices.screen_width_px),
    screen_height_px = coalesce(excluded.screen_height_px, public.user_devices.screen_height_px),
    pixel_ratio = coalesce(excluded.pixel_ratio, public.user_devices.pixel_ratio),
    network_type = coalesce(excluded.network_type, public.user_devices.network_type),
    user_agent = coalesce(excluded.user_agent, public.user_devices.user_agent),
    extra_metadata = public.user_devices.extra_metadata || coalesce(excluded.extra_metadata, '{}'::jsonb),
    last_seen_at = now()
  returning * into v_result;

  perform set_config('app.internal_write', 'false', true);
  return v_result;
end;
$$;

create or replace function public.get_device_quota_status(
  p_device_installation_id text
)
returns table (
  device_id bigint,
  guest_runs_used integer,
  free_run_limit integer,
  remaining_free_runs integer,
  requires_gmail_login boolean,
  is_gmail_authenticated boolean,
  linked_email text
)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid;
  v_profile record;
  v_device record;
  v_is_gmail boolean;
begin
  v_uid := (select auth.uid());
  if v_uid is null then
    raise exception 'Authentication required.' using errcode = '42501';
  end if;

  select p.email, p.is_anonymous
  into v_profile
  from public.profiles p
  where p.id = v_uid;

  v_is_gmail := found and (not v_profile.is_anonymous) and v_profile.email is not null;

  select d.id, d.user_id, d.guest_runs_used, d.free_run_limit
  into v_device
  from public.user_devices d
  where d.device_installation_id = trim(p_device_installation_id);

  if not found then
    return query
    select
      null::bigint,
      0,
      5,
      5,
      false,
      v_is_gmail,
      case when v_is_gmail then v_profile.email else null end;
    return;
  end if;

  if v_device.user_id is not null and v_device.user_id <> v_uid and not v_is_gmail then
    raise exception 'Device belongs to another account. Please sign in with Gmail.'
      using errcode = '42501';
  end if;

  return query
  select
    v_device.id,
    v_device.guest_runs_used,
    v_device.free_run_limit,
    greatest(v_device.free_run_limit - v_device.guest_runs_used, 0),
    (not v_is_gmail) and (v_device.guest_runs_used >= v_device.free_run_limit),
    v_is_gmail,
    case when v_is_gmail then v_profile.email else null end;
end;
$$;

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
  set user_id = dr.user_id
  from public.decision_requests dr
  where dqo.request_id = dr.id
    and dr.device_id = v_device.id
    and dqo.user_id <> dr.user_id;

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

    update public.decision_template_questions dtq
    set user_id = dt.user_id
    from public.decision_templates dt
    where dtq.template_id = dt.id
      and dtq.user_id <> dt.user_id;
  end if;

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

revoke execute on function public.upsert_user_device(
  text, text, text, text, text, text, text, text, boolean,
  text, text, text, text, integer, integer, numeric, text, text, jsonb
) from public, anon;
grant execute on function public.upsert_user_device(
  text, text, text, text, text, text, text, text, boolean,
  text, text, text, text, integer, integer, numeric, text, text, jsonb
) to authenticated;

revoke execute on function public.get_device_quota_status(text) from public, anon;
grant execute on function public.get_device_quota_status(text) to authenticated;

revoke execute on function public.claim_device_history(text) from public, anon;
grant execute on function public.claim_device_history(text) to authenticated;

-- -----------------------------------------------------------------------------
-- 9. Row-Level Security (RLS) & Explicit Role Grants
-- -----------------------------------------------------------------------------
alter table public.profiles enable row level security;
alter table public.user_devices enable row level security;
alter table public.market_templates enable row level security;
alter table public.decision_templates enable row level security;
alter table public.decision_template_questions enable row level security;
alter table public.decision_requests enable row level security;
alter table public.decision_question_outcomes enable row level security;

revoke all on public.profiles from public, anon;
revoke all on public.user_devices from public, anon;
revoke all on public.decision_templates from public, anon;
revoke all on public.decision_template_questions from public, anon;
revoke all on public.decision_requests from public, anon;
revoke all on public.decision_question_outcomes from public, anon;
revoke all on public.market_templates from public;

grant select, update on public.profiles to authenticated;
grant select, insert, update on public.user_devices to authenticated;
grant select, insert, update, delete on public.decision_templates to authenticated;
grant select, insert, update, delete on public.decision_template_questions to authenticated;
grant select, insert, update, delete on public.decision_requests to authenticated;
grant select, insert, update, delete on public.decision_question_outcomes to authenticated;
grant select on public.market_templates to anon, authenticated;

create policy "profiles_select_own"
  on public.profiles for select
  to authenticated
  using ((select auth.uid()) = id);

create policy "profiles_update_own"
  on public.profiles for update
  to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

create policy "user_devices_select_own"
  on public.user_devices for select
  to authenticated
  using ((select auth.uid()) = user_id);

create policy "user_devices_insert_own"
  on public.user_devices for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

create policy "user_devices_update_own"
  on public.user_devices for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "market_templates_select_published"
  on public.market_templates for select
  to anon, authenticated
  using (is_published = true);

create policy "decision_templates_select_own"
  on public.decision_templates for select
  to authenticated
  using ((select auth.uid()) = user_id);

create policy "decision_templates_insert_own"
  on public.decision_templates for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

create policy "decision_templates_update_own"
  on public.decision_templates for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "decision_templates_delete_own"
  on public.decision_templates for delete
  to authenticated
  using ((select auth.uid()) = user_id);

create policy "decision_template_questions_select_own"
  on public.decision_template_questions for select
  to authenticated
  using ((select auth.uid()) = user_id);

create policy "decision_template_questions_insert_own"
  on public.decision_template_questions for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

create policy "decision_template_questions_update_own"
  on public.decision_template_questions for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "decision_template_questions_delete_own"
  on public.decision_template_questions for delete
  to authenticated
  using ((select auth.uid()) = user_id);

create policy "decision_requests_select_own"
  on public.decision_requests for select
  to authenticated
  using ((select auth.uid()) = user_id);

create policy "decision_requests_insert_own"
  on public.decision_requests for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

create policy "decision_requests_update_own"
  on public.decision_requests for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "decision_requests_delete_own"
  on public.decision_requests for delete
  to authenticated
  using ((select auth.uid()) = user_id);

create policy "decision_question_outcomes_select_own"
  on public.decision_question_outcomes for select
  to authenticated
  using ((select auth.uid()) = user_id);

create policy "decision_question_outcomes_insert_own"
  on public.decision_question_outcomes for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

create policy "decision_question_outcomes_update_own"
  on public.decision_question_outcomes for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "decision_question_outcomes_delete_own"
  on public.decision_question_outcomes for delete
  to authenticated
  using ((select auth.uid()) = user_id);

-- -----------------------------------------------------------------------------
-- 10. Supabase Storage Bucket (`decision-media`) & Storage RLS Policies
-- -----------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'decision-media',
  'decision-media',
  false,
  10485760,
  array['image/jpeg', 'image/png', 'image/webp', 'image/heic']
)
on conflict (id) do update
set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

create policy "decision_media_select_own"
  on storage.objects for select
  to authenticated
  using (
    bucket_id = 'decision-media'
    and (
      (storage.foldername(name))[1] = (select auth.uid()::text)
      or exists (
        select 1
        from public.decision_requests dr
        where dr.user_id = (select auth.uid())
          and dr.has_image = true
          and dr.image_bucket = 'decision-media'
          and dr.image_storage_path = name
      )
    )
  );

create policy "decision_media_insert_own"
  on storage.objects for insert
  to authenticated
  with check (
    bucket_id = 'decision-media'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  );

create policy "decision_media_update_own"
  on storage.objects for update
  to authenticated
  using (
    bucket_id = 'decision-media'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  )
  with check (
    bucket_id = 'decision-media'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  );

create policy "decision_media_delete_own"
  on storage.objects for delete
  to authenticated
  using (
    bucket_id = 'decision-media'
    and (
      (storage.foldername(name))[1] = (select auth.uid()::text)
      or exists (
        select 1
        from public.decision_requests dr
        where dr.user_id = (select auth.uid())
          and dr.has_image = true
          and dr.image_bucket = 'decision-media'
          and dr.image_storage_path = name
      )
    )
  );
