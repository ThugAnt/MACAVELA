-- ============================================================
-- MACAVELA — Çek sorğuları: əlavə (v2)
-- Əvvəl receipt_requests.sql işlədilibsə, yalnız bu faylı işlədin.
-- Nə edir:
--   1) Çekdə bələdçinin telefon nömrəsini saxlayır (guide_phone).
--   2) Yeni sorğuda ad və nömrəni profildən avtomatik yazır.
--   3) Görünüşə guide_phone sütununu əlavə edir.
-- Təkrar işə salmaq təhlükəsizdir.
-- ============================================================

-- 1. Sütun
alter table public.receipt_requests
  add column if not exists guide_phone text not null default '';

-- 2. Insert trigger-i: ad və nömrə profildən götürülür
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

-- 3. Köhnə sətirləri doldur
update public.receipt_requests r
   set guide_phone = coalesce(p.phone, '')
  from public.profiles p
 where p.id = r.guide_id
   and r.guide_phone = '';

-- 4. Görünüş (sütun sırası dəyişdiyi üçün yenidən yaradılır)
drop view if exists public.receipt_requests_view;

create view public.receipt_requests_view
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

-- 5. Yoxlama
select count(*) as cek_sorgulari,
       count(*) filter (where guide_phone <> '') as telefonu_olan
  from public.receipt_requests;
