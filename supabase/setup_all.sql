-- MACAVELA - tam qurulum (bir defe ise salinir)
create extension if not exists pgcrypto with schema extensions;

create table if not exists public.guides (
  id uuid primary key default gen_random_uuid(),
  identifier text not null,
  full_name text not null default '',
  password_hash text not null,
  role text not null default 'guide' check (role in ('guide','admin')),
  active boolean not null default true,
  created_at timestamptz not null default now()
);
create unique index if not exists guides_identifier_key on public.guides (lower(identifier));

create table if not exists public.businesses (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  category text not null default '',
  address text not null default '',
  latitude double precision not null,
  longitude double precision not null,
  commission_percent numeric(5,2) not null default 10.00
    check (commission_percent >= 0 and commission_percent <= 100),
  commission_label text not null default '',
  description text not null default '',
  image_url text not null default '',
  active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.business_products (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses(id) on delete cascade,
  name text not null,
  description text not null default '',
  price_qepik bigint not null default 0 check (price_qepik >= 0),
  image_url text not null default '',
  sales_count integer not null default 0,
  created_at timestamptz not null default now()
);
create index if not exists business_products_business_idx on public.business_products (business_id);

create table if not exists public.transactions (
  id uuid primary key default gen_random_uuid(),
  guide_id uuid not null references public.guides(id) on delete restrict,
  business_id uuid not null references public.businesses(id) on delete restrict,
  status text not null default 'pending'
    check (status in ('draft','pending','approved','rejected','paid','reversed','disputed')),
  gross_qepik bigint not null check (gross_qepik >= 0),
  commission_percent_applied numeric(5,2),
  commission_qepik bigint check (commission_qepik is null or commission_qepik >= 0),
  tourist_name text not null default '',
  card_last8 text not null default '' check (card_last8 ~ '^[0-9]{0,8}$'),
  reference text not null default '',
  note text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists transactions_guide_idx on public.transactions (guide_id, created_at desc);
create unique index if not exists transactions_reference_key
  on public.transactions (guide_id, reference) where reference <> '';

create table if not exists public.transaction_items (
  id bigserial primary key,
  transaction_id uuid not null references public.transactions(id) on delete cascade,
  name text not null,
  quantity integer not null default 1 check (quantity > 0),
  unit_price_qepik bigint not null default 0 check (unit_price_qepik >= 0)
);
create index if not exists transaction_items_transaction_idx on public.transaction_items (transaction_id);

create table if not exists public.payouts (
  id uuid primary key default gen_random_uuid(),
  guide_id uuid not null references public.guides(id) on delete restrict,
  amount_qepik bigint not null check (amount_qepik > 0),
  status text not null default 'requested'
    check (status in ('requested','processing','paid','failed')),
  method text not null default 'bank',
  reference text not null default '',
  created_at timestamptz not null default now(),
  paid_at timestamptz
);
create index if not exists payouts_guide_idx on public.payouts (guide_id, created_at desc);

-- Yeni beledci: select public.create_guide('ali','gucluParol123','Eli Memmedov');
create or replace function public.create_guide(
  p_identifier text, p_password text, p_full_name text default '', p_role text default 'guide'
) returns uuid language plpgsql security definer set search_path = public, extensions as $$
declare v_id uuid;
begin
  if length(coalesce(p_password,'')) < 6 then raise exception 'Parol en azi 6 simvol olmalidir'; end if;
  insert into public.guides (identifier, full_name, password_hash, role)
  values (lower(trim(p_identifier)), coalesce(p_full_name,''),
          extensions.crypt(p_password, extensions.gen_salt('bf')), p_role)
  returning id into v_id;
  return v_id;
end; $$;

create or replace function public.set_guide_password(p_identifier text, p_password text)
returns boolean language plpgsql security definer set search_path = public, extensions as $$
begin
  update public.guides set password_hash = extensions.crypt(p_password, extensions.gen_salt('bf'))
   where lower(identifier) = lower(trim(p_identifier));
  return found;
end; $$;

create or replace function public.verify_guide(p_identifier text, p_password text)
returns table (id uuid, role text) language sql security definer
set search_path = public, extensions as $$
  select g.id, g.role from public.guides g
   where lower(g.identifier) = lower(trim(p_identifier)) and g.active
     and g.password_hash = extensions.crypt(p_password, g.password_hash)
   limit 1;
$$;

create or replace function public.guide_balance(p_guide uuid)
returns table (total_earned_qepik bigint, available_qepik bigint, pending_qepik bigint,
               paid_qepik bigint, cancelled_qepik bigint)
language sql stable security definer set search_path = public as $$
  select
    coalesce(sum(commission_qepik) filter (where status in ('approved','paid')),0)::bigint,
    coalesce(sum(commission_qepik) filter (where status = 'approved'),0)::bigint,
    coalesce(sum(commission_qepik) filter (where status = 'pending'),0)::bigint,
    coalesce(sum(commission_qepik) filter (where status = 'paid'),0)::bigint,
    coalesce(sum(commission_qepik) filter (where status in ('rejected','reversed','disputed')),0)::bigint
  from public.transactions where guide_id = p_guide;
$$;

create or replace function public.review_transaction(p_id uuid, p_approve boolean default true)
returns text language plpgsql security definer set search_path = public as $$
declare v_percent numeric(5,2); v_gross bigint; v_status text;
begin
  select coalesce(t.commission_percent_applied, b.commission_percent), t.gross_qepik, t.status
    into v_percent, v_gross, v_status
    from public.transactions t join public.businesses b on b.id = t.business_id
   where t.id = p_id;
  if v_status is null then raise exception 'Cek tapilmadi'; end if;
  if v_status not in ('draft','pending','disputed') then
    raise exception 'Bu cek artiq yekunlasib (status: %)', v_status;
  end if;
  update public.transactions
     set status = case when p_approve then 'approved' else 'rejected' end,
         commission_percent_applied = v_percent,
         commission_qepik = round(v_gross * v_percent / 100)::bigint,
         updated_at = now()
   where id = p_id;
  return case when p_approve then 'approved' else 'rejected' end;
end; $$;

create or replace function public.mark_transaction_paid(p_id uuid)
returns boolean language plpgsql security definer set search_path = public as $$
begin
  update public.transactions set status = 'paid', updated_at = now()
   where id = p_id and status = 'approved';
  return found;
end; $$;

-- Tehlukesizlik: tetbiq bazaya birbasa gire bilmir, yalniz server (service_role)
alter table public.guides            enable row level security;
alter table public.businesses        enable row level security;
alter table public.business_products enable row level security;
alter table public.transactions      enable row level security;
alter table public.transaction_items enable row level security;
alter table public.payouts           enable row level security;

revoke all on public.guides, public.businesses, public.business_products,
  public.transactions, public.transaction_items, public.payouts from anon, authenticated;

revoke all on function public.create_guide(text,text,text,text) from public;
revoke all on function public.set_guide_password(text,text) from public;
revoke all on function public.verify_guide(text,text) from public;
revoke all on function public.guide_balance(uuid) from public;
revoke all on function public.review_transaction(uuid,boolean) from public;
revoke all on function public.mark_transaction_paid(uuid) from public;

grant execute on function public.create_guide(text,text,text,text) to service_role;
grant execute on function public.set_guide_password(text,text) to service_role;
grant execute on function public.verify_guide(text,text) to service_role;
grant execute on function public.guide_balance(uuid) to service_role;
grant execute on function public.review_transaction(uuid,boolean) to service_role;
grant execute on function public.mark_transaction_paid(uuid) to service_role;

grant select, insert, update on public.guides, public.businesses, public.business_products,
  public.transactions, public.transaction_items, public.payouts to service_role;
grant usage, select on sequence public.transaction_items_id_seq to service_role;

-- ================= NUMUNE MELUMATI =================
-- Demo hesab:  demo / demo1234
insert into public.guides (id, identifier, full_name, password_hash, role) values
  ('11111111-1111-4111-8111-111111111111','demo','Demo Beledci',
   extensions.crypt('demo1234', extensions.gen_salt('bf')),'guide')
on conflict do nothing;

insert into public.businesses
  (id,name,category,address,latitude,longitude,commission_percent,commission_label,description) values
  ('22222222-2222-4222-8222-222222222201','Caspian Coffee House','kafe',
   'Nizami kuc. 42, Baki',40.3720,49.8370,10.00,'10%','Seherin merkezinde seher qehvesi.'),
  ('22222222-2222-4222-8222-222222222202','Old City Souvenirs','suvenir',
   'Iceriseher, Boyuk Qala 18, Baki',40.3660,49.8350,12.50,'12.5%','El isi xalcalar ve suvenirler.'),
  ('22222222-2222-4222-8222-222222222203','Baku Carpet House','xalca',
   'Fuzuli kuc. 7, Baki',40.3770,49.8470,15.00,'15%','Enenevi ve muasir xalcalar.'),
  ('22222222-2222-4222-8222-222222222204','Nizami Street Restaurant','restoran',
   'Nizami kuc. 90, Baki',40.3775,49.8430,8.00,'8%','Milli metbex, axsam canli musiqi.'),
  ('22222222-2222-4222-8222-222222222205','Flame Towers Gift Shop','suvenir',
   'Flame Towers, Baki',40.3580,49.8270,10.00,'10%','Aciqcalar, maqnitler ve hediyyelikler.')
on conflict (id) do nothing;

insert into public.business_products (id,business_id,name,description,price_qepik,sales_count) values
  ('33333333-3333-4333-8333-333333333301','22222222-2222-4222-8222-222222222201','Azerbaycan qehvesi','Yerli denelerden',650,240),
  ('33333333-3333-4333-8333-333333333302','22222222-2222-4222-8222-222222222201','Paxlava desti','4 eded',900,160),
  ('33333333-3333-4333-8333-333333333303','22222222-2222-4222-8222-222222222202','El isi mis qab','Iceriseher ustalari',4500,35),
  ('33333333-3333-4333-8333-333333333304','22222222-2222-4222-8222-222222222202','Sebekeli yayliq','Pambiq, el naxisi',1800,90),
  ('33333333-3333-4333-8333-333333333305','22222222-2222-4222-8222-222222222203','Ipek xalca 2x3','Sirvan toxumasi',78000,12),
  ('33333333-3333-4333-8333-333333333306','22222222-2222-4222-8222-222222222203','Kicik xatire xalcasi','30x50 sm',6500,48),
  ('33333333-3333-4333-8333-333333333307','22222222-2222-4222-8222-222222222204','Qutab desti','4 nov, 8 eded',2200,300),
  ('33333333-3333-4333-8333-333333333308','22222222-2222-4222-8222-222222222204','Sebz kabab','Quzu eti ile',3400,210),
  ('33333333-3333-4333-8333-333333333309','22222222-2222-4222-8222-222222222205','Alov qulleleri maqneti','Metal, 3D',800,520),
  ('33333333-3333-4333-8333-333333333310','22222222-2222-4222-8222-222222222205','Baki aciqcalar desti','10 eded',700,410)
on conflict (id) do nothing;

insert into public.transactions
  (id,guide_id,business_id,status,gross_qepik,commission_percent_applied,
   commission_qepik,tourist_name,card_last8,reference,created_at) values
  ('44444444-4444-4444-8444-444444444401','11111111-1111-4111-8111-111111111111',
   '22222222-2222-4222-8222-222222222201','approved',25000,10.00,2500,
   'Anna Muller','12345678','CEK-DEMO-001',now() - interval '34 days'),
  ('44444444-4444-4444-8444-444444444402','11111111-1111-4111-8111-111111111111',
   '22222222-2222-4222-8222-222222222202','approved',12000,12.50,1500,
   'John Carter','87654321','CEK-DEMO-002',now() - interval '21 days'),
  ('44444444-4444-4444-8444-444444444403','11111111-1111-4111-8111-111111111111',
   '22222222-2222-4222-8222-222222222203','pending',48000,15.00,7200,
   'Fatima Aliyeva','11223344','CEK-DEMO-003',now() - interval '5 days'),
  ('44444444-4444-4444-8444-444444444404','11111111-1111-4111-8111-111111111111',
   '22222222-2222-4222-8222-222222222204','paid',30000,8.00,2400,
   'Marco Rossi','55667788','CEK-DEMO-004',now() - interval '62 days'),
  ('44444444-4444-4444-8444-444444444405','11111111-1111-4111-8111-111111111111',
   '22222222-2222-4222-8222-222222222205','rejected',9000,10.00,900,
   'Leyla Hesenova','99887766','CEK-DEMO-005',now() - interval '12 days'),
  ('44444444-4444-4444-8444-444444444406','11111111-1111-4111-8111-111111111111',
   '22222222-2222-4222-8222-222222222201','draft',6000,null,null,
   '','','',now() - interval '2 hours')
on conflict (id) do nothing;

insert into public.transaction_items (transaction_id,name,quantity,unit_price_qepik) values
  ('44444444-4444-4444-8444-444444444401','Azerbaycan qehvesi',2,650),
  ('44444444-4444-4444-8444-444444444401','Paxlava desti',1,900),
  ('44444444-4444-4444-8444-444444444402','Sebekeli yayliq',1,1800),
  ('44444444-4444-4444-8444-444444444403','Ipek xalca 2x3',1,78000),
  ('44444444-4444-4444-8444-444444444404','Qutab desti',2,2200),
  ('44444444-4444-4444-8444-444444444404','Sebz kabab',2,3400)
on conflict do nothing;
