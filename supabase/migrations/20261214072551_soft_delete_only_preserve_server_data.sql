-- =============================================================================
-- Soft-delete only: never physically delete user data or Storage images
-- =============================================================================

-- 1. Add soft-delete columns to all user-owned content tables
alter table public.decision_templates
  add column if not exists is_deleted boolean not null default false,
  add column if not exists deleted_at timestamptz;

alter table public.decision_template_questions
  add column if not exists is_deleted boolean not null default false,
  add column if not exists deleted_at timestamptz;

alter table public.decision_requests
  add column if not exists is_deleted boolean not null default false,
  add column if not exists deleted_at timestamptz;

alter table public.decision_question_outcomes
  add column if not exists is_deleted boolean not null default false,
  add column if not exists deleted_at timestamptz;

-- Allow reordering/soft-deleting template questions without unique position clashes
alter table public.decision_template_questions
  drop constraint if exists decision_template_questions_template_position_unique;

create index if not exists decision_template_questions_template_active_pos_idx
  on public.decision_template_questions (template_id, position)
  where is_deleted = false;

-- 2. Partial indexes for fast active vs deleted lookups
create index if not exists decision_templates_user_active_idx
  on public.decision_templates (user_id, updated_at desc)
  where is_deleted = false and is_archived = false;

create index if not exists decision_requests_user_active_idx
  on public.decision_requests (user_id, requested_at desc)
  where is_deleted = false;

create index if not exists decision_requests_user_email_active_idx
  on public.decision_requests (user_email, requested_at desc)
  where user_email is not null and is_deleted = false;

-- 3. Auto-maintain deleted_at whenever is_deleted toggles
create or replace function private.normalize_soft_delete_columns()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.is_deleted then
    if new.deleted_at is null then
      new.deleted_at := now();
    end if;
  else
    new.deleted_at := null;
  end if;
  return new;
end;
$$;

drop trigger if exists decision_templates_normalize_soft_delete on public.decision_templates;
create trigger decision_templates_normalize_soft_delete
  before insert or update of is_deleted, deleted_at on public.decision_templates
  for each row execute function private.normalize_soft_delete_columns();

drop trigger if exists decision_template_questions_normalize_soft_delete on public.decision_template_questions;
create trigger decision_template_questions_normalize_soft_delete
  before insert or update of is_deleted, deleted_at on public.decision_template_questions
  for each row execute function private.normalize_soft_delete_columns();

drop trigger if exists decision_requests_normalize_soft_delete on public.decision_requests;
create trigger decision_requests_normalize_soft_delete
  before insert or update of is_deleted, deleted_at on public.decision_requests
  for each row execute function private.normalize_soft_delete_columns();

drop trigger if exists decision_question_outcomes_normalize_soft_delete on public.decision_question_outcomes;
create trigger decision_question_outcomes_normalize_soft_delete
  before insert or update of is_deleted, deleted_at on public.decision_question_outcomes
  for each row execute function private.normalize_soft_delete_columns();

-- 4. Cascade soft-delete/restore from parent templates & requests to child rows
create or replace function private.cascade_template_soft_delete()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.is_deleted is distinct from old.is_deleted then
    perform set_config('app.internal_write', 'true', true);
    update public.decision_template_questions
    set
      is_deleted = new.is_deleted,
      deleted_at = case when new.is_deleted then coalesce(new.deleted_at, now()) else null end
    where template_id = new.id
      and is_deleted is distinct from new.is_deleted;
    perform set_config('app.internal_write', 'false', true);
  end if;
  return null;
end;
$$;

drop trigger if exists decision_templates_cascade_soft_delete on public.decision_templates;
create trigger decision_templates_cascade_soft_delete
  after update of is_deleted on public.decision_templates
  for each row execute function private.cascade_template_soft_delete();

create or replace function private.cascade_request_soft_delete()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.is_deleted is distinct from old.is_deleted then
    perform set_config('app.internal_write', 'true', true);
    update public.decision_question_outcomes
    set
      is_deleted = new.is_deleted,
      deleted_at = case when new.is_deleted then coalesce(new.deleted_at, now()) else null end
    where request_id = new.id
      and is_deleted is distinct from new.is_deleted;
    perform set_config('app.internal_write', 'false', true);
  end if;
  return null;
end;
$$;

drop trigger if exists decision_requests_cascade_soft_delete on public.decision_requests;
create trigger decision_requests_cascade_soft_delete
  after update of is_deleted on public.decision_requests
  for each row execute function private.cascade_request_soft_delete();

-- 5. Enforce server-side preservation: revoke client DELETE on tables & Storage
drop policy if exists "decision_templates_delete_own" on public.decision_templates;
drop policy if exists "decision_template_questions_delete_own" on public.decision_template_questions;
drop policy if exists "decision_requests_delete_own" on public.decision_requests;
drop policy if exists "decision_question_outcomes_delete_own" on public.decision_question_outcomes;

revoke delete on public.decision_templates from authenticated;
revoke delete on public.decision_template_questions from authenticated;
revoke delete on public.decision_requests from authenticated;
revoke delete on public.decision_question_outcomes from authenticated;

drop policy if exists "decision_media_delete_own" on storage.objects;

-- 6. Update security-invoker summary view to expose active & soft-deleted counts
drop view if exists public.user_gmail_activity;
create view public.user_gmail_activity
  with (security_invoker = true) as
select
  p.email as user_email,
  p.id as user_id,
  p.display_name,
  p.total_decision_runs,
  p.last_seen_at,
  (select count(*) from public.user_devices d where d.user_id = p.id) as device_count,
  (select count(*) from public.decision_templates t where t.user_id = p.id and not t.is_deleted) as active_template_count,
  (select count(*) from public.decision_templates t where t.user_id = p.id and t.is_deleted) as deleted_template_count,
  (select count(*) from public.decision_requests r where r.user_id = p.id and not r.is_deleted) as active_request_count,
  (select count(*) from public.decision_requests r where r.user_id = p.id and r.is_deleted) as deleted_request_count,
  (select count(*) from public.decision_requests r where r.user_id = p.id and r.has_image) as total_image_request_count,
  (select count(*) from public.decision_question_outcomes o where o.user_id = p.id and not o.is_deleted) as active_question_outcome_count,
  (select count(*) from public.decision_question_outcomes o where o.user_id = p.id and o.is_deleted) as deleted_question_outcome_count
from public.profiles p
where not p.is_anonymous
  and p.email is not null;

revoke all on public.user_gmail_activity from public, anon;
grant select on public.user_gmail_activity to authenticated;
