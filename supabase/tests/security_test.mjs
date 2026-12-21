// ============================================================
// MACAVELA — Təhlükəsizlik testləri (PGlite / real PostgreSQL WASM)
//
// İşə salma:
//   mkdir -p .tmp_pg && cd .tmp_pg && npm init -y && npm i @electric-sql/pglite
//   cd .. && node supabase/tests/security_test.mjs
//
// Bu testlər Supabase-in `auth.uid()` funksiyasını stub edir və
// `supabase/migrations/20261218000001_security_hardening.sql` faylını
// real PostgreSQL mühitində (PGlite) tətbiq edir. RLS, trigger-lər,
// RPC-lər və audit/ledger davranışı yoxlanılır.
// ============================================================

import { readFileSync } from 'node:fs'
import { createRequire } from 'node:module'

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

const migration = [
  '../migrations/20261218000001_security_hardening.sql',
  '../migrations/20261221000001_fix_transaction_status_cast.sql',
].map((f) => readFileSync(new URL(f, import.meta.url), 'utf8')).join('\n')

const baseSchema = `
create role anon nologin;
create role authenticated nologin;
create role service_role nologin bypassrls;
create schema if not exists auth;

create or replace function auth.uid()
returns uuid
language sql
stable
as $$
  select (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')::uuid
$$;

create table auth.users (id uuid primary key);

create type public.user_role as enum ('guide', 'business', 'admin', 'super_admin');
create type public.account_status as enum ('active', 'restricted', 'disabled');
create type public.business_status as enum ('pending', 'active', 'paused', 'disabled');
create type public.tx_status as enum ('draft', 'pending', 'approved', 'rejected', 'paid', 'reversed', 'disputed');
create type public.payout_status as enum ('requested', 'processing', 'paid', 'rejected');
create type public.entry_status as enum ('approved', 'cancelled');
create type public.verification_status as enum ('pending', 'verified', 'rejected');
create type public.commission_type as enum ('percent', 'fixed');

create table public.profiles (
  id uuid primary key,
  full_name text not null default '',
  phone text not null default '',
  email text not null default '',
  role public.user_role not null default 'guide',
  status public.account_status not null default 'active',
  created_at timestamptz not null default now(),
  avatar_url text not null default ''
);

create table public.guides (
  user_id uuid primary key,
  guide_code text not null default '',
  verification public.verification_status not null default 'pending',
  created_at timestamptz not null default now(),
  valid_until date
);

create table public.businesses (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  category text not null default '',
  city text not null default '',
  address text not null default '',
  latitude numeric not null default 0,
  longitude numeric not null default 0,
  phone text not null default '',
  description text not null default '',
  working_hours text not null default '',
  photo_url text not null default '',
  status public.business_status not null default 'active',
  created_at timestamptz not null default now(),
  image_url text not null default '',
  commission_percent numeric not null default 10,
  commission_label text not null default '',
  created_by uuid default auth.uid()
);

create table public.business_products (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  name text not null,
  description text not null default '',
  price_qepik bigint not null default 0,
  image_url text not null default '',
  sales_count integer not null default 0,
  created_at timestamptz not null default now(),
  price numeric
);

create table public.business_users (
  business_id uuid not null references public.businesses(id) on delete cascade,
  user_id uuid not null,
  permission text,
  created_at timestamptz not null default now(),
  primary key (business_id, user_id)
);

create table public.transactions (
  id uuid primary key default gen_random_uuid(),
  guide_id uuid not null,
  business_id uuid not null,
  gross_amount numeric(12,2) not null default 0,
  eligible_amount numeric(12,2),
  currency text not null default 'AZN',
  status public.tx_status not null default 'pending',
  receipt_ref text not null default '',
  rule_id uuid,
  decided_by uuid,
  decided_at timestamptz,
  reject_reason text not null default '',
  created_at timestamptz not null default now(),
  tourist_name text not null default '',
  card_last8 text not null default '',
  updated_at timestamptz not null default now()
);

create table public.transaction_items (
  id bigserial primary key,
  transaction_id uuid not null references public.transactions(id) on delete cascade,
  name text not null,
  quantity integer not null default 1,
  unit_price_qepik bigint not null default 0,
  created_at timestamptz not null default now(),
  unit_price numeric
);

create table public.commission_rules (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null,
  type public.commission_type not null default 'percent',
  value numeric not null default 10,
  valid_from date,
  valid_to date,
  version integer not null default 1,
  is_active boolean not null default true,
  created_by uuid,
  created_at timestamptz not null default now(),
  label text not null default ''
);

create table public.commission_entries (
  id uuid primary key default gen_random_uuid(),
  transaction_id uuid not null,
  beneficiary_id uuid not null,
  amount numeric not null,
  currency text not null default 'AZN',
  status public.entry_status not null default 'approved',
  created_at timestamptz not null default now(),
  guide_id uuid,
  idempotency_key text
);

create table public.payouts (
  id uuid primary key default gen_random_uuid(),
  guide_id uuid not null,
  amount numeric,
  currency text not null default 'AZN',
  provider_ref text,
  status public.payout_status not null default 'requested',
  created_at timestamptz not null default now(),
  processed_at timestamptz
);

create table public.receipt_requests (
  id uuid primary key default gen_random_uuid(),
  guide_id uuid not null default auth.uid(),
  business_id uuid not null,
  guide_name text not null default '',
  fiscal_id text not null,
  amount numeric not null,
  receipt_image_url text not null default '',
  note text not null default '',
  status text not null default 'pending',
  reject_reason text not null default '',
  due_at timestamptz,
  decided_at timestamptz,
  paid_at timestamptz,
  completed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  guide_phone text not null default ''
);

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  title text not null default '',
  body text not null default '',
  kind text not null default '',
  ref_id uuid,
  read_at timestamptz,
  pushed_at timestamptz,
  created_at timestamptz not null default now()
);

create table public.admin_appeals (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid(),
  full_name text not null default '',
  message text not null,
  status text not null default 'pending',
  created_at timestamptz not null default now(),
  decided_at timestamptz,
  admin_reply text not null default ''
);

create table public.business_store_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  full_name text not null default '',
  note text not null default '',
  status text not null default 'pending',
  used boolean not null default false,
  created_at timestamptz not null default now(),
  decided_at timestamptz
);

create table public.guide_extension_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  full_name text not null default '',
  status text not null default 'pending',
  created_at timestamptz not null default now()
);

create table public.device_tokens (
  token text primary key,
  user_id uuid not null,
  platform text not null default 'android',
  updated_at timestamptz not null default now()
);

create view public.guide_balance with (security_invoker = on) as
with me as (
  select auth.uid() as uid
), earned as (
  select
    coalesce(sum(ce.amount) filter (where t.status = any (array['approved'::public.tx_status, 'paid'::public.tx_status])), 0::numeric) as total,
    coalesce(sum(ce.amount) filter (where t.status = any (array['reversed'::public.tx_status, 'rejected'::public.tx_status])), 0::numeric) as cancelled
  from public.commission_entries ce
  join public.transactions t on t.id = ce.transaction_id, me
  where t.guide_id = me.uid
), pend as (
  select count(*) as cnt, coalesce(sum(t.gross_amount), 0::numeric) as gross
  from public.transactions t, me
  where t.guide_id = me.uid and t.status = 'pending'::public.tx_status
), pay as (
  select
    coalesce(sum(p.amount) filter (where p.status = 'paid'::public.payout_status), 0::numeric) as paid,
    coalesce(sum(p.amount) filter (where p.status = any (array['requested'::public.payout_status, 'processing'::public.payout_status])), 0::numeric) as requested
  from public.payouts p, me
  where p.guide_id = me.uid
)
select
  me.uid as guide_id,
  earned.total as total_earned,
  pay.paid as paid_amount,
  pay.requested as requested_amount,
  earned.cancelled as cancelled_amount,
  pend.cnt as pending_count,
  pend.gross as pending_gross,
  (earned.total - pay.paid - pay.requested) as available_balance
from me, earned, pend, pay
where me.uid is not null;

grant usage on schema public to anon, authenticated, service_role;
grant usage on schema auth to anon, authenticated, service_role;
grant execute on function auth.uid() to public;
grant select on public.guide_balance to authenticated;

-- Fixture məlumatları (migration-dan əvvəl; created_by backfill yoxlanır)
insert into public.profiles (id, full_name, email, role, status) values
  ('${ADMIN}', 'Admin', 'admin@example.test', 'admin', 'active'),
  ('${GUIDE_A}', 'Guide A', 'a@example.test', 'guide', 'active'),
  ('${GUIDE_B}', 'Guide B', 'b@example.test', 'guide', 'active'),
  ('${OWNER_A}', 'Owner A', 'oa@example.test', 'business', 'active'),
  ('${OWNER_B}', 'Owner B', 'ob@example.test', 'business', 'active'),
  ('${OWNER_C}', 'Owner C', 'oc@example.test', 'business', 'active');

insert into public.guides (user_id, guide_code, verification) values
  ('${GUIDE_A}', 'MAC-AAAAAA', 'verified'),
  ('${GUIDE_B}', 'MAC-BBBBBB', 'verified');

insert into public.businesses (id, name, commission_percent) values
  ('${BIZ_A}', 'Store A', 10),
  ('${BIZ_B}', 'Store B', 10),
  ('${BIZ_SELF}', 'Store Self', 10);

insert into public.business_users (business_id, user_id) values
  ('${BIZ_A}', '${OWNER_A}'),
  ('${BIZ_B}', '${OWNER_B}'),
  ('${BIZ_SELF}', '${GUIDE_A}');

insert into public.transactions
  (id, guide_id, business_id, status, gross_amount, receipt_ref)
values
  ('${TX_B}', '${GUIDE_B}', '${BIZ_B}', 'approved', 100, 'REF-B-1'),
  ('${TX_A_PENDING}', '${GUIDE_A}', '${BIZ_A}', 'pending', 100, 'REF-A-1'),
  ('${TX_SELF}', '${GUIDE_A}', '${BIZ_SELF}', 'pending', 100, 'REF-SELF-1'),
  ('${TX_B2}', '${GUIDE_B}', '${BIZ_B}', 'pending', 100, 'REF-B-2');

insert into public.receipt_requests
  (id, guide_id, business_id, fiscal_id, amount, status)
values
  ('${RR_B}', '${GUIDE_B}', '${BIZ_B}', 'FISCAL-B-1', 50, 'pending'),
  ('${RR_SELF}', '${GUIDE_A}', '${BIZ_SELF}', 'FISCAL-SELF-1', 50, 'pending'),
  ('${RR_A}', '${GUIDE_B}', '${BIZ_A}', 'FISCAL-A-1', 50, 'pending');
`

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

try {
  await db.exec(baseSchema)
  await db.exec(migration)
  console.log('Migration tətbiq edildi.')

  // ---------------- 1. Başqa bələdçinin balansı / tranzaksiyaları ----------------
  await asUser(GUIDE_A)
  const balOther = await db.query('select * from public.guide_balance where guide_id = $1', [GUIDE_B])
  check('Guide A -> Guide B balansını görmür', balOther.rows.length === 0)
  const txOther = await db.query('select id from public.transactions where guide_id = $1', [GUIDE_B])
  check('Guide A Guide B tranzaksiyalarını görmür', txOther.rows.length === 0)
  const profOther = await db.query('select id from public.profiles where id = $1', [GUIDE_B])
  check('Guide A başqa profili görmür', profOther.rows.length === 0)
  const guideOther = await db.query('select user_id from public.guides where user_id = $1', [GUIDE_B])
  check('Guide A başqa bələdçi sətrini görmür', guideOther.rows.length === 0)
  const guideOwn = await db.query('select user_id from public.guides')
  check(
    'Guide A yalnız öz guides sətrini görür',
    guideOwn.rows.length === 1 && guideOwn.rows[0].user_id === GUIDE_A,
  )

  // ---------------- 2. Balans/komissiya manipulyasiyası ----------------
  const forged = await db.query(
    `insert into public.transactions
       (guide_id, business_id, status, gross_amount, eligible_amount, receipt_ref)
     values ($1, $2, 'approved', 100, 100, 'FORGED-1')
     returning status, eligible_amount`,
    [GUIDE_A, BIZ_A],
  )
  check(
    'Guide A forged status/eligible dəyərləri yaza bilmir (server sıfırlayır)',
    forged.rows[0].status === 'pending' && forged.rows[0].eligible_amount === null,
    JSON.stringify(forged.rows[0]),
  )
  await expectFail(
    'Guide A tranzaksiyanı yeniləyə bilmir',
    'update public.transactions set status = $1 where guide_id = $2',
    ['approved', GUIDE_A],
    /permission denied|icazə/i,
  )
  await expectFail(
    'Guide A öz rolunu admin edə bilmir',
    `update public.profiles set role = 'admin' where id = $1`,
    [GUIDE_A],
    /Rolu yalnız admin/,
  )
  await expectFail(
    'Yeni şəxs admin kimi profil yarada bilmir',
    `insert into public.profiles (id, role) values ('00000000-0000-0000-0000-0000000000ff', 'admin')`,
    [],
    /Admin rolunu yalnız admin|Profil yalnız öz/,
  )
  const roleAfter = await db.query('select role from public.profiles where id = $1', [GUIDE_A])
  check('Guide A rolu dəyişmədi', roleAfter.rows[0].role === 'guide')
  await db.query(`update public.guides set verification = 'rejected' where user_id = $1`, [GUIDE_A])
  await asPostgres()
  const verAfter = await db.query('select verification from public.guides where user_id = $1', [GUIDE_A])
  check('Guide A təsdiq statusunu dəyişə bilmir', verAfter.rows[0].verification === 'verified')

  // ---------------- 3. Komissiya faizi manipulyasiyası ----------------
  await asUser(OWNER_A)
  await expectFail(
    'Store A komissiya qaydası yarada bilmir',
    `insert into public.commission_rules (business_id, type, value) values ($1, 'percent', 99)`,
    [BIZ_A],
    /row-level security|policy/i,
  )
  await db.query('update public.businesses set commission_percent = 99 where id = $1', [BIZ_A])
  await asPostgres()
  const pct = await db.query('select commission_percent from public.businesses where id = $1', [BIZ_A])
  check('Store A mağaza komissiyasını dəyişə bilmir', Number(pct.rows[0].commission_percent) === 10)

  // ---------------- 4. Mağaza sahibi ilk mağazanı yarada və bağlaya bilir ----------------
  await asUser(OWNER_C)
  const newBiz = await db.query(
    `insert into public.businesses (name, latitude, longitude) values ('Owner C Store', 40.4, 49.8) returning id`,
  )
  const newBizId = newBiz.rows[0].id
  const link = await db.query(
    'insert into public.business_users (business_id, user_id) values ($1, $2) returning business_id',
    [newBizId, OWNER_C],
  )
  check('Mağaza sahibi ilk mağazanı yaradıb özünə bağlaya bilir', link.rows.length === 1)
  await expectFail(
    'Mağaza sahibi icazəsiz ikinci mağaza yarada bilmir',
    `insert into public.businesses (name, latitude, longitude) values ('Second', 40.4, 49.8)`,
    [],
    /row-level security|policy/i,
  )

  // ---------------- 5. Çek təsdiqi / sahiblik ----------------
  await asUser(OWNER_A)
  await expectFail(
    'Store A Store B çekini təsdiqləyə bilmir (receipt_request)',
    'select public.receipt_request_approve($1)',
    [RR_B],
    /mağazanıza aid deyil/,
  )
  const rrA = await db.query('select public.receipt_request_approve($1) as s', [RR_A])
  check('Store A öz çekini təsdiqlədi', rrA.rows[0].s === 'approved')
  await expectFail(
    'Təsdiqlənmiş çek təkrar təsdiqlənmir',
    'select public.receipt_request_approve($1)',
    [RR_A],
    /artıq yekunlaşıb/,
  )
  const actor = await asPostgres()
  const rrRow = await db.query('select decided_by, status from public.receipt_requests where id = $1', [RR_A])
  check('Çek qərarı aktoru yazıldı', rrRow.rows[0].decided_by === OWNER_A && rrRow.rows[0].status === 'approved')

  await asUser(GUIDE_A)
  await expectFail(
    'Bələdçi öz çekini təsdiqləyə bilmir',
    'select public.receipt_request_approve($1)',
    [RR_SELF],
    /Öz çekinizi/,
  )
  await expectFail(
    'Bələdçi öz tranzaksiyasını təsdiqləyə bilmir',
    'select public.approve_transaction($1, 100)',
    [TX_SELF],
    /Öz çekinizi/,
  )

  // ---------------- 6. Təkrar çek / replay ----------------
  await asUser(GUIDE_A)
  await db.query(
    `insert into public.receipt_requests (guide_id, business_id, fiscal_id, amount)
     values ($1, $2, 'FISCAL-DUP-1', 25)`,
    [GUIDE_A, BIZ_B],
  )
  await expectFail(
    'Eyni fiskal ID ikinci dəfə qəbul edilmir',
    `insert into public.receipt_requests (guide_id, business_id, fiscal_id, amount)
     values ($1, $2, 'FISCAL-DUP-1', 25)`,
    [GUIDE_A, BIZ_B],
    /duplicate|unique|artıq/i,
  )
  await expectFail(
    'Eyni qəbz nömrəsi ilə ikinci tranzaksiya yazılmır',
    `insert into public.transactions (guide_id, business_id, gross_amount, receipt_ref)
     values ($1, $2, 50, 'REF-A-1')`,
    [GUIDE_A, BIZ_A],
    /duplicate|unique|artıq/i,
  )

  // ---------------- 7. Mağaza sahibi başqa mağazanın tranzaksiyasını təsdiqləyə bilmir ----------------
  await asUser(OWNER_A)
  await expectFail(
    'Store A Store B tranzaksiyasını təsdiqləyə bilmir',
    'select public.approve_transaction($1, 100)',
    [TX_B2],
    /icazəniz yoxdur/,
  )

  // ---------------- 8. Komissiya təsdiqi, ledger, replay ----------------
  const approved = await db.query('select public.approve_transaction($1, 100) as s', [TX_A_PENDING])
  check('Store A öz tranzaksiyasını təsdiqlədi', approved.rows[0].s === 'approved')
  await expectFail(
    'Təsdiqlənmiş tranzaksiya təkrar təsdiqlənmir',
    'select public.approve_transaction($1, 100)',
    [TX_A_PENDING],
    /artıq yekunlaşıb/,
  )
  await asPostgres()
  const txRow = await db.query(
    'select status, eligible_amount from public.transactions where id = $1',
    [TX_A_PENDING],
  )
  const ceRow = await db.query(
    'select amount, status from public.commission_entries where transaction_id = $1',
    [TX_A_PENDING],
  )
  check(
    'Komissiya serverdə hesablandı (100 AZN * 10% = 10 AZN)',
    txRow.rows[0].status === 'approved' &&
      Number(txRow.rows[0].eligible_amount) === 100 &&
      ceRow.rows.length === 1 &&
      Number(ceRow.rows[0].amount) === 10,
    JSON.stringify({ tx: txRow.rows[0], ce: ceRow.rows[0] }),
  )
  const ledgerCount = await db.query(
    `select count(*)::int as c from public.financial_ledger where transaction_id = $1 and entry_type = 'commission'`,
    [TX_A_PENDING],
  )
  check('Komissiya üçün bir ledger yazısı var', ledgerCount.rows[0].c === 1)
  const ceCount = await db.query(
    'select count(*)::int as c from public.commission_entries where transaction_id = $1',
    [TX_A_PENDING],
  )
  check('Komissiya entries bir dəfə yazıldı', ceCount.rows[0].c === 1)
  await asUser(GUIDE_A)
  await expectFail(
    'Ledger yazısını dəyişmək mümkün deyil',
    `update public.financial_ledger set amount_qepik = 1 where transaction_id = $1`,
    [TX_A_PENDING],
    /permission denied|icazə/i,
  )
  await expectFail(
    'commission_entries dəyişdirilə bilməz',
    `update public.commission_entries set amount = 999 where transaction_id = $1`,
    [TX_A_PENDING],
    /dəyişdirilə|permission denied/i,
  )
  await asPostgres()

  // ---------------- 9. Payout limiti ----------------
  await asUser(GUIDE_A)
  const bal = await db.query('select available_balance from public.guide_balance')
  check('Guide A balansı 10 AZN-dir', Number(bal.rows[0]?.available_balance) === 10, JSON.stringify(bal.rows[0]))
  await expectFail(
    'Balansdan çox payout yazılmır',
    `insert into public.payouts (guide_id, amount, status) values ($1, 100, 'requested')`,
    [GUIDE_A],
    /balansdan böyükdür/,
  )
  await db.query(`insert into public.payouts (guide_id, amount, status) values ($1, 5, 'requested')`, [GUIDE_A])
  await expectFail(
    'Gözləyən payout nəzərə alınır (ikinci payout 6 AZN keçir)',
    `insert into public.payouts (guide_id, amount, status) values ($1, 6, 'requested')`,
    [GUIDE_A],
    /balansdan böyükdür/,
  )
  await asPostgres()
  const payoutLedger = await db.query(
    `select count(*)::int as c, coalesce(sum(amount_qepik), 0)::bigint as total
       from public.financial_ledger where guide_id = $1 and entry_type = 'payout_request'`,
    [GUIDE_A],
  )
  check(
    'Payout ledger yazısı yarandı (5 AZN = -500 qəpik)',
    payoutLedger.rows[0].c === 1 && Number(payoutLedger.rows[0].total) === -500,
    JSON.stringify(payoutLedger.rows[0]),
  )

  // ---------------- 10. Anonim / token yoxdur ----------------
  await asAnon()
  await expectFail(
    'Anonim istifadəçi tranzaksiyaları oxuya bilmir',
    'select * from public.transactions',
    [],
    /permission denied|icazə/i,
  )
  await expectFail(
    'Anonim istifadəçi profilləri oxuya bilmir',
    'select * from public.profiles',
    [],
    /permission denied|icazə/i,
  )
  await expectFail(
    'Anonim istifadəçi çek təsdiqləyə bilmir',
    'select public.receipt_request_approve($1)',
    [RR_A],
    /permission denied|icazə/i,
  )
  await asUser(GUIDE_A)
  await db.exec(`select set_config('request.jwt.claims', '', false);`)
  const noClaimTx = await db.query('select id from public.transactions')
  const noClaimProf = await db.query('select id from public.profiles')
  check('Etibarsız/boş token heç nə görmür', noClaimTx.rows.length === 0 && noClaimProf.rows.length === 0)

  // ---------------- 11. Audit log ----------------
  await asUser(GUIDE_A)
  const auditGuide = await db.query('select count(*)::int as c from public.security_audit_log')
  check('Adi istifadəçi audit logu görmür', auditGuide.rows[0].c === 0)
  await asUser(ADMIN)
  const auditAdmin = await db.query('select count(*)::int as c from public.security_audit_log')
  check('Admin audit logu görür', auditAdmin.rows[0].c > 0)
  await asPostgres()

  // ---------------- 12. Admin qərarı və audit ----------------
  await asUser(ADMIN)
  const adminUpdate = await db.query(
    `update public.profiles set role = 'business' where id = $1 returning role`,
    [GUIDE_B],
  )
  check('Admin rolu dəyişə bilir', adminUpdate.rows[0]?.role === 'business')
  await asPostgres()
  const auditAdminAct = await db.query(
    `select count(*)::int as c from public.security_audit_log where table_name = 'profiles' and action = 'update:profiles' and actor_id = $1`,
    [ADMIN],
  )
  check('Admin əməliyyatı auditə yazıldı', auditAdminAct.rows[0].c > 0)

  console.log(`\nNəticə: ${passes} PASS, ${failures} FAIL`)
} catch (e) {
  failures++
  console.error('TEST HARNESS XƏTASI:', e)
} finally {
  await db.close()
}

process.exit(failures === 0 ? 0 : 1)
