-- ============================================================
-- MACAVELA — İstifadəçi öz hesabını silir (20261227000001)
--
-- Google Play siyasəti tələb edir: hesab yaradan tətbiqdə istifadəçi
-- öz hesabını tətbiqin içindən silə bilməlidir.
--
-- delete_my_account(): yalnız cari istifadəçi (auth.uid()) öz hesabını silir.
-- Admin hesabı bu funksiya ilə silinmir (admin paneldə başqa hesabı silir).
-- Maliyyə qeydləri saxlanılır; istifadəçi bağlantısı null olur.
--
-- Təkrar işə salmaq təhlükəsizdir.
-- ============================================================

begin;

create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Sessiya bitib';
  end if;
  if public.is_admin() then
    raise exception 'Admin hesabı tətbiqdən silinmir';
  end if;
  if not exists (select 1 from public.profiles where id = v_uid) then
    raise exception 'Profil tapılmadı';
  end if;

  delete from public.notifications where user_id = v_uid;
  delete from public.device_tokens where user_id = v_uid;
  delete from public.business_store_requests where user_id = v_uid;
  delete from public.guide_extension_requests where user_id = v_uid;
  delete from public.admin_appeals where user_id = v_uid;
  delete from public.phone_otp_challenges where user_id = v_uid;
  delete from public.receipt_requests where guide_id = v_uid;
  update public.receipt_requests set decided_by = null where decided_by = v_uid;
  update public.receipt_requests set paid_by = null where paid_by = v_uid;
  update public.receipt_requests set completed_by = null where completed_by = v_uid;
  update public.transactions set decided_by = null where decided_by = v_uid;
  update public.commission_rules set created_by = null where created_by = v_uid;
  update public.commission_entries set beneficiary_id = null where beneficiary_id = v_uid;

  -- profiles silinəndə guides və business_users sətirləri CASCADE ilə silinir.
  delete from public.profiles where id = v_uid;
  delete from auth.users where id = v_uid;
end;
$$;

revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated, service_role;

commit;
