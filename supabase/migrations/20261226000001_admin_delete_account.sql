-- ============================================================
-- MACAVELA — Admin hesabı tam silir (20261226000001)
--
-- 1) Maliyyə qeydləri qalır; silinən istifadəçi ilə bağlantı null olur.
-- 2) admin_delete_account(p_user_id): yalnız admin çağıra bilər.
--    Auth istifadəçisi, profili, bələdçi sətri və şəxsi məlumatları silir.
-- 3) Köhnə üsulla "Silinmiş istifadəçi" kimi işarələnmiş hesabları təmizləyir.
--
-- Təkrar işə salmaq təhlükəsizdir.
-- ============================================================

begin;

-- Maliyyə/qayda qeydlərində istifadəçi bağlantısı silinəndə null olsun.
alter table public.commission_entries alter column beneficiary_id drop not null;
alter table public.commission_entries
  drop constraint if exists commission_entries_beneficiary_id_fkey;
alter table public.commission_entries
  add constraint commission_entries_beneficiary_id_fkey
  foreign key (beneficiary_id) references public.profiles(id) on delete set null;

alter table public.transactions
  drop constraint if exists transactions_decided_by_fkey;
alter table public.transactions
  add constraint transactions_decided_by_fkey
  foreign key (decided_by) references public.profiles(id) on delete set null;

alter table public.commission_rules
  drop constraint if exists commission_rules_created_by_fkey;
alter table public.commission_rules
  add constraint commission_rules_created_by_fkey
  foreign key (created_by) references public.profiles(id) on delete set null;

create or replace function public.admin_delete_account(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null or not public.is_admin() then
    raise exception 'Yalnız admin hesab silə bilər';
  end if;
  if p_user_id is null then
    raise exception 'İstifadəçi göstərilməyib';
  end if;
  if p_user_id = v_uid then
    raise exception 'Öz hesabınızı silə bilməzsiniz';
  end if;
  if not exists (select 1 from public.profiles where id = p_user_id) then
    raise exception 'İstifadəçi tapılmadı';
  end if;

  delete from public.notifications where user_id = p_user_id;
  delete from public.device_tokens where user_id = p_user_id;
  delete from public.business_store_requests where user_id = p_user_id;
  delete from public.guide_extension_requests where user_id = p_user_id;
  delete from public.admin_appeals where user_id = p_user_id;
  delete from public.phone_otp_challenges where user_id = p_user_id;
  delete from public.receipt_requests where guide_id = p_user_id;
  update public.receipt_requests set decided_by = null where decided_by = p_user_id;
  update public.receipt_requests set paid_by = null where paid_by = p_user_id;
  update public.receipt_requests set completed_by = null where completed_by = p_user_id;
  update public.transactions set decided_by = null where decided_by = p_user_id;
  update public.commission_rules set created_by = null where created_by = p_user_id;
  update public.commission_entries set beneficiary_id = null where beneficiary_id = p_user_id;

  -- profiles silinəndə guides və business_users sətirləri CASCADE ilə silinir.
  delete from public.profiles where id = p_user_id;
  delete from auth.users where id = p_user_id;
end;
$$;

revoke all on function public.admin_delete_account(uuid) from public, anon;
grant execute on function public.admin_delete_account(uuid) to authenticated, service_role;

-- Köhnə üsulla "Silinmiş istifadəçi" kimi işarələnmiş hesabları tam sil.
do $$
declare
  r record;
begin
  for r in
    select id from public.profiles
     where status = 'disabled'
       and full_name = 'Silinmiş istifadəçi'
       and coalesce(email, '') = ''
       and coalesce(phone, '') = ''
  loop
    delete from public.notifications where user_id = r.id;
    delete from public.device_tokens where user_id = r.id;
    delete from public.business_store_requests where user_id = r.id;
    delete from public.guide_extension_requests where user_id = r.id;
    delete from public.admin_appeals where user_id = r.id;
    delete from public.phone_otp_challenges where user_id = r.id;
    delete from public.receipt_requests where guide_id = r.id;
    update public.receipt_requests set decided_by = null where decided_by = r.id;
    update public.receipt_requests set paid_by = null where paid_by = r.id;
    update public.receipt_requests set completed_by = null where completed_by = r.id;
    update public.transactions set decided_by = null where decided_by = r.id;
    update public.commission_rules set created_by = null where created_by = r.id;
    update public.commission_entries set beneficiary_id = null where beneficiary_id = r.id;
    delete from public.profiles where id = r.id;
    delete from auth.users where id = r.id;
  end loop;
end;
$$;

commit;
