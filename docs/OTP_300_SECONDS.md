# MACAVELA — SMS OTP müddətinin 300 saniyəyə uyğunlaşdırılması

Tarix: 2026-12-31

## 1. Mövcud vəziyyət (yoxlanılıb)

- Tətbiq (`lib/data/phone_auth_api.dart`) OTP müddətini 300 saniyə kimi oxuyur
  (server `expires_in` dəyəri, standart 300).
- Edge Function (`supabase/functions/phone-auth/index.ts`):
  `OTP_TTL_SECONDS = 300`.
- DB (`phone_otp_challenges`): `phone_otp_begin` çağırışı `p_ttl_seconds = 300`
  ilə işləyir.
- Canlı Supabase Auth konfiqurasiyası (read-only yoxlama):
  - `sms_otp_exp = 60`
  - `sms_otp_length = 6` (uyğundur)
  - `external_phone_enabled = false`
  - `sms_provider = twilio`, Twilio açarları boşdur.

Nəticə: tətbiq və DB 300 saniyə gözləyir, amma Supabase Auth kodun özünü
60 saniyədən sonra rədd edir. Uyğunsuzluq yalnız Auth konfiqurasiyasındadır.
Kod dəyişikliyi tələb olunmur.

## 2. Tələb olunan dəyişiklik

Yalnız bir sahə dəyişməlidir:

| Sahə | İndi | Olmalıdır |
|---|---|---|
| `sms_otp_exp` | `60` | `300` |

Digər sahələrə toxunulmur. Bu dəyişiklik **hələ tətbiq olunmayıb**; sahibkarın
təsdiqindən sonra edilməlidir.

## 3. Tətbiq addımları

### Variant A — Supabase Dashboard (tövsiyə olunur)

1. Supabase Dashboard → layihə `bxbitbjvwzozhqkspcxi`.
2. **Authentication → Sign In / Providers → Phone**.
3. **SMS OTP Expiry** (və ya **OTP Expiration**) sahəsini `300` et.
4. **Save** düyməsini bas.
5. Yoxla: Dashboard → **Project Settings → API** və ya Management API ilə
   oxu (aşağıdakı əmr) — `sms_otp_exp: 300` görünməlidir.

### Variant B — Management API (birbaşa dəyişiklik)

Təsdiqdən sonra, `SUPABASE_ACCESS_TOKEN` ilə:

```bash
curl -X PATCH \
  -H "Authorization: Bearer $SUPABASE_ACCESS_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"sms_otp_exp": 300}' \
  "https://api.supabase.com/v1/projects/bxbitbjvwzozhqkspcxi/config/auth"
```

Yalnız `sms_otp_exp` sahəsi göndərilir; qalan konfiqurasiya dəyişmir.
Açarları CLI tarixçəsində və ya repoda saxlama.

### Yoxlama (read-only)

```bash
curl -s -H "Authorization: Bearer $SUPABASE_ACCESS_TOKEN" \
  "https://api.supabase.com/v1/projects/bxbitbjvwzozhqkspcxi/config/auth" \
  | python3 -c "import sys,json; d=json.load(sys.stdin); print(d['sms_otp_exp'], d['sms_provider'], d['external_phone_enabled'])"
```

Gözlənilən nəticə (dəyişiklikdən sonra): `300 ...` (qalan iki dəyər hələ
dəyişmir: `twilio False`).

## 4. Real SMS üçün qalan addımlar (əvvəlki sənəd)

`docs/PHONE_OTP_RECOVERY.md` bölmə 4.1–4.3-ə baxın:

- Phone provider-in aktivləşdirilməsi (`external_phone_enabled`).
- Twilio Account SID, Auth Token, Message Service SID əlavə edilməsi.
- `phone-auth` Edge Function-un deploy edilməsi.

Bu addımlar da yalnız sahibkarın təsdiqi ilə edilir. Twilio hesab məlumatları
bu sənəddə yoxdur və uydurulmur.

## 5. Qeydlər

- `sms_otp_length = 6` artıq uyğundur (tətbiq 6 rəqəm gözləyir).
- `sms_otp_exp = 300` olmasa, Edge Function 300 saniyə gözlədiyi üçün
  60–300 saniyə arasında daxil edilən kod `invalid_otp` qaytarır.
- Dəyişiklik yalnız konfiqurasiyadır; migration və DB dəyişikliyi yoxdur.
