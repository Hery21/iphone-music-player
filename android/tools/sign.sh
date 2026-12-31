#!/usr/bin/env bash
# sign.sh <built.apk> <signed.apk>: signs with Deck's own key, which is never in this repository. DECK_KEY_DIR is the folder with
# deck-signing.keystore and deck-signing.properties. The versions up to 0.3.0 had a temporary key. The lineage says that Deck's key follows
# it, so that Android takes the new version as an update. It holds nothing secret, and is in every signed app.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
: "${DECK_KEY_DIR:?Set it to the folder with deck-signing.keystore and deck-signing.properties}"
DECK_KEY_STORE_PASSWORD=$(sed -n 's/^DECK_KEY_STORE_PASSWORD=//p' "$DECK_KEY_DIR/deck-signing.properties")
export DECK_KEY_STORE_PASSWORD
tools=$(ls -d "${ANDROID_HOME:?}"/build-tools/* | sort -V | tail -1)
# Android 12 and newer know the third kind of signature, the only one that can tell of a changed key.
"$tools/apksigner" sign --ks "$DECK_KEY_DIR/deck-signing.keystore" --ks-key-alias deck --ks-pass env:DECK_KEY_STORE_PASSWORD \
    --lineage "${DECK_LINEAGE:-$here/deck-signing.lineage}" --rotation-min-sdk-version 31 --min-sdk-version 31 \
    --v1-signing-enabled false --v2-signing-enabled false --v3-signing-enabled true --v4-signing-enabled false --out "$2" "$1"
"$tools/apksigner" verify --min-sdk-version 31 --print-certs "$2" | grep 'SHA-256'
