-- ============================================================
-- MACAVELA — BÜTÜN SQL DÜZƏLİŞLƏRİ BİR FAYLDA
-- Supabase → SQL Editor → bütün mətni yapışdır → Run.
-- Təkrar işə salmaq təhlükəsizdir.
--
-- Bu fayl `fix_permissions.sql` və `security_fix.sql`-i əvəz edir.
-- Onları ayrıca işə salmaq lazım deyil.
-- ============================================================

-- ------------------------------------------------------------
-- A. Tətbiqin bazaya girişi (grant + RLS)
-- ------------------------------------------------------------
grant usage on schema public to anon, authenticated;

grant select on public.businesses to anon;
grant select on public.businesses, public.commission_rules to authenticated;
grant select on public.guides, public.profiles to authenticated;
grant select on public.business_users to authenticated;
grant select, insert on public.transactions to authenticated;
grant select on public.commission_entries to authenticated;
grant select, insert on public.payouts to authenticated;

alter table public.businesses enable row level security;
alter table public.commission_rules enable row level security;
alter table public.guides enable row level security;
alter table public.profiles enable row level security;
alter table public.business_users enable row level security;
alter table public.transactions enable row level security;
alter table public.commission_entries enable row level security;
alter table public.payouts enable row level security;

drop policy if exists macavela_businesses_read on public.businesses;
create policy macavela_businesses_read on public.businesses
  for select to authenticated using (true);

drop policy if exists macavela_businesses_anon_read on public.businesses;
create policy macavela_businesses_anon_read on public.businesses
  for select to anon using (true);

drop policy if exists macavela_rules_read on public.commission_rules;
create policy macavela_rules_read on public.commission_rules
  for select to authenticated using (true);

drop policy if exists macavela_business_users_own on public.business_users;
create policy macavela_business_users_own on public.business_users
  for select to authenticated using (user_id = auth.uid());

drop policy if exists macavela_entries_select on public.commission_entries;
create policy macavela_entries_select on public.commission_entries
  for select to authenticated using (
    transaction_id in (select t.id from public.transactions t)
  );

-- ============================================================
-- MACAVELA — SQL ilə həll olunan problemlərin düzəlişi (bir fayl)
-- Supabase → SQL Editor → bütün mətni yapışdır → Run.
-- Təkrar işə salmaq təhlükəsizdir.
--
-- Nəyi düzəldir:
--   1. Çekin sütun adları tətbiqə uyğunlaşdırılır
--      (gross_amount, eligible_amount, receipt_ref, reject_reason).
--      Köhnə sütunlar (gross_qepik, reference) qalır və sinxron saxlanılır.
--   2. Payout sütunu: amount (AZN) + amount_qepik (qəpik) sinxron.
--   3. approve_transaction / reject_transaction funksiyaları yaradılır.
--   4. profiles və guides üzərində açıq oxuma siyasəti bağlanır (yalnız özü + admin).
--   5. İstifadəçi öz rolunu "admin" etməsi və statusunu dəyişməsi bloklanır.
--   6. transactions / payouts üçün tələb olunan grant və RLS siyasətləri.
--   7. Görünüşlər (view) RLS-i keçmir: security_invoker = on
--      (Supabase "Security Definer View" xəbərdarlığı üçün).
--   8. Profil yazma: öz profili (insert/update) + admin yeniləməsi.
-- ============================================================

begin;

-- ------------------------------------------------------------
-- 0. Köməkçi funksiyalar
-- ------------------------------------------------------------
create or replace function public.macavela_col_exists(p_table text, p_column text)
returns boolean
language sql
stable
as $$
  select exists (
    select 1
      from information_schema.columns c
     where c.table_schema = 'public'
       and c.table_name   = p_table
       and c.column_name  = p_column
  );
$$;

grant execute on function public.macavela_col_exists(text, text) to authenticated;

-- Admin rolu profildən gəlir (əvvəlki fayllar işlədilməyibsə də mövcud olsun).
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
      from public.profiles p
     where p.id = auth.uid()
       and p.role in ('admin', 'super_admin')
  );
$$;

grant execute on function public.is_admin() to authenticated;

-- ------------------------------------------------------------
-- 1. transactions cədvəli: sütunların uyğunlaşdırılması
-- ------------------------------------------------------------
create table if not exists public.transactions (
  id                         uuid primary key default gen_random_uuid(),
  guide_id                   uuid not null,
  business_id                uuid not null,
  status                     text not null default 'pending',
  gross_amount               numeric(12, 2) not null default 0,
  eligible_amount            numeric(12, 2),
  commission_percent_applied numeric(5, 2),
  commission_qepik           bigint,
  receipt_ref                text not null default '',
  reject_reason              text not null default '',
  tourist_name               text not null default '',
  card_last8                 text not null default '',
  note                       text not null default '',
  created_at                 timestamptz not null default now(),
  updated_at                 timestamptz not null default now()
);

alter table public.transactions
  add column if not exists gross_amount    numeric(12, 2),
  add column if not exists eligible_amount numeric(12, 2),
  add column if not exists receipt_ref     text not null default '',
  add column if not exists reject_reason   text not null default '',
  add column if not exists updated_at      timestamptz not null default now();

-- Köhnə sütunlar qalır, amma məcburi olmamalıdır.
do $$
begin
  if public.macavela_col_exists('transactions', 'gross_qepik') then
    execute 'alter table public.transactions alter column gross_qepik drop not null';
  end if;
  if public.macavela_col_exists('transactions', 'reference') then
    execute 'alter table public.transactions alter column reference drop not null';
  end if;
end $$;

-- Köhnə və yeni sütunları iki istiqamətdə sinxron saxlayır.
create or replace function public.macavela_sync_tx_money()
returns trigger
language plpgsql
as $$
declare
  j jsonb := to_jsonb(new);
begin
  -- AZN (gross_amount) <-> qəpik (gross_qepik)
  if j ? 'gross_amount' and j ? 'gross_qepik' then
    if (j ->> 'gross_amount') is null and (j ->> 'gross_qepik') is not null then
      j := jsonb_set(j, '{gross_amount}',
                     to_jsonb(round((j ->> 'gross_qepik')::numeric / 100, 2)));
      new := jsonb_populate_record(new, j);
    elsif (j ->> 'gross_qepik') is null and (j ->> 'gross_amount') is not null then
      j := jsonb_set(j, '{gross_qepik}',
                     to_jsonb(round((j ->> 'gross_amount')::numeric * 100)));
      new := jsonb_populate_record(new, j);
    end if;
  end if;

  -- receipt_ref <-> reference
  j := to_jsonb(new);
  if j ? 'receipt_ref' and j ? 'reference' then
    if coalesce(j ->> 'receipt_ref', '') = '' and coalesce(j ->> 'reference', '') <> '' then
      new.receipt_ref := j ->> 'reference';
    elsif coalesce(j ->> 'reference', '') = '' and coalesce(j ->> 'receipt_ref', '') <> '' then
      new.reference := j ->> 'receipt_ref';
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists macavela_sync_tx_money on public.transactions;
create trigger macavela_sync_tx_money
  before insert or update on public.transactions
  for each row execute function public.macavela_sync_tx_money();

-- Mövcud köhnə sətirləri doldur (əgər dəyər boşdursa).
do $$
begin
  if public.macavela_col_exists('transactions', 'gross_qepik') then
    execute 'update public.transactions
                set gross_amount = round(gross_qepik::numeric / 100, 2)
              where gross_amount is null';
  end if;
  if public.macavela_col_exists('transactions', 'reference') then
    execute $q$update public.transactions
                 set receipt_ref = reference
               where coalesce(receipt_ref, '') = ''
                 and coalesce(reference, '') <> ''$q$;
  end if;
end $$;

-- Eyni bələdçi eyni çek nömrəsini iki dəfə yaza bilməz.
do $$
begin
  begin
    execute format(
      'create unique index if not exists transactions_guide_ref_key
         on public.transactions (guide_id, receipt_ref)
       where receipt_ref <> %L', '');
  exception when others then
    raise notice 'Təkrar çek indeksi yaradılmadı (köhnə təkrar sətirlər var): %', sqlerrm;
  end;
end $$;

create index if not exists transactions_guide_idx
  on public.transactions (guide_id, created_at desc);

create index if not exists transactions_business_idx
  on public.transactions (business_id, created_at desc);

-- ------------------------------------------------------------
-- 2. payouts cədvəli: amount (AZN) + amount_qepik (qəpik)
-- ------------------------------------------------------------
create table if not exists public.payouts (
  id           uuid primary key default gen_random_uuid(),
  guide_id     uuid not null,
  amount       numeric(12, 2) not null default 0,
  status       text not null default 'requested',
  method       text not null default 'bank',
  reference    text not null default '',
  created_at   timestamptz not null default now(),
  paid_at      timestamptz
);

alter table public.payouts
  add column if not exists amount numeric(12, 2);

do $$
begin
  if public.macavela_col_exists('payouts', 'amount_qepik') then
    execute 'alter table public.payouts alter column amount_qepik drop not null';
  end if;
end $$;

create or replace function public.macavela_sync_payout_money()
returns trigger
language plpgsql
as $$
declare
  j jsonb := to_jsonb(new);
begin
  if j ? 'amount' and j ? 'amount_qepik' then
    if (j ->> 'amount') is null and (j ->> 'amount_qepik') is not null then
      j := jsonb_set(j, '{amount}',
                     to_jsonb(round((j ->> 'amount_qepik')::numeric / 100, 2)));
      new := jsonb_populate_record(new, j);
    elsif (j ->> 'amount_qepik') is null and (j ->> 'amount') is not null then
      j := jsonb_set(j, '{amount_qepik}',
                     to_jsonb(round((j ->> 'amount')::numeric * 100)));
      new := jsonb_populate_record(new, j);
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists macavela_sync_payout_money on public.payouts;
create trigger macavela_sync_payout_money
  before insert or update on public.payouts
  for each row execute function public.macavela_sync_payout_money();

-- ------------------------------------------------------------
-- 3. Çekin təsdiqi və rəddi (tətbiqin çağırdığı funksiyalar)
--    Tətbiq: rpc('approve_transaction', {p_tx, p_eligible})
--            rpc('reject_transaction',  {p_tx, p_reason})
--    İcazə: admin və ya çekin mağazasının sahibi.
-- ------------------------------------------------------------
-- Canlı bazada eyni adlı funksiya başqa tip qaytarırsa, onu silmək lazımdır.
do $$
declare
  r record;
begin
  for r in
    select format('%I.%I(%s)', n.nspname, p.proname,
                  pg_get_function_identity_arguments(p.oid)) as sig
      from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public'
       and p.proname in ('approve_transaction', 'reject_transaction')
  loop
    begin
      execute format('drop function %s', r.sig);
      raise notice 'Köhnə funksiya silindi: %', r.sig;
    exception when others then
      raise notice 'Funksiya silinmədi: % — %', r.sig, sqlerrm;
    end;
  end loop;
end $$;

create or replace function public.approve_transaction(
  p_tx       uuid,
  p_eligible numeric default null
) returns text
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_business uuid;
  v_status   text;
  v_gross    numeric;
  v_eligible numeric;
  v_percent  numeric;
  v_rule_type text;
  v_rule_value numeric;
  v_rule_sql text;
  v_commission bigint;
  v_sets     text := '';
  v_key      text;
  v_cast     text;
  v_count integer;
  j          jsonb;
begin
  select t.business_id, t.status
    into v_business, v_status
    from public.transactions t
   where t.id = p_tx;

  if v_status is null then
    raise exception 'Çek tapılmadı';
  end if;

  if not (public.is_admin() or exists (
      select 1 from public.business_users bu
       where bu.business_id = v_business
         and bu.user_id = auth.uid()
  )) then
    raise exception 'Bu çek üçün icazəniz yoxdur';
  end if;

  if v_status not in ('draft', 'pending', 'disputed') then
    raise exception 'Bu çek artıq yekunlaşıb (status: %)', v_status;
  end if;

  select t.gross_amount into v_gross from public.transactions t where t.id = p_tx;
  if v_gross is null and public.macavela_col_exists('transactions', 'gross_qepik') then
    execute 'select round(gross_qepik::numeric / 100, 2) from public.transactions where id = $1'
      into v_gross using p_tx;
  end if;

  v_eligible := coalesce(p_eligible, v_gross, 0);
  if v_gross is null or v_gross <= 0 then
    raise exception 'Çekin məbləği düzgün deyil';
  end if;
  if v_eligible <= 0 or v_eligible > v_gross then
    raise exception 'Hesaba alınan məbləğ çek məbləğindən böyük və ya sıfır ola bilməz';
  end if;

  -- Komissiya faizi: aktiv komissiya qaydası, yoxdursa mağazanın faizi.
  if to_regclass('public.commission_rules') is not null then
    v_rule_sql := 'select r.type, r.value::numeric
                     from public.commission_rules r
                    where r.business_id = $1 and r.is_active';
    if public.macavela_col_exists('commission_rules', 'valid_from') then
      v_rule_sql := v_rule_sql || ' and (r.valid_from is null or r.valid_from <= now())';
    end if;
    if public.macavela_col_exists('commission_rules', 'valid_to') then
      v_rule_sql := v_rule_sql || ' and (r.valid_to is null or r.valid_to >= now())';
    end if;
    v_rule_sql := v_rule_sql || ' order by r.version desc nulls last limit 1';
    execute v_rule_sql into v_rule_type, v_rule_value using v_business;
  end if;
  if v_rule_value is null then
    select b.commission_percent into v_percent
      from public.businesses b where b.id = v_business;
  else
    v_percent := v_rule_value;
  end if;
  v_percent := coalesce(v_percent, 10);
  if v_percent < 0 then
    raise exception 'Komissiya dəyəri düzgün deyil';
  end if;
  if coalesce(v_rule_type, 'percent') = 'fixed' then
    v_commission := round(v_percent * 100)::bigint;
  else
    if v_percent > 100 then
      raise exception 'Komissiya faizi 100%%-dən böyük ola bilməz';
    end if;
    v_commission := round(v_eligible * v_percent)::bigint;
  end if;

  j := jsonb_build_object(
    'status',                     'approved',
    'eligible_amount',            v_eligible,
    'commission_percent_applied', v_percent,
    'commission_qepik',           v_commission,
    'updated_at',                 now()
  );

  for v_key in select * from jsonb_object_keys(j) loop
    if public.macavela_col_exists('transactions', v_key) then
      v_cast := case
                  when v_key in ('eligible_amount', 'commission_percent_applied') then 'numeric'
                  when v_key = 'commission_qepik' then 'bigint'
                  when v_key = 'updated_at' then 'timestamptz'
                  else 'text'
                end;
      v_sets := v_sets || format('%I = ($2 ->> %L)::%s, ', v_key, v_key, v_cast);
    end if;
  end loop;
  v_sets := rtrim(v_sets, ', ');
  if v_sets = '' then
    raise exception 'transactions cədvəlində yazılacaq sütun yoxdur';
  end if;

  execute format('update public.transactions set %s
                   where id = $1
                     and status in (''draft'', ''pending'', ''disputed'')', v_sets)
    using p_tx, j;
  get diagnostics v_count = row_count;
  if v_count <> 1 then
    raise exception 'Bu çek artıq yekunlaşıb';
  end if;

  return 'approved';
end;
$$;

create or replace function public.reject_transaction(
  p_tx     uuid,
  p_reason text default ''
) returns text
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_business uuid;
  v_status   text;
  v_sets     text := '';
  v_key      text;
  v_count integer;
  j          jsonb;
begin
  select t.business_id, t.status
    into v_business, v_status
    from public.transactions t
   where t.id = p_tx;

  if v_status is null then
    raise exception 'Çek tapılmadı';
  end if;

  if not (public.is_admin() or exists (
      select 1 from public.business_users bu
       where bu.business_id = v_business
         and bu.user_id = auth.uid()
  )) then
    raise exception 'Bu çek üçün icazəniz yoxdur';
  end if;

  if v_status not in ('draft', 'pending', 'disputed') then
    raise exception 'Bu çek artıq yekunlaşıb (status: %)', v_status;
  end if;

  j := jsonb_build_object(
    'status',        'rejected',
    'reject_reason', coalesce(btrim(p_reason), ''),
    'updated_at',    now()
  );

  for v_key in select * from jsonb_object_keys(j) loop
    if public.macavela_col_exists('transactions', v_key) then
      v_sets := v_sets || format(
        '%I = ($2 ->> %L)::%s, ',
        v_key, v_key,
        case when v_key = 'updated_at' then 'timestamptz' else 'text' end);
    end if;
  end loop;
  v_sets := rtrim(v_sets, ', ');
  if v_sets = '' then
    raise exception 'transactions cədvəlində yazılacaq sütun yoxdur';
  end if;

  execute format('update public.transactions set %s
                   where id = $1
                     and status in (''draft'', ''pending'', ''disputed'')', v_sets)
    using p_tx, j;
  get diagnostics v_count = row_count;
  if v_count <> 1 then
    raise exception 'Bu çek artıq yekunlaşıb';
  end if;

  return 'rejected';
end;
$$;

revoke all on function public.approve_transaction(uuid, numeric) from public;
revoke all on function public.reject_transaction(uuid, text) from public;
grant execute on function public.approve_transaction(uuid, numeric) to authenticated;
grant execute on function public.reject_transaction(uuid, text) to authenticated;

-- ------------------------------------------------------------
-- 4. Profil: rolu və statusu yalnız admin dəyişir
--    (istifadəçi özünü admin edə bilməsin)
-- ------------------------------------------------------------
alter table public.profiles
  add column if not exists status text not null default 'active';

create or replace function public.macavela_guard_profile()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  -- Server tərəfi (SQL Editor, service_role) dəyişiklikləri keçir.
  if auth.uid() is null then
    return new;
  end if;

  if tg_op = 'INSERT' then
    if new.id is distinct from auth.uid() then
      raise exception 'Profil yalnız öz istifadəçiyə aid olmalıdır';
    end if;
    if new.role in ('admin', 'super_admin') and not public.is_admin() then
      raise exception 'Admin rolunu yalnız admin təyin edə bilər';
    end if;
    if coalesce(new.status, 'active') <> 'active' then
      raise exception 'Hesab statusunu yalnız admin təyin edə bilər';
    end if;
    return new;
  end if;

  if public.is_admin() then
    return new;
  end if;

  if new.role is distinct from old.role then
    if new.role in ('admin', 'super_admin') then
      raise exception 'Admin rolunu yalnız admin təyin edə bilər';
    end if;
    if new.role not in ('guide', 'business') then
      raise exception 'Yanlış rol: %', new.role;
    end if;
  end if;

  if new.status is distinct from old.status then
    raise exception 'Hesab statusunu yalnız admin dəyişə bilər';
  end if;

  return new;
end;
$$;

drop trigger if exists macavela_guard_profile on public.profiles;
create trigger macavela_guard_profile
  before insert or update on public.profiles
  for each row execute function public.macavela_guard_profile();

-- ------------------------------------------------------------
-- 5. Açıq oxuma siyasətlərini bağla (özü + admin)
-- ------------------------------------------------------------
alter table public.profiles enable row level security;
alter table public.guides enable row level security;

drop policy if exists macavela_profiles_read on public.profiles;
create policy macavela_profiles_read on public.profiles
  for select to authenticated
  using (id = auth.uid() or public.is_admin());

drop policy if exists macavela_guides_read on public.guides;
create policy macavela_guides_read on public.guides
  for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

-- ------------------------------------------------------------
-- 6. transactions və payouts: grant + RLS
-- ------------------------------------------------------------
alter table public.transactions enable row level security;
alter table public.payouts enable row level security;

grant select, insert on public.transactions to authenticated;
grant select, insert on public.payouts to authenticated;
grant select on public.business_users to authenticated;

drop policy if exists macavela_tx_select on public.transactions;
create policy macavela_tx_select on public.transactions
  for select to authenticated
  using (
    guide_id = auth.uid()
    or public.is_admin()
    or exists (
      select 1 from public.business_users bu
       where bu.business_id = transactions.business_id
         and bu.user_id = auth.uid()
    )
  );

drop policy if exists macavela_tx_insert on public.transactions;
create policy macavela_tx_insert on public.transactions
  for insert to authenticated
  with check (guide_id = auth.uid() and status = 'pending');

-- Statusu yalnız funksiyalar dəyişir: birbaşa update bağlıdır.
revoke update on public.transactions from authenticated;
revoke delete on public.transactions from authenticated;

drop policy if exists macavela_payouts_select on public.payouts;
create policy macavela_payouts_select on public.payouts
  for select to authenticated
  using (guide_id = auth.uid() or public.is_admin());

drop policy if exists macavela_payouts_insert on public.payouts;
create policy macavela_payouts_insert on public.payouts
  for insert to authenticated
  with check (guide_id = auth.uid() and status = 'requested');

-- ------------------------------------------------------------
-- 7. Görünüşlər: RLS-i keçməsin (security_invoker)
--    "Security Definer View" = view sahibinin icazəsi ilə işləyir və
--    RLS-i yan keçir. security_invoker = on bunu bağlayır.
-- ------------------------------------------------------------
do $$
declare
  r record;
begin
  for r in
    select c.oid::regclass as rel
      from pg_class c
      join pg_namespace n on n.oid = c.relnamespace
     where n.nspname = 'public'
       and c.relkind = 'v'
  loop
    begin
      execute format('alter view %s set (security_invoker = on)', r.rel);
      raise notice 'Görünüş düzəldildi: %', r.rel;
    exception when others then
      raise notice 'Görünüş düzəldilmədi: % — %', r.rel, sqlerrm;
    end;
    begin
      execute format('grant select on %s to authenticated', r.rel);
    exception when others then
      raise notice 'Grant verilmədi: % — %', r.rel, sqlerrm;
    end;
  end loop;
end $$;

-- ------------------------------------------------------------
-- 8. Profil yazma: istifadəçi öz profilini yarada və yeniləyə bilər.
--    Rolu və statusu yalnız admin dəyişir (guard trigger yoxlayır).
-- ------------------------------------------------------------
grant insert, update on public.profiles to authenticated;

drop policy if exists macavela_profiles_self_insert on public.profiles;
create policy macavela_profiles_self_insert on public.profiles
  for insert to authenticated
  with check (id = auth.uid());

drop policy if exists macavela_profiles_self_update on public.profiles;
create policy macavela_profiles_self_update on public.profiles
  for update to authenticated
  using (id = auth.uid())
  with check (id = auth.uid());

drop policy if exists macavela_profiles_admin_update on public.profiles;
create policy macavela_profiles_admin_update on public.profiles
  for update to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- ------------------------------------------------------------
-- 9. Yoxlama
-- ------------------------------------------------------------
select
  (select count(*) from pg_proc p
     join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.proname in ('approve_transaction', 'reject_transaction')) as funksiya_sayi,
  public.macavela_col_exists('transactions', 'gross_amount')  as tx_gross_amount,
  public.macavela_col_exists('transactions', 'receipt_ref')   as tx_receipt_ref,
  public.macavela_col_exists('transactions', 'eligible_amount') as tx_eligible_amount,
  public.macavela_col_exists('payouts', 'amount')             as payout_amount,
  coalesce((select bool_and(coalesce(array_to_string(c.reloptions, ',') like '%security_invoker=on%', false))
              from pg_class c
              join pg_namespace n on n.oid = c.relnamespace
             where n.nspname = 'public' and c.relkind = 'v'), true) as viewler_invoker;

commit;
