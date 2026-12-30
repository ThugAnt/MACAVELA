# MACAVELA — E-poçtla parol bərpası (link ilə)

Tarix: 2026-12-25

## 1. İstifadəçi üçün təlimat: parolu necə yeniləməli

1. Tətbiqi açın → giriş ekranı → **«Parolu unutdum»**.
2. Hesabınıza bağlı **e-poçt ünvanını** yazın → **«Link göndər»**.
3. E-poçtunuzu açın. Məktubda **«Reset password»** linki olacaq.
4. Linkə **telefonda** basın. Link MACAVELA tətbiqini açacaq.
   - Tətbiq açılmasa: linki kopyalayıb Chrome brauzerinə yapışdırın,
     yenə MACAVELA açılmalıdır.
   - Link **5 dəqiqə** qüvvədədir. Vaxtı bitibsə, tətbiqdə
     **«Linki yenidən göndər»** basın.
5. Tətbiqdə **«Yeni parol»** ekranı açılacaq. Yeni parolu iki dəfə yazın
   (ən azı 6 simvol) → **«Parolu yenilə»**.
6. **«Parol yeniləndi»** mesajı çıxacaq → **«Tətbiqə keç»**.
7. Təhlükəsizlik üçün profildən çıxış edib yeni parolla yenidən daxil olun.

Vacib qeydlər:

- Link **linki istədiyiniz cihazda** açılmalıdır. Başqa telefonda və ya
  kompüterdə açılsa, tətbiq linki qəbul etməyə bilər.
- Link yalnız **bir dəfə** işləyir. İkinci dəfə açılsa, «Link etibarsızdır
  və ya artıq istifadə olunub» mesajı çıxacaq.
- Link **yalnız parolu** dəyişir. Bələdçi kodu bərpası («Hesab kodunu bərpa
  et») giriş ekranından çıxarılıb; hazırda bu funksiya tətbiqdə əlçatan deyil.
- «İmtina et» seçilsə, bərpa sessiyası bağlanır və giriş ekranına qayıdırsınız.

## 2. Axın (texniki)

1. Giriş ekranı → **«Parolu unutdum»**.
2. İstifadəçi e-poçtu yazır → `resetPasswordForEmail(email,
   redirectTo: 'macavela://reset-password')`.
3. Supabase Auth e-poçta link göndərir. Link
   `https://bxbitbjvwzozhqkspcxi.supabase.co/auth/v1/verify?...` ünvanından
   `macavela://reset-password?code=...` ünvanına yönləndirir.
4. Android linki tutur (intent-filter) → `RecoveryLink` linki qəbul edir.
5. Tətbiq `getSessionFromUrl(uri)` ilə bərpa sessiyası açır və
   **«Yeni parol»** ekranını göstərir.
6. **«Parolu yenilə»** → `updateUser(UserAttributes(password: ...))`.
7. «İmtina et» → `signOut(scope: local)` və giriş ekranına qayıdış.

## 3. Dəyişdirilmiş / əlavə olunmuş fayllar

- `lib/core/recovery_link_utils.dart` (yeni) — `macavela://reset-password`
  linkini tanıma, link xətasını oxuma və Azərbaycanca mesaj.
- `lib/data/recovery_link.dart` (yeni) — `app_links` ilə link dinləmə;
  link yükləmə ekranı bitməmiş gəlsə də itmir.
- `lib/data/password_reset_api.dart` — `sendLink`, `completeLink`,
  `updatePassword`, `cancel`; Azərbaycanca xəta mesajları; link və parol
  loglanmır.
- `lib/features/auth/password_reset_screen.dart` — 4 addım: e-poçt → link
  göndərildi (60 saniyəlik yenidən göndərmə sayğacı) → yeni parol → nəticə;
  linkdən açıldıqda birbaşa yeni parol addımı.
- `lib/app.dart` — `RecoveryLink` dinləyicisi; linki sessiyaya çevirib
  parol ekranını açır.
- `lib/main.dart` — `detectSessionInUri: false` (linki tətbiq özü emal edir)
  və `RecoveryLink.start()`.
- `lib/features/auth/auth_screen.dart` — giriş ekranında «Parolu unutdum»
  düyməsi (əvvəlki turdan).
- `test/recovery_link_utils_test.dart` (yeni) — link tanıma və xəta
  mesajı testləri.
- `android/` repoda yoxdur; manifest dəyişikliyi
  `.github/workflows/build-apk.yml`-də APK qurularkən edilir.

Serverdə migrasiya və ya Edge Function dəyişikliyi **tələb olunmur**.

## 4. Supabase konfiqurasiyası (artıq tətbiq edilib)

Management API ilə (`bxbitbjvwzozhqkspcxi`):

- `uri_allow_list = "macavela://reset-password,macavela://**"` — Redirect
  URL siyahısına əlavə edilib.
- `mailer_otp_exp = 300` — link 5 dəqiqə qüvvədədir.
- `mailer_otp_length = 6` — əvvəlki kod axınından qalıb, ziyanı yoxdur.
- `mailer_autoconfirm = true`, `external_email_enabled = true`.

Standart məktub şablonu linklə işləyir, ona görə free tier-də şablon
dəyişdirmək **lazım deyil**. Məktubun mətnini dəyişmək istəsəniz
(«Reset Password» şablonu), custom SMTP və ya plan yüksəltmə lazımdır —
bu, funksiya üçün məcburi deyil.

Gələcəkdə domain alsanız, App Links (`https://macavela.az/...`) daha
etibarlıdır; o vaxt `uri_allow_list`-ə domaini də əlavə edin.

### E-poçt göndərmə limiti

Supabase-in daxili e-poçt xidməti məhduddur. Çox istifadəçi üçün
**Authentication → Rate Limits** artırın və **SMTP Settings**-də öz SMTP
xidmətinizi qoşun.

## 5. Yoxlama

1. Yeni APK-nı GitHub Actions → **Build APK** işindən yükləyib quraşdırın.
2. Tətbiqdə giriş ekranı → «Parolu unutdum» → e-poçt → «Link göndər».
3. E-poçtu açın → «Reset password» linkinə basın → tətbiq açılmalı və
   «Yeni parol» ekranı gəlməlidir.
4. Yeni parolu iki dəfə yazın → «Parolu yenilə» → «Tətbiqə keç».
5. Çıxış edin → yeni parolla daxil olun.
6. Vaxtı bitmiş linki sınayın: köhnə link → «Linkin vaxtı bitib» mesajı.

## 6. Təhlükəsizlik qeydləri

- Link və yeni parol tətbiqdə loglanmır.
- Sessiya yalnız Supabase Auth-un qaytardığı linklə açılır; tətbiq özü
  token yaratmır.
- «Link göndər» cavabı e-poçtun hesabda olub-olmadığını açıqlamır.
- Bərpa linki PKCE axını ilə işləyir: kodun yoxlayıcısı yalnız linki
  istəyən cihazın yaddaşında saxlanılır, ona görə link başqa cihazda
  işləmir.
- «İmtina et» yalnız bu cihazdakı bərpa sessiyasını bağlayır
  (`signOut(scope: local)`).
- Mövcud email/parol girişi, telefon SMS OTP axını və RLS siyasətləri
  dəyişmədi.

## 7. Məlum məhdudiyyətlər

- Bəzi e-poçt proqramları (`macavela://`) linkini klikləməyə icazə
  vermir. O halda linki kopyalayıb brauzerdə açmaq lazımdır.
- Custom scheme başqa tətbiq tərəfindən də qeydiyyatdan keçirilə bilər.
  Daha güclü təhlükəsizlik üçün gələcəkdə App Links tövsiyə olunur.
- Real e-poçt axını və linkin tətbiqi açması cihazda yoxlanmalıdır; bu
  mühitdə Android cihaz yoxdur.
