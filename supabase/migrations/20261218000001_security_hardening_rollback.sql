-- ============================================================
-- MACAVELA — 20261218000001_security_hardening ROLLBACK
-- ============================================================
-- QEYD: Bu skript məlumatları SİLMİR. Audit log və ledger cədvəlləri
-- tarixi qeydlər kimi saxlanılır. RLS siyasətləri açılmır.
-- Yalnız bu migrasiya ilə əlavə olunmuş trigger-lər söndürülür və
-- köməkçi funksiyalar silinir. Lazım olsa yuxarı migrasiyanı
-- yenidən işə salmaq kifayətdir (idempotentdir).
--
-- Diqqət: bu skripti yalnız fövqəladə halda, səbəbi qeyd edərək işlədin.
-- ============================================================

begin;

-- 1. Audit trigger-ləri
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
    end if;
  end loop;
end $$;

-- 2. Ledger / guard trigger-ləri
drop trigger if exists trg_ledger_transaction on public.transactions;
drop trigger if exists trg_ledger_payout on public.payouts;
drop trigger if exists trg_sync_commission_entry on public.transactions;
drop trigger if exists trg_commission_entries_immutable on public.commission_entries;
drop trigger if exists trg_push_on_notification on public.notifications;
drop trigger if exists macavela_zz_guard_payout on public.payouts;
drop trigger if exists macavela_zz_guard_tx_insert on public.transactions;
drop trigger if exists macavela_guard_profile on public.profiles;
drop trigger if exists macavela_guard_store_request on public.business_store_requests;
drop trigger if exists macavela_guard_extension_request on public.guide_extension_requests;
drop trigger if exists macavela_guard_appeal on public.admin_appeals;

-- 3. Yalnız bu migrasiya ilə yaradılmış köməkçi funksiyalar
drop function if exists public.macavela_audit_row();
drop function if exists public.macavela_ledger_tx();
drop function if exists public.macavela_ledger_payout();
drop function if exists public.macavela_guard_commission_entries();
drop function if exists public.macavela_sync_commission_entry();
drop function if exists public.macavela_guard_store_request();
drop function if exists public.macavela_guard_extension_request();
drop function if exists public.macavela_guard_appeal();

-- 4. Cədvəllər və məlumatlar saxlanılır. İstəsəniz əl ilə (məlumat itkisi
--    ilə) aşağıdakıları ayrıca silə bilərsiniz:
--    drop table if exists public.financial_ledger;
--    drop table if exists public.security_audit_log;

commit;

select 'rollback tamamlandı' as netice;
