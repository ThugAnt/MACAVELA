-- ============================================================
-- MACAVELA — Supabase / PostgreSQL sxemi
-- Bu faylı Supabase panelində SQL Editor-ə yapışdırıb "Run" et.
-- Təkrar işə salmaq təhlükəsizdir (hər şey "if not exists" ilə).
-- ============================================================

create extension if not exists pgcrypto with schema extensions;

-- ------------------------------------------------------------
-- 1. Bələdçilər (tətbiqə daxil olan istifadəçilər)
-- ------------------------------------------------------------
create table if not exists public.guides (
  id            uuid primary key default gen_random_uuid(),
  identifier    text not null,
  full_name     text not null default '',
  password_hash text not null,
  role          text not null default 'guide' check (role in ('guide', 'admin')),
  active        boolean not null default true,
  created_at    timestamptz not null default now()
);

create unique index if not exists guides_identifier_key
  on public.guides (lower(identifier));

-- ------------------------------------------------------------
-- 2. Tərəfdaş mağazalar və onların məhsulları
-- ------------------------------------------------------------
create table if not exists public.businesses (
  id                 uuid primary key default gen_random_uuid(),
  name               text not null,
  category           text not null default '',
  address            text not null default '',
  latitude           double precision not null,
  longitude          double precision not null,
  -- Cari komissiya faizi. Hər çekə tətbiq olunan faiz çekin öz sətrində
  -- dondurulur (commission_percent_applied), yəni tarif dəyişsə də
  -- köhnə çeklərə təsir etmir.
  commission_percent numeric(5, 2) not null default 10.00
                     check (commission_percent >= 0 and commission_percent <= 100),
  commission_label   text not null default '',
  description        text not null default '',
  image_url          text not null default '',
  active             boolean not null default true,
  created_at         timestamptz not null default now()
);

create table if not exists public.business_products (
  id            uuid primary key default gen_random_uuid(),
  business_id   uuid not null references public.businesses(id) on delete cascade,
  name          text not null,
  description   text not null default '',
  price_qepik   bigint not null default 0 check (price_qepik >= 0),
  image_url     text not null default '',
  sales_count   integer not null default 0,
  created_at    timestamptz not null default now()
);

create index if not exists business_products_business_idx
  on public.business_products (business_id);

-- ------------------------------------------------------------
-- 3. Çeklər (tranzaksiyalar)
--    status: draft, pending, approved, rejected, paid, reversed, disputed
-- ------------------------------------------------------------
create table if not exists public.transactions (
  id                         uuid primary key default gen_random_uuid(),
  guide_id                   uuid not null references public.guides(id) on delete restrict,
  business_id                uuid not null references public.businesses(id) on delete restrict,
  status                     text not null default 'pending'
                             check (status in ('draft', 'pending', 'approved', 'rejected',
                                               'paid', 'reversed', 'disputed')),
  gross_qepik                bigint not null check (gross_qepik >= 0),
  commission_percent_applied numeric(5, 2),
  commission_qepik           bigint check (commission_qepik is null or commission_qepik >= 0),
  tourist_name               text not null default '',
  card_last8                 text not null default '' check (card_last8 ~ '^[0-9]{0,8}$'),
  reference                  text not null default '',
  note                       text not null default '',
  created_at                 timestamptz not null default now(),
  updated_at                 timestamptz not null default now()
);

create index if not exists transactions_guide_idx
  on public.transactions (guide_id, created_at desc);

-- Eyni bələdçi eyni çeki iki dəfə yaza bilməz.
create unique index if not exists transactions_reference_key
  on public.transactions (guide_id, reference) where reference <> '';

create table if not exists public.transaction_items (
  id               bigserial primary key,
  transaction_id   uuid not null references public.transactions(id) on delete cascade,
  name             text not null,
  quantity         integer not null default 1 check (quantity > 0),
  unit_price_qepik bigint not null default 0 check (unit_price_qepik >= 0)
);

create index if not exists transaction_items_transaction_idx
  on public.transaction_items (transaction_id);

-- ------------------------------------------------------------
-- 4. Nağdlaşdırma (payout) — hazırda yalnız baza səviyyəsində
-- ------------------------------------------------------------
create table if not exists public.payouts (
  id            uuid primary key default gen_random_uuid(),
  guide_id      uuid not null references public.guides(id) on delete restrict,
  amount_qepik  bigint not null check (amount_qepik > 0),
  status        text not null default 'requested'
                check (status in ('requested', 'processing', 'paid', 'failed')),
  method        text not null default 'bank',
  reference     text not null default '',
  created_at    timestamptz not null default now(),
  paid_at       timestamptz
);

create index if not exists payouts_guide_idx on public.payouts (guide_id, created_at desc);

-- ============================================================
-- 5. Funksiyalar
-- ============================================================

-- Yeni bələdçi yaratmaq. Parol bazada bcrypt ilə saxlanır.
-- Nümunə:  select public.create_guide('ali', 'gucluParol123', 'Əli Məmmədov');
create or replace function public.create_guide(
  p_identifier text,
  p_password   text,
  p_full_name  text default '',
  p_role       text default 'guide'
) returns uuid
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_id uuid;
begin
  if length(coalesce(p_password, '')) < 6 then
    raise exception 'Parol ən azı 6 simvol olmalıdır';
  end if;

  insert into public.guides (identifier, full_name, password_hash, role)
  values (lower(trim(p_identifier)), coalesce(p_full_name, ''),
          extensions.crypt(p_password, extensions.gen_salt('bf')), p_role)
  returning id into v_id;

  return v_id;
end;
$$;

-- Parolu dəyişmək.
create or replace function public.set_guide_password(
  p_identifier text,
  p_password   text
) returns boolean
language plpgsql
security definer
set search_path = public, extensions
as $$
begin
  update public.guides
     set password_hash = extensions.crypt(p_password, extensions.gen_salt('bf'))
   where lower(identifier) = lower(trim(p_identifier));
  return found;
end;
$$;

-- Girişi yoxlamaq. Yalnız server (service_role) çağıra bilər.
create or replace function public.verify_guide(
  p_identifier text,
  p_password   text
) returns table (id uuid, role text)
language sql
security definer
set search_path = public, extensions
as $$
  select g.id, g.role
    from public.guides g
   where lower(g.identifier) = lower(trim(p_identifier))
     and g.active
     and g.password_hash = extensions.crypt(p_password, g.password_hash)
   limit 1;
$$;

-- Balansı çeklərdən hesabla (heç bir yerdə "balans" saxlanmır).
create or replace function public.guide_balance(p_guide uuid)
returns table (
  total_earned_qepik bigint,
  available_qepik    bigint,
  pending_qepik      bigint,
  paid_qepik         bigint,
  cancelled_qepik    bigint
)
language sql
stable
security definer
set search_path = public
as $$
  select
    coalesce(sum(commission_qepik) filter (where status in ('approved', 'paid')), 0)::bigint,
    coalesce(sum(commission_qepik) filter (where status = 'approved'), 0)::bigint,
    coalesce(sum(commission_qepik) filter (where status = 'pending'), 0)::bigint,
    coalesce(sum(commission_qepik) filter (where status = 'paid'), 0)::bigint,
    coalesce(sum(commission_qepik) filter (where status in ('rejected', 'reversed', 'disputed')), 0)::bigint
  from public.transactions
  where guide_id = p_guide;
$$;

-- Admin: çeki təsdiqlə (və ya rədd et). Komissiya faizi bu anda dondurulur.
create or replace function public.review_transaction(
  p_id      uuid,
  p_approve boolean default true
) returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  v_percent numeric(5, 2);
  v_gross   bigint;
  v_status  text;
begin
  select coalesce(t.commission_percent_applied, b.commission_percent), t.gross_qepik, t.status
    into v_percent, v_gross, v_status
    from public.transactions t
    join public.businesses b on b.id = t.business_id
   where t.id = p_id;

  if v_status is null then
    raise exception 'Çek tapılmadı';
  end if;
  if v_status not in ('draft', 'pending', 'disputed') then
    raise exception 'Bu çek artıq yekunlaşıb (status: %)', v_status;
  end if;

  update public.transactions
     set status = case when p_approve then 'approved' else 'rejected' end,
         commission_percent_applied = v_percent,
         commission_qepik = round(v_gross * v_percent / 100)::bigint,
         updated_at = now()
   where id = p_id;

  return case when p_approve then 'approved' else 'rejected' end;
end;
$$;

-- Admin: ödənişi "paid" kimi işarələ.
create or replace function public.mark_transaction_paid(p_id uuid)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.transactions
     set status = 'paid', updated_at = now()
   where id = p_id and status = 'approved';
  return found;
end;
$$;

-- ============================================================
-- 6. Təhlükəsizlik
--    Bütün cədvəllər RLS ilə bağlıdır və heç bir siyasət yoxdur:
--    tətbiq bazaya birbaşa (anon açarı ilə) girə bilmir, yalnız
--    server funksiyası service_role ilə oxuyur/yazır.
-- ============================================================
alter table public.guides             enable row level security;
alter table public.businesses         enable row level security;
alter table public.business_products  enable row level security;
alter table public.transactions       enable row level security;
alter table public.transaction_items  enable row level security;
alter table public.payouts            enable row level security;

revoke all on public.guides            from anon, authenticated;
revoke all on public.businesses        from anon, authenticated;
revoke all on public.business_products from anon, authenticated;
revoke all on public.transactions      from anon, authenticated;
revoke all on public.transaction_items from anon, authenticated;
revoke all on public.payouts           from anon, authenticated;

revoke all on function public.create_guide(text, text, text, text) from public;
revoke all on function public.set_guide_password(text, text)       from public;
revoke all on function public.verify_guide(text, text)             from public;
revoke all on function public.guide_balance(uuid)                  from public;
revoke all on function public.review_transaction(uuid, boolean)    from public;
revoke all on function public.mark_transaction_paid(uuid)          from public;

grant execute on function public.create_guide(text, text, text, text) to service_role;
grant execute on function public.set_guide_password(text, text)       to service_role;
grant execute on function public.verify_guide(text, text)             to service_role;
grant execute on function public.guide_balance(uuid)                  to service_role;
grant execute on function public.review_transaction(uuid, boolean)    to service_role;
grant execute on function public.mark_transaction_paid(uuid)          to service_role;

grant select, insert, update on public.guides            to service_role;
grant select, insert, update on public.businesses        to service_role;
grant select, insert, update on public.business_products to service_role;
grant select, insert, update on public.transactions      to service_role;
grant select, insert, update on public.transaction_items to service_role;
grant select, insert, update on public.payouts           to service_role;
grant usage, select on sequence public.transaction_items_id_seq to service_role;
