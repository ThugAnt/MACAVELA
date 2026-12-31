-- ============================================================
-- MACAVELA — Komissiya/ledger uyğunluğu, komissiya xətasının gizlədilməməsi
-- və çıxarış auditinin tamlığı (20261229000001)
--
-- 1) macavela_ledger_tx(): ledger komissiyası commission_entries yoxdursa
--    (trigger sırası: ledger sync-dən əvvəl işləyir) eyni server
--    funksiyası `macavela_commission_for()` ilə hesablanır. Beləliklə
--    ledger və commission_entries həmişə eyni mənbədən (qaydalardan)
--    istifadə edir.
-- 2) macavela_sync_commission_entry(): `when others` ilə xətanı udmur;
--    yazılış uğursuz olsa əməliyyat rollback olunur. Təkrar icra üçün
--    `on conflict (transaction_id) do nothing` (bir əməliyyat = bir yazı).
-- 3) macavela_audit_row(): çıxarışın provider_ref və processed_at
--    dəyişiklikləri də auditə yazılır.
-- 4) audit_logs / security_audit_log: update/delete icazələri bağlanır.
--
-- İdempotentdir. Heç bir cədvəl/sətir silmir, köhnə məlumatı dəyişmir.
-- Mövcud `delete_my_account()` funksiyasına toxunmur.
-- Canlı bazaya avtomatik tətbiq olunmur.
-- ============================================================

begin;

-- ------------------------------------------------------------
-- 1. Ledger: komissiya mənbəyi vahid server funksiyasıdır
-- ------------------------------------------------------------
create or replace function public.macavela_ledger_tx()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_comm bigint := 0;
begin
  -- Komissiya təsdiqlənəndə müsbət yazı (bir dəfə).
  if new.status = 'approved'
     and (tg_op = 'INSERT' or old.status is distinct from 'approved') then
    select coalesce(round(sum(ce.amount) * 100), 0)::bigint
      into v_comm
      from public.commission_entries ce
     where ce.transaction_id = new.id
       and coalesce(ce.status::text, 'approved') = 'approved';

    -- Komissiya yazısı hələ yoxdursa (trigger sırası), eyni server
    -- funksiyası ilə hesablanır. Ledger və commission_entries
    -- eyni komissiya mənbəyindən istifadə edir.
    if coalesce(v_comm, 0) <= 0 then
      v_comm := round(
        public.macavela_commission_for(
          new.business_id,
          coalesce(new.eligible_amount, new.gross_amount, 0)
        ) * 100
      )::bigint;
    end if;

    if coalesce(v_comm, 0) > 0 then
      insert into public.financial_ledger
        (guide_id, entry_type, amount_qepik, transaction_id, idempotency_key, actor_id)
      values
        (new.guide_id, 'commission', v_comm, new.id,
         'tx-commission:' || new.id::text, auth.uid())
      on conflict (idempotency_key) do nothing;
    end if;
  end if;

  -- Təsdiqlənmiş komissiya çıxanda (paid / rejected / reversed) mənfi yazı.
  if tg_op = 'UPDATE'
     and old.status = 'approved'
     and new.status in ('paid', 'rejected', 'reversed') then
    select coalesce(round(sum(ce.amount) * 100), 0)::bigint
      into v_comm
      from public.commission_entries ce
     where ce.transaction_id = new.id
       and coalesce(ce.status::text, 'approved') = 'approved';
    if coalesce(v_comm, 0) > 0 then
      insert into public.financial_ledger
        (guide_id, entry_type, amount_qepik, transaction_id, idempotency_key, actor_id)
      values
        (old.guide_id, 'commission_reversal', -v_comm, new.id,
         'tx-exit:' || new.id::text, auth.uid())
      on conflict (idempotency_key) do nothing;
    end if;
  end if;

  return new;
end;
$$;

revoke all on function public.macavela_ledger_tx() from public, anon, authenticated;

-- ------------------------------------------------------------
-- 2. Komissiya yazısı: xəta udulmur, təkrar yazı yaradılmır
-- ------------------------------------------------------------
create unique index if not exists commission_entries_tx_unique
  on public.commission_entries (transaction_id);

create or replace function public.macavela_sync_commission_entry()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_amount numeric := 0;
  v_rule uuid;
begin
  if new.status <> 'approved' then
    return new;
  end if;
  if to_regclass('public.commission_entries') is null then
    return new;
  end if;
  if exists (
    select 1 from public.commission_entries ce where ce.transaction_id = new.id
  ) then
    return new;
  end if;

  v_amount := public.macavela_commission_for(
    new.business_id,
    coalesce(new.eligible_amount, new.gross_amount, 0)
  );
  if coalesce(v_amount, 0) <= 0 then
    return new;
  end if;

  select id into v_rule
    from public.commission_rules
   where business_id = new.business_id
     and is_active
     and (valid_from is null or valid_from <= current_date)
     and (valid_to is null or valid_to >= current_date)
   order by version desc
   limit 1;

  -- Xəta baş verərsə (məsələn məcburi sütun, icazə, constraint), istisna
  -- yuxarı ötürülür və bütün əməliyyat rollback olunur.
  insert into public.commission_entries
    (transaction_id, beneficiary_id, guide_id, amount, currency, status, rule_id)
  values
    (new.id, coalesce(new.guide_id, new.business_id), new.guide_id,
     v_amount, 'AZN', 'approved', v_rule)
  on conflict (transaction_id) do nothing;

  return new;
end;
$$;

revoke all on function public.macavela_sync_commission_entry()
  from public, anon, authenticated;

-- ------------------------------------------------------------
-- 3. Audit: çıxarışın bütün maliyyə sahələri izlənir
-- ------------------------------------------------------------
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
    'user_id', 'created_by', 'receipt_ref', 'balance',
    'provider_ref', 'processed_at'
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
-- 4. Audit cədvəlləri: yalnız oxuma və əlavə
-- ------------------------------------------------------------
revoke update, delete on public.security_audit_log from authenticated, anon;
grant select on public.security_audit_log to authenticated;
do $$
begin
  if to_regclass('public.audit_logs') is not null then
    execute 'revoke update, delete on public.audit_logs from authenticated, anon';
    execute 'grant select on public.audit_logs to authenticated';
  end if;
end $$;

commit;
