-- MACAVELA: tətbiqin bazaya girişi üçün icazələr.
-- Supabase → SQL Editor → bütün mətni yapışdır → Run.
-- Təkrar işə salmaq təhlükəsizdir.

grant usage on schema public to anon, authenticated;

grant select on public.businesses to anon;
grant select on public.businesses, public.commission_rules to authenticated;
grant select on public.guides, public.profiles to authenticated;
grant select on public.business_users to authenticated;
grant select, insert on public.transactions to authenticated;
grant select on public.commission_entries to authenticated;
grant select, insert on public.payouts to authenticated;
grant select on public.guide_balance to authenticated;

alter table public.businesses enable row level security;
alter table public.commission_rules enable row level security;
alter table public.guides enable row level security;
alter table public.profiles enable row level security;
alter table public.business_users enable row level security;
alter table public.transactions enable row level security;
alter table public.commission_entries enable row level security;
alter table public.payouts enable row level security;

drop policy if exists macavela_businesses_read on public.businesses;
create policy macavela_businesses_read on public.businesses
  for select to authenticated using (true);

drop policy if exists macavela_businesses_anon_read on public.businesses;
create policy macavela_businesses_anon_read on public.businesses
  for select to anon using (true);

drop policy if exists macavela_rules_read on public.commission_rules;
create policy macavela_rules_read on public.commission_rules
  for select to authenticated using (true);

-- Hər istifadəçi yalnız öz profilini görür; admin hamısını görür.
-- (əvvəl burada `using (true)` idi — bütün e-poçt və telefonlar açıq idi)
drop policy if exists macavela_profiles_read on public.profiles;
create policy macavela_profiles_read on public.profiles
  for select to authenticated
  using (id = auth.uid() or exists (
    select 1 from public.profiles me
     where me.id = auth.uid()
       and me.role in ('admin', 'super_admin')
  ));

drop policy if exists macavela_guides_read on public.guides;
create policy macavela_guides_read on public.guides
  for select to authenticated
  using (user_id = auth.uid() or exists (
    select 1 from public.profiles me
     where me.id = auth.uid()
       and me.role in ('admin', 'super_admin')
  ));

drop policy if exists macavela_business_users_own on public.business_users;
create policy macavela_business_users_own on public.business_users
  for select to authenticated using (user_id = auth.uid());

drop policy if exists macavela_tx_select on public.transactions;
create policy macavela_tx_select on public.transactions
  for select to authenticated using (
    guide_id = auth.uid()
    or business_id in (
      select bu.business_id from public.business_users bu
      where bu.user_id = auth.uid()
    )
  );

drop policy if exists macavela_tx_insert on public.transactions;
create policy macavela_tx_insert on public.transactions
  for insert to authenticated with check (
    guide_id = auth.uid() and status = 'pending'
  );

drop policy if exists macavela_entries_select on public.commission_entries;
create policy macavela_entries_select on public.commission_entries
  for select to authenticated using (
    transaction_id in (select t.id from public.transactions t)
  );

drop policy if exists macavela_payouts_select on public.payouts;
create policy macavela_payouts_select on public.payouts
  for select to authenticated using (guide_id = auth.uid());

drop policy if exists macavela_payouts_insert on public.payouts;
create policy macavela_payouts_insert on public.payouts
  for insert to authenticated with check (
    guide_id = auth.uid() and status = 'requested'
  );

do $$
declare r record;
begin
  for r in
    select p.oid::regprocedure as sig
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.proname in ('approve_transaction', 'reject_transaction')
  loop
    execute format('grant execute on function %s to authenticated', r.sig);
  end loop;
end $$;

select count(*) as biznes_sayi from public.businesses;
