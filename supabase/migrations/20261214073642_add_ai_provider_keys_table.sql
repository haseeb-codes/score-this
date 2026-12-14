-- =============================================================================
-- Server-only AI provider API key pool (read exclusively by Edge Functions
-- via service_role; never readable by anon or authenticated clients).
-- =============================================================================

create table if not exists public.ai_provider_keys (
  id bigint generated always as identity primary key,
  provider text not null default 'gemini'
    check (provider in ('gemini', 'openai', 'anthropic')),
  label text not null check (length(trim(label)) > 0),
  api_key text not null check (length(trim(api_key)) > 0),
  is_active boolean not null default true,
  priority integer not null default 100,
  usage_count bigint not null default 0 check (usage_count >= 0),
  error_count integer not null default 0 check (error_count >= 0),
  last_used_at timestamptz,
  last_error_at timestamptz,
  last_error_status integer,
  last_error_message text,
  disabled_at timestamptz,
  disabled_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists ai_provider_keys_active_lookup_idx
  on public.ai_provider_keys (provider, priority asc, id asc)
  where is_active = true;

create trigger ai_provider_keys_set_updated_at
  before update on public.ai_provider_keys
  for each row execute function private.set_updated_at();

create or replace function private.sync_ai_provider_key_status()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if not new.is_active then
    if new.disabled_at is null then
      new.disabled_at := now();
    end if;
  else
    new.disabled_at := null;
    new.disabled_reason := null;
  end if;
  return new;
end;
$$;

drop trigger if exists ai_provider_keys_sync_status on public.ai_provider_keys;
create trigger ai_provider_keys_sync_status
  before insert or update of is_active, disabled_at, disabled_reason on public.ai_provider_keys
  for each row execute function private.sync_ai_provider_key_status();

-- Strict lockdown: RLS enabled with ZERO policies for anon/authenticated,
-- and all privileges revoked from public/anon/authenticated.
alter table public.ai_provider_keys enable row level security;
revoke all on public.ai_provider_keys from public, anon, authenticated;
grant select, insert, update, delete on public.ai_provider_keys to service_role;

-- Atomic service_role-only helpers for Edge Function telemetry & failover
create or replace function public.record_ai_provider_key_usage(
  p_key_id bigint
)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
begin
  update public.ai_provider_keys
  set
    usage_count = usage_count + 1,
    last_used_at = now()
  where id = p_key_id;
end;
$$;

create or replace function public.record_ai_provider_key_error(
  p_key_id bigint,
  p_status integer,
  p_message text default null,
  p_disable boolean default false
)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
begin
  update public.ai_provider_keys
  set
    error_count = error_count + 1,
    last_error_at = now(),
    last_error_status = p_status,
    last_error_message = left(coalesce(p_message, ''), 500),
    is_active = case when p_disable then false else is_active end,
    disabled_at = case when p_disable then now() else disabled_at end,
    disabled_reason = case
      when p_disable then left(coalesce(p_message, 'Disabled after upstream HTTP ' || coalesce(p_status::text, 'error')), 250)
      else disabled_reason
    end
  where id = p_key_id;
end;
$$;

revoke execute on function public.record_ai_provider_key_usage(bigint) from public, anon, authenticated;
grant execute on function public.record_ai_provider_key_usage(bigint) to service_role;

revoke execute on function public.record_ai_provider_key_error(bigint, integer, text, boolean) from public, anon, authenticated;
grant execute on function public.record_ai_provider_key_error(bigint, integer, text, boolean) to service_role;
