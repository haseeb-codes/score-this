-- =============================================================================
-- Remote App Version & Force-Update Configuration (Play Store + Website APK)
-- =============================================================================

create table if not exists public.app_release_config (
  platform text primary key
    check (platform in ('android', 'ios', 'web')),
  min_supported_version text not null default '0.1.0'
    check (min_supported_version ~ '^[0-9]+\.[0-9]+\.[0-9]+$'),
  min_supported_build integer not null default 1
    check (min_supported_build >= 1),
  latest_version text not null default '0.2.0'
    check (latest_version ~ '^[0-9]+\.[0-9]+\.[0-9]+$'),
  latest_build integer not null default 2
    check (latest_build >= 1),
  force_update boolean not null default false,
  update_title text not null default 'Update Required',
  update_message text not null default 'A new version of score-it is available with new features and improvements. Please update to continue.',
  release_notes text,
  play_store_url text,
  website_download_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger app_release_config_set_updated_at
  before update on public.app_release_config
  for each row execute function private.set_updated_at();

alter table public.app_release_config enable row level security;

revoke all on public.app_release_config from public, anon, authenticated;
grant select on public.app_release_config to anon, authenticated;
grant select, insert, update, delete on public.app_release_config to service_role;

create policy "app_release_config_select_all"
  on public.app_release_config for select
  to anon, authenticated
  using (true);

-- Seed initial rows matching current app version (0.2.0+2)
insert into public.app_release_config (
  platform,
  min_supported_version,
  min_supported_build,
  latest_version,
  latest_build,
  force_update,
  update_title,
  update_message,
  play_store_url,
  website_download_url
)
values
  (
    'android',
    '0.2.0',
    2,
    '0.2.0',
    2,
    false,
    'Update Required',
    'A new version of score-it is available with new features and improvements. Please update to continue.',
    'https://play.google.com/store/apps/details?id=com.scorethis.app',
    null
  ),
  (
    'ios',
    '0.2.0',
    2,
    '0.2.0',
    2,
    false,
    'Update Required',
    'A new version of score-it is available with new features and improvements. Please update to continue.',
    null,
    null
  ),
  (
    'web',
    '0.2.0',
    2,
    '0.2.0',
    2,
    false,
    'New Version Available',
    'A newer version of score-it is live. Please refresh to load the latest features.',
    null,
    null
  )
on conflict (platform) do nothing;
