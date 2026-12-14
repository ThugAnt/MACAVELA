-- ============================================================
-- MACAVELA — Çek sorğuları (bələdçi → mağaza sahibi)
-- Supabase → SQL Editor → bütün mətni yapışdır → Run.
-- Təkrar işə salmaq təhlükəsizdir.
-- Qeyd: əvvəlcə admin_approvals.sql (is_admin) və business_owners.sql
-- (owns_business) işlədilməlidir.
-- ============================================================

-- ------------------------------------------------------------
-- 1. Cədvəl
--    status: pending | approved | rejected | paid | completed
--    "Gecikir" ayrıca saxlanmır: approved + due_at keçmişsə
--    `receipt_requests_view.effective_status` = 'overdue' olur.
-- ------------------------------------------------------------
create table if not exists public.receipt_requests (
  id                uuid primary key default gen_random_uuid(),
  guide_id          uuid not null default auth.uid(),
  business_id       uuid not null references public.businesses(id) on delete cascade,
  guide_name        text not null default '',
  guide_phone       text not null default '',
  fiscal_id         text not null check (length(btrim(fiscal_id)) between 3 and 64),
  amount            numeric(12, 2) not null check (amount > 0),
  receipt_image_url text not null default '',
  note              text not null default '',
  status            text not null default 'pending'
                    check (status in ('pending', 'approved', 'rejected',
                                      'paid', 'completed')),
  reject_reason     text not null default '',
  due_at            timestamptz,
  decided_at        timestamptz,
  paid_at           timestamptz,
  completed_at      timestamptz,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now()
);

create index if not exists receipt_requests_guide_idx
  on public.receipt_requests (guide_id, created_at desc);

create index if not exists receipt_requests_business_idx
  on public.receipt_requests (business_id, created_at desc);

-- Eyni fiskal ID-li çek aktiv sorğuda bir dəfə olur.
-- Rədd edilmiş çek yenidən göndərilə bilər.
create unique index if not exists receipt_requests_fiscal_active_key
  on public.receipt_requests (upper(btrim(fiscal_id)))
  where status <> 'rejected';

-- ------------------------------------------------------------
-- 2. Köməkçi trigger-lər
--    Bələdçi yalnız "pending" statusu ilə yeni sorğu yarada bilər.
--    Bələdçinin adı serverdə profildən yazılır.
-- ------------------------------------------------------------
create or replace function public.receipt_requests_before_insert()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  new.guide_id := coalesce(auth.uid(), new.guide_id);
  new.status := 'pending';
  new.fiscal_id := btrim(new.fiscal_id);
  new.reject_reason := '';
  new.due_at := null;
  new.decided_at := null;
  new.paid_at := null;
  new.completed_at := null;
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

create or replace function public.receipt_requests_touch()
returns trigger
language plpgsql
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists receipt_requests_touch on public.receipt_requests;
create trigger receipt_requests_touch
  before update on public.receipt_requests
  for each row execute function public.receipt_requests_touch();

-- ------------------------------------------------------------
-- 3. Görünüş: "Gecikir" statusu burada hesablanır
-- ------------------------------------------------------------
create or replace view public.receipt_requests_view
with (security_invoker = true) as
select
  r.id,
  r.guide_id,
  r.business_id,
  b.name as business_name,
  r.guide_name,
  r.guide_phone,
  r.fiscal_id,
  r.amount,
  r.receipt_image_url,
  r.note,
  r.status,
  case
    when r.status = 'approved' and r.due_at is not null and r.due_at < now()
      then 'overdue'
    else r.status
  end as effective_status,
  r.reject_reason,
  r.due_at,
  r.decided_at,
  r.paid_at,
  r.completed_at,
  r.created_at,
  r.updated_at
from public.receipt_requests r
join public.businesses b on b.id = r.business_id;

revoke all on public.receipt_requests_view from anon;
grant select on public.receipt_requests_view to authenticated;

-- ------------------------------------------------------------
-- 4. RLS: bələdçi öz sorğularını, sahib öz mağazasının
--    sorğularını görür. Status yalnız funksiyalarla dəyişir.
-- ------------------------------------------------------------
alter table public.receipt_requests enable row level security;

grant select, insert on public.receipt_requests to authenticated;
revoke update, delete on public.receipt_requests from authenticated;
revoke all on public.receipt_requests from anon;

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

-- ============================================================
-- 5. Status dəyişən funksiyalar (yalnız icazəli istifadəçi)
-- ============================================================

-- Mağaza sahibi təsdiqləyir. Ödəniş son tarixi: Bakı vaxtı ilə
-- günün sonu (ertəsi gün 00:00).
create or replace function public.receipt_request_approve(p_id uuid)
returns text
language plpgsql
security definer
set search_path = public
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
  if v.status <> 'pending' then
    raise exception 'Bu sorğu artıq yekunlaşıb (status: %)', v.status;
  end if;

  update public.receipt_requests
     set status = 'approved',
         decided_at = now(),
         due_at = (
           (date_trunc('day', now() at time zone 'Asia/Baku') + interval '1 day')
             at time zone 'Asia/Baku'
         ),
         updated_at = now()
   where id = p_id;

  return 'approved';
end;
$$;

-- Mağaza sahibi rədd edir. Səbəb məcburidir.
create or replace function public.receipt_request_reject(p_id uuid, p_reason text)
returns text
language plpgsql
security definer
set search_path = public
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
         updated_at = now()
   where id = p_id;

  return 'rejected';
end;
$$;

-- Mağaza sahibi ödənişi tətbiqdən kənarda edib → "Ödədim".
create or replace function public.receipt_request_mark_paid(p_id uuid)
returns text
language plpgsql
security definer
set search_path = public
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
  if v.status <> 'approved' then
    raise exception 'Yalnız təsdiqlənmiş sorğu ödənilə bilər (status: %)', v.status;
  end if;

  update public.receipt_requests
     set status = 'paid', paid_at = now(), updated_at = now()
   where id = p_id;

  return 'paid';
end;
$$;

-- Bələdçi pulu alıb → "Aldım".
create or replace function public.receipt_request_confirm_received(p_id uuid)
returns text
language plpgsql
security definer
set search_path = public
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
     set status = 'completed', completed_at = now(), updated_at = now()
   where id = p_id;

  return 'completed';
end;
$$;

revoke all on function public.receipt_request_approve(uuid) from public;
revoke all on function public.receipt_request_reject(uuid, text) from public;
revoke all on function public.receipt_request_mark_paid(uuid) from public;
revoke all on function public.receipt_request_confirm_received(uuid) from public;

grant execute on function public.receipt_request_approve(uuid) to authenticated;
grant execute on function public.receipt_request_reject(uuid, text) to authenticated;
grant execute on function public.receipt_request_mark_paid(uuid) to authenticated;
grant execute on function public.receipt_request_confirm_received(uuid) to authenticated;

-- Gecikən ödənişlərin sayı (sahib üçün xatırlatma).
create or replace function public.receipt_overdue_count()
returns integer
language sql
stable
security definer
set search_path = public
as $$
  select count(*)::integer
    from public.receipt_requests r
   where r.status = 'approved'
     and r.due_at is not null
     and r.due_at < now()
     and (public.owns_business(r.business_id) or public.is_admin());
$$;

grant execute on function public.receipt_overdue_count() to authenticated;

-- ============================================================
-- 6. Yoxlama
-- ============================================================
select count(*) as cek_sorgulari from public.receipt_requests;
