#!/usr/bin/env bash
# MACAVELA release imza açarını (keystore) yaradır və GitHub Actions sirrlərini qurur.
# GitHub Codespaces terminalında işlədin:  bash tool/setup_signing.sh
set -euo pipefail
cd "$(dirname "$0")/.."

ALIAS="macavela"
KEYSTORE="macavela-release.p12"
BACKUP="macavela-signing-backup.txt"
REPO="ThugAnt/MACAVELA"

if [ -f "$BACKUP" ] || [ -f "$KEYSTORE" ]; then
  echo "Açar və ya ehtiyat faylı artıq var ($KEYSTORE / $BACKUP)."
  echo "Yenidən yaratmaq üçün əvvəlcə həmin faylları silin."
  exit 1
fi

# 1) Java (keytool) yoxdursa quraşdır
if ! command -v keytool >/dev/null 2>&1; then
  echo "Java yoxdur, quraşdırılır..."
  if command -v apt-get >/dev/null 2>&1; then
    sudo apt-get update -qq
    sudo apt-get install -y -qq openjdk-17-jdk-headless
  else
    echo "XƏTA: keytool tapılmadı və avtomatik quraşdırma mümkün deyil."
    exit 1
  fi
fi

# 2) Təsadüfi güclü parol
STORE_PASS=$(openssl rand -base64 32 | tr -dc 'A-Za-z0-9' | cut -c1-24)
KEY_PASS="$STORE_PASS"

# 3) Açarı yarat
keytool -genkeypair -v \
  -keystore "$KEYSTORE" \
  -storetype PKCS12 \
  -alias "$ALIAS" \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -storepass "$STORE_PASS" -keypass "$KEY_PASS" \
  -dname "CN=MACAVELA, OU=Mobile, O=MACAVELA, L=Baku, C=AZ"

B64=$(base64 -w0 "$KEYSTORE")

# 4) Ehtiyat faylı (telefonunuza endirib saxlayın)
cat > "$BACKUP" <<EOF
MACAVELA İMZA AÇARI — EHTİYAT NÜSXƏSİ
Tarix (UTC): $(date -u +%Y-%m-%d)

Fayl: $KEYSTORE
Alias: $ALIAS
Store parolu: $STORE_PASS
Key parolu: $KEY_PASS

--- BASE64 (ANDROID_KEYSTORE_BASE64 dəyəri) ---
$B64
--- SON ---

Bu faylı telefonunuzda təhlükəsiz saxlayın. Heç kimlə paylaşmayın.
GitHub-a commit etməyin.
EOF
chmod 600 "$KEYSTORE" "$BACKUP"

# 5) GitHub sirrlərini qur
set_secrets() {
  printf '%s' "$B64" | gh secret set ANDROID_KEYSTORE_BASE64 --repo "$REPO"
  printf '%s' "$STORE_PASS" | gh secret set ANDROID_KEYSTORE_PASSWORD --repo "$REPO"
  printf '%s' "$KEY_PASS" | gh secret set ANDROID_KEY_PASSWORD --repo "$REPO"
  printf '%s' "$ALIAS" | gh secret set ANDROID_KEY_ALIAS --repo "$REPO"
}

if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1 && set_secrets; then
  echo
  echo "HAZIR: 4 sirr GitHub-a əlavə olundu."
  echo "İndi $BACKUP faylını telefonunuza endirin və saxlayın."
  echo "Sonra GitHub -> Actions -> Build APK -> Run workflow işə salın."
else
  echo
  echo "XƏTA: sirrləri avtomatik əlavə etmək alınmadı."
  echo "Aşağıdakı 4 dəyəri GitHub -> Settings -> Secrets and variables -> Actions"
  echo "bölməsində əl ilə əlavə edin (dəyərlər $BACKUP faylındadır):"
  echo "  ANDROID_KEYSTORE_BASE64  = fayldakı BASE64 sətri"
  echo "  ANDROID_KEYSTORE_PASSWORD = $STORE_PASS"
  echo "  ANDROID_KEY_PASSWORD      = $KEY_PASS"
  echo "  ANDROID_KEY_ALIAS         = $ALIAS"
  exit 1
fi
