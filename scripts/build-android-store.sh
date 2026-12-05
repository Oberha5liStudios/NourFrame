#!/bin/sh
set -eu
: "${NOURFRAME_UPLOAD_STORE:?}" "${NOURFRAME_STORE_PASSWORD:?}" "${NOURFRAME_KEY_ALIAS:?}" "${NOURFRAME_KEY_PASSWORD:?}" "${KEYCLOAK_ISSUER:?}" "${API_BASE_URL:?}"
case "$API_BASE_URL" in https://*) ;; *) exit 2;; esac
case "$KEYCLOAK_ISSUER" in https://*) ;; *) exit 2;; esac
cd "$(dirname "$0")/../apps/mobile"
flutter build appbundle --release --dart-define=AUTH_DEV_BYPASS=false --dart-define="KEYCLOAK_ISSUER=$KEYCLOAK_ISSUER" --dart-define="API_BASE_URL=$API_BASE_URL"
