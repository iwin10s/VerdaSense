// Runs supabase/p2c_time_assessments.sql on PGlite (Postgres in WebAssembly) with a minimal Supabase stub
// (auth schema, anon/authenticated roles, auth.uid()) and checks constraints and RLS. Synthetic data only;
// never touches a live project. Not part of `flutter test`.
//
//   (in an empty scratch folder)  npm install @electric-sql/pglite@0.2.17
//   node <repo>/supabase/test/p2c_time_assessments_test.mjs <repo>/supabase/p2c_time_assessments.sql bigint|uuid
//
// Run it from the scratch folder (NODE_PATH or a copy there) so the package resolves.
import { PGlite } from '@electric-sql/pglite';
import { readFileSync } from 'node:fs';
const sql = readFileSync(process.argv[2], 'utf8');
const idType = process.argv[3] || 'bigint';
const db = new PGlite();
const A = '11111111-1111-1111-1111-111111111111', B = '22222222-2222-2222-2222-222222222222';
await db.exec(`
  create role anon nologin; create role authenticated nologin;
  create schema auth; create table auth.users (id uuid primary key);
  create function auth.uid() returns uuid language sql stable as
    $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
  grant usage on schema auth to anon, authenticated; grant execute on function auth.uid() to anon, authenticated;
  insert into auth.users values ('${A}'), ('${B}');
  create table public.wounds (id ${idType === 'uuid' ? 'uuid primary key default gen_random_uuid()' : idType + ' generated always as identity primary key'},
                              user_id uuid, image_url text);
  grant select, insert on public.wounds to authenticated;
  grant usage on schema public to anon, authenticated;
  insert into public.wounds (user_id, image_url) values ('${A}', 'a.jpg'), ('${B}', 'b.jpg');
`);
const before = (await db.query('select count(*)::int n from public.wounds')).rows[0].n;
await db.exec(sql);   // parts 0, A, B (C is commented out)
const [wa, wb] = (await db.query(`select id from public.wounds order by image_url`)).rows.map(r => r.id);
const prov = (over = {}) => JSON.stringify({ necrotic_pct: {source: 'model_confirmed', model_value: 0},
  slough_pct: {source: 'model_confirmed', model_value: 0}, granulation_pct: {source: 'model_confirmed', model_value: 100},
  infection: {source: 'model_confirmed', model_value: 'Not infected', raw_label: 'Non-Infected'},
  moisture: {source: 'manual_correction', model_value: 'Moderate'}, edge: {source: 'model_confirmed', model_value: 'Non-advancing'},
  notes: {source: 'manual_entry', model_value: null}, ...over });
let pass = 0, fail = 0;
async function as(user, role, fn) {
  await db.exec(`set role ${role}; select set_config('request.jwt.claim.sub', '${user || ''}', false);`);
  try { return await fn(); } finally { await db.exec(`reset role;`); }
}
async function expectOk(name, q, params) {
  try { await q(params); console.log('PASS', name); pass++; } catch (e) { console.log('FAIL', name, e.code, e.message); fail++; }
}
async function expectErr(name, code, q) {
  try { await q(); console.log('FAIL', name, '(no error)'); fail++; }
  catch (e) { const ok = !code || e.code === code; console.log(ok ? 'PASS' : 'FAIL', name, e.code, ok ? '' : e.message); ok ? pass++ : fail++; }
}
const ins = (user, wound, o = {}) => db.query(
  `insert into public.time_assessments (user_id, wound_id, necrotic_pct, slough_pct, granulation_pct, infection, moisture,
     edge, notes, field_provenance, cv_request_id, box_origin, cv_summary)
   values ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10::jsonb, 'ana-1', $11, '{"contract_version":"verdasense.cv.v1"}')`,
  [user, wound, o.n ?? 0, o.s ?? 0, o.g ?? 100, o.inf ?? 'Not infected', o.moi ?? 'High', o.edge ?? 'Non-advancing',
   o.notes ?? '', o.prov ?? prov(), o.origin ?? 'yolo_confirmed']);
await as(A, 'authenticated', async () => {
  await expectOk('A inserts an assessment for own check', () => ins(A, wa));
  await expectErr('second assessment for the same check -> unique violation', '23505', () => ins(A, wa));
  await expectErr("A cannot link B's check", '42501', () => ins(A, wb));
  await expectErr('A cannot write a row owned by B', '42501', () => ins(B, wb));
  await expectErr('tissue total 105 rejected', '23514', () => ins(A, wa, {n: 5, s: 0, g: 100}));
  await expectErr('total 99.9999 rejected (no rescaling)', '23514', () => ins(A, wa, {n: 0, s: 0, g: 99.9999}));
  await expectErr('unknown label rejected', '23514', () => ins(A, wa, {moi: 'Wet'}));
  await expectErr('unconfirmed model value rejected', '23514',
                  () => ins(A, wa, {prov: prov({moisture: {source: 'model_prediction', model_value: 'High'}})}));
  await expectErr('all seven keys but one without a source rejected', '23514',
                  () => ins(A, wa, {prov: prov({edge: {model_value: 'Non-advancing'}})}));
  await expectErr('a non-object provenance entry rejected', '23514',
                  () => ins(A, wa, {prov: prov({notes: 'manual_entry'})}));
  await expectErr('missing provenance field rejected', '23514',
                  () => ins(A, wa, {prov: JSON.stringify({necrotic_pct: {source: 'manual_entry'}})}));
  await expectErr('notes over 8000 characters rejected', '23514', () => ins(A, wa, {notes: 'x'.repeat(8001)}));
  await expectErr('A cannot update', '42501', () => db.query(`update public.time_assessments set notes = 'x'`));
  await expectErr('A cannot delete', '42501', () => db.query(`delete from public.time_assessments`));
  const seen = (await db.query('select wound_id::text, notes from public.time_assessments')).rows;
  console.log(seen.length === 1 && seen[0].wound_id === String(wa) ? 'PASS' : 'FAIL', 'A reads back exactly one own row'); seen.length === 1 ? pass++ : fail++;
});
await as(B, 'authenticated', async () => {
  const rows = (await db.query('select * from public.time_assessments')).rows;
  console.log(rows.length === 0 ? 'PASS' : 'FAIL', "B cannot read A's assessment"); rows.length === 0 ? pass++ : fail++;
  await expectOk('B inserts for own check (8000-char notes, empty allowed elsewhere)', () => ins(B, wb, {notes: 'y'.repeat(8000), edge: 'Rolled/undermined'}));
});
await as(null, 'anon', async () => {
  await expectErr('anon cannot read', '42501', () => db.query('select * from public.time_assessments'));
});
const after = (await db.query('select count(*)::int n from public.wounds')).rows[0].n;
console.log(after === before ? 'PASS' : 'FAIL', 'existing wounds rows untouched', before, after); after === before ? pass++ : fail++;
const t = (await db.query(`select format_type(atttypid, atttypmod) t from pg_attribute where attrelid='public.time_assessments'::regclass and attname='wound_id'`)).rows[0].t;
console.log(t === idType ? 'PASS' : 'FAIL', 'wound_id type follows wounds.id:', t); t === idType ? pass++ : fail++;
console.log(`${pass} passed, ${fail} failed (wounds.id ${idType})`);
process.exit(fail ? 1 : 0);
