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
