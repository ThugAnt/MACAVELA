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
