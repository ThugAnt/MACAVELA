-- ============================================================
-- MACAVELA — TƏHLÜKƏSİZLİK HARDENING (migration 20261218000001)
-- Məqsəd: mövcud sxemi dağıtmadan RLS, maliyyə bütövlüyü,
-- audit log, çek yoxlama və token/qovluq qaydalarını gücləndirmək.
--
-- Tətbiq qaydası: `supabase/run_all_fix.sql` işlədildikdən sonra
-- bu faylı Supabase SQL Editor-də bir dəfə işə salın.
-- Təkrar işə salmaq təhlükəsizdir. Heç bir cədvəl/sütun silinmir.
-- ============================================================

begin;

-- ------------------------------------------------------------
-- 0. Köməkçi funksiyalar
-- ------------------------------------------------------------
create or replace function public.macavela_col_exists(p_table text, p_column text)
returns boolean
language sql
stable
set search_path = public, pg_temp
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
       and coalesce(p.status, 'active') = 'active'
  );
$$;

grant execute on function public.is_admin() to authenticated;

create or replace function public.owns_business(p_business uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
      from public.business_users bu
     where bu.business_id = p_business
       and bu.user_id = auth.uid()
  );
$$;

grant execute on function public.owns_business(uuid) to authenticated;

create or replace function public.is_business_owner(p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
      from public.profiles p
     where p.id = p_user
       and p.role = 'business'
       and coalesce(p.status, 'active') = 'active'
  );
$$;

grant execute on function public.is_business_owner(uuid) to authenticated;

-- Mağaza sayı: yaradılan mağazalara görə (created_by yoxdursa köhnə üsul).
create or replace function public.business_store_count(p_user uuid)
returns integer
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
  v_count integer;
begin
  if auth.uid() is not null and p_user is distinct from auth.uid() and not public.is_admin() then
    return 0;
  end if;
  if public.macavela_col_exists('businesses', 'created_by') then
    select count(*)::integer into v_count
      from public.businesses b
     where b.created_by = p_user;
  else
    select count(*)::integer into v_count
      from public.business_users bu
     where bu.user_id = p_user;
  end if;
  return coalesce(v_count, 0);
end;
$$;

create or replace function public.business_store_slots(p_user uuid)
returns integer
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
  v_slots integer;
begin
  if auth.uid() is not null and p_user is distinct from auth.uid() and not public.is_admin() then
    return 0;
  end if;
  select 1 + count(*)::integer into v_slots
    from public.business_store_requests r
   where r.user_id = p_user
     and r.status = 'approved'
     and r.used = false;
  return coalesce(v_slots, 1);
end;
$$;

create or replace function public.can_add_business(p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select public.is_business_owner(p_user)
     and public.business_store_count(p_user)
         < public.business_store_slots(p_user);
$$;

grant execute on function public.business_store_count(uuid) to authenticated;
grant execute on function public.business_store_slots(uuid) to authenticated;
grant execute on function public.can_add_business(uuid) to authenticated;

-- ------------------------------------------------------------
-- 1. Audit log (yalnız admin oxuyur, yazma trigger-lərlədir)
-- ------------------------------------------------------------
create table if not exists public.security_audit_log (
  id         bigserial primary key,
  occurred_at timestamptz not null default now(),
  actor_id   uuid,
  actor_role text not null default 'system',
  action     text not null,
  table_name text,
  row_id     text,
  details    jsonb not null default '{}'::jsonb
);

create index if not exists security_audit_log_created_idx
  on public.security_audit_log (occurred_at desc);
create index if not exists security_audit_log_table_idx
  on public.security_audit_log (table_name, occurred_at desc);

alter table public.security_audit_log enable row level security;
revoke all on public.security_audit_log from anon, authenticated;
grant select on public.security_audit_log to authenticated;

drop policy if exists macavela_audit_admin_read on public.security_audit_log;
create policy macavela_audit_admin_read on public.security_audit_log
  for select to authenticated using (public.is_admin());

create or replace function public.macavela_audit_row()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_old jsonb := '{}'::jsonb;
  v_new jsonb := '{}'::jsonb;
  v_details jsonb := '{}'::jsonb;
  v_keys text[] := array[
    'status', 'role', 'verification', 'valid_until', 'active',
    'commission_percent', 'amount', 'amount_qepik', 'gross_amount',
    'eligible_amount', 'commission_qepik', 'commission_percent_applied',
    'percent', 'value', 'type', 'is_active', 'version', 'used',
    'decided_at', 'paid_at', 'completed_at', 'decided_by', 'paid_by',
    'completed_by', 'reject_reason', 'guide_id', 'business_id',
    'user_id', 'created_by', 'receipt_ref', 'balance'
  ];
  k text;
  v_row text;
  v_actor uuid := auth.uid();
begin
  if tg_op in ('UPDATE', 'DELETE') then v_old := to_jsonb(old); end if;
  if tg_op in ('INSERT', 'UPDATE') then v_new := to_jsonb(new); end if;

  if tg_op = 'UPDATE' then
    foreach k in array v_keys loop
      if (v_new ? k) or (v_old ? k) then
        if (v_old -> k) is distinct from (v_new -> k) then
          v_details := v_details || jsonb_build_object(
            k, jsonb_build_object('from', v_old -> k, 'to', v_new -> k)
          );
        end if;
      end if;
    end loop;
    if v_details = '{}'::jsonb then
      return null;
    end if;
  else
    foreach k in array v_keys loop
      if v_new ? k then
        v_details := v_details || jsonb_build_object(k, v_new -> k);
      elsif v_old ? k then
        v_details := v_details || jsonb_build_object(k, v_old -> k);
      end if;
    end loop;
  end if;

  v_row := coalesce(
    v_new ->> 'id',
    v_old ->> 'id',
    nullif(concat_ws(':', v_new ->> 'business_id', v_new ->> 'user_id'), ':'),
    nullif(concat_ws(':', v_old ->> 'business_id', v_old ->> 'user_id'), ':')
  );

  insert into public.security_audit_log
    (actor_id, actor_role, action, table_name, row_id, details)
  values (
    v_actor,
    case
      when v_actor is null then 'service'
      when public.is_admin() then 'admin'
      else 'authenticated'
    end,
    lower(tg_op) || ':' || tg_table_name,
    tg_table_name,
    v_row,
    v_details
  );
  return null;
end;
$$;

revoke all on function public.macavela_audit_row() from public, anon, authenticated;

-- ------------------------------------------------------------
-- 2. Maliyyə ledger-i (dəyişməz jurnal)
-- ------------------------------------------------------------
create table if not exists public.financial_ledger (
  id              uuid primary key default gen_random_uuid(),
  guide_id        uuid not null,
  entry_type      text not null check (entry_type in (
                    'commission', 'commission_reversal',
                    'payout_request', 'payout_paid', 'payout_failed',
                    'adjustment'
                  )),
  amount_qepik    bigint not null,
  transaction_id  uuid,
  payout_id       uuid,
  idempotency_key text not null unique,
  actor_id        uuid,
  created_at      timestamptz not null default now()
);

create index if not exists financial_ledger_guide_idx
  on public.financial_ledger (guide_id, created_at desc);
create index if not exists financial_ledger_tx_idx
  on public.financial_ledger (transaction_id);
create index if not exists financial_ledger_payout_idx
  on public.financial_ledger (payout_id);

alter table public.financial_ledger enable row level security;
revoke all on public.financial_ledger from anon, authenticated;
grant select on public.financial_ledger to authenticated;

drop policy if exists macavela_ledger_read on public.financial_ledger;
create policy macavela_ledger_read on public.financial_ledger
  for select to authenticated
  using (guide_id = auth.uid() or public.is_admin());

-- Ledger sətirləri yalnız trigger-lərlə yazılır; update/delete yoxdur.
create or replace function public.macavela_ledger_tx()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  -- Komissiya təsdiqlənəndə müsbət yazı (bir dəfə).
  if new.status = 'approved' and coalesce(new.commission_qepik, 0) > 0 then
    if tg_op = 'INSERT' then
      insert into public.financial_ledger
        (guide_id, entry_type, amount_qepik, transaction_id, idempotency_key, actor_id)
      values
        (new.guide_id, 'commission', new.commission_qepik, new.id,
         'tx-commission:' || new.id::text, auth.uid())
      on conflict (idempotency_key) do nothing;
    elsif old.status is distinct from 'approved' then
      insert into public.financial_ledger
        (guide_id, entry_type, amount_qepik, transaction_id, idempotency_key, actor_id)
      values
        (new.guide_id, 'commission', new.commission_qepik, new.id,
         'tx-commission:' || new.id::text, auth.uid())
      on conflict (idempotency_key) do nothing;
    end if;
  end if;

  -- Təsdiqlənmiş komissiya çıxanda (paid / rejected / reversed) mənfi yazı.
  if tg_op = 'UPDATE'
     and old.status = 'approved'
     and new.status in ('paid', 'rejected', 'reversed')
     and coalesce(old.commission_qepik, 0) > 0 then
    insert into public.financial_ledger
      (guide_id, entry_type, amount_qepik, transaction_id, idempotency_key, actor_id)
    values
      (old.guide_id, 'commission_reversal', -old.commission_qepik, new.id,
       'tx-exit:' || new.id::text, auth.uid())
    on conflict (idempotency_key) do nothing;
  end if;

  return new;
end;
$$;

revoke all on function public.macavela_ledger_tx() from public, anon, authenticated;

drop trigger if exists trg_ledger_transaction on public.transactions;
create trigger trg_ledger_transaction
  after insert or update of status, commission_qepik on public.transactions
  for each row execute function public.macavela_ledger_tx();

create or replace function public.macavela_ledger_payout()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_amount_qepik bigint;
begin
  v_amount_qepik := coalesce(
    (to_jsonb(new) ->> 'amount_qepik')::bigint,
    round(coalesce((to_jsonb(new) ->> 'amount')::numeric, 0) * 100)::bigint,
    0
  );

  if tg_op = 'INSERT' then
    if v_amount_qepik > 0 then
      insert into public.financial_ledger
        (guide_id, entry_type, amount_qepik, payout_id, idempotency_key, actor_id)
      values
        (new.guide_id, 'payout_request', -v_amount_qepik, new.id,
         'payout-request:' || new.id::text, auth.uid())
      on conflict (idempotency_key) do nothing;
    end if;
  elsif tg_op = 'UPDATE' and old.status is distinct from new.status then
    if new.status = 'paid' and old.status is distinct from 'paid' then
      insert into public.financial_ledger
        (guide_id, entry_type, amount_qepik, payout_id, idempotency_key, actor_id)
      values
        (new.guide_id, 'payout_paid', 0, new.id,
         'payout-paid:' || new.id::text, auth.uid())
      on conflict (idempotency_key) do nothing;
    elsif new.status = 'failed' and old.status is distinct from 'failed' then
      insert into public.financial_ledger
        (guide_id, entry_type, amount_qepik, payout_id, idempotency_key, actor_id)
      values
        (new.guide_id, 'payout_failed', v_amount_qepik, new.id,
         'payout-failed:' || new.id::text, auth.uid())
      on conflict (idempotency_key) do nothing;
    end if;
  end if;
  return new;
end;
$$;

revoke all on function public.macavela_ledger_payout() from public, anon, authenticated;

drop trigger if exists trg_ledger_payout on public.payouts;
create trigger trg_ledger_payout
  after insert or update of status on public.payouts
  for each row execute function public.macavela_ledger_payout();

-- ------------------------------------------------------------
-- 3. RLS: bütün cədvəllərdə aktiv + icazələr
-- ------------------------------------------------------------
alter table public.profiles enable row level security;
alter table public.guides enable row level security;
alter table public.businesses enable row level security;
alter table public.business_products enable row level security;
alter table public.business_users enable row level security;
alter table public.transactions enable row level security;
alter table public.transaction_items enable row level security;
alter table public.commission_rules enable row level security;
alter table public.commission_entries enable row level security;
alter table public.payouts enable row level security;
alter table public.receipt_requests enable row level security;
alter table public.notifications enable row level security;
alter table public.admin_appeals enable row level security;
alter table public.business_store_requests enable row level security;
alter table public.guide_extension_requests enable row level security;
alter table public.device_tokens enable row level security;

-- ------------------------------------------------------------
-- 4. profiles: özü + admin; rol/status dəyişikliyi yalnız admin
-- ------------------------------------------------------------
create or replace function public.macavela_guard_profile()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  -- Server tərəfi (SQL Editor / service_role) dəyişiklikləri keçir.
  if auth.uid() is null then
    return new;
  end if;
  if public.is_admin() then
    return new;
  end if;

  if tg_op = 'INSERT' then
    if new.id is distinct from auth.uid() then
      raise exception 'Profil yalnız öz istifadəçiyə aid olmalıdır';
    end if;
    if new.role in ('admin', 'super_admin') then
      raise exception 'Admin rolunu yalnız admin təyin edə bilər';
    end if;
    if new.role not in ('guide', 'business') then
      raise exception 'Yanlış rol: %', new.role;
    end if;
    if coalesce(new.status, 'active') <> 'active' then
      raise exception 'Hesab statusunu yalnız admin təyin edə bilər';
    end if;
    return new;
  end if;

  if new.id is distinct from old.id then
    raise exception 'Profil id-si dəyişdirilə bilməz';
  end if;
  if new.role is distinct from old.role then
    raise exception 'Rolu yalnız admin dəyişə bilər';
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

revoke all on public.profiles from anon;
revoke delete on public.profiles from authenticated;
grant select, insert, update on public.profiles to authenticated;

drop policy if exists macavela_profiles_read on public.profiles;
create policy macavela_profiles_read on public.profiles
  for select to authenticated
  using (id = auth.uid() or public.is_admin());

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
-- 5. guides: password_hash oxuna bilməz; yazma yalnız admin
-- ------------------------------------------------------------
do $$
declare
  v_cols text;
begin
  select string_agg(quote_ident(column_name), ', ' order by ordinal_position)
    into v_cols
    from information_schema.columns
   where table_schema = 'public'
     and table_name = 'guides'
     and column_name <> 'password_hash';

  if v_cols is not null then
    execute 'revoke all on public.guides from anon';
    execute 'revoke all on public.guides from authenticated';
    execute format('grant select (%s) on public.guides to authenticated', v_cols);
    execute 'grant insert, update on public.guides to authenticated';
  end if;
end $$;

drop policy if exists macavela_guides_read on public.guides;
create policy macavela_guides_read on public.guides
  for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

drop policy if exists macavela_guides_admin_write on public.guides;
create policy macavela_guides_admin_write on public.guides
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- ------------------------------------------------------------
-- 6. businesses / business_products / business_users
-- ------------------------------------------------------------
alter table public.businesses
  add column if not exists created_by uuid default auth.uid();
alter table public.businesses
  add column if not exists status text not null default 'active';

update public.businesses b
   set created_by = (
     select bu.user_id
       from public.business_users bu
      where bu.business_id = b.id
      order by bu.created_at
      limit 1
   )
 where b.created_by is null;

revoke all on public.businesses from anon;
grant select on public.businesses to anon;
grant select, insert, update, delete on public.businesses to authenticated;

drop policy if exists macavela_businesses_read on public.businesses;
create policy macavela_businesses_read on public.businesses
  for select to authenticated
  using (status = 'active' or public.owns_business(id) or public.is_admin());

drop policy if exists macavela_businesses_anon_read on public.businesses;
create policy macavela_businesses_anon_read on public.businesses
  for select to anon using (status = 'active');

drop policy if exists macavela_businesses_owner_insert on public.businesses;
create policy macavela_businesses_owner_insert on public.businesses
  for insert to authenticated
  with check (public.can_add_business(auth.uid()) and created_by = auth.uid());

drop policy if exists macavela_businesses_admin_write on public.businesses;
create policy macavela_businesses_admin_write on public.businesses
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists macavela_businesses_owner_delete on public.businesses;
create policy macavela_businesses_owner_delete on public.businesses
  for delete to authenticated
  using (public.owns_business(id));

revoke all on public.business_products from anon;
grant select, insert, update, delete on public.business_products to authenticated;

drop policy if exists macavela_products_read on public.business_products;
create policy macavela_products_read on public.business_products
  for select to authenticated
  using (
    exists (
      select 1 from public.businesses b
       where b.id = business_id
         and (b.status = 'active' or public.owns_business(b.id) or public.is_admin())
    )
  );

drop policy if exists macavela_products_admin_insert on public.business_products;
create policy macavela_products_admin_insert on public.business_products
  for insert to authenticated
  with check (public.is_admin());

drop policy if exists macavela_products_owner_insert on public.business_products;
create policy macavela_products_owner_insert on public.business_products
  for insert to authenticated
  with check (public.owns_business(business_id));

drop policy if exists macavela_products_admin_write on public.business_products;
create policy macavela_products_admin_write on public.business_products
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

revoke all on public.business_users from anon;
grant select, insert, delete on public.business_users to authenticated;

drop policy if exists macavela_business_users_own on public.business_users;
create policy macavela_business_users_own on public.business_users
  for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

drop policy if exists macavela_business_users_insert on public.business_users;
create policy macavela_business_users_insert on public.business_users
  for insert to authenticated
  with check (
    user_id = auth.uid()
    and exists (
      select 1 from public.businesses b
       where b.id = business_id
         and b.created_by = auth.uid()
    )
  );

drop policy if exists macavela_business_users_delete on public.business_users;
create policy macavela_business_users_delete on public.business_users
  for delete to authenticated
  using (user_id = auth.uid() or public.is_admin());

-- ------------------------------------------------------------
-- 7. transactions: insert yalnız pending; komissiya serverdə
-- ------------------------------------------------------------
revoke all on public.transactions from anon;
grant select, insert on public.transactions to authenticated;
revoke update, delete on public.transactions from authenticated;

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

create or replace function public.macavela_zz_guard_tx_insert()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null or public.is_admin() then
    return new;
  end if;

  new.guide_id := auth.uid();
  new.status := 'pending';
  new.commission_qepik := null;
  new.commission_percent_applied := null;
  new.eligible_amount := null;
  new.reject_reason := '';
  new.created_at := now();
  new.updated_at := now();

  if coalesce(new.gross_amount, 0) <= 0 then
    raise exception 'Çekin məbləği sıfırdan böyük olmalıdır';
  end if;
  if not exists (
    select 1 from public.businesses b
     where b.id = new.business_id and coalesce(b.status, 'active') = 'active'
  ) then
    raise exception 'Mağaza aktiv deyil';
  end if;
  return new;
end;
$$;

drop trigger if exists macavela_zz_guard_tx_insert on public.transactions;
create trigger macavela_zz_guard_tx_insert
  before insert on public.transactions
  for each row execute function public.macavela_zz_guard_tx_insert();

-- Eyni çek nömrəsi (qəbz) təkrar yazıla bilməz.
do $$
begin
  begin
    execute 'create unique index if not exists transactions_receipt_unique_key
               on public.transactions (upper(receipt_ref))
             where receipt_ref <> ''''';
  exception when others then
    raise notice 'transactions_receipt_unique_key yaradılmadı: %', sqlerrm;
  end;
end $$;

-- ------------------------------------------------------------
-- 8. transaction_items: valideyn çek görünürsə oxunur
-- ------------------------------------------------------------
revoke all on public.transaction_items from anon;
grant select, insert on public.transaction_items to authenticated;
revoke update, delete on public.transaction_items from authenticated;

drop policy if exists macavela_tx_items_read on public.transaction_items;
create policy macavela_tx_items_read on public.transaction_items
  for select to authenticated
  using (exists (
    select 1 from public.transactions t
     where t.id = transaction_id
  ));

drop policy if exists macavela_tx_items_insert on public.transaction_items;
create policy macavela_tx_items_insert on public.transaction_items
  for insert to authenticated
  with check (exists (
    select 1 from public.transactions t
     where t.id = transaction_id
       and t.guide_id = auth.uid()
       and t.status = 'pending'
  ));

-- ------------------------------------------------------------
-- 9. commission_rules: oxuma hamıya, yazma yalnız admin
-- ------------------------------------------------------------
revoke all on public.commission_rules from anon;
grant select, insert on public.commission_rules to authenticated;
revoke update, delete on public.commission_rules from authenticated;

drop policy if exists macavela_rules_read on public.commission_rules;
create policy macavela_rules_read on public.commission_rules
  for select to authenticated using (true);

drop policy if exists macavela_rules_admin_insert on public.commission_rules;
create policy macavela_rules_admin_insert on public.commission_rules
  for insert to authenticated
  with check (public.is_admin());

-- ------------------------------------------------------------
-- 10. commission_entries: dəyişməz, yalnız server yazır
-- ------------------------------------------------------------
create table if not exists public.commission_entries (
  id              uuid primary key default gen_random_uuid(),
  transaction_id  uuid not null,
  guide_id        uuid,
  amount          numeric(12, 2) not null default 0,
  idempotency_key text,
  created_at      timestamptz not null default now()
);

alter table public.commission_entries
  add column if not exists guide_id uuid;
alter table public.commission_entries
  add column if not exists amount numeric(12, 2) not null default 0;
alter table public.commission_entries
  add column if not exists idempotency_key text;
alter table public.commission_entries
  add column if not exists created_at timestamptz not null default now();

do $$
begin
  begin
    execute 'create unique index if not exists commission_entries_tx_unique
               on public.commission_entries (transaction_id)';
  exception when others then
    raise notice 'commission_entries_tx_unique yaradılmadı: %', sqlerrm;
  end;
end $$;

revoke all on public.commission_entries from anon;
revoke insert, update, delete on public.commission_entries from authenticated;
grant select on public.commission_entries to authenticated;

drop policy if exists macavela_entries_select on public.commission_entries;
create policy macavela_entries_select on public.commission_entries
  for select to authenticated
  using (exists (
    select 1 from public.transactions t
     where t.id = transaction_id
  ));

create or replace function public.macavela_guard_commission_entries()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  raise exception 'Komissiya yazısı dəyişdirilə və ya silinə bilməz';
end;
$$;

revoke all on function public.macavela_guard_commission_entries()
  from public, anon, authenticated;

drop trigger if exists trg_commission_entries_immutable on public.commission_entries;
create trigger trg_commission_entries_immutable
  before update or delete on public.commission_entries
  for each row execute function public.macavela_guard_commission_entries();

-- Köhnə tətbiq `commission_entries`-i oxuyur; təsdiqdə sətir yarat.
create or replace function public.macavela_sync_commission_entry()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if new.status <> 'approved' or coalesce(new.commission_qepik, 0) <= 0 then
    return new;
  end if;
  if to_regclass('public.commission_entries') is null then
    return new;
  end if;
  begin
    if exists (
      select 1 from public.commission_entries ce where ce.transaction_id = new.id
    ) then
      return new;
    end if;
    insert into public.commission_entries (transaction_id, guide_id, amount)
    values (new.id, new.guide_id, round(new.commission_qepik / 100.0, 2));
  exception when others then
    -- Mövcud cədvəldə başqa məcburi sütunlar varsa, təsdiq pozulmasın.
    raise notice 'commission_entries yazılmadı: %', sqlerrm;
  end;
  return new;
end;
$$;

revoke all on function public.macavela_sync_commission_entry()
  from public, anon, authenticated;

drop trigger if exists trg_sync_commission_entry on public.transactions;
create trigger trg_sync_commission_entry
  after insert or update of status on public.transactions
  for each row execute function public.macavela_sync_commission_entry();

-- ------------------------------------------------------------
-- 11. payouts: balansdan çox çıxarış yoxdur + kilid
-- ------------------------------------------------------------
revoke all on public.payouts from anon;
grant select, insert on public.payouts to authenticated;
revoke update, delete on public.payouts from authenticated;

drop policy if exists macavela_payouts_select on public.payouts;
create policy macavela_payouts_select on public.payouts
  for select to authenticated
  using (guide_id = auth.uid() or public.is_admin());

drop policy if exists macavela_payouts_insert on public.payouts;
create policy macavela_payouts_insert on public.payouts
  for insert to authenticated
  with check (guide_id = auth.uid() and status = 'requested');

create or replace function public.macavela_zz_guard_payout()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid       uuid := auth.uid();
  v_amount    numeric;
  v_available numeric;
  v_pending   numeric;
begin
  v_amount := coalesce(
    (to_jsonb(new) ->> 'amount')::numeric,
    (to_jsonb(new) ->> 'amount_qepik')::numeric / 100.0,
    0
  );
  if v_amount <= 0 then
    raise exception 'Məbləğ sıfırdan böyük olmalıdır';
  end if;

  if v_uid is null or public.is_admin() then
    return new;
  end if;

  perform pg_advisory_xact_lock(hashtext('macavela:payout:' || v_uid::text));

  new.guide_id := v_uid;
  new.status := 'requested';
  new.paid_at := null;

  select coalesce(sum(t.commission_qepik), 0) / 100.0
    into v_available
    from public.transactions t
   where t.guide_id = v_uid
     and t.status = 'approved';

  select coalesce(sum(
           coalesce(
             (to_jsonb(p) ->> 'amount')::numeric,
             (to_jsonb(p) ->> 'amount_qepik')::numeric / 100.0,
             0
           )
         ), 0)
    into v_pending
    from public.payouts p
   where p.guide_id = v_uid
     and p.status in ('requested', 'processing', 'paid');

  if v_amount > (v_available - v_pending) + 0.0001 then
    raise exception 'Məbləğ mövcud balansdan böyükdür';
  end if;

  return new;
end;
$$;

drop trigger if exists macavela_zz_guard_payout on public.payouts;
create trigger macavela_zz_guard_payout
  before insert on public.payouts
  for each row execute function public.macavela_zz_guard_payout();

-- guide_balance: IDOR bağlanır (yalnız özü + admin/service).
create or replace function public.guide_balance(p_guide uuid)
returns table (
  total_earned_qepik bigint,
  available_qepik    bigint,
  pending_qepik      bigint,
  paid_qepik         bigint,
  cancelled_qepik    bigint
)
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
  v_payouts bigint := 0;
begin
  if auth.uid() is not null
     and p_guide is distinct from auth.uid()
     and not public.is_admin() then
    raise exception 'İcazə yoxdur';
  end if;

  select coalesce(sum(
           coalesce(
             (to_jsonb(p) ->> 'amount_qepik')::bigint,
             round(coalesce((to_jsonb(p) ->> 'amount')::numeric, 0) * 100)::bigint,
             0
           )
         ), 0)::bigint
    into v_payouts
    from public.payouts p
   where p.guide_id = p_guide
     and p.status in ('requested', 'processing', 'paid');

  return query
  select
    coalesce(sum(t.commission_qepik) filter (where t.status in ('approved', 'paid')), 0)::bigint,
    greatest(
      coalesce(sum(t.commission_qepik) filter (where t.status = 'approved'), 0)::bigint
        - v_payouts,
      0::bigint
    )::bigint,
    coalesce(sum(t.commission_qepik) filter (where t.status = 'pending'), 0)::bigint,
    coalesce(sum(t.commission_qepik) filter (where t.status = 'paid'), 0)::bigint,
    coalesce(sum(t.commission_qepik) filter (where t.status in ('rejected', 'reversed', 'disputed')), 0)::bigint
  from public.transactions t
  where t.guide_id = p_guide;
end;
$$;

revoke all on function public.guide_balance(uuid) from public, anon;
grant execute on function public.guide_balance(uuid) to authenticated, service_role;

-- ------------------------------------------------------------
-- 12. Çek təsdiqi / rəddi: öz çekini təsdiqləmək olmaz
--     (approve_transaction / reject_transaction funksiyalarını əvəz edir)
-- ------------------------------------------------------------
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
  v_guide    uuid;
  v_status   text;
  v_gross    numeric;
  v_eligible numeric;
  v_percent  numeric;
  v_rule_type text;
  v_rule_value numeric;
  v_commission bigint;
  v_sets     text := '';
  v_key      text;
  v_type     text;
  v_count integer;
  j          jsonb;
begin
  select t.business_id, t.guide_id, t.status, t.gross_amount
    into v_business, v_guide, v_status, v_gross
    from public.transactions t
   where t.id = p_tx
   for update;

  if v_status is null then
    raise exception 'Çek tapılmadı';
  end if;

  if auth.uid() is not null then
    if not (public.is_admin() or public.owns_business(v_business)) then
      raise exception 'Bu çek üçün icazəniz yoxdur';
    end if;
    if v_guide = auth.uid() and not public.is_admin() then
      raise exception 'Öz çekinizi təsdiqləyə bilməzsiniz';
    end if;
  end if;

  if v_status not in ('draft', 'pending', 'disputed') then
    raise exception 'Bu çek artıq yekunlaşıb (status: %)', v_status;
  end if;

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

  if to_regclass('public.commission_rules') is not null then
    select r.type::text, r.value::numeric
      into v_rule_type, v_rule_value
      from public.commission_rules r
     where r.business_id = v_business
       and r.is_active
       and (r.valid_from is null or r.valid_from <= current_date)
       and (r.valid_to is null or r.valid_to >= current_date)
     order by r.version desc nulls last
     limit 1;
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
  if v_commission < 0 or v_commission > round(v_eligible * 100)::bigint then
    raise exception 'Komissiya məbləği düzgün deyil';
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
      select pg_catalog.format_type(a.atttypid, a.atttypmod)
        into v_type
        from pg_catalog.pg_attribute a
        join pg_catalog.pg_class c on c.oid = a.attrelid
        join pg_catalog.pg_namespace n on n.oid = c.relnamespace
       where n.nspname = 'public'
         and c.relname = 'transactions'
         and a.attname = v_key
         and a.attnum > 0
         and not a.attisdropped;
      v_sets := v_sets || format(
        '%I = ($2 ->> %L)::%s, ', v_key, v_key, coalesce(v_type, 'text'));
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
  v_guide    uuid;
  v_status   text;
  v_sets     text := '';
  v_key      text;
  v_type     text;
  v_count integer;
  j          jsonb;
begin
  select t.business_id, t.guide_id, t.status
    into v_business, v_guide, v_status
    from public.transactions t
   where t.id = p_tx
   for update;

  if v_status is null then
    raise exception 'Çek tapılmadı';
  end if;

  if auth.uid() is not null then
    if not (public.is_admin() or public.owns_business(v_business)) then
      raise exception 'Bu çek üçün icazəniz yoxdur';
    end if;
    if v_guide = auth.uid() and not public.is_admin() then
      raise exception 'Öz çekiniz barədə qərar verə bilməzsiniz';
    end if;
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
      select pg_catalog.format_type(a.atttypid, a.atttypmod)
        into v_type
        from pg_catalog.pg_attribute a
        join pg_catalog.pg_class c on c.oid = a.attrelid
        join pg_catalog.pg_namespace n on n.oid = c.relnamespace
       where n.nspname = 'public'
         and c.relname = 'transactions'
         and a.attname = v_key
         and a.attnum > 0
         and not a.attisdropped;
      v_sets := v_sets || format(
        '%I = ($2 ->> %L)::%s, ', v_key, v_key, coalesce(v_type, 'text'));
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

revoke all on function public.approve_transaction(uuid, numeric) from public, anon;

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
  v_guide    uuid;
  v_status   text;
  v_sets     text := '';
  v_key      text;
  v_count integer;
  j          jsonb;
begin
  select t.business_id, t.guide_id, t.status
    into v_business, v_guide, v_status
    from public.transactions t
   where t.id = p_tx
   for update;

  if v_status is null then
    raise exception 'Çek tapılmadı';
  end if;

  if auth.uid() is not null then
    if not (public.is_admin() or public.owns_business(v_business)) then
      raise exception 'Bu çek üçün icazəniz yoxdur';
    end if;
    if v_guide = auth.uid() and not public.is_admin() then
      raise exception 'Öz çekiniz barədə qərar verə bilməzsiniz';
    end if;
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

revoke all on function public.approve_transaction(uuid, numeric) from public, anon;
revoke all on function public.reject_transaction(uuid, text) from public, anon;
grant execute on function public.approve_transaction(uuid, numeric) to authenticated;
grant execute on function public.reject_transaction(uuid, text) to authenticated;

-- ------------------------------------------------------------
-- 13. receipt_requests: tranzisiya, aktor, öz çekini təsdiq etmə
-- ------------------------------------------------------------
alter table public.receipt_requests
  add column if not exists decided_by uuid;
alter table public.receipt_requests
  add column if not exists paid_by uuid;
alter table public.receipt_requests
  add column if not exists completed_by uuid;

revoke all on public.receipt_requests from anon;
grant select, insert on public.receipt_requests to authenticated;
revoke update, delete on public.receipt_requests from authenticated;

drop policy if exists receipt_requests_read on public.receipt_requests;
create policy receipt_requests_read on public.receipt_requests
  for select to authenticated
  using (
    guide_id = auth.uid()
    or public.owns_business(business_id)
    or public.is_admin()
  );

drop policy if exists receipt_requests_insert on public.receipt_requests;
create policy receipt_requests_insert on public.receipt_requests
  for insert to authenticated
  with check (guide_id = auth.uid() and status = 'pending');

create or replace function public.receipt_requests_before_insert()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  new.guide_id := coalesce(auth.uid(), new.guide_id);
  new.status := 'pending';
  new.fiscal_id := btrim(coalesce(new.fiscal_id, ''));
  new.reject_reason := '';
  new.due_at := null;
  new.decided_at := null;
  new.paid_at := null;
  new.completed_at := null;
  new.decided_by := null;
  new.paid_by := null;
  new.completed_by := null;

  if length(new.fiscal_id) < 3 or length(new.fiscal_id) > 64 then
    raise exception 'Fiskal ID yanlışdır';
  end if;
  if coalesce(new.amount, 0) <= 0 then
    raise exception 'Məbləğ sıfırdan böyük olmalıdır';
  end if;
  new.amount := round(new.amount, 2);

  if not exists (
    select 1 from public.businesses b
     where b.id = new.business_id
       and coalesce(b.status, 'active') = 'active'
  ) then
    raise exception 'Mağaza aktiv deyil';
  end if;
  if auth.uid() is not null
     and public.owns_business(new.business_id)
     and not public.is_admin() then
    raise exception 'Öz mağazanıza çek göndərə bilməzsiniz';
  end if;

  select coalesce(p.full_name, ''), coalesce(p.phone, '')
    into new.guide_name, new.guide_phone
    from public.profiles p
   where p.id = new.guide_id;
  new.guide_name := coalesce(new.guide_name, '');
  new.guide_phone := coalesce(new.guide_phone, '');
  return new;
end;
$$;

drop trigger if exists receipt_requests_before_insert on public.receipt_requests;
create trigger receipt_requests_before_insert
  before insert on public.receipt_requests
  for each row execute function public.receipt_requests_before_insert();

do $$
begin
  begin
    execute 'create unique index if not exists receipt_requests_fiscal_active_key
               on public.receipt_requests (upper(btrim(fiscal_id)))
             where status <> ''rejected''';
  exception when others then
    raise notice 'receipt_requests_fiscal_active_key yaradılmadı: %', sqlerrm;
  end;
end $$;

create or replace function public.receipt_request_approve(p_id uuid)
returns text
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v public.receipt_requests;
begin
  select * into v from public.receipt_requests where id = p_id for update;
  if not found then
    raise exception 'Sorğu tapılmadı';
  end if;
  if not (public.owns_business(v.business_id) or public.is_admin()) then
    raise exception 'Bu sorğu sizin mağazanıza aid deyil';
  end if;
  if v.guide_id = auth.uid() and not public.is_admin() then
    raise exception 'Öz çekinizi təsdiqləyə bilməzsiniz';
  end if;
  if v.status <> 'pending' then
    raise exception 'Bu sorğu artıq yekunlaşıb (status: %)', v.status;
  end if;

  update public.receipt_requests
     set status = 'approved',
         decided_at = now(),
         decided_by = auth.uid(),
         due_at = (
           (date_trunc('day', now() at time zone 'Asia/Baku') + interval '1 day')
             at time zone 'Asia/Baku'
         ),
         updated_at = now()
   where id = p_id;

  return 'approved';
end;
$$;

create or replace function public.receipt_request_reject(p_id uuid, p_reason text)
returns text
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v public.receipt_requests;
begin
  select * into v from public.receipt_requests where id = p_id for update;
  if not found then
    raise exception 'Sorğu tapılmadı';
  end if;
  if not (public.owns_business(v.business_id) or public.is_admin()) then
    raise exception 'Bu sorğu sizin mağazanıza aid deyil';
  end if;
  if v.guide_id = auth.uid() and not public.is_admin() then
    raise exception 'Öz çekinizi rədd edə bilməzsiniz';
  end if;
  if v.status <> 'pending' then
    raise exception 'Bu sorğu artıq yekunlaşıb (status: %)', v.status;
  end if;
  if coalesce(btrim(p_reason), '') = '' then
    raise exception 'Rədd səbəbi məcburidir';
  end if;

  update public.receipt_requests
     set status = 'rejected',
         reject_reason = btrim(p_reason),
         decided_at = now(),
         decided_by = auth.uid(),
         updated_at = now()
   where id = p_id;

  return 'rejected';
end;
$$;

create or replace function public.receipt_request_mark_paid(p_id uuid)
returns text
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v public.receipt_requests;
begin
  select * into v from public.receipt_requests where id = p_id for update;
  if not found then
    raise exception 'Sorğu tapılmadı';
  end if;
  if not (public.owns_business(v.business_id) or public.is_admin()) then
    raise exception 'Bu sorğu sizin mağazanıza aid deyil';
  end if;
  if v.guide_id = auth.uid() and not public.is_admin() then
    raise exception 'Öz çekinizi ödənilmiş kimi işarə edə bilməzsiniz';
  end if;
  if v.status <> 'approved' then
    raise exception 'Yalnız təsdiqlənmiş sorğu ödənilə bilər (status: %)', v.status;
  end if;

  update public.receipt_requests
     set status = 'paid',
         paid_at = now(),
         paid_by = auth.uid(),
         updated_at = now()
   where id = p_id;

  return 'paid';
end;
$$;

create or replace function public.receipt_request_confirm_received(p_id uuid)
returns text
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v public.receipt_requests;
begin
  select * into v from public.receipt_requests where id = p_id for update;
  if not found then
    raise exception 'Sorğu tapılmadı';
  end if;
  if not (v.guide_id = auth.uid() or public.is_admin()) then
    raise exception 'Bu sorğu sizə aid deyil';
  end if;
  if v.status <> 'paid' then
    raise exception 'Yalnız ödənilmiş sorğu təsdiqlənə bilər (status: %)', v.status;
  end if;

  update public.receipt_requests
     set status = 'completed',
         completed_at = now(),
         completed_by = auth.uid(),
         updated_at = now()
   where id = p_id;

  return 'completed';
end;
$$;

revoke all on function public.receipt_request_approve(uuid) from public, anon;
revoke all on function public.receipt_request_reject(uuid, text) from public, anon;
revoke all on function public.receipt_request_mark_paid(uuid) from public, anon;
revoke all on function public.receipt_request_confirm_received(uuid) from public, anon;
grant execute on function public.receipt_request_approve(uuid) to authenticated;
grant execute on function public.receipt_request_reject(uuid, text) to authenticated;
grant execute on function public.receipt_request_mark_paid(uuid) to authenticated;
grant execute on function public.receipt_request_confirm_received(uuid) to authenticated;

-- Görünüş RLS-i keçməsin.
do $$
begin
  if to_regclass('public.receipt_requests_view') is not null then
    execute 'alter view public.receipt_requests_view set (security_invoker = on)';
    execute 'revoke all on public.receipt_requests_view from anon';
    execute 'grant select on public.receipt_requests_view to authenticated';
  end if;
end $$;

-- ------------------------------------------------------------
-- 14. notifications / admin_appeals / sorğu cədvəlləri
-- ------------------------------------------------------------
revoke all on public.notifications from anon;
revoke insert, delete on public.notifications from authenticated;
grant select on public.notifications to authenticated;
revoke update on public.notifications from authenticated;
grant update (read_at) on public.notifications to authenticated;

drop policy if exists macavela_notifications_read on public.notifications;
create policy macavela_notifications_read on public.notifications
  for select to authenticated using (user_id = auth.uid());

drop policy if exists macavela_notifications_update on public.notifications;
create policy macavela_notifications_update on public.notifications
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

revoke all on public.admin_appeals from anon;
revoke delete on public.admin_appeals from authenticated;
grant select, insert, update on public.admin_appeals to authenticated;

drop policy if exists macavela_appeals_insert on public.admin_appeals;
create policy macavela_appeals_insert on public.admin_appeals
  for insert to authenticated
  with check (user_id = auth.uid() and status = 'pending');

drop policy if exists macavela_appeals_read on public.admin_appeals;
create policy macavela_appeals_read on public.admin_appeals
  for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

drop policy if exists macavela_appeals_admin_update on public.admin_appeals;
create policy macavela_appeals_admin_update on public.admin_appeals
  for update to authenticated
  using (public.is_admin())
  with check (public.is_admin());

revoke all on public.business_store_requests from anon;
revoke delete on public.business_store_requests from authenticated;
grant select, insert, update on public.business_store_requests to authenticated;

drop policy if exists macavela_store_req_insert on public.business_store_requests;
create policy macavela_store_req_insert on public.business_store_requests
  for insert to authenticated
  with check (user_id = auth.uid() and status = 'pending');

drop policy if exists macavela_store_req_read on public.business_store_requests;
create policy macavela_store_req_read on public.business_store_requests
  for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

drop policy if exists macavela_store_req_admin_update on public.business_store_requests;
create policy macavela_store_req_admin_update on public.business_store_requests
  for update to authenticated
  using (public.is_admin())
  with check (public.is_admin());

create or replace function public.macavela_guard_store_request()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null or public.is_admin() then
    return new;
  end if;
  if tg_op = 'INSERT' then
    new.user_id := auth.uid();
    new.status := 'pending';
    new.used := false;
    new.decided_at := null;
    return new;
  end if;
  if new.user_id is distinct from old.user_id
     or new.status is distinct from old.status
     or new.decided_at is distinct from old.decided_at
     or new.note is distinct from old.note then
    raise exception 'Bu sorğunu yalnız admin dəyişə bilər';
  end if;
  -- İstifadəçi yalnız `consume_business_store_request()` ilə `used=true` edə bilər.
  if new.used is distinct from old.used then
    if not (old.status = 'approved' and old.used = false and new.used = true) then
      raise exception 'İstifadə nişanını yalnız admin dəyişə bilər';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists macavela_guard_store_request on public.business_store_requests;
create trigger macavela_guard_store_request
  before insert or update on public.business_store_requests
  for each row execute function public.macavela_guard_store_request();

revoke all on public.guide_extension_requests from anon;
revoke delete on public.guide_extension_requests from authenticated;
grant select, insert, update on public.guide_extension_requests to authenticated;

drop policy if exists macavela_ext_insert on public.guide_extension_requests;
create policy macavela_ext_insert on public.guide_extension_requests
  for insert to authenticated with check (user_id = auth.uid());

drop policy if exists macavela_ext_read on public.guide_extension_requests;
create policy macavela_ext_read on public.guide_extension_requests
  for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

drop policy if exists macavela_ext_admin_update on public.guide_extension_requests;
create policy macavela_ext_admin_update on public.guide_extension_requests
  for update to authenticated
  using (public.is_admin())
  with check (public.is_admin());

create or replace function public.macavela_guard_extension_request()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null or public.is_admin() then
    return new;
  end if;
  if tg_op = 'INSERT' then
    new.user_id := auth.uid();
    new.status := 'pending';
    return new;
  end if;
  raise exception 'Bu sorğunu yalnız admin dəyişə bilər';
end;
$$;

drop trigger if exists macavela_guard_extension_request on public.guide_extension_requests;
create trigger macavela_guard_extension_request
  before insert or update on public.guide_extension_requests
  for each row execute function public.macavela_guard_extension_request();

create or replace function public.macavela_guard_appeal()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null or public.is_admin() then
    return new;
  end if;
  if tg_op = 'INSERT' then
    new.user_id := auth.uid();
    new.status := 'pending';
    new.decided_at := null;
    return new;
  end if;
  raise exception 'Müraciəti yalnız admin dəyişə bilər';
end;
$$;

drop trigger if exists macavela_guard_appeal on public.admin_appeals;
create trigger macavela_guard_appeal
  before insert or update on public.admin_appeals
  for each row execute function public.macavela_guard_appeal();

-- device_tokens: yalnız öz tokenlərini görür/silir
revoke all on public.device_tokens from anon;
revoke insert, update on public.device_tokens from authenticated;
grant select, delete on public.device_tokens to authenticated;

drop policy if exists macavela_device_tokens_read on public.device_tokens;
create policy macavela_device_tokens_read on public.device_tokens
  for select to authenticated using (user_id = auth.uid());

drop policy if exists macavela_device_tokens_delete on public.device_tokens;
create policy macavela_device_tokens_delete on public.device_tokens
  for delete to authenticated using (user_id = auth.uid());

-- ------------------------------------------------------------
-- 15. Audit trigger-ləri
-- ------------------------------------------------------------
do $$
declare
  t text;
  tables text[] := array[
    'profiles', 'guides', 'businesses', 'business_users',
    'transactions', 'commission_rules', 'commission_entries',
    'payouts', 'receipt_requests', 'admin_appeals',
    'business_store_requests', 'guide_extension_requests'
  ];
begin
  foreach t in array tables loop
    if to_regclass('public.' || t) is not null then
      execute format('drop trigger if exists trg_audit_%s on public.%I', t, t);
      execute format(
        'create trigger trg_audit_%s after insert or update or delete on public.%I
         for each row execute function public.macavela_audit_row()',
        t, t
      );
    end if;
  end loop;
end $$;

-- ------------------------------------------------------------
-- 16. Storage: yalnız öz qovluğu və ya admin
-- ------------------------------------------------------------
do $$
begin
  if to_regclass('storage.objects') is not null then
    execute 'drop policy if exists macavela_images_owner_insert on storage.objects';
    execute $p$
      create policy macavela_images_owner_insert on storage.objects
        for insert to authenticated
        with check (
          bucket_id = 'business-images'
          and (
            public.is_admin()
            or (
              (storage.foldername(name))[1] in ('businesses', 'receipts')
              and split_part(name, '/', 2) like (auth.uid()::text || '-%')
            )
          )
        )
    $p$;
    execute 'drop policy if exists macavela_images_owner_update on storage.objects';
    execute $p$
      create policy macavela_images_owner_update on storage.objects
        for update to authenticated
        using (
          bucket_id = 'business-images'
          and (
            public.is_admin()
            or (
              (storage.foldername(name))[1] in ('businesses', 'receipts')
              and split_part(name, '/', 2) like (auth.uid()::text || '-%')
            )
          )
        )
        with check (
          bucket_id = 'business-images'
          and (
            public.is_admin()
            or (
              (storage.foldername(name))[1] in ('businesses', 'receipts')
              and split_part(name, '/', 2) like (auth.uid()::text || '-%')
            )
          )
        )
    $p$;
  end if;
end $$;

-- ------------------------------------------------------------
-- 17. Push webhook secret
-- ------------------------------------------------------------
create table if not exists public.app_secrets (
  key   text primary key,
  value text not null
);
alter table public.app_secrets enable row level security;
revoke all on public.app_secrets from anon, authenticated;

insert into public.app_secrets (key, value)
values ('push_webhook_secret', 'REPLACE_WITH_LONG_RANDOM_SECRET')
on conflict (key) do nothing;

create or replace function public.macavela_push_on_notification()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_secret text := '';
begin
  begin
    select s.value into v_secret
      from public.app_secrets s
     where s.key = 'push_webhook_secret';
  exception when others then
    v_secret := '';
  end;

  perform net.http_post(
    url := 'https://bxbitbjvwzozhqkspcxi.supabase.co/functions/v1/send-push',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'apikey', 'sb_publishable_AK_8xV7pPLTpNbGI9mDREg_NsFOMf6R',
      'x-webhook-secret', coalesce(v_secret, '')
    ),
    body := jsonb_build_object('notification_id', new.id),
    timeout_milliseconds := 5000
  );
  return new;
end;
$$;

revoke all on function public.macavela_push_on_notification()
  from public, anon, authenticated;

do $$
begin
  if exists (
    select 1 from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'net' and p.proname = 'http_post'
  ) then
    execute 'drop trigger if exists trg_push_on_notification on public.notifications';
    execute 'create trigger trg_push_on_notification
               after insert on public.notifications
               for each row execute function public.macavela_push_on_notification()';
  end if;
end $$;

-- service_role (Edge Functions / SQL Editor) üçün icazələr
grant all on public.security_audit_log to service_role;
grant usage, select on sequence public.security_audit_log_id_seq to service_role;
grant all on public.financial_ledger to service_role;
grant all on public.app_secrets to service_role;

commit;

-- ------------------------------------------------------------
-- Yoxlama nəticəsi (SQL Editor-də görünür)
-- ------------------------------------------------------------
select
  (select count(*) from pg_trigger t join pg_class c on c.oid = t.tgrelid
    where not t.tgisinternal
      and t.tgname in ('macavela_zz_guard_payout',
                       'macavela_zz_guard_tx_insert',
                       'macavela_guard_profile',
                       'trg_ledger_transaction',
                       'trg_ledger_payout')) as yeni_trigger_sayi,
  (select count(*) from public.security_audit_log) as audit_sayi,
  (select count(*) from public.app_secrets where key = 'push_webhook_secret') as push_secret_var;
