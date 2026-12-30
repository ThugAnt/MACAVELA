-- ============================================================
-- MACAVELA — Telefon təsdiqi (real SMS OTP) və hesab kodu bərpası
--
-- Bu migrasiya idempotentdir; heç bir cədvəl/sətir silmir.
-- Mövcud RLS siyasətlərini zəiflətmir.
--
-- 1) profiles.phone_verified — yalnız server (service_role) təyin edir.
--    Client `profiles.phone` yazsa belə, təsdiq sayılmır.
-- 2) phone_otp_challenges — 60 saniyəlik göndərmə limiti, 5 cəhd limiti,
--    OTP müddəti (300 saniyə). Yalnız service_role əlçatandır.
-- 3) phone_identity_lookup — telefonla Auth istifadəçisini yalnız
--    service_role (Edge Function) üçün tapır.
-- ============================================================

-- ------------------------------------------------------------
-- 1. profiles.phone_verified
-- ------------------------------------------------------------
alter table public.profiles
  add column if not exists phone_verified boolean not null default false;

-- Profil guard trigger-i: istifadəçi phone_verified dəyərini dəyişə bilməz.
-- Telefon nömrəsi dəyişəndə təsdiq avtomatik sıfırlanır.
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
    -- Telefon təsdiqini yalnız server təyin edir.
    new.phone_verified := false;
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
-- 2. OTP çağırışları (rate limit və cəhd limiti)
-- ------------------------------------------------------------
create table if not exists public.phone_otp_challenges (
  phone        text not null check (phone ~ '^\+[1-9][0-9]{7,14}$'),
  purpose      text not null check (purpose in ('verify', 'recover')),
  user_id      uuid,
  last_sent_at timestamptz not null default now(),
  expires_at   timestamptz not null,
  attempts     integer not null default 0 check (attempts >= 0),
  verified_at  timestamptz,
  primary key (phone, purpose)
);

alter table public.phone_otp_challenges enable row level security;

revoke all on table public.phone_otp_challenges from public, anon, authenticated;
revoke all on table public.phone_otp_challenges from service_role;
grant all on table public.phone_otp_challenges to service_role;

-- Yeni OTP göndərməyə icazə verib-vermədiyini atomik yoxlayır.
-- 60 saniyəlik təkrar göndərmə intervalı və 300 saniyəlik OTP müddəti.
create or replace function public.phone_otp_begin(
  p_phone text,
  p_purpose text,
  p_user_id uuid default null,
  p_ttl_seconds integer default 300,
  p_cooldown_seconds integer default 60
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_row public.phone_otp_challenges%rowtype;
  v_ttl integer;
  v_cooldown integer;
  v_retry integer;
begin
  if p_phone is null or p_phone !~ '^\+[1-9][0-9]{7,14}$' then
    return jsonb_build_object('ok', false, 'code', 'invalid_phone');
  end if;
  if p_purpose is null or p_purpose not in ('verify', 'recover') then
    return jsonb_build_object('ok', false, 'code', 'invalid_purpose');
  end if;

  v_ttl := least(greatest(coalesce(p_ttl_seconds, 300), 60), 900);
  v_cooldown := least(greatest(coalesce(p_cooldown_seconds, 60), 0), 600);

  insert into public.phone_otp_challenges as c
    (phone, purpose, user_id, last_sent_at, expires_at, attempts, verified_at)
  values
    (p_phone, p_purpose, p_user_id, now(),
     now() + make_interval(secs => v_ttl), 0, null)
  on conflict (phone, purpose) do update
    set user_id = excluded.user_id,
        last_sent_at = now(),
        expires_at = excluded.expires_at,
        attempts = 0,
        verified_at = null
    where c.last_sent_at <= now() - make_interval(secs => v_cooldown);

  if found then
    return jsonb_build_object(
      'ok', true,
      'resend_after', v_cooldown,
      'expires_in', v_ttl
    );
  end if;

  select * into v_row
    from public.phone_otp_challenges
   where phone = p_phone
     and purpose = p_purpose;

  v_retry := greatest(
    1,
    ceil(extract(epoch from (
      v_row.last_sent_at + make_interval(secs => v_cooldown) - now()
    )))::int
  );

  return jsonb_build_object(
    'ok', false,
    'code', 'rate_limited',
    'retry_after', coalesce(v_retry, v_cooldown)
  );
end;
$$;

revoke all on function public.phone_otp_begin(text, text, uuid, integer, integer)
  from public, anon, authenticated;
grant execute on function public.phone_otp_begin(text, text, uuid, integer, integer)
  to service_role;

-- Doğrulama cəhdini qeyd edir: 5 cəhd limiti və OTP müddəti yoxlanır.
create or replace function public.phone_otp_attempt(
  p_phone text,
  p_purpose text
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_row public.phone_otp_challenges%rowtype;
  v_left integer;
begin
  if p_phone is null or p_purpose is null or p_purpose not in ('verify', 'recover') then
    return jsonb_build_object('ok', false, 'code', 'expired');
  end if;

  select * into v_row
    from public.phone_otp_challenges
   where phone = p_phone
     and purpose = p_purpose
     for update;

  if not found or v_row.expires_at is null or v_row.expires_at < now() then
    return jsonb_build_object('ok', false, 'code', 'expired');
  end if;

  if v_row.attempts >= 5 then
    return jsonb_build_object('ok', false, 'code', 'too_many_attempts');
  end if;

  update public.phone_otp_challenges
     set attempts = attempts + 1
   where phone = p_phone
     and purpose = p_purpose;

  v_left := greatest(0, 4 - v_row.attempts);
  return jsonb_build_object('ok', true, 'attempts_left', v_left);
end;
$$;

revoke all on function public.phone_otp_attempt(text, text)
  from public, anon, authenticated;
grant execute on function public.phone_otp_attempt(text, text)
  to service_role;

-- Uğurlu təsdiqdən sonra qeyd edir.
create or replace function public.phone_otp_mark_verified(
  p_phone text,
  p_purpose text
)
returns boolean
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  update public.phone_otp_challenges
     set verified_at = now()
   where phone = p_phone
     and purpose = p_purpose;
  return found;
end;
$$;

revoke all on function public.phone_otp_mark_verified(text, text)
  from public, anon, authenticated;
grant execute on function public.phone_otp_mark_verified(text, text)
  to service_role;

-- ------------------------------------------------------------
-- 3. Telefonla Auth istifadəçisini tapmaq (yalnız service_role)
-- ------------------------------------------------------------
create or replace function public.phone_identity_lookup(p_phone text)
returns table (
  user_id uuid,
  phone_confirmed boolean,
  role text,
  status text,
  phone_verified boolean,
  full_name text
)
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select u.id as user_id,
         (u.phone is not null
          and u.phone = p_phone
          and u.phone_confirmed_at is not null) as phone_confirmed,
         coalesce(p.role::text, 'guide') as role,
         coalesce(p.status::text, 'active') as status,
         coalesce(p.phone_verified, false) as phone_verified,
         coalesce(p.full_name, '') as full_name
    from auth.users u
    left join public.profiles p on p.id = u.id
   where u.phone = p_phone
   limit 1;
$$;

revoke all on function public.phone_identity_lookup(text)
  from public, anon, authenticated;
grant execute on function public.phone_identity_lookup(text)
  to service_role;
