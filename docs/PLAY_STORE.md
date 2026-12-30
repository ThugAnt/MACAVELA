# MACAVELA — Google Play-ə hazırlıq

Tarix: 2026-12-27

## 1. Kod və build tərəfində edilən işlər

- **AAB (App Bundle):** `.github/workflows/build-apk.yml` artıq hər push-da
  həm APK, həm də AAB (`app-release.aab`) qurur. Artefakt adı: `macavela-aab`.
  Play Console-a AAB yüklənir; APK yalnız əl ilə quraşdırma üçündür.
- **Versiya kodu:** hər build `--build-number=<GitHub run number>` alır, ona
  görə Play hər yükləmədə artan versiya kodu görür. `pubspec.yaml` versiyası
  `0.3.0+3`-dür (run number onu əvəz edir).
- **İmza:** sabit release keystore (`ANDROID_KEYSTORE_BASE64` və s. secret-lər)
  ilə imzalanır. Play App Signing aktiv olsa da, ilk yükləmə bu açarla
  imzalanmış olmalıdır.
- **minSdk 24**, `targetSdk` Flutter stable-ın default dəyəridir (Play tələbinə
  uyğun).
- **İcazələr:** INTERNET, ACCESS_FINE_LOCATION, ACCESS_COARSE_LOCATION,
  CAMERA, NFC, POST_NOTIFICATIONS. Kamera və NFC `required="false"`-dır.
  `allowBackup="false"`, `usesCleartextTraffic="false"`, `debuggable` yoxdur.
- **Hesabın silinməsi (Play tələbi):**
  - Tətbiqin içində: **Profil → Hesabımı sil**. Təsdiqdən sonra
    `delete_my_account()` RPC çağırılır, hesab və şəxsi məlumatlar silinir,
    istifadəçi cihazdan çıxarılır. Admin hesabı bu düyməni görmür.
  - Server: `supabase/migrations/20261227000001_self_delete_account.sql`
    (istehsal bazasına tətbiq olunub).
  - Veb səhifə: aşağıdakı URL-lər.
- **Gizlilik siyasəti və hesab silmə səhifəsi:** `store-site/` qovluğunda
  statik səhifələrdir (Azərbaycanca + ingiliscə).

## 2. URL-lər

Play Console üçün nəzərdə tutulan səhifələr:

- Gizlilik siyasəti: `https://macavela-legal-yfa20k.freebuff.site/privacy`
- Hesabın silinməsi: `https://macavela-legal-yfa20k.freebuff.site/delete-account`

Səhifələr **production** mühitində dərc olunub (2026-12-27):
`https://macavela-legal-yfa20k.freebuff.site/privacy` və
`.../delete-account`. Hər ikisi 200 cavabı verir.

Preview mühiti də açıqdır (test üçün):
`https://macavela-legal-yfa20k-preview.freebuff.site/privacy` və
`.../delete-account`.

## 3. Play Console-da sizin etməli olduğunuz addımlar

1. **Tətbiq yarat:** Play Console → Create app → ad: MACAVELA, dil:
   Azərbaycanca, tətbiq növü: App, pulsuz.
2. **AAB yüklə:** Release → Production (və ya Testing → Internal testing) →
   Create new release → `macavela-aab` artefaktını yüklə.
3. **App content** bölməsi:
   - **Privacy policy:** yuxarıdakı gizlilik siyasəti URL-i.
   - **Data safety:** hesab məlumatları (ad, e-poçt, telefon), maliyyə məlumatı
     (əqdlər), yer (təqribi/dəqiq — yalnız xəritə üçün), foto/şəkillər,
     cihaz ID-si (push tokeni). Məlumatların şifrələndiyini, istifadəçinin
     silmə istəyə biləcəyini qeyd edin. Hesab silmə URL-i yuxarıdakıdır.
   - **Ads:** tətbiqdə reklam yoxdur → No.
   - **App access:** tətbiqə giriş tələb olunur. Play rəyçisi üçün işlək
     demo hesab hazırlayın (bələdçi rolu, admin tərəfindən təsdiqlənmiş) və
     e-poçt + parolu App access bölməsində yazın. Admin hesabını verməyin.
   - **Content rating:** anketi doldurun (reklam yoxdur, qumar yoxdur, UGC
     məhduddur).
   - **Target audience:** 18+.
   - **Government apps / Financial features:** tətbiq ödəniş emal etmir,
     yalnız komissiya hesabını göstərir — müvafiq sualları diqqətlə cavablandırın.
4. **Store listing:** qısa və uzun təsvir, tətbiq ikonu (512×512), feature
   graphic (1024×500), ən azı 2 telefon ekran görüntüsü. Təsvirdə demo/test
   yazmayın.
5. **Release:** yeni APK-nı yoxladıqdan sonra Review-ə göndərin. İlk dəfə
   yoxlama bir neçə gün çəkə bilər.

## 3.1. Hazır mağaza materialları

`store-assets/` qovluğunda Play Console üçün hazır şəkillər var:

- `play_icon_512.png` — tətbiq ikonu, 512×512.
- `play_feature_graphic_1024x500.png` — feature graphic, 1024×500.

**Ekran şəkilləri (minimum 2 ədəd):** real cihazdan çəkilməlidir (xəritə,
balans, çeklər ekranları). Onları telefonda açıb ekran şəkli kimi çəkin.

**Demo hesab (App access üçün):** admin paneldən adi (bələdçi və ya mağaza
sahibi, admin olmayan) hesab yaradın, təsdiqləyin və e-poçt + parolu Play
Console → App content → App access bölməsində yazın. Admin hesabını verməyin.

**Tətbiq daxilində gizlilik siyasəti:** Ayarlar → «Gizlilik siyasəti» linki
xarici səhifəni (`https://macavela-legal-yfa20k.freebuff.site/privacy`) açır.

## 4. Yoxlama

- `delete_my_account` canlı bazada tranzaksiya (rollback) ilə yoxlanıb:
  adi istifadəçi özünü sildikdə `profiles`, `auth.users`, `guides`,
  `notifications` → 0; admin çağırdıqda «Admin hesabı tətbiqdən silinmir»
  xətası.
- Kodu CI-də `flutter analyze` və `flutter test` yoxlayır.
- Real cihazda «Hesabımı sil» axını və Play Console yükləməsi yoxlanmalıdır.
