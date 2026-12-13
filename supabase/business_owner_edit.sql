-- MACAVELA: mağaza sahibi öz mağazasını redaktə edə bilsin.
-- Supabase → SQL Editor → bütün mətni yapışdır → Run.
-- Təkrar işə salmaq təhlükəsizdir.
-- Qeyd: əvvəlcə admin_approvals.sql və business_owners.sql işlədilməlidir.

-- ------------------------------------------------------------
-- 1. Sahiblik yoxlaması (business_owners.sql-də də var)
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

-- ------------------------------------------------------------
-- 2. Mağaza sətri: sahib dəyişiklik edə bilər
-- ------------------------------------------------------------
grant select, insert, update, delete on public.businesses
  to authenticated;

drop policy if exists macavela_businesses_owner_update on public.businesses;
create policy macavela_businesses_owner_update on public.businesses
  for update to authenticated
  using (public.owns_business(id))
  with check (public.owns_business(id));

-- ------------------------------------------------------------
-- 3. Məhsullar: sahib əlavə edir, dəyişir, silir
-- ------------------------------------------------------------
grant select, insert, update, delete on public.business_products
  to authenticated;

drop policy if exists macavela_products_owner_update
  on public.business_products;
create policy macavela_products_owner_update on public.business_products
  for update to authenticated
  using (public.owns_business(business_id))
  with check (public.owns_business(business_id));

drop policy if exists macavela_products_owner_delete
  on public.business_products;
create policy macavela_products_owner_delete on public.business_products
  for delete to authenticated
  using (public.owns_business(business_id));

-- ------------------------------------------------------------
-- 4. Komissiya qaydası: sahib öz mağazası üçün yazır
-- ------------------------------------------------------------
grant select, insert, update on public.commission_rules
  to authenticated;

drop policy if exists macavela_rules_owner_insert on public.commission_rules;
create policy macavela_rules_owner_insert on public.commission_rules
  for insert to authenticated
  with check (public.owns_business(business_id));

drop policy if exists macavela_rules_owner_update on public.commission_rules;
create policy macavela_rules_owner_update on public.commission_rules
  for update to authenticated
  using (public.owns_business(business_id))
  with check (public.owns_business(business_id));

-- ------------------------------------------------------------
-- 5. Şəkillər: sahib `business-images` bucket-inə yükləyir
-- ------------------------------------------------------------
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
-- 6. Yoxlama
-- ------------------------------------------------------------
select id, name, status
  from public.businesses
 order by name;
