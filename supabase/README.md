# MACAVELA backend (Supabase)

Bu qovluq mobil tətbiqin gözlədiyi API-ni Supabase üzərində qurur.
Mobil kodda dəyişiklik lazım deyil — tətbiq `API_BASE_URL` ünvanına
`/auth/login`, `/businesses`, `/guide/balance`, `/guide/transactions`
sorğuları göndərir.

| Fayl | Nə edir |
|---|---|
| `schema.sql` | Cədvəllər, komissiya/balans funksiyaları, təhlükəsizlik (RLS) |
| `seed.sql` | Demo bələdçi, 5 mağaza, çeklər |
| `admin_approvals.sql` | Admin rolu və hesab təsdiqi |
| `admin_manage_users.sql` | İstifadəçi/mağaza idarəetməsi və şəkillər |
| `business_owners.sql` | Mağaza sahibi hesabları, 2-ci mağaza sorğusu, 1 mağaza limiti |
| `functions/api/index.ts` | API-nin özü (Supabase Edge Function) |

## Quraşdırma (bir dəfə)

1. **Baza:** Supabase → SQL Editor → `schema.sql`-i yapışdır → Run.
   Sonra eyni qaydada `admin_approvals.sql`, `admin_manage_users.sql` və
   `business_owners.sql` fayllarını işlət.
2. **Test məlumatı:** eyni qaydada `seed.sql` → Run.
3. **İstifadəçi:** SQL Editor-də öz hesabını yarat:
   ```sql
   select public.create_guide('ali', 'gucluParol123', 'Əli Məmmədov');
   ```
   (Demo hesab: `demo` / `demo1234`.)
4. **Server:** Edge Functions → Deploy a new function → adı **`api`** →
   `functions/api/index.ts`-i yapışdır → **Verify JWT söndür** → Deploy.
5. **Secret:** [Edge Function secrets](https://supabase.com/dashboard/project/bxbitbjvwzozhqkspcxi/settings/functions) →
   `JWT_SECRET` = uzun təsadüfi sətir.
6. **Yoxla:** brauzerdə aç
   `https://<layihə>.supabase.co/functions/v1/api/health`
   → `{"ok":true,...}` görməlisən.
7. **Tətbiq:** [GitHub Actions variables](https://github.com/ThugAnt/MACAVELA/settings/variables/actions) →
   `API_BASE_URL` = `https://<layihə>.supabase.co/functions/v1/api`.
   Sonra [Build APK workflow](https://github.com/ThugAnt/MACAVELA/actions/workflows/build-apk.yml)
   işini yenidən başlat.

## Təhlükəsizlik düzəlişləri

`run_all_fix.sql`-dən sonra `supabase/migrations/20261218000001_security_hardening.sql`
faylını tətbiq et. Təlimat: `supabase/migrations/README.md`.
Tam audit hesabatı: `docs/SECURITY_AUDIT.md`.

Tətbiqdən sonra məcburi ayarlar:

1. `app_secrets` cədvəlindəki `push_webhook_secret` dəyərini uzun təsadüfi sətirlə əvəz et.
2. [Edge Function secrets](https://supabase.com/dashboard/project/bxbitbjvwzozhqkspcxi/settings/functions) →
   `PUSH_WEBHOOK_SECRET` = həmin sətir.
3. `api` funksiyası üçün `JWT_SECRET` ən azı 32 simvol olmalıdır:
   [Edge Function secrets](https://supabase.com/dashboard/project/bxbitbjvwzozhqkspcxi/settings/functions).
4. Demo hesabı (`demo / demo1234`) istehsal bazasından sil
   ([SQL Editor](https://supabase.com/dashboard/project/bxbitbjvwzozhqkspcxi/sql/new)).

Testlər: `node supabase/tests/security_test.mjs` (PGlite tələb edir;
təlimat `supabase/migrations/README.md`-dədir).

## Biznes qaydaları (dəyişmək üçün yer)

- **Komissiya** yalnız serverdə hesablanır: `review_transaction()`
  funksiyası çekin `commission_percent_applied` sahəsini dondurur.
  Faiz `businesses.commission_percent`-dən götürülür.
- **Balans** heç yerdə saxlanmır; `guide_balance()` hər dəfə çeklərdən
  hesablayır: `available` = təsdiqlənmiş, `pending` = gözləyən,
  `paid` = ödənilmiş, `cancelled` = rədd/geri qaytarılmış.
- **Pul** bazada qəpik (tam ədəd), API-də `"10.00"` sətri kimi.
- Çekin statusu dəyişməlidirsə, yalnız `review_transaction()` və
  `mark_transaction_paid()` funksiyaları ilə.

## Nə hələ yoxdur

- Nağdlaşdırma endpoint-i (`payouts` cədvəli var, API yox).
- Push bildirişlər (Firebase lazımdır).
- Admin panel (hazırda admin əməliyyatları SQL ilə aparılır).
