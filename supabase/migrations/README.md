# Supabase migrations — MACAVELA

Bu qovluqdakı fayllar versiyalaşdırılmış, təkrar işə salına bilən
(idempotent) migrasiyalardır. Heç bir cədvəl/sütun silinmir.

| Fayl | Nə edir |
|---|---|
| `20261218000001_security_hardening.sql` | RLS, maliyyə ledger-i, audit log, çek/qəbz qaydaları, payout limiti, storage və push secret qaydaları |
| `../rollback/20261218000001_security_hardening_rollback.sql` | Fövqəladə halda əlavə trigger-ləri söndürür (məlumat silmir). Migrasiya kimi tətbiq olunmur. |
| `../tests/security_test.mjs` | 43 ssenarili avtomatik SQL testləri (PGlite) |

## Tətbiq sırası

1. Əvvəlcə mövcud layihə qaydası ilə `supabase/run_all_fix.sql`
   tətbiq olunmuş olmalıdır.
2. Sonra `20261218000001_security_hardening.sql` tətbiq olunur.
   Təkrar işə salmaq təhlükəsizdir.

## Necə tətbiq etməli

### Variant A — GitHub Actions (tövsiyə olunur)

1. [GitHub Actions secrets](https://github.com/ThugAnt/MACAVELA/settings/secrets/actions) →
   **New repository secret**: `SUPABASE_DB_URL` =
   [Supabase Database settings](https://supabase.com/dashboard/project/bxbitbjvwzozhqkspcxi/settings/database) →
   Connection string (URI, `postgresql://postgres:<parol>@...`).
2. [Supabase Migrations workflow](https://github.com/ThugAnt/MACAVELA/actions/workflows/supabase-migrate.yml) →
   **Run workflow**.

Workflow yalnız siz əl ilə başladanda işləyir; avtomatik deploy yoxdur.

### Variant B — Supabase CLI (lokal)

```bash
supabase link --project-ref <project-ref>
supabase db push
```

### Variant C — SQL Editor

[Supabase SQL Editor](https://supabase.com/dashboard/project/bxbitbjvwzozhqkspcxi/sql/new) →
`20261218000001_security_hardening.sql` mətnini yapışdır → Run.

## Tətbiqdən sonra məcburi ayarlar

1. `public.app_secrets` cədvəlində `push_webhook_secret` dəyərini uzun
   təsadüfi sətirlə əvəz edin:
   ```sql
   update public.app_secrets
      set value = '<uzun-tesadufi-setir>'
    where key = 'push_webhook_secret';
   ```
2. [Edge Function secrets](https://supabase.com/dashboard/project/bxbitbjvwzozhqkspcxi/settings/functions) →
   `PUSH_WEBHOOK_SECRET` = həmin sətir.
3. [Edge Function secrets](https://supabase.com/dashboard/project/bxbitbjvwzozhqkspcxi/settings/functions) →
   `JWT_SECRET` = ən azı 32 simvol təsadüfi sətir.
4. [send-push funksiyası](https://supabase.com/dashboard/project/bxbitbjvwzozhqkspcxi/functions/send-push)
   → "Verify JWT" söndürülmüş olsun (`x-webhook-secret` yoxlanır).
5. Demo hesab `demo / demo1234` istehsal bazasında silinsin
   ([SQL Editor](https://supabase.com/dashboard/project/bxbitbjvwzozhqkspcxi/sql/new)):
   ```sql
   delete from public.guides where identifier = 'demo';
   ```
6. `public.profiles`-də ən azı bir admin hesabı olduğundan əmin olun
   (admin təyin etmə səhifəsində göstərilib).

## Testlərin işə salınması

```bash
mkdir -p .tmp_pg && cd .tmp_pg
npm init -y && npm i @electric-sql/pglite
cd ..
node supabase/tests/security_test.mjs
```

Nəticə: `43 PASS, 0 FAIL` (real PostgreSQL WASM mühitində, Supabase
`auth.uid()` stub ilə). Bu testlər Supabase istehsal bazasında deyil,
PGlite-də işləyir.
