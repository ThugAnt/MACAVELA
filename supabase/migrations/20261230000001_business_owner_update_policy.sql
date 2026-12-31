-- Mağaza sahibi öz mağazasının məlumatını (o cümlədən şəklini) yeniləyə bilsin.
-- Əvvəl yalnız admin yazma və sahibin silməsi var idi; sahibin update siyasəti yox idi.

drop policy if exists macavela_businesses_owner_update on public.businesses;
create policy macavela_businesses_owner_update on public.businesses
  for update to authenticated
  using (public.owns_business(id))
  with check (public.owns_business(id));
