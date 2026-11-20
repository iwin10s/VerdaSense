-- P2-C: persist the user-confirmed seven-field T.I.M.E. assessment of a
-- APPLIED to gonaefdpgjpahfarecbf on 18 Nov 2026 by the researcher (parts 0, A, B), in
-- this exact form: the reviewed version, which adds the seven per-field
-- `source` checks to time_assessments_provenance_shape (a key without a
-- `source` passed the jsonpath test alone). Do not run part A again.
-- wound check. Project: gonaefdpgjpahfarecbf (the mobile app). NOT the
-- clinical-KB portal database.
--
-- Run by hand in the Supabase SQL editor, like the other files here:
-- part 0 first (read only), check the results, then part A (one
-- transaction: any failure rolls everything back), then part B (read only).
--
-- Additive only: creates one new table with its policies. No existing table,
-- row, policy or storage object is changed. Rollback: part C.
--
-- Design
-- * One assessment per check: wound_id is UNIQUE and references wounds.id
--   (the wounds primary key, preflight 0b2 of rls_preflight.sql). Its type is
--   read from wounds.id at run time, so the FK matches it exactly.
-- * Ownership: user_id = auth.uid(), and the linked check must belong to the
--   same user (insert policy), so nobody can attach an assessment to another
--   user's check.
-- * Users can read and insert their own rows only. No update or delete
--   policy (a stored assessment is not edited from the app); nothing for anon.
-- * Values: the V6 vocabulary and rules of the app's review (time_assessment.dart):
--   0..100 percentages totalling exactly 100 (tolerance 1e-8, never rescaled),
--   exact labels, notes up to 8000 characters (empty allowed).
-- * field_provenance holds, per field, where the final value came from
--   (model_confirmed / manual_correction / manual_entry) and the model's
--   original value, so a correction stays visible. An unconfirmed model value
--   ('model_prediction') cannot be stored.
-- * cv_summary: non-clinical CV context (contract, model revisions, IME
--   mapping id, mask/cluster scores). No images, no personal data.
-- * Model outputs are suggestions. Nothing in this table is a clinical
--   diagnosis or clinician-approved.

------------------------------------------------------------------------------
-- PART 0 · Preflight (read only). Expect:
--   0a  one row: id | bigint (or integer / uuid) | is primary key = true
--   0b  no rows (the table doesn't exist yet)
--   0c  wounds RLS on or off (either is fine; recorded for the report)
------------------------------------------------------------------------------

-- 0a. wounds.id type and whether it is the primary key.
select a.attname as column_name,
       format_type(a.atttypid, a.atttypmod) as data_type,
       exists (select 1 from pg_index i
               where i.indrelid = a.attrelid and i.indisprimary
                 and a.attnum = any (i.indkey)) as is_primary_key
from pg_attribute a
where a.attrelid = 'public.wounds'::regclass and a.attname = 'id' and not a.attisdropped;

-- 0b. Nothing named time_assessments yet.
select table_schema, table_name from information_schema.tables where table_name = 'time_assessments';

-- 0c. RLS state of wounds (context only; not changed here).
select relname, relrowsecurity from pg_class where oid = 'public.wounds'::regclass;

------------------------------------------------------------------------------
-- PART A · Create the table and its policies (one transaction)
------------------------------------------------------------------------------

begin;

do $$
declare
  id_type text;
begin
  select format_type(a.atttypid, a.atttypmod) into id_type
  from pg_attribute a
  where a.attrelid = 'public.wounds'::regclass and a.attname = 'id' and not a.attisdropped;
  if id_type is null then
    raise exception 'public.wounds.id not found: stop and check the schema.';
  end if;
  if id_type not in ('bigint', 'integer', 'uuid') then
    raise exception 'Unexpected public.wounds.id type %: stop and check the schema.', id_type;
  end if;

  execute format($ddl$
    create table public.time_assessments (
      id                uuid primary key default gen_random_uuid(),
      user_id           uuid not null default auth.uid() references auth.users (id) on delete cascade,
      wound_id          %s not null unique references public.wounds (id) on delete cascade,
      necrotic_pct      double precision not null check (necrotic_pct between 0 and 100),
      slough_pct        double precision not null check (slough_pct between 0 and 100),
      granulation_pct   double precision not null check (granulation_pct between 0 and 100),
      infection         text not null check (infection in ('Not infected', 'Locally infected')),
      moisture          text not null check (moisture in ('Low', 'Moderate', 'High')),
      edge              text not null check (edge in ('Advancing', 'Non-advancing', 'Rolled/undermined')),
      notes             text not null default '' check (char_length(notes) <= 8000),
      field_provenance  jsonb not null,
      cv_request_id     text check (char_length(cv_request_id) <= 128),
      detect_request_id text check (char_length(detect_request_id) <= 128),
      box_origin        text check (box_origin in ('yolo_confirmed', 'user_drawn')),
      cv_summary        jsonb not null default '{}'::jsonb check (jsonb_typeof(cv_summary) = 'object'),
      created_at        timestamptz not null default now(),
      constraint time_assessments_tissue_total_100
        check (abs(necrotic_pct + slough_pct + granulation_pct - 100) <= 1e-8),
      constraint time_assessments_provenance_shape check (
        jsonb_typeof(field_provenance) = 'object'
        and field_provenance ?& array['necrotic_pct', 'slough_pct', 'granulation_pct',
                                      'infection', 'moisture', 'edge', 'notes']
        and not jsonb_path_exists(field_provenance,
              '$.* ? (!(@.source == "model_confirmed" || @.source == "manual_correction" || @.source == "manual_entry"))')
        -- Require an explicit valid source for each of the seven expected fields.
        and coalesce(field_provenance->'necrotic_pct'->>'source', '') in ('model_confirmed', 'manual_correction', 'manual_entry')
        and coalesce(field_provenance->'slough_pct'->>'source', '') in ('model_confirmed', 'manual_correction', 'manual_entry')
        and coalesce(field_provenance->'granulation_pct'->>'source', '') in ('model_confirmed', 'manual_correction', 'manual_entry')
        and coalesce(field_provenance->'infection'->>'source', '') in ('model_confirmed', 'manual_correction', 'manual_entry')
        and coalesce(field_provenance->'moisture'->>'source', '') in ('model_confirmed', 'manual_correction', 'manual_entry')
        and coalesce(field_provenance->'edge'->>'source', '') in ('model_confirmed', 'manual_correction', 'manual_entry')
        and coalesce(field_provenance->'notes'->>'source', '') in ('model_confirmed', 'manual_correction', 'manual_entry')
      )
    )
  $ddl$, id_type);
end
$$;

comment on table public.time_assessments is
  'P2-C: user-confirmed seven-field T.I.M.E. assessment of one wound check. AI values are suggestions the user '
  'confirmed or corrected; not a clinical diagnosis.';

create index time_assessments_user_id_idx on public.time_assessments (user_id);

alter table public.time_assessments enable row level security;

create policy "time_assessments: read own" on public.time_assessments
  for select to authenticated
  using (user_id = (select auth.uid()));

create policy "time_assessments: insert own for own check" on public.time_assessments
  for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and exists (
      select 1 from public.wounds w
      where w.id = time_assessments.wound_id and w.user_id = (select auth.uid())
    )
  );

-- Privileges: authenticated may read and insert (RLS still applies); no
-- update/delete/truncate; anon gets nothing.
revoke all on public.time_assessments from anon, authenticated;
grant select, insert on public.time_assessments to authenticated;

commit;

------------------------------------------------------------------------------
-- PART B · Check (read only). Expect: the table, RLS on, 2 policies, 0 rows.
------------------------------------------------------------------------------

select relname, relrowsecurity from pg_class where oid = 'public.time_assessments'::regclass;
select policyname, cmd, roles from pg_policies where tablename = 'time_assessments' order by policyname;
select grantee, privilege_type from information_schema.role_table_grants
where table_name = 'time_assessments' and grantee in ('anon', 'authenticated') order by grantee, privilege_type;
select count(*) as rows from public.time_assessments;

------------------------------------------------------------------------------
-- PART C · ROLLBACK (commented out). Removes only what part A created; the
-- assessments stored since then are deleted with the table.
------------------------------------------------------------------------------

-- begin;
-- drop table if exists public.time_assessments;
-- commit;
