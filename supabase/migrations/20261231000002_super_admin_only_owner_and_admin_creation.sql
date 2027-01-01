-- ============================================================
-- MACAVELA — Super Admin yalnız admin@macavela.az + Admin yalnız yeni hesaba
-- (20261231000002)
--
-- Qaydalar:
--   1) Super Admin rolu yalnız admin@macavela.az e-poçtu olan hesaba verilə bilər.
--      Bu hesab super_admin rolundan məhrum edilə bilməz.
--   2) admin@macavela.az-dan başqa heç kəsə (heç Super Admin də) super_admin
--      verilə bilməz — nə trigger, nə də admin_set_role RPC ilə.
--   3) Admin rolu yalnız yeni (hələ təsdiqlənməmiş) hesaba Super Admin
--      tərəfindən verilə bilər. Artıq aktiv/təsdiqlənmiş hesaba admin
--      verilə bilməz (admin_set_role və trigger bloklayır).
--
-- İdempotentdir. Mövcud cədvəl/sətir silmir.
-- ============================================================

begin;

-- ------------------------------------------------------------
-- 1. Profil guard trigger-i (RBAC + yeni qaydalar)
-- ------------------------------------------------------------
create or replace function public.macavela_guard_profile()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  -- Super Admin rolu yalnız admin@macavela.az hesabına verilə bilər.
  if new.role = 'super_admin'
     and lower(coalesce(new.email, '')) <> 'admin@macavela.az' then
    raise exception 'Super Admin rolu yalnız admin@macavela.az hesabına verilə bilər';
  end if;

  -- Server tərəfi (SQL Editor / service_role) dəyişiklikləri keçir.
  if auth.uid() is null then
    return new;
  end if;

  if tg_op = 'INSERT' then
    if new.role = 'super_admin' then
      if not public.is_super_admin() then
        raise exception 'Super Admin rolu verilə bilməz';
      end if;
      return new;
    end if;
    if public.is_super_admin() then
      return new;
    end if;
    if public.is_admin() then
      if new.role in ('admin', 'super_admin') then
        raise exception 'Admin rolunu yalnız Super Admin təyin edə bilər';
      end if;
      return new;
    end if;
    if new.id is distinct from auth.uid() then
      raise exception 'Profil yalnız öz istifadəçiyə aid olmalıdır';
    end if;
    if new.role in ('admin', 'super_admin') then
      raise exception 'Admin rolunu yalnız Super Admin təyin edə bilər';
    end if;
    if new.role not in ('guide', 'business') then
      raise exception 'Yanlış rol: %', new.role;
    end if;
    if coalesce(new.status::text, 'active') <> 'active' then
      raise exception 'Hesab statusunu yalnız admin təyin edə bilər';
    end if;
    new.phone_verified := false;
    return new;
  end if;

  -- UPDATE
  if new.id is distinct from old.id then
    raise exception 'Profil id-si dəyişdirilə bilməz';
  end if;

  -- admin@macavela.az Super Admin səlahiyyətindən məhrum edilə bilməz.
  if old.role = 'super_admin'
     and lower(coalesce(old.email, '')) = 'admin@macavela.az'
     and new.role is distinct from 'super_admin' then
    raise exception 'admin@macavela.az Super Admin səlahiyyətindən məhrum edilə bilməz';
  end if;

  -- Super Admin başqa hesaba verilə bilməz (trigger səviyyəsində).
  if new.role = 'super_admin' and old.role is distinct from 'super_admin' then
    raise exception 'Super Admin rolu verilə bilməz';
  end if;

  -- Admin rolu yalnız yeni (təsdiqlənməmiş) hesaba verilə bilər.
  if new.role = 'admin' and old.role is distinct from 'admin' then
    if not public.is_super_admin() then
      raise exception 'Admin rolunu yalnız Super Admin təyin edə bilər';
    end if;
    if exists (
      select 1 from public.guides g
       where g.user_id = new.id
         and g.verification = 'verified'
    ) then
      raise exception 'Admin rolu yalnız yeni hesaba verilə bilər';
    end if;
  end if;

  if public.is_super_admin() then
    return new;
  end if;

  if public.is_admin() then
    -- Admin başqa admin/super admin hesabına toxuna bilməz.
    if old.role in ('admin', 'super_admin') then
      if new.role is distinct from old.role
         or new.status is distinct from old.status then
        raise exception 'Admin hesabının rolunu yalnız Super Admin dəyişə bilər';
      end if;
      if new.phone_verified is distinct from old.phone_verified then
        raise exception 'Telefon təsdiqini yalnız server dəyişə bilər';
      end if;
      return new;
    end if;
    -- Admin öz rolunu/statusunu dəyişə bilməz.
    if new.id = auth.uid()
       and (new.role is distinct from old.role
            or new.status is distinct from old.status) then
      raise exception 'Öz rolunuzu və statusunuzu dəyişə bilməzsiniz';
    end if;
    if new.role is distinct from old.role
       and new.role not in ('guide', 'business') then
      raise exception 'Admin rolunu yalnız Super Admin təyin edə bilər';
    end if;
    if new.phone_verified is distinct from old.phone_verified then
      raise exception 'Telefon təsdiqini yalnız server dəyişə bilər';
    end if;
    if new.phone is distinct from old.phone then
      new.phone_verified := false;
    end if;
    return new;
  end if;

  -- Adi istifadəçi (guide / business)
  if new.role is distinct from old.role then
    raise exception 'Rolu yalnız admin dəyişə bilər';
  end if;
  if new.status is distinct from old.status then
    raise exception 'Hesab statusunu yalnız admin dəyişə bilər';
  end if;
  if new.phone_verified is distinct from old.phone_verified then
    raise exception 'Telefon təsdiqini yalnız server dəyişə bilər';
  end if;
  if new.phone is distinct from old.phone then
    new.phone_verified := false;
  end if;

  return new;
end;
$$;

drop trigger if exists macavela_guard_profile on public.profiles;
create trigger macavela_guard_profile
  before insert or update on public.profiles
  for each row execute function public.macavela_guard_profile();

-- ------------------------------------------------------------
-- 2. admin_set_role: super_admin yoxdur; admin yalnız yeni hesaba
-- ------------------------------------------------------------
create or replace function public.admin_set_role(
  p_user_id uuid,
  p_role public.user_role
) returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_exists boolean;
begin
  if v_uid is null or not public.is_super_admin() then
    raise exception 'Yalnız Super Admin rol dəyişə bilər';
  end if;
  if p_user_id is null then
    raise exception 'İstifadəçi göstərilməyib';
  end if;
  if p_user_id = v_uid then
    raise exception 'Öz rolunuzu dəyişə bilməzsiniz';
  end if;
  select exists (select 1 from public.profiles where id = p_user_id) into v_exists;
  if not v_exists then
    raise exception 'İstifadəçi tapılmadı';
  end if;
  if p_role = 'super_admin' then
    raise exception 'Super Admin rolu verilə bilməz';
  end if;
  if p_role = 'admin' and exists (
    select 1 from public.guides g
     where g.user_id = p_user_id
       and g.verification = 'verified'
  ) then
    raise exception 'Admin rolu yalnız yeni hesaba verilə bilər';
  end if;
  update public.profiles set role = p_role where id = p_user_id;
end;
$$;

revoke all on function public.admin_set_role(uuid, public.user_role) from public, anon;
grant execute on function public.admin_set_role(uuid, public.user_role) to authenticated, service_role;

commit;
