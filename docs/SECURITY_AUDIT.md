# MACAVELA — Təhlükəsizlik auditi və düzəlişlər

Tarix: 2026-12-18
Əhatə: Flutter tətbiqi, Supabase sxemi/RLS/RPC, Edge Functions, Android build.

## 1. İlkin vəziyyət

Layihə Flutter + Supabase-dir. Mobil tətbiq Supabase Auth (e-poçt/parol)
ilə işləyir və `publishable` açarı ilə birbaşa PostgREST-ə müraciət edir.
Ayrıca köhnə HTTP API (`supabase/functions/api`) və push funksiyası
(`send-push`) var. Android platform faylları repoda yoxdur; CI onları
`flutter create` ilə yaradır.

## 2. Tapılan əsas problemlər

| Səviyyə | Problem | Harada |
|---|---|---|
| CRITICAL | `guide_balance(uuid)` istənilən istifadəçiyə başqasının balansını oxumağa imkan verirdi (IDOR) | SQL funksiyası |
| CRITICAL | `payouts` cədvəlinə bələdçi özü istənilən məbləği yaza bilirdi | RLS + trigger yox idi |
| CRITICAL | `guides.password_hash` sütunu `authenticated` üçün açıq idi | grants |
| CRITICAL | `businesses`/`business_users` vasitəsilə başqa mağazaya bağlanma | RLS |
| HIGH | Bələdçi `transactions` sətrində `status='approved'` və komissiyanı özü yaza bilirdi | insert trigger yox idi |
| HIGH | Eyni bələdçi/eyni çek təkrarı üçün qoruma zəif idi; `receipt_requests` fiskal ID unikallığı yox idi | indekslər |
| HIGH | Bələdçi öz çekini təsdiqləyə bilərdi (biznes sahibi də olanda) | RPC funksiyaları |
| HIGH | Admin əməliyyatları üçün audit jurnalı yox idi | bütün cədvəllər |
| HIGH | `send-push` webhook-u açıq idi | Edge Function |
| MEDIUM | `profiles` trigger-i istifadəçiyə `guide↔business` rolunu özü dəyişməyə icazə verirdi | trigger |
| MEDIUM | Storage `business-images` siyasəti istənilən istifadəçiyə başqasının şəklini əvəz etməyə icazə verirdi | storage policy |
| MEDIUM | `transactions`/`payouts` balans dəyişikliklərinin dəyişməz ledger-i yox idi | sxem |
| MEDIUM | API xətaları istifadəçiyə SQL mətnini ötürə bilirdi | `Api.errorText` |
| MEDIUM | Supabase sessiyası `shared_preferences`-də açıq saxlanılırdı | `main.dart` |
| MEDIUM | Android `allowBackup`, cleartext traffic konfiqurasiyası yox idi | CI workflow |
| LOW | `api` Edge Function-da login rate limit yalnız yaddaşdadır | Edge Function |
| LOW | Şifrə bərpası (password recovery) axını yoxdur | mobil UI |

## 3. Düzəlişlər

### Supabase (migration `20261218000001_security_hardening.sql`)
- Bütün private cədvəllərdə RLS aktiv və rol əsaslı siyasətlər.
- `guides.password_hash` sütun səviyyəsində oxunuşdan çıxarıldı.
- `profiles`: rol/status yalnız admin tərəfindən dəyişilir; istifadəçi özü
  yalnız ad/telefon/avatar yeniləyə bilir.
- `guide_balance(uuid)`: yalnız özü və ya admin; balansdan payout-lar çıxılır.
- `payouts`: guard trigger + advisory lock; balansdan və gözləyən
  çıxarışlardan çox məbləğ yazıla bilməz; client `status/guide_id` dəyərləri
  serverdə sıfırlanır.
- `transactions`: `guide_id`, `status`, komissiya sahələri, tarixlər serverdə
  məcburi təyin olunur; `pending`-dən başqa statusla insert yoxdur;
  update/delete hüququ yoxdur; eyni qəbz nömrəsi təkrar yazılmır.
- `commission_entries` dəyişməzdir (update/delete trigger ilə bloklanır);
  təsdiqdə bir dəfə yazılır.
- `financial_ledger`: hər komissiya və payout dəyişikliyi üçün idempotent
  (`idempotency_key` unikal) dəyişməz yazı.
- `approve_transaction` / `reject_transaction`: sətir kilidi (`for update`),
  sahiblik yoxlaması, öz çekini təsdiqləmə/ rədd etmə qadağası, komissiya
  faizi/məbləği serverdə validasiya.
- `receipt_requests`: `PENDING → APPROVED/REJECTED` keçidi RPC ilə, `for update`
  kilidi, təkrar qərar qadağası, aktor (`decided_by`, `paid_by`, `completed_by`)
  qeydi, öz mağazasına çek göndərmə qadağası, aktiv fiskal ID unikallığı.
- `businesses`: anon yalnız `status='active'` görür; `authenticated` yalnız
  aktiv və ya öz mağazasını; `created_by` sahiblik yoxlaması; mağaza limiti
  yaradılan mağazalara görə sayılır.
- `business_users`, `business_products`, `transaction_items` üçün RLS.
- `notifications`: yalnız `read_at` yenilənir; digər sütunlar bağlıdır.
- `business_store_requests`, `guide_extension_requests`, `admin_appeals`:
  istifadəçi yalnız `pending` sorğu yarada bilər; qərarı yalnız admin verir.
- Storage `business-images`: yalnız `businesses|receipts/<uid>-*` yolu və ya admin.
- `app_secrets` + `x-webhook-secret` push trigger-də.
- `security_audit_log`: admin əməliyyatları, rol/status dəyişiklikləri,
  komissiya qaydaları, tranzaksiya/payout/çek qərarları avtomatik yazılır.
  Yalnız admin oxuyur; parol/token yazılmır.

### Edge Functions
- `api`: `JWT_SECRET` minimum 32 simvol; login rate limit (IP + istifadəçi adı,
  10 cəhd / 15 dəq); hər sorğuda rol/status serverdən yoxlanılır; dondurulmuş
  hesab üçün token verilmir; uğursuz girişlər audit log-a yazılır; daxili
  xətalar istifadəçiyə göstərilmir; təhlükəsizlik başlıqları; 404 mesajı ünvanı
  əks etdirmir.
- `send-push`: webhook secret yoxlanması (sabit vaxtlı), UUID validasiyası,
  `pushed_at` ilə bir dəfəlik göndərmə, icazəsiz cəhdlərin audit log-a yazılması,
  FCM cavab mətninin loglanmaması.

### Mobil tətbiq
- Supabase sessiyası `flutter_secure_storage` (Android Keystore) ilə saxlanılır
  (`lib/core/secure_session_storage.dart`).
- İstifadəçi öz rolunu `guide → business` kimi dəyişmir; rol yalnız admin
  təsdiqində təyin olunur.
- `Api.errorText` daxili SQL/sxem xətalarını istifadəçiyə göstərmir.
- Komissiya göstərilməsində `commission_qepik` fallback-i əlavə olundu.
- Kart məlumatları əvvəlki düzəlişlə yalnız son 4 rəqəm saxlanılır; təsdiq
  kodu `Random.secure()` ilə yaradılır.

### Android / CI
- `AndroidManifest.xml`-ə `allowBackup="false"`, `fullBackupContent="false"`,
  `usesCleartextTraffic="false"`, `networkSecurityConfig` əlavə olunur;
  `debuggable="true"` silinir.
- `network_security_config.xml` yalnız HTTPS-ə icazə verir.
- Release APK `flutter build apk --release` ilə qurulur (debug deyil).

### Migrasiya / deploy
- `supabase/migrations/20261218000001_security_hardening.sql` — idempotent,
  heç bir cədvəl/sütun silmir.
- `supabase/rollback/20261218000001_security_hardening_rollback.sql` — əlavə
  trigger-ləri söndürür; məlumat silmir.
- `.github/workflows/supabase-migrate.yml` — yalnız əl ilə (`workflow_dispatch`)
  başladılan deploy workflow-u.
- `supabase/migrations/README.md` — addım-addım tətbiq təlimatı.

## 4. Dəyişdirilmiş / yaradılmış fayllar

- `supabase/migrations/20261218000001_security_hardening.sql` (yeni)
- `supabase/rollback/20261218000001_security_hardening_rollback.sql` (yeni)
- `supabase/migrations/README.md` (yeni)
- `supabase/tests/security_test.mjs` (yeni)
- `.github/workflows/supabase-migrate.yml` (yeni)
- `supabase/security_hardening.sql` (migrasiya ilə eyniləşdirildi)
- `supabase/README.md` (təlimat yeniləndi)
- `supabase/functions/api/index.ts`
- `supabase/functions/send-push/index.ts`
- `lib/core/secure_session_storage.dart` (yeni)
- `lib/main.dart`
- `lib/data/supabase_api.dart`
- `lib/models/sb_models.dart`
- `lib/data/cash_out_store.dart` (əvvəlki düzəliş)
- `lib/features/balance/cash_out_screen.dart` (əvvəlki düzəliş)
- `.github/workflows/build-apk.yml`
- `docs/SECURITY_AUDIT.md` (bu fayl)

## 5. Yoxlanmış testlər

`node supabase/tests/security_test.mjs` — PGlite (PostgreSQL 17 WASM)
üzərində real SQL icrası, Supabase `auth.uid()` stub ilə.

Nəticə: **43 PASS, 0 FAIL** (exit code 0).

Yoxlanan ssenarilər:
1. Guide A → Guide B balansı: bloklandı.
2. Guide A öz tranzaksiyasına saxta komissiya/status yazması: server sıfırladı.
3. Guide A başqa bələdçinin tranzaksiyalarını görmür.
4. Store A → Store B çekini təsdiqləyə bilmir.
5. Guide öz çekini / tranzaksiyasını təsdiqləyə bilmir.
6. Eyni fiskal ID / eyni qəbz nömrəsi təkrarı: unikal pozuntu.
7. İstifadəçi öz rolunu admin edə bilmir; admin kimi profil yarada bilmir.
8. Anonim istifadəçi qorunan cədvəl/funksiyalara girmir.
9. Komissiya faizi/qaydası dəyişdirilə bilmir (yalnız admin).
10. Təsdiq təkrarı bloklanır; ledger və `commission_entries` bir dəfə yazılır.
11. Boş/etibarsız token (sub yoxdur) heç bir sətir görmür.
12. Başqa istifadəçinin profili və `password_hash` oxunmur.
Əlavə: payout limiti, ilk mağazanın yaradılıb bağlanması, audit log
görünürlüyü, admin əməliyyatının auditə yazılması.

Məhdudiyyət: PGlite bir bağlantıdır; həqiqi paralel iki sorğu testi
aparılmadı. Paralellik üçün `for update` sətir kilidi və `pg_advisory_xact_lock`
koddadır. Edge Functions (Deno) və Flutter tətbiqi bu mühitdə kompilyasiya
olunmadı (Deno/Flutter quraşdırılmayıb).

## 6. Qalan risklər / hələ edilməyənlər

- **HIGH:** Dəyişikliklər hələ Supabase istehsal bazasına tətbiq
  olunmayıb. Migrasiya işlədilməyincə yuxarıdakı kritik problemlər canlıda qalır.
- **HIGH:** `PUSH_WEBHOOK_SECRET` və `app_secrets.push_webhook_secret` hələ
  placeholder-dır; `JWT_SECRET` dəyəri yoxlanılmalıdır.
- **MEDIUM:** Demo hesab `demo / demo1234` istehsal bazasından silinməlidir.
- **MEDIUM:** Şifrə bərpası axını yoxdur; Supabase Auth-un e-poçt bərpası
  üçün deep link/ekran əlavə edilməlidir.
- **MEDIUM:** Edge Function rate limit yaddaşdaddır (soyuq başlamada sıfırlanır);
  çox-instanslı mühit üçün DB əsaslı limit tövsiyə olunur.
- **MEDIUM:** QR/çek yalnız bələdçi tərəfindən yüklənən sübutdur; POS
  inteqrasiyası olmadığı üçün mağaza sahibinin əl təsdiqi ilə ayrılır.
  Bu, app-da "demo/əlçatan" kimi göstərilməlidir.
- **LOW:** `supabase/functions/api` köhnə HTTP qatıdır; mobil tətbiq ondan
  istifadə etmir. İstehsalda istifadə olunmursa, funksiya söndürülməlidir.
- **HIGH:** `google-services.json` repo-dan silindi və `.gitignore`-a əlavə
  olundu. Köhnə commit-lərdə qalan açıq Firebase API açarı ləğv edilməli və
  Android paketi (`az.macavela.macavela`) + SHA-1 ilə məhdudlaşdırılmalıdır.
  Build workflow açarı `GOOGLE_SERVICES_JSON` secret-indən götürür.
- **LOW:** `supabase/run_all_fix.sql` faylındakı `approve_transaction`
  funksiyasında `100%-dən` mətni PL/pgSQL-də `%%` olmalıdır; migrasiya bu
  funksiyanı düzgün versiya ilə əvəz edir.

## 7. Manual addımlar (istifadəçi üçün)

1. `supabase/migrations/20261218000001_security_hardening.sql`-i tətbiq edin:
   [GitHub Actions secrets](https://github.com/ThugAnt/MACAVELA/settings/secrets/actions)-ə
   əvvəlcə `SUPABASE_DB_URL` əlavə edin
   ([Supabase Database](https://supabase.com/dashboard/project/bxbitbjvwzozhqkspcxi/settings/database)),
   sonra [Supabase Migrations workflow](https://github.com/ThugAnt/MACAVELA/actions/workflows/supabase-migrate.yml)-u
   işə salın, və ya `supabase db push` edin.
2. `app_secrets.push_webhook_secret`
   ([SQL Editor](https://supabase.com/dashboard/project/bxbitbjvwzozhqkspcxi/sql/new))
   və `PUSH_WEBHOOK_SECRET`-i
   ([Edge Function secrets](https://supabase.com/dashboard/project/bxbitbjvwzozhqkspcxi/settings/functions))
   eyni uzun təsadüfi sətirlə əvəz edin.
3. `JWT_SECRET`-in ən azı 32 simvol olduğunu yoxlayın
   ([Edge Function secrets](https://supabase.com/dashboard/project/bxbitbjvwzozhqkspcxi/settings/functions)).
4. [send-push funksiyasında](https://supabase.com/dashboard/project/bxbitbjvwzozhqkspcxi/functions/send-push)
   Verify JWT söndürülmüş olsun.
5. Demo hesabı silin
   ([SQL Editor](https://supabase.com/dashboard/project/bxbitbjvwzozhqkspcxi/sql/new)).
6. APK-nı yenidən qurun
   ([Build APK workflow](https://github.com/ThugAnt/MACAVELA/actions/workflows/build-apk.yml)).
7. Testləri lokal olaraq işə salın (yuxarıdakı əmr).

## 8. Təhlükəsizlik balı

**7 / 10** — kod və migrasiya səviyyəsində kritik IDOR, balans manipulyasiyası,
rol eskalasiyası və çek təkrarı problemləri bağlanıb və 43 avtomatik test
keçib. Bal 10 deyil, çünki: (a) migrasiya istehsal bazasına tətbiq
olunmayıb, (b) secret-lər dəyişdirilməyib, (c) Flutter/Deno kompilyasiyası
və real cihaz testi aparılmayıb, (d) şifrə bərpası və POS əsaslı
doğrulama hələ yoxdur.
