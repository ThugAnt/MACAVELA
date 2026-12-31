-- ============================================================
-- MACAVELA — RBAC (Super Admin), komissiya versiyaları, çıxarış
-- və bildiriş idarəetməsi (20261228000001)
--
-- İdempotentdir. Mövcud cədvəl/sətir silmir.
-- Mövcud `delete_my_account()` funksiyasına toxunmur.
-- ============================================================

begin;

-- ------------------------------------------------------------
-- 1. Super Admin yoxlaması
-- ------------------------------------------------------------
create or replace function public.is_super_admin()
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
      from public.profiles
     where id = auth.uid()
       and role = 'super_admin'
       and coalesce(status::text, 'active') = 'active'
  );
$$;

revoke all on function public.is_super_admin() from public, anon;
grant execute on function public.is_super_admin() to authenticated, service_role;

-- ------------------------------------------------------------
-- 2. Profil guard trigger-i (RBAC)
--    - super_admin: hər şey (son super admin qoruması ayrıca trigger)
--    - admin: yalnız guide/business hesabların rolunu (guide/business)
--      və statusunu dəyişə bilər; admin/super_admin sətrinə toxuna bilməz;
--      öz rolunu/statusunu dəyişə bilməz
--    - guide/business: rol/status dəyişə bilməz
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

  if tg_op = 'INSERT' then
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
      raise exception 'Admin rolunu yalnız admin təyin edə bilər';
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
-- 3. Son aktiv Super Admin qoruması (silinmə / deaktivasiya / rol dəyişmə)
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
    if old.role = 'super_admin' and old.status = 'active' then
      select count(*) into v_others
        from public.profiles
       where role = 'super_admin'
         and status = 'active'
         and id <> old.id;
      if v_others = 0 then
        raise exception 'Son aktiv Super Admin silinə bilməz';
      end if;
    end if;
    return old;
  end if;

  if old.role = 'super_admin' and old.status = 'active'
     and (new.role is distinct from 'super_admin'
          or new.status is distinct from 'active') then
    select count(*) into v_others
      from public.profiles
     where role = 'super_admin'
       and status = 'active'
       and id <> old.id;
    if v_others = 0 then
      raise exception 'Son aktiv Super Admin deaktiv edilə və ya rolundan məhrum edilə bilməz';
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
-- 4. Super Admin RPC-ləri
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
  update public.profiles set role = p_role where id = p_user_id;
end;
$$;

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
  v_exists boolean;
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
  select exists (select 1 from public.profiles where id = p_user_id) into v_exists;
  if not v_exists then
    raise exception 'İstifadəçi tapılmadı';
  end if;
  update public.profiles set status = p_status where id = p_user_id;
end;
$$;

revoke all on function public.admin_set_role(uuid, public.user_role) from public, anon;
revoke all on function public.admin_set_user_status(uuid, public.account_status) from public, anon;
grant execute on function public.admin_set_role(uuid, public.user_role) to authenticated, service_role;
grant execute on function public.admin_set_user_status(uuid, public.account_status) to authenticated, service_role;

-- ------------------------------------------------------------
-- 5. admin_delete_account: admin iyerarxiyası + son super admin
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
  v_status public.account_status;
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
  select role, status into v_role, v_status
    from public.profiles where id = p_user_id;
  if v_role is null then
    raise exception 'İstifadəçi tapılmadı';
  end if;
  if v_role in ('admin', 'super_admin') and not public.is_super_admin() then
    raise exception 'Admin hesabını yalnız Super Admin silə bilər';
  end if;
  if v_role = 'super_admin' and v_status = 'active' then
    if (select count(*) from public.profiles
         where role = 'super_admin' and status = 'active' and id <> p_user_id) = 0 then
      raise exception 'Son aktiv Super Admin silinə bilməz';
    end if;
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

-- ------------------------------------------------------------
-- 6. Komissiya qaydaları: versiya, tarix, audit
-- ------------------------------------------------------------
alter table public.commission_entries
  add column if not exists rule_id uuid;

create unique index if not exists commission_entries_tx_unique
  on public.commission_entries (transaction_id);

-- Cari aktiv qaydaya görə komissiya məbləği (yalnız server hesablayır).
create or replace function public.macavela_commission_for(
  p_business_id uuid,
  p_amount numeric
) returns numeric
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
  r public.commission_rules%rowtype;
  v numeric := 0;
begin
  select * into r
    from public.commission_rules
   where business_id = p_business_id
     and is_active
     and (valid_from is null or valid_from <= current_date)
     and (valid_to is null or valid_to >= current_date)
   order by version desc
   limit 1;
  if found then
    if r.type = 'fixed' then
      v := r.value;
    else
      v := round(coalesce(p_amount, 0) * r.value / 100.0, 2);
    end if;
  else
    select round(coalesce(p_amount, 0)
                 * coalesce(b.commission_percent, 10) / 100.0, 2)
      into v
      from public.businesses b
     where b.id = p_business_id;
  end if;
  return coalesce(v, 0);
end;
$$;

revoke all on function public.macavela_commission_for(uuid, numeric) from public, anon;

-- Yeni əməliyyat üçün komissiya yazısı (bir əməliyyat = bir yazı).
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
  begin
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
    insert into public.commission_entries
      (transaction_id, beneficiary_id, guide_id, amount, currency, status, rule_id)
    values
      (new.id, coalesce(new.guide_id, new.business_id), new.guide_id,
       v_amount, 'AZN', 'approved', v_rule);
  exception when others then
    raise notice 'commission_entries yazılmadı: %', sqlerrm;
  end;
  return new;
end;
$$;

revoke all on function public.macavela_sync_commission_entry()
  from public, anon, authenticated;

-- Admin yeni komissiya qaydası təyin edir. Köhnə qayda deaktiv olur,
-- keçmiş əməliyyatların komissiya yazıları dəyişmir.
create or replace function public.admin_set_commission_rule(
  p_business_id uuid,
  p_type public.commission_type,
  p_value numeric,
  p_valid_from date default null,
  p_valid_to date default null,
  p_label text default ''
) returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_version integer;
  v_id uuid;
  v_from date := coalesce(p_valid_from, current_date);
begin
  if v_uid is null or not public.is_admin() then
    raise exception 'Yalnız admin komissiya qaydası yarada bilər';
  end if;
  if p_business_id is null
     or not exists (select 1 from public.businesses where id = p_business_id) then
    raise exception 'Obyekt tapılmadı';
  end if;
  if p_value is null or p_value <= 0 then
    raise exception 'Komissiya dəyəri sıfırdan böyük olmalıdır';
  end if;
  if p_type = 'percent' and p_value > 100 then
    raise exception 'Faiz 100-dən çox ola bilməz';
  end if;
  if p_valid_to is not null and p_valid_to < v_from then
    raise exception 'Bitmə tarixi başlama tarixindən əvvəl ola bilməz';
  end if;

  update public.commission_rules
     set is_active = false
   where business_id = p_business_id
     and is_active;

  select coalesce(max(version), 0) + 1 into v_version
    from public.commission_rules
   where business_id = p_business_id;

  insert into public.commission_rules
    (business_id, type, value, valid_from, valid_to, version, is_active,
     created_by, label)
  values
    (p_business_id, p_type, p_value, v_from, p_valid_to, v_version, true,
     v_uid, coalesce(p_label, ''))
  returning id into v_id;

  return v_id;
end;
$$;

create or replace function public.admin_set_commission_rule_active(
  p_rule_id uuid,
  p_active boolean
) returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_business uuid;
begin
  if auth.uid() is null or not public.is_admin() then
    raise exception 'Yalnız admin komissiya qaydasını dəyişə bilər';
  end if;
  select business_id into v_business
    from public.commission_rules where id = p_rule_id;
  if v_business is null then
    raise exception 'Qayda tapılmadı';
  end if;
  if p_active then
    update public.commission_rules
       set is_active = false
     where business_id = v_business
       and is_active
       and id <> p_rule_id;
  end if;
  update public.commission_rules
     set is_active = coalesce(p_active, false)
   where id = p_rule_id;
end;
$$;

revoke all on function public.admin_set_commission_rule(uuid, public.commission_type, numeric, date, date, text) from public, anon;
revoke all on function public.admin_set_commission_rule_active(uuid, boolean) from public, anon;
grant execute on function public.admin_set_commission_rule(uuid, public.commission_type, numeric, date, date, text) to authenticated, service_role;
grant execute on function public.admin_set_commission_rule_active(uuid, boolean) to authenticated, service_role;

-- ------------------------------------------------------------
-- 7. Çıxarış (payout): admin qərarı, idempotent, ikiqat ödəniş yoxdur
-- ------------------------------------------------------------
create unique index if not exists payouts_provider_ref_unique
  on public.payouts (provider_ref)
  where provider_ref is not null and btrim(provider_ref) <> '';

create or replace function public.admin_set_payout_status(
  p_payout_id uuid,
  p_status public.payout_status,
  p_provider_ref text default null
) returns text
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v public.payouts%rowtype;
  v_ref text := nullif(btrim(coalesce(p_provider_ref, '')), '');
begin
  if v_uid is null or not public.is_admin() then
    raise exception 'Yalnız admin çıxarışa qərar verə bilər';
  end if;
  select * into v from public.payouts where id = p_payout_id for update;
  if not found then
    raise exception 'Çıxarış sorğusu tapılmadı';
  end if;
  if p_status is null then
    raise exception 'Status göstərilməyib';
  end if;
  -- İdempotentlik: eyni status təkrar göndərilirsə heç nə dəyişmir.
  if v.status = p_status then
    return 'unchanged';
  end if;
  if v.status in ('paid', 'rejected') then
    raise exception 'Bu çıxarış artıq yekunlaşıb (status: %)', v.status;
  end if;
  if v.status = 'requested' and p_status not in ('processing', 'paid', 'rejected') then
    raise exception 'Yanlış status keçidi: % -> %', v.status, p_status;
  end if;
  if v.status = 'processing' and p_status not in ('paid', 'rejected') then
    raise exception 'Yanlış status keçidi: % -> %', v.status, p_status;
  end if;
  if p_status = 'paid' and v.amount is null then
    raise exception 'Çıxarış məbləği göstərilməyib';
  end if;

  update public.payouts
     set status = p_status,
         provider_ref = coalesce(v_ref, provider_ref),
         processed_at = case
           when p_status in ('paid', 'rejected') then now()
           else processed_at
         end
   where id = p_payout_id;

  return p_status::text;
end;
$$;

revoke all on function public.admin_set_payout_status(uuid, public.payout_status, text) from public, anon;
grant execute on function public.admin_set_payout_status(uuid, public.payout_status, text) to authenticated, service_role;

-- ------------------------------------------------------------
-- 8. Bildirişlər: admin göndərişi + admin oxu
-- ------------------------------------------------------------
drop policy if exists macavela_notifications_admin_read on public.notifications;
create policy macavela_notifications_admin_read on public.notifications
  for select to authenticated using (public.is_admin());

create or replace function public.admin_send_notification(
  p_title text,
  p_body text,
  p_audience text,
  p_user_id uuid default null
) returns integer
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_count integer := 0;
  v_title text := btrim(coalesce(p_title, ''));
  v_body text := btrim(coalesce(p_body, ''));
begin
  if v_uid is null or not public.is_admin() then
    raise exception 'Yalnız admin bildiriş göndərə bilər';
  end if;
  if v_title = '' or v_body = '' then
    raise exception 'Başlıq və mətn boş ola bilməz';
  end if;
  if p_audience not in ('all', 'guide', 'business', 'user') then
    raise exception 'Yanlış auditoriya: %', p_audience;
  end if;

  if p_audience = 'user' then
    if p_user_id is null
       or not exists (select 1 from public.profiles where id = p_user_id) then
      raise exception 'İstifadəçi tapılmadı';
    end if;
    insert into public.notifications (user_id, title, body, kind)
    values (p_user_id, v_title, v_body, 'admin');
    v_count := 1;
  else
    insert into public.notifications (user_id, title, body, kind)
    select p.id, v_title, v_body, 'admin'
      from public.profiles p
     where coalesce(p.status::text, 'active') = 'active'
       and (
         p_audience = 'all'
         or (p_audience = 'guide' and p.role = 'guide')
         or (p_audience = 'business' and p.role = 'business')
       );
    get diagnostics v_count = row_count;
  end if;

  return v_count;
end;
$$;

revoke all on function public.admin_send_notification(text, text, text, uuid) from public, anon;
grant execute on function public.admin_send_notification(text, text, text, uuid) to authenticated, service_role;

-- ------------------------------------------------------------
-- 9. Audit jurnalları: yalnız oxuma + əlavə (dəyişmə/silmə qadağan)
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
