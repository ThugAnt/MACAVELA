-- ============================================================
-- MACAVELA — Bildirişlər və adminə müraciətlər
-- Supabase → SQL Editor → bütün mətni yapışdır → Run.
-- Təkrar işə salmaq təhlükəsizdir.
--
-- Nə edir:
--   1) notifications cədvəli: hər istifadəçi yalnız öz bildirişlərini görür.
--   2) Trigger-lər bildirişi avtomatik yaradır:
--      - bələdçi çek sorğusu göndərdi → mağaza sahibinə (sahib yoxdursa adminə)
--      - çek qəbul / rədd edildi → bələdçiyə (səbəb ilə)
--      - mağaza əlavə etmək istəyi → adminə
--      - yeni hesab → adminə
--      - +1 il uzatma sorğusu → adminə
--      - adminə müraciət → adminə
--      - admin profili dəyişdi → istifadəçiyə
--   3) admin_appeals cədvəli: ayarlardan adminə müraciət.
-- ============================================================

begin;

-- ------------------------------------------------------------
-- 1. Cədvəllər
-- ------------------------------------------------------------
create table if not exists public.notifications (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null,
  title      text not null default '',
  body       text not null default '',
  kind       text not null default '',
  ref_id     uuid,
  read_at    timestamptz,
  created_at timestamptz not null default now()
);

create index if not exists notifications_user_idx
  on public.notifications (user_id, created_at desc);

create table if not exists public.admin_appeals (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null default auth.uid(),
  full_name  text not null default '',
  message    text not null check (length(btrim(message)) > 0),
  status     text not null default 'pending'
             check (status in ('pending', 'approved', 'rejected')),
  created_at timestamptz not null default now(),
  decided_at timestamptz
);

-- ------------------------------------------------------------
-- 2. RLS
-- ------------------------------------------------------------
alter table public.notifications enable row level security;
alter table public.admin_appeals enable row level security;

grant select, update on public.notifications to authenticated;
revoke insert, delete on public.notifications from authenticated;

drop policy if exists macavela_notifications_read on public.notifications;
create policy macavela_notifications_read on public.notifications
  for select to authenticated
  using (user_id = auth.uid());

drop policy if exists macavela_notifications_update on public.notifications;
create policy macavela_notifications_update on public.notifications
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

grant select, insert, update on public.admin_appeals to authenticated;

drop policy if exists macavela_appeals_insert on public.admin_appeals;
create policy macavela_appeals_insert on public.admin_appeals
  for insert to authenticated
  with check (user_id = auth.uid() and status = 'pending');

drop policy if exists macavela_appeals_read on public.admin_appeals;
create policy macavela_appeals_read on public.admin_appeals
  for select to authenticated
  using (
    user_id = auth.uid()
    or exists (
      select 1 from public.profiles p
       where p.id = auth.uid()
         and p.role in ('admin', 'super_admin')
    )
  );

drop policy if exists macavela_appeals_admin_update on public.admin_appeals;
create policy macavela_appeals_admin_update on public.admin_appeals
  for update to authenticated
  using (
    exists (
      select 1 from public.profiles p
       where p.id = auth.uid()
         and p.role in ('admin', 'super_admin')
    )
  )
  with check (true);

-- ------------------------------------------------------------
-- 3. Köməkçi funksiya
-- ------------------------------------------------------------
create or replace function public.macavela_notify(
  p_user  uuid,
  p_title text,
  p_body  text,
  p_kind  text,
  p_ref   uuid default null
) returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if p_user is null then
    return;
  end if;
  insert into public.notifications (user_id, title, body, kind, ref_id)
  values (p_user, coalesce(p_title, ''), coalesce(p_body, ''),
          coalesce(p_kind, ''), p_ref);
end;
$$;

revoke all on function public.macavela_notify(uuid, text, text, text, uuid)
  from public, authenticated;

-- Adminlərin siyahısı (trigger-lər üçün).
create or replace function public.macavela_is_admin_user(p_uid uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1 from public.profiles p
     where p.id = p_uid and p.role in ('admin', 'super_admin')
  );
$$;

revoke all on function public.macavela_is_admin_user(uuid)
  from public, authenticated;

-- ------------------------------------------------------------
-- 4. Çek sorğusu: göndərən → mağaza sahibi (sahib yoxdursa admin)
-- ------------------------------------------------------------
create or replace function public.macavela_notify_receipt_insert()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_name   text;
  v_biz    text;
  v_amount text;
  v_owners int := 0;
  r        record;
begin
  v_name := coalesce(nullif(btrim(new.guide_name), ''), 'Bələdçi');
  select coalesce(b.name, '') into v_biz
    from public.businesses b where b.id = new.business_id;
  v_amount := to_char(new.amount, 'FM999999990.00');

  for r in
    select bu.user_id
      from public.business_users bu
     where bu.business_id = new.business_id
  loop
    v_owners := v_owners + 1;
    perform public.macavela_notify(
      r.user_id,
      v_name || ' çek sorğusu göndərdi',
      coalesce(nullif(v_biz, ''), 'Mağaza') || ' · ' || v_amount || ' AZN',
      'receipt_request',
      new.id
    );
  end loop;

  -- Mağazanın sahibi yoxdursa (admin yaradıb) — adminlərə gedir.
  if v_owners = 0 then
    for r in
      select p.id from public.profiles p
       where p.role in ('admin', 'super_admin')
    loop
      perform public.macavela_notify(
        r.id,
        v_name || ' çek sorğusu göndərdi',
        coalesce(nullif(v_biz, ''), 'Mağaza') || ' · ' || v_amount || ' AZN',
        'receipt_request',
        new.id
      );
    end loop;
  end if;

  return null;
end;
$$;

drop trigger if exists trg_notify_receipt_insert on public.receipt_requests;
create trigger trg_notify_receipt_insert
  after insert on public.receipt_requests
  for each row execute function public.macavela_notify_receipt_insert();

-- ------------------------------------------------------------
-- 5. Çek təsdiq / rədd: mağaza sahibi → bələdçi (səbəb ilə)
-- ------------------------------------------------------------
create or replace function public.macavela_notify_receipt_update()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_biz    text;
  v_amount text;
  v_title  text;
  v_body   text;
begin
  if old.status is not distinct from new.status then
    return null;
  end if;
  if new.status not in ('approved', 'rejected') then
    return null;
  end if;

  select coalesce(b.name, '') into v_biz
    from public.businesses b where b.id = new.business_id;
  v_amount := to_char(new.amount, 'FM999999990.00');

  if new.status = 'approved' then
    v_title := 'Tələb etdiyiniz çek qəbul edildi';
    v_body  := coalesce(nullif(v_biz, ''), 'Mağaza') || ' · ' || v_amount || ' AZN';
  else
    v_title := 'Tələb etdiyiniz çek rədd edildi';
    v_body  := coalesce(nullif(v_biz, ''), 'Mağaza') || ' · ' || v_amount || ' AZN';
    if coalesce(btrim(new.reject_reason), '') <> '' then
      v_body := v_body || ' · Səbəb: ' || btrim(new.reject_reason);
    end if;
  end if;

  perform public.macavela_notify(
    new.guide_id, v_title, v_body, 'receipt_decision', new.id
  );
  return null;
end;
$$;

drop trigger if exists trg_notify_receipt_update on public.receipt_requests;
create trigger trg_notify_receipt_update
  after update on public.receipt_requests
  for each row execute function public.macavela_notify_receipt_update();

-- ------------------------------------------------------------
-- 6. Mağaza əlavə etmək istəyi: mağaza sahibi → admin
-- ------------------------------------------------------------
create or replace function public.macavela_notify_store_request()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_name text;
  r      record;
begin
  select coalesce(nullif(btrim(p.full_name), ''), nullif(btrim(new.full_name), ''), 'İstifadəçi')
    into v_name
    from public.profiles p where p.id = new.user_id;
  v_name := coalesce(v_name, nullif(btrim(new.full_name), ''), 'İstifadəçi');

  for r in
    select p.id from public.profiles p
     where p.role in ('admin', 'super_admin')
  loop
    perform public.macavela_notify(
      r.id,
      'Yeni mağaza sorğusu',
      v_name || ' adlı istifadəçi mağaza əlavə etmək istəyir',
      'store_request',
      new.id
    );
  end loop;
  return null;
end;
$$;

drop trigger if exists trg_notify_store_request on public.business_store_requests;
create trigger trg_notify_store_request
  after insert on public.business_store_requests
  for each row execute function public.macavela_notify_store_request();

-- ------------------------------------------------------------
-- 7. +1 il uzatma sorğusu → admin
-- ------------------------------------------------------------
create or replace function public.macavela_notify_extension_request()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_name text;
  r      record;
begin
  select coalesce(nullif(btrim(p.full_name), ''), nullif(btrim(new.full_name), ''), 'İstifadəçi')
    into v_name
    from public.profiles p where p.id = new.user_id;
  v_name := coalesce(v_name, nullif(btrim(new.full_name), ''), 'İstifadəçi');

  for r in
    select p.id from public.profiles p
     where p.role in ('admin', 'super_admin')
  loop
    perform public.macavela_notify(
      r.id,
      'Uzatma sorğusu',
      v_name || ' adlı istifadəçi +1 illik bələdçilik tələb edir',
      'extension_request',
      new.id
    );
  end loop;
  return null;
end;
$$;

drop trigger if exists trg_notify_extension_request on public.guide_extension_requests;
create trigger trg_notify_extension_request
  after insert on public.guide_extension_requests
  for each row execute function public.macavela_notify_extension_request();

-- ------------------------------------------------------------
-- 8. Adminə müraciət → admin
-- ------------------------------------------------------------
create or replace function public.macavela_notify_appeal()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_name text;
  r      record;
begin
  select coalesce(nullif(btrim(p.full_name), ''), nullif(btrim(new.full_name), ''), 'İstifadəçi')
    into v_name
    from public.profiles p where p.id = new.user_id;
  v_name := coalesce(v_name, nullif(btrim(new.full_name), ''), 'İstifadəçi');

  for r in
    select p.id from public.profiles p
     where p.role in ('admin', 'super_admin')
  loop
    perform public.macavela_notify(
      r.id,
      'Adminə müraciət',
      v_name || ' adlı istifadəçi yazdı: ' || btrim(new.message),
      'appeal',
      new.id
    );
  end loop;
  return null;
end;
$$;

drop trigger if exists trg_notify_appeal on public.admin_appeals;
create trigger trg_notify_appeal
  after insert on public.admin_appeals
  for each row execute function public.macavela_notify_appeal();

-- ------------------------------------------------------------
-- 9. Yeni hesab sorğusu → admin
-- ------------------------------------------------------------
create or replace function public.macavela_notify_profile_insert()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_name text;
  r      record;
begin
  -- Yalnız istifadəçinin özü qeydiyyatdan keçəndə (SQL Editor keçmir).
  if auth.uid() is null or auth.uid() is distinct from new.id then
    return null;
  end if;
  if new.role not in ('guide', 'business') then
    return null;
  end if;

  v_name := coalesce(nullif(btrim(new.full_name), ''), nullif(btrim(new.email), ''), 'İstifadəçi');

  for r in
    select p.id from public.profiles p
     where p.role in ('admin', 'super_admin')
       and p.id <> new.id
  loop
    perform public.macavela_notify(
      r.id,
      'Yeni hesab sorğusu',
      v_name || ' adlı istifadəçi hesab yaratmaq istəyir',
      'account_request',
      new.id
    );
  end loop;
  return null;
end;
$$;

drop trigger if exists trg_notify_profile_insert on public.profiles;
create trigger trg_notify_profile_insert
  after insert on public.profiles
  for each row execute function public.macavela_notify_profile_insert();

-- ------------------------------------------------------------
-- 10. Admin profilə düzəliş etdi → istifadəçiyə
-- ------------------------------------------------------------
create or replace function public.macavela_notify_profile_update()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null or auth.uid() = new.id then
    return null;
  end if;
  if not public.macavela_is_admin_user(auth.uid()) then
    return null;
  end if;

  if new.full_name is not distinct from old.full_name
     and new.phone is not distinct from old.phone
     and new.email is not distinct from old.email
     and new.avatar_url is not distinct from old.avatar_url
     and new.role is not distinct from old.role then
    return null;
  end if;

  perform public.macavela_notify(
    new.id,
    'Admin hesab profilinizə düzəliş etdi',
    'Profil məlumatlarınız admin tərəfindən yeniləndi.',
    'profile_edit',
    new.id
  );
  return null;
end;
$$;

drop trigger if exists trg_notify_profile_update on public.profiles;
create trigger trg_notify_profile_update
  after update on public.profiles
  for each row execute function public.macavela_notify_profile_update();

commit;

-- Yoxlama
select
  (select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.proname like 'macavela_notify%') as bildiris_funksiyalari,
  (select count(*) from pg_trigger t join pg_class c on c.oid = t.tgrelid
    where not t.tgisinternal
      and t.tgname like 'trg_notify_%') as trigger_sayi;
