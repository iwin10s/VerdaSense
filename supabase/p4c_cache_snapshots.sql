-- P4-C: persistent retrieval and recommendation caches for saved T.I.M.E. assessments.
-- Project: gonaefdpgjpahfarecbf (the mobile app). NOT the clinical-KB portal database.
--
-- Run by hand in the Supabase SQL editor, like the other files here:
-- part 0 first (read only), check the results, then part A (one transaction:
-- any failure rolls everything back), then part B (read only).
--
-- Additive only: creates two new tables, two trigger functions, their
-- policies and indexes. No existing table, row, policy or storage object is
-- changed. Rollback: part C.
--
-- Design
-- * One row per cached result of ONE saved check's assessment
--   (time_assessments.id), never per long-term wound profile.
-- * retrieval_snapshots: one canonical RET-C1 result per
--   (assessment_id, assessment_hash, kb_revision, retrieval_config_id).
--   Stores parent IDs, citation metadata, context token count and SHA-256
--   only. No KB passage text, no source documents.
-- * recommendation_snapshots: every generation attempt (initial or an
--   explicit regenerate) is one row; only status = 'ready' rows are reusable
--   validated results. The structured output is stored, never the provider
--   request body, KB text or keys. At most one 'pending' attempt per
--   assessment (partial unique index) so concurrent requests cannot start a
--   second paid call.
-- * Trusted writes: only the backend writes, with the server-side Supabase
--   secret key (service_role) held as a Hugging Face Space secret. App users
--   (authenticated) may only SELECT their own rows; they have no
--   insert/update/delete privilege, so they cannot forge or overwrite a
--   cached result. anon gets nothing.
-- * Ownership guard triggers (plain SECURITY INVOKER, not callable directly):
--   a row's user_id must equal the owning assessment's user_id, a
--   recommendation must point at a retrieval snapshot of the same assessment
--   version, and identity columns cannot change after insert. These hold
--   even for the backend's key.
-- * Leases: lease_token + lease_expires_at mark an in-progress claim; the
--   backend takes over an expired claim with a conditional update on the old
--   lease_token, so only one taker wins.
-- * Deleting an assessment (or the user) cascades to its cache rows.

------------------------------------------------------------------------------
-- PART 0 · Preflight (read only). Expect:
--   0a  one row: id | uuid | true
--   0b  no rows (the tables don't exist yet)
--   0c  time_assessments RLS on (true)
------------------------------------------------------------------------------

select a.attname as column_name, format_type(a.atttypid, a.atttypmod) as data_type,
       exists (select 1 from pg_index i where i.indrelid = a.attrelid and i.indisprimary
               and a.attnum = any (i.indkey)) as is_primary_key
from pg_attribute a
where a.attrelid = 'public.time_assessments'::regclass and a.attname = 'id' and not a.attisdropped;

select table_name from information_schema.tables
where table_schema = 'public' and table_name in ('retrieval_snapshots', 'recommendation_snapshots');

select relname, relrowsecurity from pg_class where oid = 'public.time_assessments'::regclass;

-- 0d. The guard triggers run as the writer (security invoker), so the backend role must be able to read
--     time_assessments. Expect: true. (Supabase grants this to service_role by default.)
select has_table_privilege('service_role', 'public.time_assessments', 'select') as service_role_can_read_assessments;

------------------------------------------------------------------------------
-- PART A · Create the tables, guards and policies (one transaction)
------------------------------------------------------------------------------

begin;

create table public.retrieval_snapshots (
  id                   uuid primary key default gen_random_uuid(),
  assessment_id        uuid not null references public.time_assessments (id) on delete cascade,
  user_id              uuid not null references auth.users (id) on delete cascade,
  assessment_hash      text not null check (assessment_hash ~ '^[0-9a-f]{64}$'),
  fingerprint_version  text not null check (char_length(fingerprint_version) <= 64),
  kb_release_id        text not null check (char_length(kb_release_id) <= 200),
  kb_revision          text not null check (char_length(kb_revision) <= 200),
  retrieval_config_id  text not null check (char_length(retrieval_config_id) <= 200),
  status               text not null check (status in ('pending', 'ready', 'failed', 'invalid')),
  selected_parent_ids  jsonb check (selected_parent_ids is null or jsonb_typeof(selected_parent_ids) = 'array'),
  delivered_parent_ids jsonb check (delivered_parent_ids is null or jsonb_typeof(delivered_parent_ids) = 'array'),
  evidence             jsonb check (evidence is null or jsonb_typeof(evidence) = 'array'),
  provenance           jsonb check (provenance is null or jsonb_typeof(provenance) = 'object'),
  context_tokens       integer check (context_tokens is null or context_tokens >= 0),
  context_sha256       text check (context_sha256 is null or context_sha256 ~ '^[0-9a-f]{64}$'),
  error_code           text check (char_length(error_code) <= 200),
  lease_token          uuid,
  lease_expires_at     timestamptz,
  created_at           timestamptz not null default now(),
  completed_at         timestamptz,
  constraint retrieval_snapshots_key unique (assessment_id, assessment_hash, kb_revision, retrieval_config_id),
  constraint retrieval_snapshots_ready_complete check (
    status <> 'ready' or (selected_parent_ids is not null and delivered_parent_ids is not null
                          and evidence is not null and provenance is not null and context_tokens is not null
                          and context_sha256 is not null and completed_at is not null)),
  constraint retrieval_snapshots_size check (
    octet_length(coalesce(evidence::text, '')) + octet_length(coalesce(provenance::text, '')) <= 65536)
);

create table public.recommendation_snapshots (
  id                    uuid primary key default gen_random_uuid(),
  assessment_id         uuid not null references public.time_assessments (id) on delete cascade,
  retrieval_snapshot_id uuid not null references public.retrieval_snapshots (id) on delete cascade,
  user_id               uuid not null references auth.users (id) on delete cascade,
  assessment_hash       text not null check (assessment_hash ~ '^[0-9a-f]{64}$'),
  trigger_kind          text not null check (trigger_kind in ('initial', 'regenerate')),
  status                text not null check (status in ('pending', 'ready', 'safety_blocked', 'failed',
                                                          'interrupted', 'stale', 'review_needed')),
  recommendation        jsonb check (recommendation is null or jsonb_typeof(recommendation) = 'object'),
  content_sha256        text check (content_sha256 is null or content_sha256 ~ '^[0-9a-f]{64}$'),
  model                 text check (char_length(model) <= 200),
  prompt_version        text check (char_length(prompt_version) <= 200),
  rules_version         text check (char_length(rules_version) <= 200),
  validator_version     text check (char_length(validator_version) <= 200),
  validation_problems   jsonb not null default '[]'::jsonb check (jsonb_typeof(validation_problems) = 'array'),
  input_tokens          integer check (input_tokens is null or input_tokens >= 0),
  output_tokens         integer check (output_tokens is null or output_tokens >= 0),
  generation_ms         double precision,
  finish_reason         text check (char_length(finish_reason) <= 64),
  error_code            text check (char_length(error_code) <= 200),
  lease_token           uuid,
  lease_expires_at      timestamptz,
  created_at            timestamptz not null default now(),
  completed_at          timestamptz,
  constraint recommendation_snapshots_ready_complete check (
    status <> 'ready' or (recommendation is not null and content_sha256 is not null and model is not null
                          and prompt_version is not null and rules_version is not null
                          and validator_version is not null and completed_at is not null)),
  constraint recommendation_snapshots_size check (octet_length(coalesce(recommendation::text, '')) <= 65536)
);

comment on table public.retrieval_snapshots is
  'P4-C: cached frozen RET-C1 result (IDs, citation metadata, context hash; no KB text) for one saved assessment version. Backend-written only.';
comment on table public.recommendation_snapshots is
  'P4-C: generation attempts for one saved assessment version; status ready = output that passed the backend validator (not clinical validation). Backend-written only.';

-- At most one in-progress generation per assessment: a second concurrent claim fails with 23505.
create unique index recommendation_snapshots_one_pending
  on public.recommendation_snapshots (assessment_id) where status = 'pending';
create index recommendation_snapshots_latest on public.recommendation_snapshots (assessment_id, created_at desc);
create index recommendation_snapshots_user_created on public.recommendation_snapshots (user_id, created_at);
create index recommendation_snapshots_retrieval on public.recommendation_snapshots (retrieval_snapshot_id);
create index retrieval_snapshots_user on public.retrieval_snapshots (user_id);

-- Ownership and immutability guards (fire for every writer, including the backend key).
create function public.retrieval_snapshots_guard() returns trigger
language plpgsql security invoker set search_path = '' as $$
begin
  if tg_op = 'UPDATE' and (new.id, new.assessment_id, new.user_id, new.assessment_hash, new.kb_revision,
                           new.retrieval_config_id, new.created_at)
        is distinct from (old.id, old.assessment_id, old.user_id, old.assessment_hash, old.kb_revision,
                          old.retrieval_config_id, old.created_at) then
    raise exception 'retrieval_snapshots: identity columns cannot change' using errcode = '23514';
  end if;
  if not exists (select 1 from public.time_assessments a
                 where a.id = new.assessment_id and a.user_id = new.user_id) then
    raise exception 'retrieval_snapshots: user_id must own the assessment' using errcode = '23514';
  end if;
  return new;
end $$;

create function public.recommendation_snapshots_guard() returns trigger
language plpgsql security invoker set search_path = '' as $$
begin
  if tg_op = 'UPDATE' and (new.id, new.assessment_id, new.retrieval_snapshot_id, new.user_id, new.assessment_hash,
                           new.trigger_kind, new.created_at)
        is distinct from (old.id, old.assessment_id, old.retrieval_snapshot_id, old.user_id, old.assessment_hash,
                          old.trigger_kind, old.created_at) then
    raise exception 'recommendation_snapshots: identity columns cannot change' using errcode = '23514';
  end if;
  if not exists (select 1 from public.retrieval_snapshots r
                 where r.id = new.retrieval_snapshot_id and r.assessment_id = new.assessment_id
                   and r.user_id = new.user_id and r.assessment_hash = new.assessment_hash) then
    raise exception 'recommendation_snapshots: must reference a retrieval snapshot of the same assessment version'
      using errcode = '23514';
  end if;
  return new;
end $$;

revoke all on function public.retrieval_snapshots_guard() from public, anon, authenticated;
revoke all on function public.recommendation_snapshots_guard() from public, anon, authenticated;

create trigger retrieval_snapshots_guard before insert or update on public.retrieval_snapshots
  for each row execute function public.retrieval_snapshots_guard();
create trigger recommendation_snapshots_guard before insert or update on public.recommendation_snapshots
  for each row execute function public.recommendation_snapshots_guard();

alter table public.retrieval_snapshots enable row level security;
alter table public.recommendation_snapshots enable row level security;

create policy "retrieval_snapshots: read own" on public.retrieval_snapshots
  for select to authenticated using (user_id = (select auth.uid()));
create policy "recommendation_snapshots: read own" on public.recommendation_snapshots
  for select to authenticated using (user_id = (select auth.uid()));

-- Privileges: app users read their own rows only (RLS); only the backend's
-- service_role key writes; nobody deletes (an assessment delete cascades).
revoke all on public.retrieval_snapshots, public.recommendation_snapshots from anon, authenticated, service_role;
grant select on public.retrieval_snapshots, public.recommendation_snapshots to authenticated;
grant select, insert, update on public.retrieval_snapshots, public.recommendation_snapshots to service_role;

commit;

------------------------------------------------------------------------------
-- PART B · Check (read only). Expect: both tables with RLS on; one "read own"
-- policy each; authenticated = SELECT only; service_role = INSERT/SELECT/UPDATE;
-- no anon grants; 2 guard triggers; 0 rows.
------------------------------------------------------------------------------

select relname, relrowsecurity from pg_class
where oid in ('public.retrieval_snapshots'::regclass, 'public.recommendation_snapshots'::regclass) order by relname;
select tablename, policyname, cmd, roles from pg_policies
where tablename in ('retrieval_snapshots', 'recommendation_snapshots') order by tablename, policyname;
select table_name, grantee, privilege_type from information_schema.role_table_grants
where table_name in ('retrieval_snapshots', 'recommendation_snapshots')
  and grantee in ('anon', 'authenticated', 'service_role') order by table_name, grantee, privilege_type;
select event_object_table, trigger_name from information_schema.triggers
where event_object_table in ('retrieval_snapshots', 'recommendation_snapshots') group by 1, 2 order by 1;
select (select count(*) from public.retrieval_snapshots) as retrieval_rows,
       (select count(*) from public.recommendation_snapshots) as recommendation_rows;

------------------------------------------------------------------------------
-- PART C · ROLLBACK (commented out). Removes only what part A created; the
-- cached rows are deleted with the tables. No existing table is touched.
------------------------------------------------------------------------------

-- begin;
-- drop table if exists public.recommendation_snapshots;
-- drop table if exists public.retrieval_snapshots;
-- drop function if exists public.recommendation_snapshots_guard();
-- drop function if exists public.retrieval_snapshots_guard();
-- commit;
