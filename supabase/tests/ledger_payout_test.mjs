// ============================================================
// MACAVELA — Komissiya/ledger uyğunluğu, xəta ötürülməsi və
// çıxarış təhlükəsizliyi testləri (PGlite)
//
// İşə salma:
//   mkdir -p .tmp_pg && npm i --prefix .tmp_pg @electric-sql/pglite
//   node supabase/tests/ledger_payout_test.mjs
// ============================================================

import { readFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import { makeBaseSchema } from './_base_schema.mjs'

const require = createRequire(import.meta.url)
const { PGlite } = require('../../.tmp_pg/node_modules/@electric-sql/pglite')

const ADMIN = '00000000-0000-0000-0000-0000000000a1'
const GUIDE_A = '00000000-0000-0000-0000-0000000000a2'
const GUIDE_B = '00000000-0000-0000-0000-0000000000a3'
const OWNER_A = '00000000-0000-0000-0000-0000000000b1'
const OWNER_B = '00000000-0000-0000-0000-0000000000b2'
const OWNER_C = '00000000-0000-0000-0000-0000000000b3'
const BIZ_A = '00000000-0000-0000-0000-0000000000c1'
const BIZ_B = '00000000-0000-0000-0000-0000000000c2'
const BIZ_SELF = '00000000-0000-0000-0000-0000000000c3'
const TX_B = '00000000-0000-0000-0000-0000000000d1'
const TX_A_PENDING = '00000000-0000-0000-0000-0000000000d2'
const TX_SELF = '00000000-0000-0000-0000-0000000000d3'
const TX_B2 = '00000000-0000-0000-0000-0000000000d4'
const RR_B = '00000000-0000-0000-0000-0000000000e1'
const RR_SELF = '00000000-0000-0000-0000-0000000000e2'
const RR_A = '00000000-0000-0000-0000-0000000000e3'

const migrations = [
  '../migrations/20261218000001_security_hardening.sql',
  '../migrations/20261221000001_fix_transaction_status_cast.sql',
  '../migrations/20261225000001_phone_otp_recovery.sql',
  '../migrations/20261226000001_admin_delete_account.sql',
  '../migrations/20261227000001_self_delete_account.sql',
  '../migrations/20261228000001_rbac_and_admin_ops.sql',
  '../migrations/20261229000001_commission_ledger_payout_fixes.sql',
].map((f) => readFileSync(new URL(f, import.meta.url), 'utf8')).join('\n')

const baseSchema = makeBaseSchema({
  ADMIN, GUIDE_A, GUIDE_B, OWNER_A, OWNER_B, OWNER_C,
  BIZ_A, BIZ_B, BIZ_SELF, TX_B, TX_A_PENDING, TX_SELF, TX_B2,
  RR_B, RR_SELF, RR_A,
})

const db = await PGlite.create()
let passes = 0
let failures = 0

async function asPostgres() {
  await db.exec(`reset role; select set_config('request.jwt.claims', '', false);`)
}
async function asUser(uid) {
  const claims = JSON.stringify({ sub: uid, role: 'authenticated' })
  await db.exec(
    `reset role; select set_config('request.jwt.claims', '${claims}', false); set role authenticated;`,
  )
}
async function expectFail(name, sql, params, pattern) {
  try {
    await db.query(sql, params)
    failures++
    console.error(`FAIL ${name}: gözlənilən xəta alınmadı`)
  } catch (e) {
    const msg = String(e.message ?? e)
    if (pattern && !pattern.test(msg)) {
      failures++
      console.error(`FAIL ${name}: xəta mətni uyğun deyil -> ${msg}`)
    } else {
      passes++
      console.log(`PASS ${name}`)
    }
  }
}
function check(name, cond, detail = '') {
  if (cond) {
    passes++
    console.log(`PASS ${name}`)
  } else {
    failures++
    console.error(`FAIL ${name}${detail ? ': ' + detail : ''}`)
  }
}
async function ok(name, sql, params) {
  try {
    const r = await db.query(sql, params)
    passes++
    console.log(`PASS ${name}`)
    return r
  } catch (e) {
    failures++
    console.error(`FAIL ${name}: ${String(e.message ?? e)}`)
    return null
  }
}

try {
  await db.exec(baseSchema)
  await db.exec(`alter table auth.users add column if not exists phone text;
                 alter table auth.users add column if not exists email text;
                 alter table auth.users add column if not exists phone_confirmed_at timestamptz;
                 alter table auth.users add column if not exists email_confirmed_at timestamptz;
                 alter table auth.users add column if not exists created_at timestamptz default now();
                 alter table auth.users add column if not exists raw_app_meta_data jsonb;
                 alter table auth.users add column if not exists raw_user_meta_data jsonb;`)
  await db.exec(migrations)
  await db.exec(migrations) // təkrar icra təhlükəsizdir
  passes++
  console.log('PASS Migrasiyalar (və təkrar icra) uğurla tətbiq edildi')

  // ---------------- 1. Sabit komissiya: ledger = commission_entries ----------------
  await asUser(ADMIN)
  await ok(
    'Admin sabit 3 AZN komissiya qaydası yaradır',
    `select public.admin_set_commission_rule($1, 'fixed', 3, current_date, null, 'sabit')`,
    [BIZ_A],
  )

  await asPostgres()
  const tx1 = await db.query(
    `insert into public.transactions
       (guide_id, business_id, status, gross_amount, eligible_amount, receipt_ref)
     values ($1, $2, 'approved', 50, 50, 'LP-TX-1') returning id`,
    [GUIDE_A, BIZ_A],
  )
  const tx1Id = tx1.rows[0].id

  let r = await db.query(
    `select round(amount, 2)::text as amount from public.commission_entries where transaction_id = $1`,
    [tx1Id],
  )
  check('Sabit qayda: komissiya yazısı 3.00 AZN', r.rows[0]?.amount === '3.00', JSON.stringify(r.rows))

  r = await db.query(
    `select amount_qepik from public.financial_ledger
      where transaction_id = $1 and entry_type = 'commission'`,
    [tx1Id],
  )
  check(
    'Ledger komissiyası commission_entries ilə eynidir (300 qəpik, 10% yox)',
    Number(r.rows[0]?.amount_qepik) === 300,
    JSON.stringify(r.rows),
  )

  // Təkrar trigger icrası (status yenə 'approved')
  await db.query(`update public.transactions set status = 'approved' where id = $1`, [tx1Id])
  r = await db.query(
    `select
       (select count(*)::int from public.commission_entries where transaction_id = $1) as entries,
       (select count(*)::int from public.financial_ledger
         where transaction_id = $1 and entry_type = 'commission') as ledgers`,
    [tx1Id],
  )
  check(
    'Təkrar təsdiq əlavə komissiya/ledger yaratmır (1/1)',
    r.rows[0]?.entries === 1 && r.rows[0]?.ledgers === 1,
    JSON.stringify(r.rows),
  )

  // ---------------- 2. Qayda dəyişməsi keçmişi dəyişmir ----------------
  await asUser(ADMIN)
  await ok(
    'Admin 20% faizli yeni qayda yaradır',
    `select public.admin_set_commission_rule($1, 'percent', 20, current_date, null, 'faiz')`,
    [BIZ_A],
  )
  await asPostgres()
  r = await db.query(
    `select round(amount, 2)::text as amount from public.commission_entries where transaction_id = $1`,
    [tx1Id],
  )
  check('Köhnə əməliyyatın komissiyası dəyişmədi (3.00)', r.rows[0]?.amount === '3.00')
  const tx2 = await db.query(
    `insert into public.transactions
       (guide_id, business_id, status, gross_amount, eligible_amount, receipt_ref)
     values ($1, $2, 'approved', 50, 50, 'LP-TX-2') returning id`,
    [GUIDE_A, BIZ_A],
  )
  const tx2Id = tx2.rows[0].id
  r = await db.query(
    `select
       (select round(amount, 2)::text from public.commission_entries where transaction_id = $1) as entry,
       (select amount_qepik from public.financial_ledger
         where transaction_id = $1 and entry_type = 'commission') as ledger`,
    [tx2Id],
  )
  check(
    'Yeni əməliyyat 20% = 10.00 AZN, ledger 1000 qəpik',
    r.rows[0]?.entry === '10.00' && Number(r.rows[0]?.ledger) === 1000,
    JSON.stringify(r.rows),
  )

  // ---------------- 3. Komissiya xətası udulmur, rollback olur ----------------
  await db.exec(`
    create or replace function public._test_fail_commission() returns trigger
    language plpgsql as $$ begin raise exception 'TEST_COMMISSION_FAIL'; end; $$;
    create trigger trg_test_fail_commission before insert on public.commission_entries
      for each row execute function public._test_fail_commission();`)
  const before = await db.query(
    `select (select count(*)::int from public.transactions) as tx,
            (select count(*)::int from public.financial_ledger) as ledger`,
  )
  await expectFail(
    'Komissiya yazısı uğursuz olanda əməliyyat xəta ilə geri qaytarılır',
    `insert into public.transactions
       (guide_id, business_id, status, gross_amount, eligible_amount, receipt_ref)
     values ($1, $2, 'approved', 50, 50, 'LP-TX-FAIL')`,
    [GUIDE_A, BIZ_A],
    /TEST_COMMISSION_FAIL/,
  )
  const after = await db.query(
    `select (select count(*)::int from public.transactions) as tx,
            (select count(*)::int from public.financial_ledger) as ledger`,
  )
  check(
    'Uğursuz əməliyyatdan yarımçıq sətir qalmadı (tx və ledger dəyişmədi)',
    before.rows[0].tx === after.rows[0].tx && before.rows[0].ledger === after.rows[0].ledger,
    JSON.stringify({ before: before.rows[0], after: after.rows[0] }),
  )
  await db.exec(`drop trigger trg_test_fail_commission on public.commission_entries;
                 drop function public._test_fail_commission();`)

  // ---------------- 4. Çıxarış: idempotent, atomik, auditli ----------------
  // GUIDE_A balansı: 3.00 + 10.00 = 13.00
  await asUser(GUIDE_A)
  const p1 = await ok(
    'Bələdçi balans daxilində çıxarış sorğusu yaradır',
    `insert into public.payouts (guide_id, amount, status) values ($1, 2, 'requested') returning id`,
    [GUIDE_A],
  )
  const p1Id = p1?.rows?.[0]?.id
  await expectFail(
    'Bələdçi öz payout statusunu dəyişə bilmir',
    `update public.payouts set status = 'paid' where id = $1`,
    [p1Id],
    /permission denied|icazə/i,
  )
  await expectFail(
    'Bələdçi admin_set_payout_status çağıra bilmir',
    `select public.admin_set_payout_status($1, 'paid', 'X')`,
    [p1Id],
    /Yalnız admin/i,
  )

  await asUser(ADMIN)
  let st = await ok(
    'Admin çıxarışı ödənilib edir',
    `select public.admin_set_payout_status($1, 'paid', 'REF-1') as s`,
    [p1Id],
  )
  check('Status paid qayıtdı', st?.rows?.[0]?.s === 'paid')
  st = await ok(
    'Eyni paid təkrarı idempotentdir',
    `select public.admin_set_payout_status($1, 'paid', 'REF-2') as s`,
    [p1Id],
  )
  check('Təkrar paid "unchanged" qaytarır', st?.rows?.[0]?.s === 'unchanged')
  await expectFail(
    'Ödənilmiş çıxarış rədd edilə bilmir',
    `select public.admin_set_payout_status($1, 'rejected', null)`,
    [p1Id],
    /yekunlaşıb/i,
  )
  r = await db.query(
    `select
       (select provider_ref from public.payouts where id = $1) as ref,
       (select count(*)::int from public.financial_ledger
         where payout_id = $1 and entry_type = 'payout_paid') as paid,
       (select count(*)::int from public.security_audit_log
         where table_name = 'payouts' and action = 'update:payouts'
           and details ? 'status' and row_id = $1::text) as audits`,
    [p1Id],
  )
  check(
    'İstinad dəyişmədi, tək payout_paid yazısı və audit qeydi var',
    r.rows[0]?.ref === 'REF-1' && r.rows[0]?.paid === 1 && r.rows[0]?.audits >= 1,
    JSON.stringify(r.rows),
  )

  // Rədd edilmiş müraciət yenidən ödənilə bilmir
  await asUser(GUIDE_A)
  const p2 = await ok(
    'Bələdçi ikinci çıxarış sorğusu yaradır',
    `insert into public.payouts (guide_id, amount, status) values ($1, 1, 'requested') returning id`,
    [GUIDE_A],
  )
  const p2Id = p2?.rows?.[0]?.id
  await asUser(ADMIN)
  st = await ok(
    'Admin çıxarışı rədd edir',
    `select public.admin_set_payout_status($1, 'rejected', null) as s`,
    [p2Id],
  )
  check('Status rejected qayıtdı', st?.rows?.[0]?.s === 'rejected')
  await expectFail(
    'Rədd edilmiş çıxarış ödənilib edilə bilmir',
    `select public.admin_set_payout_status($1, 'paid', 'REF-3')`,
    [p2Id],
    /yekunlaşıb/i,
  )
  r = await db.query(
    `select
       (select round(amount, 2)::text from public.commission_entries where transaction_id = $1) as entry,
       (select amount_qepik from public.financial_ledger
         where transaction_id = $1 and entry_type = 'commission_reversal') as rev
     from (select 1) x`,
    [tx1Id],
  )
  check('Rədd edilmiş çıxarış komissiyaya təsir etmədi', r.rows[0]?.entry === '3.00')

  // Komissiya geri qaytarılması (reversed) ledger-də mənfi yazı yaradır
  await asPostgres()
  await db.query(`update public.transactions set status = 'reversed' where id = $1`, [tx1Id])
  r = await db.query(
    `select amount_qepik from public.financial_ledger
      where transaction_id = $1 and entry_type = 'commission_reversal'`,
    [tx1Id],
  )
  check(
    'Geri qaytarılmada ledger mənfi yazı (-300 qəpik) yaradır',
    Number(r.rows[0]?.amount_qepik) === -300,
    JSON.stringify(r.rows),
  )
} catch (e) {
  failures++
  console.error('TEST XƏTASI:', e)
}

console.log(`\nNəticə: ${passes} PASS, ${failures} FAIL`)
process.exit(failures ? 1 : 0)
