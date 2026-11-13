-- Schema notes for VerdaSense (Supabase / Postgres)
--
-- This repo has NO migration setup yet: schema changes are applied by hand
-- in the Supabase dashboard (SQL editor). This file records those changes so
-- the schema can be rebuilt or reviewed. It is not run automatically.
-- When a migration tool is introduced (e.g. `supabase migration new`), move
-- these statements into proper migrations.

-- 2026-11-13: tissue composition from the segmentation Space (`tissue_stats`).
-- Nullable: null for older checks and when no wound / no tissue is classified.
-- Shape: {"total_pixels", "unclassified_pixels", "best_k",
--         "tissues": {"granulation": {"percent"}, "slough": {...}, "necrotic": {...}}}
-- Already applied in the live project.
alter table public.wounds
  add column if not exists tissue_composition jsonb;
