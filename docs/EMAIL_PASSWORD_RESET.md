# MACAVELA — E-poçtla parol bərpası (6 rəqəmli kod)

Tarix: 2026-12-25

## 1. Axın

1. Giriş ekranı → **«Parolu unutdum»**.
2. İstifadəçi hesabına bağlı e-poçtu yazır → **«Kod göndər»**.
3. Supabase Auth e-poçta **6 rəqəmli kod** göndərir.
4. İstifadəçi kodu tətbiqdə yazır → **«Təsdiq et»**.
5. Kod düzgündürsə, bərpa sessiyası açılır və istifadəçi **yeni parol**
   yazır (təkrar daxil olmaqla).
6. **«Parolu yenilə»** → parol dəyişir, istifadəçi tətbiqə keçir.
7. «İmtina et» seçilsə, bərpa sessiyası bağlanır və istifadəçi giriş
   ekranına qayıdır.

Bu axın **yalnız parolu** yeniləyir. «Hesab kodunu bərpa et» (bələdçi kodu)
funksiyası əvvəlki kimi təsdiqlənmiş telefonla SMS OTP istifadə edir.

## 2. Dəyişdirilmiş / əlavə olunmuş fayllar

- `lib/data/password_reset_api.dart` (yeni) — `sendCode`, `verifyCode`,
  `updatePassword`, `cancel`; Azərbaycanca xəta mesajları; kod və parol
  loglanmır.
- `lib/features/auth/password_reset_screen.dart` (yeni) — 4 addımlı ekran:
  e-poçt → kod (60 saniyəlik yenidən göndərmə sayğacı) → yeni parol → nəticə.
- `lib/features/auth/auth_screen.dart` — giriş rejimində «Parolu unutdum»
  düyməsi əlavə olundu («Hesab kodunu bərpa et» düyməsinin yanında).
- `lib/core/email_utils.dart` (yeni) — e-poçt formatının sadə yoxlaması.
- `test/email_utils_test.dart` (yeni) — e-poçt yoxlama testləri.

Serverdə migrasiya və ya Edge Function dəyişikliyi **tələb olunmur**:
Supabase Auth-un hazır e-poçt bərpası istifadə olunur (`email: true` artıq
aktivdir).

## 3. Supabase konfiqurasiyası (vacib)

### 3.1. «Reset Password» məktub şablonu (free tier məhdudiyyəti)

**Vacib:** Supabase free tier + standart e-poçt provayderi şablonu dəyişməyə
icazə vermir (`HTTP 400 entitlement_required`). Şablonu dəyişmək üçün ya
**custom SMTP** qoşulmalı, ya da plan yüksəldilməlidir. Custom SMTP
qoşulandan sonra şablonu dəyişmək mümkün olur.

Hazırda Dashboard/API ilə təyin edilib: `mailer_otp_length = 6`,
`mailer_otp_exp = 300` (5 dəqiqə). Yəni token 6 rəqəmlidir və 5 dəqiqə
qüvvədədir.

SMTP qoşulandan sonra: Supabase Dashboard → layihə `bxbitbjvwzozhqkspcxi` →
**Authentication → Email Templates → Reset Password** (və ya Management API
`PATCH /v1/projects/bxbitbjvwzozhqkspcxi/config/auth`). Mətnə kodu əlavə edin
(nümunə):

```html
<h2>MACAVELA — parol bərpası</h2>
<p>Parolu yeniləmək üçün 6 rəqəmli kod:</p>
<p style="font-size:24px;font-weight:700;letter-spacing:6px">{{ .Token }}</p>
<p>Kod tətbiqdə «Parolu bərpa et» ekranına yazılır.</p>
<p>Kodu siz istəməmisinizsə, bu məktubu nəzərə almayın.</p>
```

Sonra **Save** basın.

Şablon dəyişdirilməyibsə, məktubda yalnız link olacaq və istifadəçi
6 rəqəmli kodu görə bilməyəcək.

### 3.2. Kodun vaxtı

Artıq API ilə təyin edilib: **Email OTP Expiry = 300 saniyə** (5 dəqiqə).
Kodun vaxtı bitibsə, tətbiq «Kod yanlışdır və ya vaxtı bitib» mesajını
göstərir və istifadəçi kodu yenidən göndərə bilər.

### 3.3. E-poçt göndərmə limiti

Supabase-in daxili e-poçt xidməti məhduddur (saatda bir neçə məktub). Çox
istifadəçi üçün:

- **Authentication → Rate Limits** → e-poçt limitini artırın və
- **Project Settings → Authentication → SMTP Settings** bölməsində öz SMTP
  xidmətinizi (məsələn Resend, Brevo, SendGrid) qoşun.

SMTP qoşulmadan real istifadəçilər «Çox tez-tez sorğu» xətası ala bilər.

### 3.4. Yoxlama

1. Tətbiqi açın → giriş ekranı → «Parolu unutdum».
2. E-poçtu yazın → «Kod göndər».
3. E-poçta gələn 6 rəqəmli kodu yazın → «Təsdiq et».
4. Yeni parolu iki dəfə yazın → «Parolu yenilə».
5. «Tətbiqə keç» → hesab açılır. Çıxış edib yeni parolla yenidən daxil olun.

## 4. Təhlükəsizlik qeydləri

- Kod və yeni parol tətbiqdə loglanmır, ekranda birdən çox göstərilmir.
- Kod yalnız Supabase Auth tərəfindən yoxlanılır; tətbiq özü kod yaratmır
  və yoxlamır.
- «Kod göndər» cavabı e-poçtun hesabda olub-olmadığını açıqlamır.
- Yeni parol yalnız kodla açılmış bərpa sessiyasında dəyişdirilir
  (`updateUser`); başqa sessiya və ya anonim sorğu parolu dəyişə bilməz.
- «İmtina et» yalnız bu cihazdakı bərpa sessiyasını bağlayır
  (`signOut(scope: local)`).
- Mövcud email/parol girişi, telefon SMS OTP axını və RLS siyasətləri
  dəyişmədi.

## 5. Yoxlamalar

- `flutter analyze --no-fatal-infos --no-fatal-warnings`: exit 0; yalnız
  bütün layihədə olan `info` (deprecated_member_use və s.) xəbərdarlıqları;
  error/warning yoxdur.
- `flutter test`: **7/7 keçdi** (`money_test`, `phone_utils_test`,
  `email_utils_test`).
- Real e-poçt göndərişi, kodun yoxlanması və yeni parolun təyini cihazda
  yoxlanmalıdır; məktub şablonu Dashboard-da dəyişdirilmədən kod
  görünməyəcək.
