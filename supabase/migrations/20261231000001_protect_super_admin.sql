-- ============================================================
-- MACAVELA — Super Admin qoruması (20261231000001)
--
-- Super Admin hesabı heç vaxt dondurulmur və silinmir:
--   1) Trigger: super_admin profilini silmək və ya statusunu
--      aktivdən fərqli etmək bloklanır (neçə super admin olmasından asılı olmayaraq).
--   2) admin_set_user_status: super_admin hesabını dondurmaq qadağandır.
--   3) admin_delete_account: super_admin hesabını silmək qadağandır.
--   4) delete_my_account() artıq admin hesabını silmir (toxunulmur).
--
-- İdempotentdir. Mövcud cədvəl/sətir silmir.
-- ============================================================

begin;

-- ------------------------------------------------------------
-- 1. Super Admin qoruma trigger-i
-- ------------------------------------------------------------
create or replace function public.macavela_guard_last_super_admin()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_others integer;
begin
  if tg_op = 'DELETE' then
    if old.role = 'super_admin' then
      raise exception 'Super Admin hesabı silinə bilməz';
    end if;
    return old;
  end if;

  -- Super Admin hesabı dondurula bilməz (aktivdən başqa statusa keçirilə bilməz).
  if old.role = 'super_admin'
     and new.status is distinct from old.status
     and new.status is distinct from 'active' then
    raise exception 'Super Admin hesabı dondurula bilməz';
  end if;

  -- Son aktiv Super Admin rolundan məhrum edilə bilməz.
  if old.role = 'super_admin' and old.status = 'active'
     and new.role is distinct from 'super_admin' then
    select count(*) into v_others
      from public.profiles
     where role = 'super_admin'
       and status = 'active'
       and id <> old.id;
    if v_others = 0 then
      raise exception 'Son aktiv Super Admin rolundan məhrum edilə bilməz';
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists macavela_guard_last_super_admin on public.profiles;
create trigger macavela_guard_last_super_admin
  before update or delete on public.profiles
  for each row execute function public.macavela_guard_last_super_admin();

-- ------------------------------------------------------------
-- 2. admin_set_user_status: Super Admin dondurula bilməz
-- ------------------------------------------------------------
create or replace function public.admin_set_user_status(
  p_user_id uuid,
  p_status public.account_status
) returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_role public.user_role;
begin
  if v_uid is null or not public.is_super_admin() then
    raise exception 'Yalnız Super Admin hesab statusunu dəyişə bilər';
  end if;
  if p_user_id is null then
    raise exception 'İstifadəçi göstərilməyib';
  end if;
  if p_user_id = v_uid then
    raise exception 'Öz hesab statusunuzu dəyişə bilməzsiniz';
  end if;
  select role into v_role from public.profiles where id = p_user_id;
  if v_role is null then
    raise exception 'İstifadəçi tapılmadı';
  end if;
  if v_role = 'super_admin' and p_status is distinct from 'active' then
    raise exception 'Super Admin hesabı dondurula bilməz';
  end if;
  update public.profiles set status = p_status where id = p_user_id;
end;
$$;

revoke all on function public.admin_set_user_status(uuid, public.account_status) from public, anon;
grant execute on function public.admin_set_user_status(uuid, public.account_status) to authenticated, service_role;

-- ------------------------------------------------------------
-- 3. admin_delete_account: Super Admin silinə bilməz
-- ------------------------------------------------------------
create or replace function public.admin_delete_account(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_role public.user_role;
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
  select role into v_role from public.profiles where id = p_user_id;
  if v_role is null then
    raise exception 'İstifadəçi tapılmadı';
  end if;
  if v_role = 'super_admin' then
    raise exception 'Super Admin hesabı silinə bilməz';
  end if;
  if v_role in ('admin', 'super_admin') and not public.is_super_admin() then
    raise exception 'Admin hesabını yalnız Super Admin silə bilər';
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

  delete from public.profiles where id = p_user_id;
  delete from auth.users where id = p_user_id;
end;
$$;

revoke all on function public.admin_delete_account(uuid) from public, anon;
grant execute on function public.admin_delete_account(uuid) to authenticated, service_role;

commit;
