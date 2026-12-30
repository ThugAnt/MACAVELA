# MACAVELA — Telefon təsdiqi və hesab kodu bərpası (real SMS OTP)

Tarix: 2026-12-25 (yeniləndi: 2026-12-26)

## 1. Vəziyyət (vacib)

Kod hazırdır, amma **real SMS hələ aktiv deyil**. Səbəb: Supabase Auth
ayarlarında telefon provayderi söndürülüb (`phone: false`). Vəziyyət:

- Yeni SQL migrasiyası (`20261225000001_phone_otp_recovery.sql`) istehsal
  bazasına **tətbiq olunub** (2026-12-25): `profiles.phone_verified` sütunu,
  `phone_otp_challenges` cədvəli və 4 funksiya mövcuddur.
- `phone-auth` Edge Function hələ deploy olunmayıb (endpoint 404 qaytarır).
- Telefon provayderi hələ aktiv deyil (`/auth/v1/settings` → `phone: false`).
- Twilio (və ya başqa SMS provayder) açarları Supabase Dashboard-a əlavə
  olunmayıb.

Aşağıdakı addımlar tamamlanana qədər tətbiqdə «SMS kodu göndər» düyməsi
işləməyəcək və «Telefon xidməti əlçatan deyil» mesajı göstərəcək.
Real SMS göndərilməsi yalnız Dashboard konfiqurasiyasından sonra mümkündür.

### Yenilik (2026-12-26)
- Giriş ekranından «Hesab kodunu bərpa et» düyməsi **çıxarıldı**. Nömrə ilə
  bərpa giriş ekranından artıq əlçatan deyil (`recovery_screen.dart` faylı
  repoda qalır, amma girişdən açılmır).
- Profildə «Telefon təsdiqi» kartı yalnız telefon təsdiqlənməyəndə görünür;
  təsdiqdən sonra nömrənin yanında təsdiq işarəsi göstərilir.

## 2. Dəyişdirilmiş / əlavə olunmuş fayllar

### Tətbiq (Flutter)
- `lib/core/phone_utils.dart` (yeni) — telefonu E.164 formatına gətirir
  (`0501234567`, `501234567`, `994...`, `+994...` → `+994501234567`).
- `lib/data/phone_auth_api.dart` (yeni) — `phone-auth` Edge Function çağırışı,
  Azərbaycanca xəta mesajları, bərpa sessiyasının aktivləşdirilməsi.
- `lib/features/auth/recovery_screen.dart` (yeni) — «Hesab kodunu bərpa et»
  ekranı: telefon → 6 rəqəmli OTP → geri sayım / yenidən göndərmə → nəticə
  (bələdçi üçün `guide_code`).
- `lib/features/profile/phone_verify_screen.dart` (yeni) — daxil olmuş
  istifadəçi üçün SMS OTP ilə telefon təsdiqi.
- `lib/features/auth/auth_screen.dart` — «Hesab kodunu bərpa et» düyməsi
  2026-12-26-da giriş ekranından çıxarıldı; giriş rejimində yalnız «Parolu
  unutdum» və «Qeydiyyatdan keç» qalır.
- `lib/features/profile/profile_screen.dart` — «Telefon təsdiqi» kartı əlavə
  olundu; təsdiqdən sonra profil yenilənir və kart gizlənir. Profil kartında
  nömrənin yanında təsdiq işarəsi göstərilir.
- `lib/models/sb_models.dart` — `GuideInfo.phoneVerified` sahəsi.
- `lib/data/supabase_api.dart` — `Api.me()` `profiles.phone_verified` oxuyur.
- `test/phone_utils_test.dart` (yeni) — telefon formatı testləri.

### Server (Supabase)
- `supabase/migrations/20261225000001_phone_otp_recovery.sql` (yeni):
  - `profiles.phone_verified boolean not null default false`.
  - Guard trigger: client `phone_verified` dəyərini dəyişə bilməz; telefon
    dəyişəndə təsdiq sıfırlanır.
  - `phone_otp_challenges` cədvəli (RLS aktiv, yalnız `service_role` çıxışı).
  - `phone_otp_begin`, `phone_otp_attempt`, `phone_otp_mark_verified`,
    `phone_identity_lookup` funksiyaları (yalnız `service_role`).
  - Mövcud RLS siyasətləri dəyişmədi.
- `supabase/functions/phone-auth/index.ts` (yeni) — Edge Function:
  - `action: start | resend | verify`, `purpose: verify | recover`.
  - `verify` rejimində JWT yoxlanılır; `recover` anonim çağırılır.
  - SMS yalnız Supabase Auth vasitəsilə göndərilir (`shouldCreateUser: false`).
  - 60 saniyə təkrar göndərmə intervalı, 5 cəhd limiti, 300 saniyə OTP müddəti.
  - `recover` cavabı həmişə ümumidir (telefonun mövcudluğu açıqlanmır).
  - Uğurlu bərpadan sonra yalnız OTP ilə təsdiqlənmiş istifadəçinin öz
    `profiles` və `guides.guide_code` məlumatı qaytarılır.
  - OTP, telefon, token loglanmır; `service_role` açarı yalnız serverdədir.
- `supabase/config.toml` — `[functions.phone-auth] verify_jwt = false`.
- `supabase/tests/phone_otp_test.mjs` (yeni) — 19 SQL testi (PGlite).
- `supabase/migrations/README.md`, `supabase/README.md` — təlimat yeniləndi.
- `docs/PHONE_OTP_RECOVERY.md` — bu hesabat.

## 3. SQL dəyişiklikləri

Yeni migrasiya: `supabase/migrations/20261225000001_phone_otp_recovery.sql`.

Əlavə olunanlar:
- `profiles.phone_verified` sütunu.
- `phone_otp_challenges(phone, purpose)` cədvəli: `last_sent_at`,
  `expires_at`, `attempts`, `verified_at`.
- `macavela_guard_profile()` funksiyası yeniləndi.
- 4 funksiya: `phone_otp_begin`, `phone_otp_attempt`,
  `phone_otp_mark_verified`, `phone_identity_lookup`.

Tətbiq üsulları:
1. GitHub → Actions → **Supabase Migrations** → Run workflow (mövcud
   `SUPABASE_DB_URL` secret-i ilə).
2. Və ya Supabase → SQL Editor → faylın mətnini yapışdır → Run.
3. Və ya `supabase db push`.

Migrasiya idempotentdir; mövcud cədvəl/sətirləri silmir, RLS-i zəiflətmir.

## 4. Supabase konfiqurasiyası (real SMS üçün)

### 4.1. SMS provayderi (Twilio nümunəsi)

1. Twilio hesabı yaradın (https://www.twilio.com) və SMS göndərmək üçün
   nömrə (və ya Messaging Service) alın. Azərbaycana SMS göndərmə
   qabiliyyətini Twilio-də yoxlayın.
2. Supabase Dashboard → layihə `bxbitbjvwzozhqkspcxi` →
   **Authentication → Sign In / Providers → Phone**:
   - **Enable phone** = aktiv.
   - **SMS provider** = Twilio.
   - **Twilio Account SID**, **Auth Token**, **Message Service SID**
     (və ya From number) sahələrini doldurun.
   - **Allow new users to sign up** = söndürün (yeni telefon istifadəçisi
     yaradılmasın; `shouldCreateUser: false` da bunu təmin edir).
   - OTP length = **6**, OTP expiry = **300** saniyə (5 dəqiqə).
3. Bu açarlar yalnız Supabase Dashboard-da saxlanılır. APK-da və repoda
   saxlanılmır.

### 4.2. Rate limit (Dashboard)

**Authentication → Rate Limits**:
- SMS göndərmə limitini 60 saniyəyə uyğun saxlayın (Edge Function özü də
  60 saniyəlik intervalı və 5 cəhd limitini tətbiq edir).
- Lazım gələrsə saatlıq SMS limitini məhdudlaşdırın.

### 4.3. Edge Function deploy

Variant A — Dashboard:
1. **Edge Functions → Deploy a new function** → ad: `phone-auth`.
2. `supabase/functions/phone-auth/index.ts` mətnini yapışdırın.
3. **Verify JWT** = söndürün (funksiya `verify` rejimində JWT-ni özü yoxlayır).
4. Deploy.

Variant B — CLI:
```bash
supabase functions deploy phone-auth --no-verify-jwt
```

Secret tələb olunmur: `SUPABASE_URL`, `SUPABASE_ANON_KEY`,
`SUPABASE_SERVICE_ROLE_KEY` Supabase tərəfindən avtomatik verilir.

### 4.4. Yoxlama

1. Tətbiqdə hesaba daxil olun → Profil → «Telefon təsdiqi» → nömrə yazın
   (`0501234567` və ya `+994501234567`) → «SMS kodu göndər».
2. Real SMS gəlməlidir (Twilio Dashboard → Logs → Messaging-də görünəcək).
3. 6 rəqəmli kodu daxil edin → «Telefon nömrəsi təsdiqləndi».
4. Çıxış edin → giriş ekranı (nömrə ilə bərpa düyməsi artıq yoxdur); hesab
   kodu bərpası yalnız giriş ekranından çıxarıldığı üçün bu addım əlçatan
   deyil.
5. Supabase-də yoxlayın: Database → SQL Editor:
   ```sql
   select id, phone, phone_verified from public.profiles;
   select id, phone, phone_confirmed_at from auth.users;
   ```

Test OTP-dən fərqi: əvvəlki `admin`/demo girişləri və ya sabit OTP yoxdur;
hər kod Supabase Auth-un yaratdığı real birdəfəlik koddur və yalnız Twilio
vasitəsilə telefona çatır. SMS provayderi söndürülmüşkən heç bir kod
yaradılmır və funksiya `sms_failed` qaytarır.

## 5. Təhlükəsizlik qeydləri

- Telefon təsdiqi `profiles.phone` yazmaqla deyil, yalnız Supabase Auth
  tərəfindən təsdiqlənmiş `auth.users.phone` + server tərəfində yazılan
  `profiles.phone_verified` ilə hesablanır.
- Client `profiles.phone_verified` dəyərini dəyişə bilmir (trigger bloklayır).
- `phone_otp_challenges` və funksiyalar `anon`/`authenticated` üçün bağlıdır.
- Bərpa yalnız `auth.users.phone_confirmed_at is not null` və
  `profiles.phone_verified = true` olan nömrələr üçün işləyir.
- Bərpada telefon mövcud olmasa da cavab eynidir; SMS göndərilmir.
- Bərpa nəticəsində yalnız OTP ilə təsdiqlənmiş istifadəçinin öz
  `guide_code` dəyəri qaytarılır; başqa istifadəçinin məlumatı sorğulanmır.
- Hesab kodu URL-də, loglarda və ya xəta mesajlarında göstərilmir.
- Mövcud email/parol girişi və RLS siyasətləri dəyişmədi.

## 6. Test nəticələri

- `flutter analyze --no-fatal-infos --no-fatal-warnings`: yalnız mövcud
  `info` xəbərdarlıqları (deprecated_member_use və s.); **error/warning yoxdur**.
- `flutter test`: **5/5 keçdi** (`money_test.dart` + `phone_utils_test.dart`).
- `node supabase/tests/phone_otp_test.mjs`: **19 PASS, 0 FAIL** — telefon
  formatı, təkrar göndərmə limiti, 5 cəhd limiti, vaxtı bitmiş OTP, yenidən
  göndərmə, təsdiqlənməmiş telefon, qeydiyyatsız telefon, başqa istifadəçi
  məlumatının qaytarılmaması, RLS və grant yoxlamaları.
- Edge Function bu mühitdə Deno ilə kompilyasiya olunmadı; real SMS göndərişi
  və bərpa axını cihazda, Twilio qoşulduqdan sonra yoxlanmalıdır.

Ssenari yoxlaması:
| # | Ssenari | Harada yoxlanıldı | Nəticə |
|---|---|---|---|
| 1 | Düzgün telefon + düzgün OTP | SQL testi + kod axını | SQL keçdi; real SMS yoxlanmalıdır |
| 2 | Səhv OTP | SQL cəhd limiti + `invalid_otp` mesajı | SQL keçdi; cihazda yoxlanmalıdır |
| 3 | Vaxtı bitmiş OTP | SQL testi | Keçdi |
| 4 | Təkrar SMS göndərilməsi | SQL 60 saniyə limiti | Keçdi |
| 5 | Qeydiyyatsız telefon | SQL lookup + ümumi cavab | Keçdi |
| 6 | Təsdiqlənməmiş telefon | SQL lookup + Edge yoxlaması | Keçdi |
| 7 | Başqa istifadəçinin hesab kodu | SQL lookup + RLS | Keçdi |
| 8 | Email/parol girişi | Kod dəyişmədi | Mövcud axın saxlanıldı |
| 9 | Bələdçi / mağaza rolları | `Api.me()` + rol yoxlaması | Kod saxlanıldı; cihazda yoxlanmalıdır |
