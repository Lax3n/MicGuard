#!/usr/bin/env bash
# build_app.sh — assemble MicGuard.app à partir de la sortie Swift Package Manager
# Usage : ./build_app.sh            (release par défaut)
#         ./build_app.sh debug      (pour itérer plus vite)

set -euo pipefail

CONFIG="${1:-release}"
ROOT="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="MicGuard"
BUNDLE_ID="io.velys.micguard"
APP_DIR="${ROOT}/build/${APP_NAME}.app"
CONTENTS="${APP_DIR}/Contents"
MACOS="${CONTENTS}/MacOS"
RES="${CONTENTS}/Resources"

echo "▶︎ swift build -c ${CONFIG}"
swift build -c "${CONFIG}"

BIN_PATH="$(swift build -c "${CONFIG}" --show-bin-path)/${APP_NAME}"
if [[ ! -x "${BIN_PATH}" ]]; then
  echo "✖ binaire introuvable : ${BIN_PATH}" >&2
  exit 1
fi

echo "▶︎ assemblage du bundle ${APP_DIR}"
rm -rf "${APP_DIR}"
mkdir -p "${MACOS}" "${RES}"

cp "${BIN_PATH}" "${MACOS}/${APP_NAME}"
cp "${ROOT}/Resources/Info.plist" "${CONTENTS}/Info.plist"

# Remplace $(EXECUTABLE_NAME) par le vrai nom d'exécutable
/usr/libexec/PlistBuddy -c "Set :CFBundleExecutable ${APP_NAME}" "${CONTENTS}/Info.plist"

# Copie le sub-bundle SPM qui contient les ressources (ex : les .lproj).
# Indispensable pour que Bundle.module / String(localized:) trouve les strings.
BIN_DIR="$(dirname "${BIN_PATH}")"
SPM_BUNDLE="${BIN_DIR}/${APP_NAME}_${APP_NAME}.bundle"
if [[ -d "${SPM_BUNDLE}" ]]; then
  cp -R "${SPM_BUNDLE}" "${RES}/"
else
  echo "⚠ sub-bundle SPM introuvable à ${SPM_BUNDLE} — les localisations ne seront pas chargées" >&2
fi

echo "▶︎ signature ad-hoc avec entitlements"
codesign --force --deep --sign - \
  --entitlements "${ROOT}/Resources/MicGuard.entitlements" \
  --options runtime \
  "${APP_DIR}"

echo "▶︎ vérification"
codesign --verify --verbose=2 "${APP_DIR}" || true

echo ""
echo "✔ bundle prêt : ${APP_DIR}"
echo ""
echo "Pour l'installer :"
echo "  cp -R \"${APP_DIR}\" /Applications/"
echo ""
echo "Pour le lancer directement :"
echo "  open \"${APP_DIR}\""
