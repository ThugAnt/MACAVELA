# MACAVELA

Turizm bələdçiləri üçün rəqəmsal komissiya və tərəfdaşlıq platforması (Android APK, sonra iOS).

## Vəziyyət
- Faza 1: mobil skelet (giriş, naviqasiya, xəritə, balans, arxiv). Hamısı backend API-dən oxuyur, saxta demo məlumat yoxdur.
- Backend hələ yazılmayıb (Faza 2). Ona qədər tətbiq "Server ünvanı təyin olunmayıb" göstərəcək.

## APK necə əldə olunur
1. GitHub → **Actions** → **Build Android APK** → son işə bas.
2. Aşağıdakı **Artifacts** bölməsindən `macavela-apk` yüklə, içindən `app-release.apk` çıxar.

Backend ünvanı: Settings → Secrets and variables → Actions → **Variables** → `API_BASE_URL`.

## Qeydlər
- Pul məbləğləri qəpik (tam ədəd) kimi emal olunur (`lib/core/money.dart`).
- API müqaviləsi: `docs/API_CONTRACT.md`.
- Xəritə OpenStreetMap plitələrindən istifadə edir; istehsalda plitə siyasəti yoxlanmalıdır.
