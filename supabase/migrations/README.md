# Supabase migrations — MACAVELA

Bu qovluqdakı fayllar versiyalaşdırılmış, təkrar işə salına bilən
(idempotent) migrasiyalardır. Heç bir cədvəl/sütun silinmir.

| Fayl | Nə edir |
|---|---|
| `20261218000001_security_hardening.sql` | RLS, maliyyə ledger-i, audit log, çek/qəbz qaydaları, payout limiti, storage və push secret qaydaları |
| `20261219000001_appeal_reply.sql` | Admin müraciətinin cavabı və bağlanması |
| `20261221000001_fix_transaction_status_cast.sql` | `approve_transaction` / `reject_transaction` funksiyalarında `status` enum cast xətasını düzəldir |
| `20261225000001_phone_otp_recovery.sql` | Telefon təsdiqi (`profiles.phone_verified`), OTP limitləri və hesab kodu bərpası üçün SQL funksiyaları |
| `20261226000001_admin_delete_account.sql` | Admin hesabı tam silir (`admin_delete_account`), köhnə silinmiş hesabları təmizləyir |
| `20261227000001_self_delete_account.sql` | İstifadəçi öz hesabını silir (`delete_my_account`) — Google Play tələbi |
| `20261231000001_protect_super_admin.sql` | Super Admin hesabı heç vaxt dondurulmur və silinmir (trigger + RPC-lər) |
| `20261231000002_super_admin_only_owner_and_admin_creation.sql` | Super Admin yalnız admin@macavela.az hesabına verilir; admin rolu yalnız yeni hesaba Super Admin tərəfindən verilir |
| `../rollback/20261218000001_security_hardening_rollback.sql` | Fövqəladə halda əlavə trigger-ləri söndürür (məlumat silmir). Migrasiya kimi tətbiq olunmur. |
| `../tests/security_test.mjs` | 43 ssenarili avtomatik SQL testləri (PGlite) |
| `../tests/phone_otp_test.mjs` | 19 ssenarili telefon OTP / bərpa SQL testləri (PGlite) |

## Tətbiq sırası

1. Əvvəlcə mövcud layihə qaydası ilə `supabase/run_all_fix.sql`
   tətbiq olunmuş olmalıdır.
2. Sonra `20261218000001_security_hardening.sql` tətbiq olunur.
   Təkrar işə salmaq təhlükəsizdir.

**Vəziyyət (2026-12-26):** bütün migrasiyalar (`20261218000001_security_hardening`,
`20261219000001_appeal_reply`, `20261221000001_fix_transaction_status_cast`,
`20261225000001_phone_otp_recovery`, `20261226000001_admin_delete_account`,
`20261227000001_self_delete_account`) istehsal bazasına tətbiq olunub.

**Testlər:** `security_test.mjs` istehsalat sxeminə (enum tipləri,
`commission_entries`, `guide_balance` görünüşü) uyğun yenilənib.
Nəticə: 43 PASS, 0 FAIL.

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

## Tətbiqdən sonra məcburi ayarlar (hamısı 2026-12-21-də canlıda edilib)

1. `public.app_secrets.push_webhook_secret` uzun təsadüfi sətirlə əvəz olunub.
2. `PUSH_WEBHOOK_SECRET` həmin sətirə bərabərdir.
3. `JWT_SECRET` ən azı 32 simvoldur.
4. [send-push funksiyasında](https://supabase.com/dashboard/project/bxbitbjvwzozhqkspcxi/functions/send-push)
   "Verify JWT" söndürülüb (`x-webhook-secret` yoxlanır).
5. Demo hesab `demo / demo1234` istehsal bazasından silinib.
6. `public.profiles`-də admin hesabı mövcuddur.
7. Köhnə `api` Edge Function söndürülüb.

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
