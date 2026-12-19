-- Admin müraciətə cavab yaza bilər.
-- Cavab yazılanda müraciət bağlanır və istifadəçiyə bildiriş gedir.

alter table public.admin_appeals
  add column if not exists admin_reply text;

alter table public.admin_appeals
  drop constraint if exists admin_appeals_status_check;

alter table public.admin_appeals
  add constraint admin_appeals_status_check
  check (status in ('pending', 'approved', 'rejected', 'answered'));

-- İstifadəçi müraciət yaradanda cavab sahəsi boş qalır.
create or replace function public.macavela_guard_appeal()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null or public.is_admin() then
    return new;
  end if;
  if tg_op = 'INSERT' then
    new.user_id := auth.uid();
    new.status := 'pending';
    new.decided_at := null;
    new.admin_reply := null;
    return new;
  end if;
  raise exception 'Müraciəti yalnız admin dəyişə bilər';
end;
$$;

-- Admin cavab yazanda müraciət sahibinə bildiriş göndər.
create or replace function public.macavela_notify_appeal_reply()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if new.admin_reply is null or length(btrim(new.admin_reply)) = 0 then
    return new;
  end if;
  if tg_op = 'UPDATE'
     and old.admin_reply is not distinct from new.admin_reply then
    return new;
  end if;

  insert into public.notifications (user_id, title, body, kind, ref_id)
  values (
    new.user_id,
    'Admin cavabı',
    btrim(new.admin_reply),
    'appeal',
    new.id
  );
  return new;
end;
$$;

drop trigger if exists trg_notify_appeal_reply on public.admin_appeals;
create trigger trg_notify_appeal_reply
  after insert or update of admin_reply on public.admin_appeals
  for each row execute function public.macavela_notify_appeal_reply();
