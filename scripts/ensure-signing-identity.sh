#!/bin/sh
# Create or reuse a self-signed "Hestia Developer" identity so Full Disk Access
# can remember the app across rebuilds. Ad-hoc signatures change CDHash every
# build, which makes macOS treat each copy as a new app.
# The keychain password lives in Application Support, not in this repo.
set -e
SUPPORT="${HOME}/Library/Application Support/Hestia"
KEYCHAIN="${SUPPORT}/codesign.keychain-db"
P12="${SUPPORT}/HestiaDeveloper.p12"
CRT="${SUPPORT}/HestiaDeveloper.crt"
KEY="${SUPPORT}/HestiaDeveloper.key"
PASS_FILE="${SUPPORT}/keychain.pass"
IDENTITY="Hestia Developer"
# Password this script used before it stored one locally. New keychains never use it.
OLD_PASS="hestia-codesign"

mkdir -p "$SUPPORT"
chmod 700 "$SUPPORT" >/dev/null 2>&1 || true

write_pass() {
  umask 077
  printf '%s' "$1" > "$PASS_FILE"
  chmod 600 "$PASS_FILE"
}

new_pass() {
  openssl rand -base64 32 | tr -d '\n'
}

if [ ! -f "$PASS_FILE" ]; then
  if [ -f "$KEYCHAIN" ]; then
    if security unlock-keychain -p "$OLD_PASS" "$KEYCHAIN" >/dev/null 2>&1; then
      FRESH="$(new_pass)"
      security set-keychain-password -o "$OLD_PASS" -p "$FRESH" "$KEYCHAIN"
      write_pass "$FRESH"
    else
      echo "could not unlock the Hestia codesign keychain" >&2
      exit 1
    fi
  else
    write_pass "$(new_pass)"
  fi
fi

KC_PASS="$(cat "$PASS_FILE")"

if [ ! -f "$KEYCHAIN" ]; then
  security create-keychain -p "$KC_PASS" "$KEYCHAIN"
fi
security set-keychain-settings -lut 21600 "$KEYCHAIN" >/dev/null 2>&1 || true
security unlock-keychain -p "$KC_PASS" "$KEYCHAIN"

# Keep the login keychain; only prepend ours if it is missing.
CURRENT=$(security list-keychains -d user | tr -d '"' | awk '{print $1}')
case "$CURRENT" in
  *"$KEYCHAIN"*) ;;
  *)
    # shellcheck disable=SC2086
    security list-keychains -d user -s "$KEYCHAIN" $CURRENT
    ;;
esac

has_identity() {
  security find-identity -v -p codesigning "$KEYCHAIN" 2>/dev/null | grep -q "$IDENTITY"
}

if ! has_identity; then
  if [ ! -f "$P12" ] || [ ! -f "$CRT" ]; then
    openssl req -new -x509 -days 3650 -nodes \
      -newkey rsa:2048 \
      -subj "/CN=${IDENTITY}/O=Hestia/" \
      -addext "basicConstraints=critical,CA:FALSE" \
      -addext "keyUsage=critical,digitalSignature" \
      -addext "extendedKeyUsage=critical,codeSigning" \
      -keyout "$KEY" \
      -out "$CRT"
    chmod 600 "$KEY"
    openssl pkcs12 -export -inkey "$KEY" -in "$CRT" \
      -out "$P12" -passout pass:"$KC_PASS" -name "$IDENTITY" \
      -legacy 2>/dev/null \
    || openssl pkcs12 -export -inkey "$KEY" -in "$CRT" \
      -out "$P12" -passout pass:"$KC_PASS" -name "$IDENTITY" \
      -keypbe PBE-SHA1-3DES -certpbe PBE-SHA1-3DES -macalg sha1
    chmod 600 "$P12" "$KEY"
  fi
  security import "$P12" -k "$KEYCHAIN" -P "$KC_PASS" -T /usr/bin/codesign -T /usr/bin/security >/dev/null
  security add-trusted-cert -d -r trustRoot -k "$KEYCHAIN" "$CRT" >/dev/null 2>&1 || true
  security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$KC_PASS" "$KEYCHAIN" >/dev/null
fi

if ! has_identity; then
  echo "could not create a Hestia Developer signing identity" >&2
  exit 1
fi

printf '%s\n' "$IDENTITY"
