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
