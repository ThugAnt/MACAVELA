-- ============================================================
-- MACAVELA — Push bildirişlər (telefonun yuxarı bildirişi)
-- Supabase → SQL Editor → bütün mətni yapışdır → Run.
-- Təkrar işə salmaq təhlükəsizdir.
--
-- Şərt: əvvəlcə notifications.sql işə salınmış olmalıdır.
-- Nə edir:
--   1) device_tokens cədvəli: hər cihazın FCM tokeni və sahibi.
--   2) register_device_token(): tətbiq öz tokenini yazır (yalnız öz hesabı üçün).
--   3) notifications.pushed_at: eyni bildiriş iki dəfə push olunmasın.
--   4) Yeni bildiriş yarananda Supabase Edge Function "send-push" çağırılır.
-- ============================================================

begin;

create extension if not exists pg_net with schema extensions;

alter table public.notifications
  add column if not exists pushed_at timestamptz;

create table if not exists public.device_tokens (
  token      text primary key,
  user_id    uuid not null references auth.users(id) on delete cascade,
  platform   text not null default 'android',
  updated_at timestamptz not null default now()
);

create index if not exists device_tokens_user_idx
  on public.device_tokens (user_id);

alter table public.device_tokens enable row level security;

grant select, delete on public.device_tokens to authenticated;
revoke insert, update on public.device_tokens from authenticated;

drop policy if exists macavela_device_tokens_read on public.device_tokens;
create policy macavela_device_tokens_read on public.device_tokens
  for select to authenticated
  using (user_id = auth.uid());

drop policy if exists macavela_device_tokens_delete on public.device_tokens;
create policy macavela_device_tokens_delete on public.device_tokens
  for delete to authenticated
  using (user_id = auth.uid());

-- Token qeydiyyatı: eyni cihaz başqa hesaba keçəndə token yeni sahibə keçir.
create or replace function public.register_device_token(
  p_token text,
  p_platform text default 'android'
) returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_token text := nullif(btrim(p_token), '');
begin
  if v_uid is null then
    raise exception 'Sessiya yoxdur';
  end if;
  if v_token is null or length(v_token) < 20 then
    raise exception 'Token yanlışdır';
  end if;
  insert into public.device_tokens (token, user_id, platform, updated_at)
  values (v_token, v_uid, coalesce(nullif(btrim(p_platform), ''), 'android'), now())
  on conflict (token) do update
    set user_id = excluded.user_id,
        platform = excluded.platform,
        updated_at = now();
end;
$$;

revoke all on function public.register_device_token(text, text) from public, anon;
grant execute on function public.register_device_token(text, text) to authenticated;

-- Edge Function çağırışı üçün gizli başlıq (send-push yoxlayır).
create table if not exists public.app_secrets (
  key   text primary key,
  value text not null
);
alter table public.app_secrets enable row level security;
revoke all on public.app_secrets from anon, authenticated;
insert into public.app_secrets (key, value)
values ('push_webhook_secret', 'REPLACE_WITH_LONG_RANDOM_SECRET')
on conflict (key) do nothing;

-- Yeni bildiriş yarananda Supabase Edge Function "send-push" çağırılır.
create or replace function public.macavela_push_on_notification()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_secret text := '';
begin
  begin
    select s.value into v_secret
      from public.app_secrets s
     where s.key = 'push_webhook_secret';
  exception when others then
    v_secret := '';
  end;

  perform net.http_post(
    url := 'https://bxbitbjvwzozhqkspcxi.supabase.co/functions/v1/send-push',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'apikey', 'sb_publishable_AK_8xV7pPLTpNbGI9mDREg_NsFOMf6R',
      'x-webhook-secret', coalesce(v_secret, '')
    ),
    body := jsonb_build_object('notification_id', new.id),
    timeout_milliseconds := 5000
  );
  return new;
end;
$$;

revoke all on function public.macavela_push_on_notification() from public, anon, authenticated;

drop trigger if exists trg_push_on_notification on public.notifications;
create trigger trg_push_on_notification
  after insert on public.notifications
  for each row execute function public.macavela_push_on_notification();

commit;

-- Yoxlama: push_trigger = 1 olmalıdır.
select
  (select count(*) from pg_trigger t join pg_class c on c.oid = t.tgrelid
    where not t.tgisinternal
      and t.tgname = 'trg_push_on_notification') as push_trigger;
