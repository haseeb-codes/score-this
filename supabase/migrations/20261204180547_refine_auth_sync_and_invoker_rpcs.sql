-- Make auth user sync resilient if an auth.users row is created before email is set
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

    update public.decision_requests
    set user_email = v_email
    where user_id = new.id
      and user_email is distinct from v_email;
  end if;

  perform set_config('app.internal_write', 'false', true);
  return new;
end;
$$;

-- Switch upsert_user_device to SECURITY INVOKER (uses RLS + column protection trigger)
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
security invoker
set search_path = ''
as $$
declare
  v_uid uuid;
  v_result public.user_devices;
begin
  v_uid := (select auth.uid());
  if v_uid is null then
    raise exception 'Authentication required.' using errcode = '42501';
  end if;

  if p_device_installation_id is null or length(trim(p_device_installation_id)) < 8 then
    raise exception 'device_installation_id must be at least 8 characters.' using errcode = '22023';
  end if;

  insert into public.user_devices (
    device_installation_id,
    user_id,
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
  where public.user_devices.user_id = v_uid
  returning * into v_result;

  if not found then
    raise exception 'Device is linked to another session. Sign in with Gmail and call claim_device_history first.'
      using errcode = '42501';
  end if;

  return v_result;
end;
$$;

-- Switch get_device_quota_status to SECURITY INVOKER (uses RLS on profiles + user_devices)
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
security invoker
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

  select d.id, d.guest_runs_used, d.free_run_limit
  into v_device
  from public.user_devices d
  where d.device_installation_id = trim(p_device_installation_id)
    and d.user_id = v_uid;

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
