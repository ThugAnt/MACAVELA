// ============================================================
// MACAVELA — Telefon OTP / bərpa SQL testləri (PGlite)
//
// İşə salma:
//   mkdir -p .tmp_pg && cd .tmp_pg && npm init -y && npm i @electric-sql/pglite
//   cd .. && node supabase/tests/phone_otp_test.mjs
//
// Yoxlanan ssenarilər:
//   1. Düzgün telefon + düzgün OTP yolu (challenge, attempt, verified).
//   2. Səhv OTP cəhdlərinin sayılması və 5 cəhd limiti.
//   3. Vaxtı bitmiş OTP-nin rədd edilməsi və yenidən göndərmə.
//   4. 60 saniyəlik təkrar SMS limiti.
//   5. Təsdiqlənməmiş telefonla bərpanın mümkün olmaması.
//   6. Başqa istifadəçinin hesab kodu / məlumatının qaytarılmaması.
//   7. `profiles.phone_verified` dəyərini client-in dəyişə bilməməsi.
//   8. RLS: anon/authenticated OTP cədvəlinə çıxışının olmaması.
// ============================================================

import { readFileSync } from 'node:fs'
import { createRequire } from 'node:module'

const require = createRequire(import.meta.url)
const { PGlite } = require('../../.tmp_pg/node_modules/@electric-sql/pglite')

const ADMIN = '00000000-0000-0000-0000-0000000000a1'
const GUIDE_A = '00000000-0000-0000-0000-0000000000a2'
const GUIDE_B = '00000000-0000-0000-0000-0000000000a3'

const migration = readFileSync(
  new URL('../migrations/20261225000001_phone_otp_recovery.sql', import.meta.url),
  'utf8',
)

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

create table auth.users (
  id uuid primary key,
  phone text,
  phone_confirmed_at timestamptz
);

create type public.user_role as enum ('guide', 'business', 'admin', 'super_admin');
create type public.account_status as enum ('active', 'disabled');
create type public.verification_status as enum ('pending', 'verified', 'rejected');

create table public.profiles (
  id uuid primary key,
  full_name text not null default '',
  phone text not null default '',
  email text not null default '',
  role public.user_role not null default 'guide',
  status public.account_status not null default 'active'
);

create table public.guides (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id),
  guide_code text not null default '',
  verification public.verification_status not null default 'pending'
);

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.role in ('admin', 'super_admin')
  );
$$;
grant execute on function public.is_admin() to authenticated;

alter table public.profiles enable row level security;
grant select, insert, update on public.profiles to authenticated;
create policy macavela_profiles_read on public.profiles
  for select to authenticated using (id = auth.uid() or public.is_admin());
create policy macavela_profiles_self_update on public.profiles
  for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

insert into auth.users (id, phone, phone_confirmed_at) values
  ('${GUIDE_A}', '+994501234567', now()),
  ('${GUIDE_B}', '+994551234567', now());

insert into public.profiles (id, full_name, phone, role) values
  ('${GUIDE_A}', 'Bələdçi A', '+994501234567', 'guide'),
  ('${GUIDE_B}', 'Bələdçi B', '+994551234567', 'guide');

insert into public.guides (user_id, guide_code, verification) values
  ('${GUIDE_A}', 'MAC-AAAAAA', 'verified'),
  ('${GUIDE_B}', 'MAC-BBBBBB', 'verified');
`

let pass = 0
let fail = 0

function check(name, condition, detail = '') {
  if (condition) {
    pass++
    console.log(`PASS: ${name}`)
  } else {
    fail++
    console.log(`FAIL: ${name}${detail ? ` — ${detail}` : ''}`)
  }
}

const db = new PGlite()
await db.exec(baseSchema)
await db.exec(migration)
await db.exec(migration) // idempotent

// 7. phone_verified yalnız server tərəfində dəyişir.
{
  await db.exec(`select set_config('request.jwt.claims', '{"sub":"${GUIDE_A}"}', false)`)
  let blocked = false
  try {
    await db.exec(
      `update public.profiles set phone_verified = true where id = '${GUIDE_A}'`,
    )
  } catch {
    blocked = true
  }
  check('Client profiles.phone_verified dəyişə bilmir', blocked)

  // Telefon dəyişəndə təsdiq sıfırlanır.
  await db.exec(`select set_config('request.jwt.claims', '', false)`)
  await db.exec(`update public.profiles set phone_verified = true where id = '${GUIDE_A}'`)
  await db.exec(`select set_config('request.jwt.claims', '{"sub":"${GUIDE_A}"}', false)`)
  await db.exec(`update public.profiles set phone = '0500000000' where id = '${GUIDE_A}'`)
  const r = await db.query(
    `select phone_verified from public.profiles where id = '${GUIDE_A}'`,
  )
  check('Telefon dəyişəndə təsdiq sıfırlanır', r.rows[0].phone_verified === false)

  // Insert zamanı client phone_verified=true yaza bilmir.
  await db.exec(`select set_config('request.jwt.claims', '', false)`)
  await db.exec(`delete from public.profiles where id = '${GUIDE_B}'`)
  await db.exec(`select set_config('request.jwt.claims', '{"sub":"${GUIDE_B}"}', false)`)
  await db.exec(
    `insert into public.profiles (id, full_name, phone, role, phone_verified)
     values ('${GUIDE_B}', 'Bələdçi B', '+994551234567', 'guide', true)`,
  )
  const r2 = await db.query(
    `select phone_verified from public.profiles where id = '${GUIDE_B}'`,
  )
  check('Client insert phone_verified=true yaza bilmir', r2.rows[0].phone_verified === false)

  // Server (auth.uid yoxdur) təsdiq edə bilər.
  await db.exec(`select set_config('request.jwt.claims', '', false)`)
  await db.exec(
    `update public.profiles set phone = '+994501234567', phone_verified = true where id = '${GUIDE_A}'`,
  )
  const r3 = await db.query(
    `select phone_verified from public.profiles where id = '${GUIDE_A}'`,
  )
  check('Server phone_verified=true təyin edə bilər', r3.rows[0].phone_verified === true)
}

// 5. Təsdiqlənməmiş telefon bərpada uyğun sayılmır.
{
  const r = await db.query(
    `select * from public.phone_identity_lookup('+994551234567')`,
  )
  check(
    'Təsdiqlənməmiş telefon bərpa üçün uyğun deyil',
    r.rows.length === 1 &&
      r.rows[0].phone_confirmed === true &&
      r.rows[0].phone_verified === false,
  )
  const rInvalid = await db.query(
    `select * from public.phone_identity_lookup('+994500000000')`,
  )
  check('Qeydiyyatsız nömrə tapılmır', rInvalid.rows.length === 0)
}

// 1 + 4. Düzgün telefon, göndərmə və 60 saniyə limiti.
{
  await db.query(
    `select * from public.phone_otp_begin('+994501234567', 'recover', null, 300, 60)`,
  )
  const first = (await db.query(
    `select public.phone_otp_begin('+994501234567', 'recover', null, 300, 60) as r`,
  )).rows[0].r
  check(
    '60 saniyə içində təkrar SMS bloklanır',
    first.ok === false && first.code === 'rate_limited' && first.retry_after > 0,
    JSON.stringify(first),
  )

  const other = (await db.query(
    `select public.phone_otp_begin('+994551234567', 'recover', null, 300, 60) as r`,
  )).rows[0].r
  check('Başqa nömrə limitdən təsirlənmir', other.ok === true)
}

// 2. Səhv OTP cəhdləri: 5 cəhd sonra blok.
{
  let last = null
  for (let i = 0; i < 5; i++) {
    last = (await db.query(
      `select public.phone_otp_attempt('+994501234567', 'recover') as r`,
    )).rows[0].r
  }
  check('5 cəhdə qədər icazə verilir', last.ok === true && last.attempts_left === 0)
  const sixth = (await db.query(
    `select public.phone_otp_attempt('+994501234567', 'recover') as r`,
  )).rows[0].r
  check(
    '5 cəhddən sonra OTP bloklanır',
    sixth.ok === false && sixth.code === 'too_many_attempts',
    JSON.stringify(sixth),
  )
}

// 3. Vaxtı bitmiş OTP rədd edilir, yenidən göndərmə mümkündür.
{
  const future = (await db.query(
    `select public.phone_otp_begin('+994551234567', 'recover', null, 300, -1) as r`,
  )).rows[0].r
  // SQL funksiyası cooldown-u 0-a endirir; aşağıda vaxtı əl ilə keçmiş edirik.
  check('Yeni OTP yaradıldı', future.ok === true, JSON.stringify(future))

  await db.exec(
    `update public.phone_otp_challenges
        set last_sent_at = now() - interval '2 minutes',
            expires_at = now() - interval '1 second'
      where phone = '+994551234567' and purpose = 'recover'`,
  )
  const expired = (await db.query(
    `select public.phone_otp_attempt('+994551234567', 'recover') as r`,
  )).rows[0].r
  check(
    'Vaxtı bitmiş OTP rədd edilir',
    expired.ok === false && expired.code === 'expired',
    JSON.stringify(expired),
  )
  const resend = (await db.query(
    `select public.phone_otp_begin('+994551234567', 'recover', null, 300, 60) as r`,
  )).rows[0].r
  check('Müddət bitdikdən sonra yenidən göndərmə mümkündür', resend.ok === true)

  // Uğurlu təsdiqdən sonra attempt işləyir və verified qeyd olunur.
  const okAttempt = (await db.query(
    `select public.phone_otp_attempt('+994551234567', 'recover') as r`,
  )).rows[0].r
  const marked = (await db.query(
    `select public.phone_otp_mark_verified('+994551234567', 'recover') as r`,
  )).rows[0].r
  check('Düzgün OTP yolu açıqdır və qeyd olunur', okAttempt.ok === true && marked === true)
}

// 6. Bərpa yalnız telefon sahibinin öz user_id-sini qaytarır.
{
  const r = await db.query(
    `select * from public.phone_identity_lookup('+994501234567')`,
  )
  check(
    'Telefon yalnız öz Auth istifadəçisini göstərir',
    r.rows.length === 1 && r.rows[0].user_id === GUIDE_A && r.rows[0].phone_verified === true,
  )
  const count = (await db.query(
    `select count(*)::int as c from public.phone_identity_lookup('+994501234567')`,
  )).rows[0].c
  check('Başqa istifadəçi nəticəyə düşmür', count === 1)
}

// 8. OTP cədvəli anon/authenticated üçün bağlıdır.
{
  const grants = (await db.query(
    `select grantee, privilege_type
       from information_schema.role_table_grants
      where table_name = 'phone_otp_challenges'
        and grantee in ('anon', 'authenticated', 'PUBLIC')`,
  )).rows
  check('OTP cədvəlinə anon/authenticated çıxışı yoxdur', grants.length === 0)

  const rls = (await db.query(
    `select relrowsecurity from pg_class where relname = 'phone_otp_challenges'`,
  )).rows[0].relrowsecurity
  check('OTP cədvəlində RLS aktivdir', rls === true)

  const exec = (await db.query(
    `select has_function_privilege('authenticated',
       'public.phone_otp_begin(text,text,uuid,integer,integer)', 'execute') as a,
       has_function_privilege('authenticated',
       'public.phone_identity_lookup(text)', 'execute') as b`,
  )).rows[0]
  check('Authenticated OTP funksiyalarını çağıra bilmir', exec.a === false && exec.b === false)
}

console.log(`\n${pass} PASS, ${fail} FAIL`)
await db.close()
process.exit(fail === 0 ? 0 : 1)
