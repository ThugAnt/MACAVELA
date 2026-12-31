// security_test.mjs ilə eyni baza sxemi (RBAC testləri üçün ortaq).
export function makeBaseSchema({ ADMIN, GUIDE_A, GUIDE_B, OWNER_A, OWNER_B, OWNER_C, BIZ_A, BIZ_B, BIZ_SELF, TX_B, TX_A_PENDING, TX_SELF, TX_B2, RR_B, RR_SELF, RR_A }) {
  return `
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
`;
}
