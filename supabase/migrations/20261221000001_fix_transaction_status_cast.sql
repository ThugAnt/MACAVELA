-- ============================================================
-- MACAVELA — approve_transaction / reject_transaction düzəlişi
-- (migration 20261221000001)
--
-- Problem: `transactions.status` istehsalatda `public.tx_status` enum-udur.
-- Əvvəlki versiya status-u `::text` kimi yazırdı və PostgreSQL
-- "column status is of type tx_status but expression is of type text"
-- xətası verirdi; nəticədə çek təsdiqi/rəddi işləmirdi.
--
-- Düzəliş: hər sütunun tipi `pg_attribute`-dən oxunur və düzgün tipə
-- cast olunur. Təkrar işə salmaq təhlükəsizdir.
-- ============================================================

begin;

create or replace function public.approve_transaction(
  p_tx       uuid,
  p_eligible numeric default null
) returns text
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_business uuid;
  v_guide    uuid;
  v_status   text;
  v_gross    numeric;
  v_eligible numeric;
  v_percent  numeric;
  v_rule_type text;
  v_rule_value numeric;
  v_commission bigint;
  v_sets     text := '';
  v_key      text;
  v_type     text;
  v_count integer;
  j          jsonb;
begin
  select t.business_id, t.guide_id, t.status, t.gross_amount
    into v_business, v_guide, v_status, v_gross
    from public.transactions t
   where t.id = p_tx
   for update;

  if v_status is null then
    raise exception 'Çek tapılmadı';
  end if;

  if auth.uid() is not null then
    if not (public.is_admin() or public.owns_business(v_business)) then
      raise exception 'Bu çek üçün icazəniz yoxdur';
    end if;
    if v_guide = auth.uid() and not public.is_admin() then
      raise exception 'Öz çekinizi təsdiqləyə bilməzsiniz';
    end if;
  end if;

  if v_status not in ('draft', 'pending', 'disputed') then
    raise exception 'Bu çek artıq yekunlaşıb (status: %)', v_status;
  end if;

  if v_gross is null and public.macavela_col_exists('transactions', 'gross_qepik') then
    execute 'select round(gross_qepik::numeric / 100, 2) from public.transactions where id = $1'
      into v_gross using p_tx;
  end if;

  v_eligible := coalesce(p_eligible, v_gross, 0);
  if v_gross is null or v_gross <= 0 then
    raise exception 'Çekin məbləği düzgün deyil';
  end if;
  if v_eligible <= 0 or v_eligible > v_gross then
    raise exception 'Hesaba alınan məbləğ çek məbləğindən böyük və ya sıfır ola bilməz';
  end if;

  if to_regclass('public.commission_rules') is not null then
    select r.type::text, r.value::numeric
      into v_rule_type, v_rule_value
      from public.commission_rules r
     where r.business_id = v_business
       and r.is_active
       and (r.valid_from is null or r.valid_from <= current_date)
       and (r.valid_to is null or r.valid_to >= current_date)
     order by r.version desc nulls last
     limit 1;
  end if;

  if v_rule_value is null then
    select b.commission_percent into v_percent
      from public.businesses b where b.id = v_business;
  else
    v_percent := v_rule_value;
  end if;
  v_percent := coalesce(v_percent, 10);
  if v_percent < 0 then
    raise exception 'Komissiya dəyəri düzgün deyil';
  end if;

  if coalesce(v_rule_type, 'percent') = 'fixed' then
    v_commission := round(v_percent * 100)::bigint;
  else
    if v_percent > 100 then
      raise exception 'Komissiya faizi 100%%-dən böyük ola bilməz';
    end if;
    v_commission := round(v_eligible * v_percent)::bigint;
  end if;
  if v_commission < 0 or v_commission > round(v_eligible * 100)::bigint then
    raise exception 'Komissiya məbləği düzgün deyil';
  end if;

  j := jsonb_build_object(
    'status',                     'approved',
    'eligible_amount',            v_eligible,
    'commission_percent_applied', v_percent,
    'commission_qepik',           v_commission,
    'updated_at',                 now()
  );

  for v_key in select * from jsonb_object_keys(j) loop
    if public.macavela_col_exists('transactions', v_key) then
      select pg_catalog.format_type(a.atttypid, a.atttypmod)
        into v_type
        from pg_catalog.pg_attribute a
        join pg_catalog.pg_class c on c.oid = a.attrelid
        join pg_catalog.pg_namespace n on n.oid = c.relnamespace
       where n.nspname = 'public'
         and c.relname = 'transactions'
         and a.attname = v_key
         and a.attnum > 0
         and not a.attisdropped;
      v_sets := v_sets || format(
        '%I = ($2 ->> %L)::%s, ', v_key, v_key, coalesce(v_type, 'text'));
    end if;
  end loop;
  v_sets := rtrim(v_sets, ', ');
  if v_sets = '' then
    raise exception 'transactions cədvəlində yazılacaq sütun yoxdur';
  end if;

  execute format('update public.transactions set %s
                   where id = $1
                     and status in (''draft'', ''pending'', ''disputed'')', v_sets)
    using p_tx, j;
  get diagnostics v_count = row_count;
  if v_count <> 1 then
    raise exception 'Bu çek artıq yekunlaşıb';
  end if;

  return 'approved';
end;
$$;

create or replace function public.reject_transaction(
  p_tx     uuid,
  p_reason text default ''
) returns text
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_business uuid;
  v_guide    uuid;
  v_status   text;
  v_sets     text := '';
  v_key      text;
  v_type     text;
  v_count integer;
  j          jsonb;
begin
  select t.business_id, t.guide_id, t.status
    into v_business, v_guide, v_status
    from public.transactions t
   where t.id = p_tx
   for update;

  if v_status is null then
    raise exception 'Çek tapılmadı';
  end if;

  if auth.uid() is not null then
    if not (public.is_admin() or public.owns_business(v_business)) then
      raise exception 'Bu çek üçün icazəniz yoxdur';
    end if;
    if v_guide = auth.uid() and not public.is_admin() then
      raise exception 'Öz çekiniz barədə qərar verə bilməzsiniz';
    end if;
  end if;

  if v_status not in ('draft', 'pending', 'disputed') then
    raise exception 'Bu çek artıq yekunlaşıb (status: %)', v_status;
  end if;

  j := jsonb_build_object(
    'status',        'rejected',
    'reject_reason', coalesce(btrim(p_reason), ''),
    'updated_at',    now()
  );

  for v_key in select * from jsonb_object_keys(j) loop
    if public.macavela_col_exists('transactions', v_key) then
      select pg_catalog.format_type(a.atttypid, a.atttypmod)
        into v_type
        from pg_catalog.pg_attribute a
        join pg_catalog.pg_class c on c.oid = a.attrelid
        join pg_catalog.pg_namespace n on n.oid = c.relnamespace
       where n.nspname = 'public'
         and c.relname = 'transactions'
         and a.attname = v_key
         and a.attnum > 0
         and not a.attisdropped;
      v_sets := v_sets || format(
        '%I = ($2 ->> %L)::%s, ', v_key, v_key, coalesce(v_type, 'text'));
    end if;
  end loop;
  v_sets := rtrim(v_sets, ', ');
  if v_sets = '' then
    raise exception 'transactions cədvəlində yazılacaq sütun yoxdur';
  end if;

  execute format('update public.transactions set %s
                   where id = $1
                     and status in (''draft'', ''pending'', ''disputed'')', v_sets)
    using p_tx, j;
  get diagnostics v_count = row_count;
  if v_count <> 1 then
    raise exception 'Bu çek artıq yekunlaşıb';
  end if;

  return 'rejected';
end;
$$;

revoke all on function public.approve_transaction(uuid, numeric) from public, anon;
revoke all on function public.reject_transaction(uuid, text) from public, anon;
grant execute on function public.approve_transaction(uuid, numeric) to authenticated;
grant execute on function public.reject_transaction(uuid, text) to authenticated;

commit;
