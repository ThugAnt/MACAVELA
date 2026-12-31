// ============================================================
// MACAVELA — RBAC, Super Admin, komissiya, çıxarış, bildiriş testləri
//
// İşə salma:
//   mkdir -p .tmp_pg && npm i --prefix .tmp_pg @electric-sql/pglite
//   node supabase/tests/rbac_test.mjs
// ============================================================

import { readFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import { makeBaseSchema } from './_base_schema.mjs'

const require = createRequire(import.meta.url)
const { PGlite } = require('../../.tmp_pg/node_modules/@electric-sql/pglite')

const ADMIN = '00000000-0000-0000-0000-0000000000a1'
const ADMIN2 = '00000000-0000-0000-0000-0000000000a4'
const SUPER1 = '00000000-0000-0000-0000-0000000000a5'
const SUPER2 = '00000000-0000-0000-0000-0000000000a6'
const NEWBIE = '00000000-0000-0000-0000-0000000000a7'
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
  '../migrations/20261231000001_protect_super_admin.sql',
  '../migrations/20261231000002_super_admin_only_owner_and_admin_creation.sql',
].map((f) => readFileSync(new URL(f, import.meta.url), 'utf8')).join('\n')

const baseSchema = makeBaseSchema({
  ADMIN, GUIDE_A, GUIDE_B, OWNER_A, OWNER_B, OWNER_C,
  BIZ_A, BIZ_B, BIZ_SELF, TX_B, TX_A_PENDING, TX_SELF, TX_B2,
  RR_B, RR_SELF, RR_A,
})

const db = await PGlite.create()
let failures = 0
let passes = 0

async function asPostgres() {
  await db.exec(`reset role; select set_config('request.jwt.claims', '', false);`)
}
async function asUser(uid) {
  const claims = JSON.stringify({ sub: uid, role: 'authenticated' })
  await db.exec(
    `reset role; select set_config('request.jwt.claims', '${claims}', false); set role authenticated;`,
  )
}
async function asAnon() {
  await db.exec(`reset role; select set_config('request.jwt.claims', '', false); set role anon;`)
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
  // Real Supabase auth.users sütunları (20261225 migrasiyası üçün).
  await db.exec(`alter table auth.users add column if not exists phone text;
                 alter table auth.users add column if not exists email text;
                 alter table auth.users add column if not exists phone_confirmed_at timestamptz;
                 alter table auth.users add column if not exists email_confirmed_at timestamptz;
                 alter table auth.users add column if not exists created_at timestamptz default now();
                 alter table auth.users add column if not exists raw_app_meta_data jsonb;
                 alter table auth.users add column if not exists raw_user_meta_data jsonb;`)
  await db.exec(migrations)
  console.log('Migrasiyalar tətbiq edildi.')

  // ---------------- Hazırlıq ----------------
  await asPostgres()
  await db.exec(`
    insert into auth.users (id) values
      ('${ADMIN2}'), ('${SUPER1}'), ('${SUPER2}'), ('${NEWBIE}');
    insert into public.profiles (id, full_name, email, role, status) values
      ('${ADMIN2}', 'Admin 2', 'admin2@example.test', 'admin', 'active'),
      ('${SUPER1}', 'Super 1', 'admin@macavela.az', 'super_admin', 'active'),
      ('${SUPER2}', 'Admin 3', 'super2@example.test', 'admin', 'active'),
      ('${NEWBIE}', 'Newbie', 'newbie@example.test', 'guide', 'active');
    insert into public.guides (user_id, guide_code, verification) values
      ('${NEWBIE}', 'MAC-NEWB01', 'pending');
  `)

  // ---------------- 1. Adi admin özünü Super Admin edə bilmir ----------------
  await asUser(ADMIN)
  await expectFail(
    'Admin özünü super_admin edə bilmir (birbaşa update)',
    `update public.profiles set role = 'super_admin' where id = $1`,
    [ADMIN],
    /Super Admin|Öz rolunuzu/i,
  )
  await expectFail(
    'Admin başqa guide-i super_admin edə bilmir',
    `update public.profiles set role = 'super_admin' where id = $1`,
    [GUIDE_A],
    /Super Admin/i,
  )
  await expectFail(
    'Admin başqa adminin rolunu dəyişə bilmir',
    `update public.profiles set role = 'guide' where id = $1`,
    [ADMIN2],
    /Super Admin/i,
  )
  await expectFail(
    'Admin super_admin hesabının statusunu dəyişə bilmir',
    `update public.profiles set status = 'disabled' where id = $1`,
    [SUPER1],
    /Super Admin|Super Admin/i,
  )
  await expectFail(
    'Admin admin_set_role RPC-sini çağıra bilmir',
    `select public.admin_set_role($1, 'super_admin')`,
    [GUIDE_A],
    /Super Admin/i,
  )
  await expectFail(
    'Admin admin_set_user_status RPC-sini çağıra bilmir',
    `select public.admin_set_user_status($1, 'disabled')`,
    [SUPER1],
    /Super Admin/i,
  )
  await expectFail(
    'Admin başqa admini silə bilmir',
    `select public.admin_delete_account($1)`,
    [ADMIN2],
    /Super Admin/i,
  )
  await expectFail(
    'Admin super_admini silə bilmir',
    `select public.admin_delete_account($1)`,
    [SUPER1],
    /Super Admin/i,
  )

  // Admin guide/business rolunu qanuni dəyişə bilir
  await ok(
    'Admin guide rolunu business edə bilir',
    `update public.profiles set role = 'business' where id = $1`,
    [GUIDE_B],
  )
  await ok(
    'Admin guide rolunu qaytarır',
    `update public.profiles set role = 'guide' where id = $1`,
    [GUIDE_B],
  )

  // Guide öz rolunu dəyişə bilmir
  await asUser(GUIDE_A)
  await expectFail(
    'Guide öz rolunu admin edə bilmir',
    `update public.profiles set role = 'admin' where id = $1`,
    [GUIDE_A],
    /Rolu yalnız administrator|admin/i,
  )
  await expectFail(
    'Guide admin_set_role çağıra bilmir',
    `select public.admin_set_role($1, 'admin')`,
    [GUIDE_A],
    /Super Admin/i,
  )

  // ---------------- 2. Super Admin səlahiyyətləri ----------------
  await asUser(SUPER1)
  await ok(
    'Super Admin yeni hesabı admin edir',
    `select public.admin_set_role($1, 'admin')`,
    [NEWBIE],
  )
  let r = await db.query(`select role from public.profiles where id = $1`, [NEWBIE])
  check('Rol dəyişikliyi tətbiq olundu', r.rows[0]?.role === 'admin')
  await ok(
    'Super Admin admini guide edir',
    `select public.admin_set_role($1, 'guide')`,
    [NEWBIE],
  )
  await expectFail(
    'Aktiv (təsdiqlənmiş) hesaba admin verilə bilmir',
    `select public.admin_set_role($1, 'admin')`,
    [GUIDE_B],
    /yalnız yeni hesaba/i,
  )
  await expectFail(
    'Super Admin başqasına super_admin verə bilmir (RPC)',
    `select public.admin_set_role($1, 'super_admin')`,
    [GUIDE_A],
    /Super Admin rolu verilə bilməz/i,
  )
  await expectFail(
    'Super Admin öz rolunu dəyişə bilmir',
    `select public.admin_set_role($1, 'admin')`,
    [SUPER1],
    /Öz rolunuzu/i,
  )
  await expectFail(
    'Super Admin öz statusunu dəyişə bilmir',
    `select public.admin_set_user_status($1, 'disabled')`,
    [SUPER1],
    /Öz hesab statusunuzu/i,
  )

  // ---------------- 3. Super Admin qoruması ----------------
  // Yalnız bir Super Admin var: admin@macavela.az (SUPER1).
  await asUser(SUPER1)
  await expectFail(
    'Super Admin öz hesabını dondurа bilmir (birbaşa update)',
    `update public.profiles set status = 'disabled' where id = $1`,
    [SUPER1],
    /Super Admin hesabı dondurula bilməz/i,
  )
  await asPostgres()
  await expectFail(
    'Super Admin profili birbaşa dondurula bilmir',
    `update public.profiles set status = 'disabled' where id = $1`,
    [SUPER1],
    /Super Admin hesabı dondurula bilməz/i,
  )
  await expectFail(
    'Super Admin profili birbaşa silinə bilmir',
    `delete from public.profiles where id = $1`,
    [SUPER1],
    /Super Admin hesabı silinə bilməz/i,
  )
  await expectFail(
    'admin@macavela.az Super Admin rolundan məhrum edilə bilmir',
    `update public.profiles set role = 'admin' where id = $1`,
    [SUPER1],
    /məhrum edilə bilməz/i,
  )
  await expectFail(
    'Başqa e-poçta super_admin verilə bilmir (birbaşa insert)',
    `insert into public.profiles (id, full_name, email, role, status)
     values ('00000000-0000-0000-0000-0000000000f1', 'Fake', 'fake@example.test', 'super_admin', 'active')`,
    [],
    /yalnız admin@macavela.az/i,
  )
  let supers = await db.query(
    `select count(*)::int n from public.profiles where role = 'super_admin' and status = 'active'`,
  )
  check('Yalnız bir Super Admin hesabı var və aktivdir', supers.rows[0]?.n === 1)
  r = await db.query(
    `select count(*)::int n from public.profiles where role = 'super_admin' and lower(email) = 'admin@macavela.az'`,
  )
  check('Super Admin admin@macavela.az hesabıdır', r.rows[0]?.n === 1)
  await asUser(SUPER1)
  await expectFail(
    'Super Admin öz rolunu birbaşa dəyişə bilmir',
    `update public.profiles set role = 'admin' where id = $1`,
    [SUPER1],
    /məhrum edilə bilməz/i,
  )
  await asUser(ADMIN)
  await expectFail(
    'Admin super admini silə bilmir (RPC)',
    `select public.admin_delete_account($1)`,
    [SUPER1],
    /Super Admin/i,
  )
  await asUser(SUPER2)
  await expectFail(
    'Başqa admin də Super Admini silə bilmir (RPC)',
    `select public.admin_delete_account($1)`,
    [SUPER1],
    /Super Admin/i,
  )
  await asUser(SUPER1)
  await ok(
    'Super Admin adi istifadəçinin statusunu dəyişə bilir',
    `select public.admin_set_user_status($1, 'restricted')`,
    [GUIDE_B],
  )
  await asPostgres()
  await db.exec(`update public.profiles set status = 'active' where id = '${GUIDE_B}'`)

  // ---------------- 4. Komissiya versiyaları ----------------
  await asUser(ADMIN)
  const rule1 = await ok(
    'Admin faizli komissiya qaydası yaradır (5%)',
    `select public.admin_set_commission_rule($1, 'percent', 5, current_date, null, 'ilk') as id`,
    [BIZ_A],
  )
  const rule1Id = rule1?.rows?.[0]?.id
  r = await db.query(`select version, is_active from public.commission_rules where id = $1`, [rule1Id])
  check('Qayda versiya 1 və aktivdir', r.rows[0]?.version === 1 && r.rows[0]?.is_active === true)

  // Yeni qayda ilə əməliyyat təsdiqlənir (50 * 5% = 2.50)
  await asPostgres()
  const tx1 = await db.query(
    `insert into public.transactions (guide_id, business_id, status, gross_amount, eligible_amount, receipt_ref)
     values ($1, $2, 'approved', 50, 50, 'RBAC-TX-1') returning id`,
    [GUIDE_A, BIZ_A],
  )
  const tx1Id = tx1.rows[0].id
  r = await db.query(`select amount, rule_id from public.commission_entries where transaction_id = $1`, [tx1Id])
  check('Yeni əməliyyat üçün komissiya 5% = 2.50', Number(r.rows[0]?.amount) === 2.5, JSON.stringify(r.rows[0]))
  check('Komissiya yazısı qayda versiyasına bağlıdır', r.rows[0]?.rule_id === rule1Id)

  // Kəsr/sabit məbləğli yeni qayda
  await asUser(ADMIN)
  const rule2 = await ok(
    'Admin sabit məbləğli komissiya qaydası yaradır (3 AZN)',
    `select public.admin_set_commission_rule($1, 'fixed', 3, current_date, null, 'ikinci') as id`,
    [BIZ_A],
  )
  const rule2Id = rule2?.rows?.[0]?.id
  r = await db.query(`select id, is_active, version from public.commission_rules where business_id = $1 order by version`, [BIZ_A])
  check(
    'Köhnə qayda deaktiv, yeni qayda aktiv və versiya 2-dir',
    r.rows.length === 2 && r.rows[0].is_active === false && r.rows[1].is_active === true && r.rows[1].version === 2,
    JSON.stringify(r.rows),
  )
  await asPostgres()
  // Keçmiş əməliyyatın komissiyası dəyişməyib
  r = await db.query(`select amount from public.commission_entries where transaction_id = $1`, [tx1Id])
  check('Keçmiş əməliyyatın komissiyası dəyişmədi (2.50)', Number(r.rows[0]?.amount) === 2.5)
  const tx2 = await db.query(
    `insert into public.transactions (guide_id, business_id, status, gross_amount, eligible_amount, receipt_ref)
     values ($1, $2, 'approved', 50, 50, 'RBAC-TX-2') returning id`,
    [GUIDE_A, BIZ_A],
  )
  r = await db.query(`select amount from public.commission_entries where transaction_id = $1`, [tx2.rows[0].id])
  check('Yeni əməliyyat sabit 3 AZN alır', Number(r.rows[0]?.amount) === 3, JSON.stringify(r.rows[0]))

  // Eyni əməliyyat üçün ikinci komissiya yazısı yaradılmır
  await db.query(`update public.transactions set status = 'approved' where id = $1`, [tx2.rows[0].id])
  r = await db.query(`select count(*)::int n from public.commission_entries where transaction_id = $1`, [tx2.rows[0].id])
  check('Bir əməliyyat üçün tək komissiya yazısı (dublikat yoxdur)', r.rows[0]?.n === 1)

  await asUser(ADMIN)
  await ok(
    'Admin qaydanı deaktiv edir',
    `select public.admin_set_commission_rule_active($1, false)`,
    [rule2Id],
  )
  await asUser(GUIDE_A)
  await expectFail(
    'Guide komissiya qaydası yarada bilmir',
    `select public.admin_set_commission_rule($1, 'percent', 1, current_date, null, 'x')`,
    [BIZ_A],
    /Yalnız admin/i,
  )

  // ---------------- 5. Çıxarış (payout) ----------------
  // GUIDE_A balansı: 2.50 + 3.00 = 5.50
  await asUser(GUIDE_A)
  const pay = await ok(
    'Guide balans daxilində çıxarış sorğusu yaradır',
    `insert into public.payouts (guide_id, amount, status) values ($1, 2, 'requested') returning id`,
    [GUIDE_A],
  )
  const payId = pay?.rows?.[0]?.id
  await expectFail(
    'Guide balansdan çox çıxarış istəyə bilmir',
    `insert into public.payouts (guide_id, amount, status) values ($1, 9999, 'requested')`,
    [GUIDE_A],
    /balans/i,
  )
  await expectFail(
    'Guide öz çıxarışının statusunu dəyişə bilmir',
    `update public.payouts set status = 'paid' where id = $1`,
    [payId],
    /permission denied|icazə/i,
  )
  await expectFail(
    'Guide admin_set_payout_status çağıra bilmir',
    `select public.admin_set_payout_status($1, 'paid', 'REF-X')`,
    [payId],
    /Yalnız admin/i,
  )
  await asUser(ADMIN)
  let st = await ok(
    'Admin çıxarışı "paid" edir',
    `select public.admin_set_payout_status($1, 'paid', 'BANK-REF-1') as s`,
    [payId],
  )
  check('Status paid qayıtdı', st?.rows?.[0]?.s === 'paid')
  st = await ok(
    'Eyni "paid" təkrar göndəriləndə idempotentdir',
    `select public.admin_set_payout_status($1, 'paid', 'BANK-REF-1') as s`,
    [payId],
  )
  check('Təkrar status "unchanged" qaytarır', st?.rows?.[0]?.s === 'unchanged')
  await expectFail(
    'Yekunlaşmış çıxarış rədd edilə bilmir',
    `select public.admin_set_payout_status($1, 'rejected', null)`,
    [payId],
    /yekunlaşıb/i,
  )
  st = await ok(
    'Yekunlaşmış çıxarış başqa istinadla yenidən ödənilə bilmir (dəyişmir)',
    `select public.admin_set_payout_status($1, 'paid', 'BANK-REF-2') as s`,
    [payId],
  )
  check('İkinci paid cəhdi "unchanged" qaytarır', st?.rows?.[0]?.s === 'unchanged')
  r = await db.query(`select provider_ref from public.payouts where id = $1`, [payId])
  check('Ödəniş istinadı dəyişmədi', r.rows[0]?.provider_ref === 'BANK-REF-1')
  r = await db.query(`select count(*)::int n from public.payouts where id = $1 and status = 'paid'`, [payId])
  check('Çıxarış bir dəfə ödənilib', r.rows[0]?.n === 1)
  r = await db.query(`select count(*)::int n from public.financial_ledger where payout_id = $1 and entry_type = 'payout_paid'`, [payId])
  check('Maliyyə jurnalında tək payout_paid yazısı var', r.rows[0]?.n === 1, JSON.stringify(r.rows))

  // ---------------- 6. Bildirişlər ----------------
  await asUser(GUIDE_A)
  await expectFail(
    'Guide bildiriş göndərə bilmir',
    `select public.admin_send_notification('Başlıq', 'Mətn', 'all', null)`,
    [],
    /Yalnız admin/i,
  )
  await expectFail(
    'Guide notifications cədvəlinə birbaşa yaza bilmir',
    `insert into public.notifications (user_id, title, body) values ($1, 'x', 'y')`,
    [GUIDE_A],
    /permission denied|icazə/i,
  )
  await asUser(ADMIN)
  const sent = await ok(
    'Admin yalnız guide roluna bildiriş göndərir',
    `select public.admin_send_notification('Yeni qayda', 'Komissiya yeniləndi', 'guide', null) as n`,
    [],
  )
  r = await db.query(`select count(*)::int n from public.notifications where title = 'Yeni qayda' and user_id = $1`, [GUIDE_A])
  check('Guide bildirişi aldı', r.rows[0]?.n === 1)
  r = await db.query(`select count(*)::int n from public.notifications where title = 'Yeni qayda' and user_id = $1`, [OWNER_A])
  check('Business istifadəçisi guide bildirişini almadı', r.rows[0]?.n === 0)
  const direct = await ok(
    'Admin ayrı istifadəçiyə bildiriş göndərir',
    `select public.admin_send_notification('Fərdi', 'Salam', 'user', $1) as n`,
    [OWNER_A],
  )
  check('Fərdi bildiriş 1 istifadəçiyə getdi', direct?.rows?.[0]?.n === 1)
  await expectFail(
    'Admin olmayan istifadəçiyə bildiriş getmir',
    `select public.admin_send_notification('Yox', 'Yox', 'user', $1)`,
    ['00000000-0000-0000-0000-0000000000ff'],
    /tapılmadı/i,
  )

  // ---------------- 7. Guide / Business məxfilik (RLS) ----------------
  await asUser(GUIDE_A)
  r = await db.query(`select id from public.profiles where id = $1`, [OWNER_A])
  check('Guide business profilini görmür', r.rows.length === 0)
  r = await db.query(`select id from public.notifications where user_id = $1`, [OWNER_A])
  check('Guide başqa istifadəçinin bildirişini görmür', r.rows.length === 0)
  r = await db.query(`select id from public.payouts where guide_id = $1`, [GUIDE_B])
  check('Guide başqa bələdçinin çıxarışını görmür', r.rows.length === 0)

  await asUser(OWNER_A)
  r = await db.query(`select id from public.transactions where business_id = $1`, [BIZ_B])
  check('Business başqa mağazanın əməliyyatlarını görmür', r.rows.length === 0)
  const hijack = await db.query(
    `update public.businesses set name = 'Hacked' where id = $1 returning id`,
    [BIZ_B],
  )
  check('Business başqa mağazanın məlumatını dəyişə bilmir (0 sətir)', hijack.rows.length === 0)
  r = await db.query(`select name from public.businesses where id = $1`, [BIZ_B])
  check('Başqa mağazanın adı dəyişmədi', r.rows[0]?.name === 'Store B')
  await expectFail(
    'Business admin RPC-lərini çağıra bilmir',
    `select public.admin_set_role($1, 'admin')`,
    [GUIDE_A],
    /Super Admin/i,
  )

  // ---------------- 8. Audit qeydləri dəyişməzdir ----------------
  await asUser(ADMIN)
  r = await db.query(`select count(*)::int n from public.security_audit_log where table_name = 'profiles'`)
  check('Rol dəyişiklikləri təhlükəsizlik auditinə yazıldı', r.rows[0]?.n > 0)
  r = await db.query(`select count(*)::int n from public.security_audit_log where table_name = 'commission_rules'`)
  check('Komissiya dəyişiklikləri auditə yazıldı', r.rows[0]?.n > 0)
  await expectFail(
    'Admin audit qeydini dəyişə bilmir',
    `update public.security_audit_log set action = 'x'`,
    [],
    /permission denied|icazə/i,
  )
  await expectFail(
    'Admin audit qeydini silə bilmir',
    `delete from public.security_audit_log`,
    [],
    /permission denied|icazə/i,
  )

  // ---------------- 9. Hesabın silinməsi qaydaları qalır ----------------
  await asUser(GUIDE_B)
  await ok('İstifadəçi öz hesabını silir (delete_my_account işləyir)', `select public.delete_my_account()`)
  await asPostgres()
  r = await db.query(`select id from public.profiles where id = $1`, [GUIDE_B])
  check('Silinmiş istifadəçinin profili yoxdur', r.rows.length === 0)
  await asUser(SUPER1)
  await expectFail(
    'Super Admin öz hesabını RPC ilə silə bilmir',
    `select public.admin_delete_account($1)`,
    [SUPER1],
    /Öz hesabınızı/i,
  )
} catch (e) {
  failures++
  console.error('TEST XƏTASI:', e)
}

console.log(`\nNəticə: ${passes} PASS, ${failures} FAIL`)
process.exit(failures ? 1 : 0)
