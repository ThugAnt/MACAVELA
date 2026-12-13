-- MACAVELA: mağaza sahibi funksiyası üçün tam SQL.
-- Supabase → SQL Editor → hamısını yapışdır → Run.
-- Sıra: 1) admin_approvals.sql  2) admin_manage_users.sql  3) business_owners.sql

-- ============================================================
-- FAYL: admin_approvals.sql
-- ============================================================
-- MACAVELA: admin rolu, hesab təsdiqi və mağaza əlavə etmə icazələri.
-- Supabase → SQL Editor → bütün mətni yapışdır → Run.
-- Təkrar işə salmaq təhlükəsizdir.

-- ------------------------------------------------------------
-- 1. Cari istifadəçinin admin olub-olmadığını yoxlayan funksiya
-- ------------------------------------------------------------
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
      from public.profiles p
     where p.id = auth.uid()
       and p.role in ('admin', 'super_admin')
  );
$$;

grant execute on function public.is_admin() to authenticated;

-- ------------------------------------------------------------
-- 2. Admin hesabını təyin etmək
--    Aşağıdakı blokda 'admin@example.com' yerinə öz admin
--    e-poçtunuzu yazıb bir dəfə işə salın.
-- ------------------------------------------------------------
-- insert into public.profiles (id, full_name, email, role)
-- select u.id,
--        coalesce(u.raw_user_meta_data->>'full_name', 'Administrator'),
--        u.email,
--        'admin'
--   from auth.users u
--  where lower(u.email) = lower('admin@example.com')
-- on conflict (id) do update set role = 'admin';

-- ------------------------------------------------------------
-- 3. Bələdçi hesablarının təsdiqi (qəbul / rədd)
--    Admin istənilən istifadəçinin `verification` dəyərini
--    'pending' | 'verified' | 'rejected' kimi dəyişə bilər.
-- ------------------------------------------------------------
alter table public.guides enable row level security;

grant select, insert, update on public.guides to authenticated;

drop policy if exists macavela_guides_admin_write on public.guides;
create policy macavela_guides_admin_write on public.guides
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- ------------------------------------------------------------
-- 4. Mağaza əlavə etmə — yalnız admin
-- ------------------------------------------------------------
alter table public.businesses enable row level security;
grant insert on public.businesses to authenticated;

drop policy if exists macavela_businesses_admin_insert on public.businesses;
create policy macavela_businesses_admin_insert on public.businesses
  for insert to authenticated
  with check (public.is_admin());

alter table public.business_products enable row level security;
grant select, insert on public.business_products to authenticated;

drop policy if exists macavela_products_read on public.business_products;
create policy macavela_products_read on public.business_products
  for select to authenticated using (true);

drop policy if exists macavela_products_admin_insert on public.business_products;
create policy macavela_products_admin_insert on public.business_products
  for insert to authenticated
  with check (public.is_admin());

alter table public.commission_rules enable row level security;
grant select, insert on public.commission_rules to authenticated;

drop policy if exists macavela_rules_admin_insert on public.commission_rules;
create policy macavela_rules_admin_insert on public.commission_rules
  for insert to authenticated
  with check (public.is_admin());

-- ------------------------------------------------------------
-- 5. Yoxlama
-- ------------------------------------------------------------
select id, full_name, email, role from public.profiles order by role;

-- ============================================================
-- FAYL: admin_manage_users.sql
-- ============================================================
-- MACAVELA: istifadəçi idarəetməsi, bələdçilik uzatma sorğuları və şəkillər.
-- Supabase → SQL Editor → bütün mətni yapışdır → Run.
-- Təkrar işə salmaq təhlükəsizdir.
-- Qeyd: əvvəlcə admin_approvals.sql işlədilməlidir (public.is_admin() funksiyası).

-- ------------------------------------------------------------
-- 1. Status və etibarlılıq sütunları
-- ------------------------------------------------------------
alter table public.profiles
  add column if not exists status text not null default 'active';

alter table public.guides
  add column if not exists valid_until date;

-- ------------------------------------------------------------
-- 2. Bələdçilik müddətinin +1 il uzadılması sorğuları
-- ------------------------------------------------------------
create table if not exists public.guide_extension_requests (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null,
  full_name  text not null default '',
  status     text not null default 'pending',
  created_at timestamptz not null default now()
);

alter table public.guide_extension_requests enable row level security;

grant select, insert on public.guide_extension_requests to authenticated;
grant update on public.guide_extension_requests to authenticated;

drop policy if exists macavela_ext_insert on public.guide_extension_requests;
create policy macavela_ext_insert on public.guide_extension_requests
  for insert to authenticated
  with check (user_id = auth.uid());

drop policy if exists macavela_ext_read on public.guide_extension_requests;
create policy macavela_ext_read on public.guide_extension_requests
  for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

drop policy if exists macavela_ext_admin_update on public.guide_extension_requests;
create policy macavela_ext_admin_update on public.guide_extension_requests
  for update to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- ------------------------------------------------------------
-- 3. Hər istifadəçi yalnız öz məlumatını görür (admin hamısını)
-- ------------------------------------------------------------
drop policy if exists macavela_profiles_read on public.profiles;
create policy macavela_profiles_read on public.profiles
  for select to authenticated
  using (id = auth.uid() or public.is_admin());

drop policy if exists macavela_guides_read on public.guides;
create policy macavela_guides_read on public.guides
  for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

-- Istifadəçi öz ad/telefonunu yeniləyə bilər.
grant update on public.profiles to authenticated;
drop policy if exists macavela_profiles_self_update on public.profiles;
create policy macavela_profiles_self_update on public.profiles
  for update to authenticated
  using (id = auth.uid())
  with check (id = auth.uid());

-- Admin istənilən istifadəçinin statusunu dəyişə və hesabı silə bilər.
drop policy if exists macavela_profiles_admin_update on public.profiles;
create policy macavela_profiles_admin_update on public.profiles
  for update to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- ------------------------------------------------------------
-- 4. Şəkillər: `business-images` bucket
-- ------------------------------------------------------------
insert into storage.buckets (id, name, public)
values ('business-images', 'business-images', true)
on conflict (id) do update set public = true;

drop policy if exists macavela_images_read on storage.objects;
create policy macavela_images_read on storage.objects
  for select to public
  using (bucket_id = 'business-images');

drop policy if exists macavela_images_admin_insert on storage.objects;
create policy macavela_images_admin_insert on storage.objects
  for insert to authenticated
  with check (bucket_id = 'business-images' and public.is_admin());

drop policy if exists macavela_images_admin_update on storage.objects;
create policy macavela_images_admin_update on storage.objects
  for update to authenticated
  using (bucket_id = 'business-images' and public.is_admin())
  with check (bucket_id = 'business-images' and public.is_admin());

-- ------------------------------------------------------------
-- 5. Profil kartı şəkli (admin redaktə edir)
-- ------------------------------------------------------------
alter table public.profiles
  add column if not exists avatar_url text not null default '';

-- ------------------------------------------------------------
-- 6. Mağaza və məhsul idarəetməsi (yalnız admin yazır)
-- ------------------------------------------------------------
alter table public.businesses
  add column if not exists status text not null default 'active';

alter table public.businesses
  add column if not exists photo_url text not null default '';

grant select, insert, update, delete on public.businesses to authenticated;
grant select, insert, update, delete on public.business_products to authenticated;

drop policy if exists macavela_businesses_admin_write on public.businesses;
create policy macavela_businesses_admin_write on public.businesses
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists macavela_products_admin_write on public.business_products;
create policy macavela_products_admin_write on public.business_products
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- ============================================================
-- FAYL: business_owners.sql
-- ============================================================
-- MACAVELA: mağaza sahibi hesabları və mağaza limiti.
-- Supabase → SQL Editor → bütün mətni yapışdır → Run.
-- Təkrar işə salmaq təhlükəsizdir.
-- Qeyd: əvvəlcə admin_approvals.sql işlədilməlidir (public.is_admin()).

-- ------------------------------------------------------------
-- 1. İkinci mağaza üçün adminə sorğular
-- ------------------------------------------------------------
create table if not exists public.business_store_requests (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null,
  full_name  text not null default '',
  note       text not null default '',
  status     text not null default 'pending'
             check (status in ('pending', 'approved', 'rejected')),
  -- Təsdiq bir dəfəlikdir: mağaza yaradılanda `used` olur.
  used       boolean not null default false,
  created_at timestamptz not null default now(),
  decided_at timestamptz
);

create index if not exists business_store_requests_user_idx
  on public.business_store_requests (user_id, created_at desc);

-- Bir istifadəçinin eyni anda yalnız bir gözləyən sorğusu ola bilər.
create unique index if not exists business_store_requests_one_pending
  on public.business_store_requests (user_id)
  where status = 'pending';

alter table public.business_store_requests enable row level security;
grant select, insert, update on public.business_store_requests
  to authenticated;

drop policy if exists macavela_store_req_insert
  on public.business_store_requests;
create policy macavela_store_req_insert
  on public.business_store_requests
  for insert to authenticated
  with check (user_id = auth.uid() and status = 'pending');

drop policy if exists macavela_store_req_read
  on public.business_store_requests;
create policy macavela_store_req_read
  on public.business_store_requests
  for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

drop policy if exists macavela_store_req_admin_update
  on public.business_store_requests;
create policy macavela_store_req_admin_update
  on public.business_store_requests
  for update to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- ------------------------------------------------------------
-- 2. Mağaza sahibi ↔ mağaza bağlantısı
-- ------------------------------------------------------------
create table if not exists public.business_users (
  business_id uuid not null references public.businesses(id) on delete cascade,
  user_id     uuid not null,
  created_at  timestamptz not null default now(),
  primary key (business_id, user_id)
);

alter table public.business_users enable row level security;
grant select, insert, delete on public.business_users to authenticated;

-- ------------------------------------------------------------
-- 3. Limit funksiyaları
-- ------------------------------------------------------------
create or replace function public.is_business_owner(p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
     where id = p_user and role = 'business'
  );
$$;

create or replace function public.business_store_count(p_user uuid)
returns integer
language sql
stable
security definer
set search_path = public
as $$
  select count(*)::integer
    from public.business_users
   where user_id = p_user;
$$;

-- 1 pulsuz mağaza + hər istifadə olunmamış təsdiq bir yer açır.
create or replace function public.business_store_slots(p_user uuid)
returns integer
language sql
stable
security definer
set search_path = public
as $$
  select 1 + count(*)::integer
    from public.business_store_requests
   where user_id = p_user
     and status = 'approved'
     and used = false;
$$;

create or replace function public.can_add_business(p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.is_business_owner(p_user)
     and public.business_store_count(p_user)
         < public.business_store_slots(p_user);
$$;

-- Mağaza yaradılandan sonra istifadə olunmuş icazəni bağlayır.
-- Beləliklə mağaza silinsə, yenisini yaratmaq üçün admin yenidən
-- təsdiq verməlidir.
create or replace function public.consume_business_store_request()
returns void
language sql
security definer
set search_path = public
as $$
  update public.business_store_requests
     set used = true
   where id = (
     select id
       from public.business_store_requests
      where user_id = auth.uid()
        and status = 'approved'
        and used = false
      order by decided_at asc nulls last, created_at asc
      limit 1
   );
$$;

grant execute on function public.is_business_owner(uuid) to authenticated;
grant execute on function public.business_store_count(uuid) to authenticated;
grant execute on function public.business_store_slots(uuid) to authenticated;
grant execute on function public.can_add_business(uuid) to authenticated;
grant execute on function public.consume_business_store_request()
  to authenticated;

-- ------------------------------------------------------------
-- 4. Mağaza yaratmaq və silmək icazəsi
-- ------------------------------------------------------------
create or replace function public.owns_business(p_business uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.business_users
     where business_id = p_business and user_id = auth.uid()
  );
$$;

grant execute on function public.owns_business(uuid) to authenticated;

drop policy if exists macavela_business_users_own on public.business_users;
create policy macavela_business_users_own on public.business_users
  for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

drop policy if exists macavela_business_users_insert on public.business_users;
create policy macavela_business_users_insert on public.business_users
  for insert to authenticated
  with check (user_id = auth.uid() and public.can_add_business(auth.uid()));

drop policy if exists macavela_business_users_delete on public.business_users;
create policy macavela_business_users_delete on public.business_users
  for delete to authenticated
  using (user_id = auth.uid() or public.is_admin());

grant select, insert, delete on public.businesses to authenticated;

drop policy if exists macavela_businesses_owner_insert on public.businesses;
create policy macavela_businesses_owner_insert on public.businesses
  for insert to authenticated
  with check (public.can_add_business(auth.uid()));

drop policy if exists macavela_businesses_owner_delete on public.businesses;
create policy macavela_businesses_owner_delete on public.businesses
  for delete to authenticated
  using (public.owns_business(id));

-- Mağaza sahibi öz mağazasının məhsullarını yaza bilər.
grant select, insert, delete on public.business_products to authenticated;

drop policy if exists macavela_products_owner_insert
  on public.business_products;
create policy macavela_products_owner_insert on public.business_products
  for insert to authenticated
  with check (public.owns_business(business_id));

-- Mağaza sahibi şəkil yükləyə bilər.
drop policy if exists macavela_images_owner_insert on storage.objects;
create policy macavela_images_owner_insert on storage.objects
  for insert to authenticated
  with check (bucket_id = 'business-images');

drop policy if exists macavela_images_owner_update on storage.objects;
create policy macavela_images_owner_update on storage.objects
  for update to authenticated
  using (bucket_id = 'business-images')
  with check (bucket_id = 'business-images');

-- ------------------------------------------------------------
-- 5. Yoxlama
-- ------------------------------------------------------------
select id, full_name, status, used
  from public.business_store_requests
 order by created_at;

