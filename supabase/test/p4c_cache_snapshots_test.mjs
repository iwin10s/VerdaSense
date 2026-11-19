// Runs supabase/p2c_time_assessments.sql then supabase/p4c_cache_snapshots.sql on PGlite (Postgres in WebAssembly)
// with a minimal Supabase stub (auth schema, anon/authenticated/service_role roles, auth.uid()) and checks the cache
// tables: grants, RLS, ownership guards, unique keys, the one-pending claim, leases and cascade. Synthetic data only;
// never touches a live project. Not part of `flutter test`.
//
//   (in an empty scratch folder)  npm install @electric-sql/pglite@0.2.17
//   node <repo>/supabase/test/p4c_cache_snapshots_test.mjs <repo>/supabase/p2c_time_assessments.sql <repo>/supabase/p4c_cache_snapshots.sql
import { PGlite } from '@electric-sql/pglite';
import { readFileSync } from 'node:fs';
const p2c = readFileSync(process.argv[2], 'utf8');
const p4c = readFileSync(process.argv[3], 'utf8');
const db = new PGlite();
const A = '11111111-1111-1111-1111-111111111111', B = '22222222-2222-2222-2222-222222222222';
const H1 = 'a'.repeat(64), H2 = 'b'.repeat(64), SHA = 'c'.repeat(64);
await db.exec(`
  create role anon nologin; create role authenticated nologin; create role service_role nologin bypassrls;
  create schema auth; create table auth.users (id uuid primary key);
  create function auth.uid() returns uuid language sql stable as
    $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
  grant usage on schema auth to anon, authenticated, service_role;
  grant execute on function auth.uid() to anon, authenticated, service_role;
  insert into auth.users values ('${A}'), ('${B}');
  create table public.wounds (id uuid primary key default gen_random_uuid(), user_id uuid, image_url text);
  grant select, insert on public.wounds to authenticated;
  grant usage on schema public to anon, authenticated, service_role;
  insert into public.wounds (user_id, image_url) values ('${A}', 'a.jpg'), ('${B}', 'b.jpg');
`);
await db.exec(p2c);
await db.exec(`grant select on public.time_assessments to service_role;`);   // Supabase default (preflight 0d)
const [wa, wb] = (await db.query(`select id from public.wounds order by image_url`)).rows.map(r => r.id);
const prov = JSON.stringify(Object.fromEntries(['necrotic_pct', 'slough_pct', 'granulation_pct', 'infection', 'moisture',
  'edge', 'notes'].map(k => [k, {source: 'manual_entry', model_value: null}])));
for (const [u, w] of [[A, wa], [B, wb]]) {
  await db.query(`insert into public.time_assessments (user_id, wound_id, necrotic_pct, slough_pct, granulation_pct,
    infection, moisture, edge, notes, field_provenance) values ($1, $2, 0, 0, 100, 'Not infected', 'High',
    'Non-advancing', '', $3::jsonb)`, [u, w, prov]);
}
const [aa, ab] = (await db.query(`select id from public.time_assessments order by user_id`)).rows.map(r => r.id);
const p4cCount = (await db.query('select count(*)::int n from public.time_assessments')).rows[0].n;
await db.exec(p4c);   // parts 0, A, B (C is commented out)

let pass = 0, fail = 0;
const ok = (name, cond, extra = '') => { console.log(cond ? 'PASS' : 'FAIL', name, extra); cond ? pass++ : fail++; };
async function as(user, role, fn) {
  await db.exec(`set role ${role}; select set_config('request.jwt.claim.sub', '${user || ''}', false);`);
  try { return await fn(); } finally { await db.exec(`reset role;`); }
}
async function expectOk(name, q) {
  try { const r = await q(); ok(name, true); return r; } catch (e) { ok(name, false, `${e.code} ${e.message}`); }
}
async function expectErr(name, code, q) {
  try { await q(); ok(name, false, '(no error)'); }
  catch (e) { ok(name, !code || e.code === code, `${e.code}${!code || e.code === code ? '' : ' ' + e.message}`); }
}
const insR = (user, asmt, hash = H1, o = {}) => db.query(
  `insert into public.retrieval_snapshots (assessment_id, user_id, assessment_hash, fingerprint_version, kb_release_id,
     kb_revision, retrieval_config_id, status, lease_token, lease_expires_at)
   values ($1, $2, $3, 'time7-v1', 'rel', $4, 'cfg', 'pending', gen_random_uuid(), now() + interval '2 minutes')
   returning id, lease_token`, [asmt, user, hash, o.rev ?? 'rev1']);
const readyR = (id) => db.query(
  `update public.retrieval_snapshots set status = 'ready', selected_parent_ids = '["p1"]', delivered_parent_ids = '["p1"]',
     evidence = '[{"label":"S1","parent_id":"p1"}]', provenance = '{"query_axes":[]}', context_tokens = 10,
     context_sha256 = '${SHA}', completed_at = now(), lease_token = null where id = $1`, [id]);
const insG = (user, asmt, rsid, hash = H1, kind = 'initial') => db.query(
  `insert into public.recommendation_snapshots (assessment_id, retrieval_snapshot_id, user_id, assessment_hash,
     trigger_kind, status, lease_token, lease_expires_at)
   values ($1, $2, $3, $4, $5, 'pending', gen_random_uuid(), now() + interval '2 minutes') returning id, lease_token`,
  [asmt, rsid, user, hash, kind]);

let rs, g1;
await as(null, 'service_role', async () => {
  rs = (await expectOk('backend claims a retrieval snapshot for A', () => insR(A, aa))).rows[0];
  await expectErr('second claim for the same key -> unique violation', '23505', () => insR(A, aa));
  await expectOk('a different assessment hash is a separate key', () => insR(A, aa, H2));
  await expectOk('a different KB revision is a separate key', () => insR(A, aa, H1, {rev: 'rev2'}));
  await expectErr("backend cannot attach A's assessment to user B", '23514', () => insR(B, aa));
  await expectErr('ready without payload rejected', '23514',
                  () => db.query(`update public.retrieval_snapshots set status = 'ready' where id = $1`, [rs.id]));
  await expectOk('ready with payload accepted', () => readyR(rs.id));
  await expectErr('identity column (assessment_hash) cannot change', '23514',
                  () => db.query(`update public.retrieval_snapshots set assessment_hash = '${H2}' where id = $1`, [rs.id]));
  await expectErr('ownership (user_id) cannot change', '23514',
                  () => db.query(`update public.retrieval_snapshots set user_id = '${B}' where id = $1`, [rs.id]));
  g1 = (await expectOk('backend claims a generation for A', () => insG(A, aa, rs.id))).rows[0];
  await expectErr('second concurrent generation claim -> unique violation', '23505', () => insG(A, aa, rs.id));
  await expectErr('concurrent regenerate claim also blocked', '23505', () => insG(A, aa, rs.id, H1, 'regenerate'));
  await expectErr('recommendation must match the retrieval snapshot assessment version', '23514',
                  () => insG(A, aa, rs.id, H2));
  const rb = (await insR(B, ab)).rows[0];
  await expectErr("recommendation for A cannot reference B's retrieval snapshot", '23514', () => insG(A, aa, rb.id));
  const won = await db.query(`update public.recommendation_snapshots set lease_token = gen_random_uuid()
                               where id = $1 and lease_token = $2 returning id`, [g1.id, g1.lease_token]);
  const lost = await db.query(`update public.recommendation_snapshots set lease_token = gen_random_uuid()
                                where id = $1 and lease_token = $2 returning id`, [g1.id, g1.lease_token]);
  ok('lease takeover: the first conditional update wins, the second matches nothing',
     won.rows.length === 1 && lost.rows.length === 0);
  await expectErr('ready recommendation without versions rejected', '23514',
                  () => db.query(`update public.recommendation_snapshots set status = 'ready' where id = $1`, [g1.id]));
  await expectOk('ready recommendation with output and versions accepted', () => db.query(
    `update public.recommendation_snapshots set status = 'ready', recommendation = '{"dressing_categories":[]}',
       content_sha256 = '${SHA}', model = 'm', prompt_version = 'p', rules_version = 'r', validator_version = 'v',
       completed_at = now(), lease_token = null where id = $1`, [g1.id]));
  await expectOk('after the first finishes, an explicit regenerate can claim', () => insG(A, aa, rs.id, H1, 'regenerate'));
  await expectErr('backend key cannot delete (no privilege)', '42501',
                  () => db.query(`delete from public.recommendation_snapshots`));
});
await as(A, 'authenticated', async () => {
  const r = (await db.query('select user_id::text from public.retrieval_snapshots')).rows;
  ok('A reads only own retrieval snapshots', r.length === 3 && r.every(x => x.user_id === A), `(${r.length})`);
  const g = (await db.query('select user_id::text from public.recommendation_snapshots')).rows;
  ok('A reads only own recommendation snapshots', g.length === 2 && g.every(x => x.user_id === A), `(${g.length})`);
  await expectErr('A cannot insert a retrieval snapshot', '42501', () => insR(A, aa, 'd'.repeat(64)));
  await expectErr('A cannot insert (forge) a recommendation', '42501', () => insG(A, aa, rs.id, H1, 'regenerate'));
  await expectErr('A cannot overwrite a recommendation', '42501',
                  () => db.query(`update public.recommendation_snapshots set recommendation = '{}'`));
  await expectErr('A cannot mark a retrieval snapshot ready', '42501',
                  () => db.query(`update public.retrieval_snapshots set status = 'ready'`));
  await expectErr('A cannot delete', '42501', () => db.query(`delete from public.recommendation_snapshots`));
});
await as(B, 'authenticated', async () => {
  const g = (await db.query('select * from public.recommendation_snapshots')).rows;
  ok("B cannot read A's recommendations", g.length === 0);
  const r = (await db.query('select user_id::text from public.retrieval_snapshots')).rows;
  ok('B reads only own retrieval snapshot', r.length === 1 && r[0].user_id === B);
});
await as(null, 'anon', async () => {
  await expectErr('anon cannot read retrieval snapshots', '42501', () => db.query('select * from public.retrieval_snapshots'));
  await expectErr('anon cannot read recommendations', '42501', () => db.query('select * from public.recommendation_snapshots'));
});
await as(A, 'authenticated', async () => {
  await expectErr('trigger functions are not callable by app users', null,
                  () => db.query('select public.retrieval_snapshots_guard()'));
});
ok('existing assessments untouched by the migration',
   (await db.query('select count(*)::int n from public.time_assessments')).rows[0].n === p4cCount);
await db.query('delete from public.time_assessments where id = $1', [aa]);
const left = (await db.query(`select (select count(*)::int from public.retrieval_snapshots where assessment_id = $1) r,
                                     (select count(*)::int from public.recommendation_snapshots where assessment_id = $1) g`, [aa])).rows[0];
ok('deleting the assessment cascades to both cache tables', left.r === 0 && left.g === 0);
const other = (await db.query(`select count(*)::int n from public.retrieval_snapshots where assessment_id = $1`, [ab])).rows[0].n;
ok("B's cache row is unaffected by A's delete", other === 1);
console.log(`${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
