# MACAVELA API müqaviləsi (backend üçün)

JSON, auth: `Authorization: Bearer <token>`. Pul məbləğləri **string** (`"10.00"`), valyuta AZN.

| Metod | Yol | Cavab |
|---|---|---|
| POST | `/auth/login` | Giriş `{identifier, password}` → `{access_token}`. Yanlış məlumat: 401 |
| GET | `/businesses` | `[{id, name, category, address, latitude, longitude, commission_label}]` |
| GET | `/guide/balance` | `{total_earned, available, pending, paid, cancelled}` |
| GET | `/guide/transactions` | `[{id, business_name, status, gross_amount, commission_amount (null ola bilər), created_at (ISO 8601)}]` |

Statuslar: draft, pending, approved, rejected, paid, reversed, disputed.
Komissiya hesablaması yalnız serverdə, versiyalaşdırılmış qaydalarla aparılır.
