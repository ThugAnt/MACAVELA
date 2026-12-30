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
- Release APK sabit release keystore ilə imzalanır: `ANDROID_KEYSTORE_BASE64`,
  `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, `ANDROID_KEY_ALIAS`
  GitHub secret-lərindən götürülür. Secret yoxdursa build debug imzasına
  keçmir, xəbərdarlıq edir (PR build-ləri üçün).
- Firebase Android API açarı yalnız `az.macavela.macavela` paketi və release
  sertifikatın SHA-1 barmaq izi ilə məhdudlaşdırılıb; 5 FCM xidmətindən
  başqasına icazə yoxdur.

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

## 6. Canlı vəziyyət və qalan işlər (2026-12-21)

### Artıq canlıda tətbiq olunub
- Bütün migrasiyalar (`20261218000001_security_hardening`,
  `20261219000001_appeal_reply`) istehsal bazasındadır; bütün cədvəllərdə
  RLS və trigger-lər aktivdir.
- `app_secrets.push_webhook_secret` və `PUSH_WEBHOOK_SECRET` eyni uzun
  təsadüfi dəyərlə əvəz olunub; `send-push` secret olmadan 401 qaytarır.
- Demo hesab istehsal bazasından silinib.
- Köhnə `api` Edge Function söndürülüb (404).
- Repo tarixçəsindəki Firebase Android API açarı (`AIza...HMOE`) silinib.
  Əvəzinə yalnız FCM üçün 5 xidmətə açıq yeni açar yaradılıb. Yeni APK
  bu açarla qurulub (Build APK run 184, uğurlu) və sabit release keystore
  ilə imzalanır.
  Yeni açar `az.macavela.macavela` paketi + release sertifikatın SHA-1
  barmaq izi ilə məhdudlaşdırılıb.
- `supabase/run_all_fix.sql` və `supabase/security_fix.sql` fayllarındakı
  PL/pgSQL `100%-dən` xətası `100%%-dən` ilə düzəldilib.
- `20261221000001_fix_transaction_status_cast.sql` migrasiyası istehsalda
  tətbiq olunub: `approve_transaction` / `reject_transaction` `status`
  sütununu enum tipinə (`tx_status`) düzgün cast edir. Əvvəlki versiya
  `::text` yazdığı üçün istehsalatda çek təsdiqi xəta verə bilərdi.
- `supabase/tests/security_test.mjs` istehsalat sxeminə uyğun yenilənib
  (enum tipləri, `commission_entries` sütunları, `guide_balance` görünüşü).
  Nəticə: 43 PASS, 0 FAIL.
- `guide_balance` istehsalatda `security_invoker=on` olan görünüşdür; yalnız
  öz balansını göstərir, IDOR yoxdur.

### Hələ qalan (yeni funksiya tələb edir, bu auditin əhatəsindən kənar)
- **QAPANDI:** E-poçtla parol bərpası link axını əlavə olunub
  (`macavela://reset-password`); real cihazda yoxlanması qalır.
- **MEDIUM:** Edge Function rate limit yaddaşdaddır (soyuq başlamada sıfırlanır).
  `api` funksiyası söndürüldüyü üçün hazırda təsiri yoxdur.
- **MEDIUM:** QR/çek yalnız bələdçi tərəfindən yüklənən sübutdur; POS
  inteqrasiyası olmadığı üçün mağaza sahibinin əl təsdiqi ilə ayrılır.
- **LOW:** Firebase-in avtomatik yaratdığı "Browser key" hələ də mövcuddur.
  Tətbiq ondan istifadə etmir, amma açarın `apiTargets` siyahısı genişdir.
  İstifadə olunmursa, Google Cloud Console → API Keys-dən silinə bilər.
- **LOW:** `supabase/functions/api` faylı repoda qalır (istehsalda söndürülüb).
- **LOW:** Flutter/Deno kodu bu mühitdə kompilyasiya olunmadı; APK GitHub
  Actions-da qurulur, real cihazda push testi istifadəçi tərəfindən edilməlidir.

## 6.1. Hesab silinməsi və giriş ekranı dəyişiklikləri (2026-12-26)

- **Hesabın birdəfəlik silinməsi:** admin paneldə   «Hesabı sil» artıq
  `public.admin_delete_account(p_user_id uuid)` RPC funksiyasını çağırır
  (istifadəçi özü üçün: «Profil → Hesabımı sil» → `delete_my_account()`,
  bax: `docs/PLAY_STORE.md`)
  (`supabase/migrations/20261226000001_admin_delete_account.sql`, istehsal
  bazasına tətbiq olunub). Funksiya `security definer`-dir, yalnız
  `is_admin()` olan istifadəçi çağıra bilər və öz hesabını silə bilməz.
  Silinən: `auth.users`, `profiles`, `guides`, `business_users` (CASCADE),
  bildirişlər, cihaz tokenləri, sorğular, OTP cəhdləri və bələdçinin çek
  sorğuları. Maliyyə qeydləri saxlanılır: `commission_entries.beneficiary_id`,
  `transactions.decided_by`, `commission_rules.created_by` və
  `receipt_requests` aktor sahələri `NULL` olur (FK `ON DELETE SET NULL`).
- Köhnə üsulla yaradılmış «Silinmiş istifadəçi» profilləri miqrasiya ilə
  təmizlənib; artıq belə profil yaradılmır.
- **Ortaq təsdiq pəncərəsi:** `lib/core/confirm_dialog.dart`
  (`showConfirmDialog`) çıxış və hesab silmə pəncərələrində istifadə olunur;
  düymələr yan-yana, eyni ölçüdədir.
- **Giriş ekranı:** «Hesab kodunu bərpa et» (nömrə ilə bərpa) giriş
  ekranından çıxarıldı. Giriş rejimində yalnız «Parolu unutdum» və
  «Qeydiyyatdan keç» düymələri var. E-poçt linki ilə parol yeniləmə axını
  qalır (`docs/EMAIL_PASSWORD_RESET.md`). `recovery_screen.dart` faylı repoda
  qalır, amma giriş ekranından açılmır.
- **Profil:** «Telefon təsdiqi» kartı yalnız `phone_verified = false` olanda
  görünür. Təsdiqdən sonra nömrənin yanında yaşıl təsdiq işarəsi göstərilir.
- **Canlı yoxlama:** silmə funksiyası tranzaksiya (rollback) ilə yoxlanıb:
  admin silməsində `auth.users`, `profiles`, `guides`, `notifications` → 0;
  adi istifadəçi cəhdində «Yalnız admin hesab silə bilər» xətası.
- **Qalan:** real cihazda çıxış/silmə pəncərələrinin, giriş ekranının və
  profil görünüşünün vizual yoxlaması; admin paneldə real hesabla silmə testi.

## 7. İstifadəçi üçün qalan addımlar

1. Yeni imzalı APK-nı [Build APK workflow](https://github.com/ThugAnt/MACAVELA/actions/workflows/build-apk.yml)-un
   son işindən yükləyib quraşdırın (imza dəyişdiyi üçün köhnəni silmək lazım ola bilər).
   Push bildirişini real cihazda yoxlayın.
2. İş bitəndən sonra `freebuff-temp` service account-u Google Cloud IAM-dan silin
   və Freebuff → Settings → Project settings → Secrets-dən
   `FIREBASE_SERVICE_ACCOUNT_JSON` dəyərini çıxarın.
3. Release keystore-u itirməyin: o, GitHub Actions secret-lərindədir
   (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`,
   `ANDROID_KEY_PASSWORD`, `ANDROID_KEY_ALIAS`). Bu secret-lər silinsə,
   tətbiqin yeni versiyasını eyni imza ilə buraxmaq mümkün olmayacaq.
4. İstəyə bağlı: istifadə olunmayan "Browser key"-i Google Cloud Console-dan silin.
5. Yeni APK-nı quraşdırıb çıxış/silmə pəncərələrini, giriş ekranını və
   telefon təsdiqindən sonra profil görünüşünü telefonda yoxlayın.

## 8. Təhlükəsizlik balı

**8 / 10** — kritik IDOR, balans manipulyasiyası, rol eskalasiyası, çek
təkrarı, sızmış Firebase açarı və açıq `send-push` webhook-u həm kodda, həm
də istehsalda bağlanıb; 43 avtomatik test keçib; APK sabit keystore ilə
imzalanır və Firebase açarı paket + SHA-1 ilə məhdudlaşdırılıb. Bal 10 deyil,
çünki: (a) e-poçtla parol bərpası link axını əlavə olunub, amma real e-poçt
və deep link axını cihazda yoxlanmayıb, (b) POS əsaslı çek doğrulaması yoxdur, (c) real cihaz
push testi bu mühitdə aparılmayıb.
