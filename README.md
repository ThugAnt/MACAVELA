# MACAVELA

Turizm bələdçiləri üçün komissiya və tərəfdaşlıq platforması (Android MVP).

## Audit (mövcud kod nə idi)
Repo artıq Flutter (Dart) layihəsi idi: xəritə, balans, arxiv, skaner ekranları
vardı, lakin məlumat mənbəyi köhnə HTTP API və nümunə (demo) məlumat idi.
Bu mərhələdə məlumat qatı **Supabase**-ə keçirildi və rol axını yenidən quruldu:

- Backend: **Supabase** (`supabase_flutter`), ayrıca server yoxdur.
- Xəritə: **`flutter_map` + OpenStreetMap** (Google Maps istifadə olunmur).
- Komissiya **yalnız serverdə** hesablanır (`approve_transaction` RPC).
  Mobil tətbiq yalnız nəticəni göstərir.
- Köhnə demo/HTTP qatı (`lib/core/api_client.dart`, `lib/data/...`) tarixi
  səbəblərdən repoda qalır, lakin yeni axında istifadə olunmur.

## Quraşdırma
Bağlantı: `lib/core/config.dart` (Supabase URL + publishable/anon açar).
`service_role` açarı tətbiqdə **yoxdur** və olmamalıdır.

```bash
flutter pub get
flutter run
```

Baza icazələri üçün bir dəfə `supabase/fix_permissions.sql` işə salınır.
Mağaza sahibinin öz mağazasını redaktə etməsi üçün bir dəfə
`supabase/business_owner_edit.sql` də işə salınır.

## Struktur
- `lib/core/config.dart` — Supabase ünvanı və açıq açar.
- `lib/data/supabase_api.dart` — bütün Supabase sorğuları və RPC-lər.
- `lib/features/auth/` — e-poçt + parol ilə giriş / qeydiyyat.
- `lib/features/home/home_gate.dart` — rol üzrə marşrut (`guide` / `business` / `admin`).
- `lib/features/map/map_home_screen.dart` — aktiv obyektlər, filtr, alış sorğusu.
- `lib/features/wallet/` — `guide_balance` görünüşü və çıxarış sorğusu.
- `lib/features/archive/` — əməliyyatlar və server komissiyası.
- `lib/features/business/` — mağaza sahibi: təsdiq / rədd, çeklər və
  **Mağazalarım** bölməsi (mağazanın bütün məlumatını redaktə edir).

## APK necə əldə olunur
Workflow **hər branch-ə push** zamanı özü işə düşür (əl ilə də: **Actions** →
**Build APK** → **Run workflow**).
1. GitHub → **Actions** → **Build APK** → ən son işə bas.
2. Səhifənin aşağısındakı **Artifacts** bölməsindən `macavela-apk` yüklə.
3. Artifact içində **bir** APK var: `macavela-<branch>-<commit>.apk`. Onu telefona quraşdır.

Artifact 30 gün saxlanır. Yoxlamalar (`flutter analyze`, `flutter test`)
APK build-ini dayandırmır; nəticə işin xülasəsində görünür.

### Quraşdırma qaydası
- Telefonda köhnə MACAVELA varsa, **əvvəlcə onu sil**. Əvvəlki build-lər hər dəfə
yeni imza açarı ilə çıxırdı, ona görə üzərinə quraşdırmaq alınmırdı.
- İmza açarı artıq cache-də saxlanır. Sonrakı build-ləri birbaşa üzərinə
qurmaq olur.
- Hər build-də `versionCode` artır (`github.run_number`), ona görə sistem
yeniləməni köhnə versiyanın üzərinə qəbul edir.

Workflow Android platform fayllarını hər build-də `flutter create` ilə yaradır
(`android/` repoda saxlanmır), `minSdk` 24 edilir və lazımi icazələr
(`INTERNET`, məkan, kamera, NFC) əlavə olunur.

## Qeydlər
- Məbləğlər `double` ilə toplanmır/vurulmur — yalnız göstərilir (iki onluq, AZN).
- Admin işləri MVP-də Supabase Table Editor ilə aparılır.
- Real pul köçürməsi, iOS, push bildirişlər bu mərhələyə daxil deyil.
