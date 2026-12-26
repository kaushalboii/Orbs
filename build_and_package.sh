#!/usr/bin/env bash
set -euo pipefail

APP_NAME="Orbs"
VERSION="${VERSION:-1.0.16}"
PROJECT="Orbs.xcodeproj"
SCHEME="Orbs"
CONFIGURATION="${CONFIGURATION:-Release}"
ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="${ROOT_DIR}/build"
DIST_DIR="${ROOT_DIR}/dist"
DERIVED_DATA="${BUILD_DIR}/DerivedData"
APP_BUNDLE="${DIST_DIR}/${APP_NAME}.app"
DMG_NAME="${APP_NAME}-${VERSION}.dmg"
DMG_PATH="${DIST_DIR}/${DMG_NAME}"
CREATE_DMG="${CREATE_DMG:-1}"

echo "==> Building ${APP_NAME} v${VERSION} (${CONFIGURATION}, Ad-Hoc Signed)"
rm -rf "${BUILD_DIR}" "${DIST_DIR}"
mkdir -p "${BUILD_DIR}" "${DIST_DIR}"

# Build standalone Release bundle with zero developer-account requirements.
xcodebuild \
  -project "${ROOT_DIR}/${PROJECT}" \
  -scheme "${SCHEME}" \
  -configuration "${CONFIGURATION}" \
  -derivedDataPath "${DERIVED_DATA}" \
  CODE_SIGN_IDENTITY="-" \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGNING_ALLOWED=NO \
  DEVELOPMENT_TEAM="" \
  ENABLE_HARDENED_RUNTIME=NO \
  ENABLE_APP_SANDBOX=NO \
  ARCHS="arm64 x86_64" \
  ONLY_ACTIVE_ARCH=NO \
  clean build

BUILT_APP="${DERIVED_DATA}/Build/Products/${CONFIGURATION}/${APP_NAME}.app"
if [[ ! -d "${BUILT_APP}" ]]; then
  echo "ERROR: Expected app bundle not found at ${BUILT_APP}" >&2
  exit 1
fi

cp -R "${BUILT_APP}" "${APP_BUNDLE}"

if [[ -f "${ROOT_DIR}/Orbs/Resources/PrivacyInfo.xcprivacy" ]]; then
  cp "${ROOT_DIR}/Orbs/Resources/PrivacyInfo.xcprivacy" "${APP_BUNDLE}/Contents/Resources/PrivacyInfo.xcprivacy"
fi

echo "==> Verifying universal binary architectures"
lipo -info "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"

echo "==> Applying clean ad-hoc signature"
codesign --force --deep --sign - "${APP_BUNDLE}"

echo "==> Verifying bundle signature integrity"
codesign --verify --deep --strict --verbose=2 "${APP_BUNDLE}"

if [[ "${CREATE_DMG}" == "1" ]]; then
  echo "==> Packaging minimalist installer DMG: ${DMG_NAME}"
  DMG_STAGE="${BUILD_DIR}/dmg-stage"
  rm -rf "${DMG_STAGE}"
  mkdir -p "${DMG_STAGE}"
  cp -R "${APP_BUNDLE}" "${DMG_STAGE}/${APP_NAME}.app"
  ln -s /Applications "${DMG_STAGE}/Applications"

  hdiutil create \
    -volname "${APP_NAME}" \
    -srcfolder "${DMG_STAGE}" \
    -ov \
    -format UDZO \
    -imagekey zlib-level=9 \
    "${DMG_PATH}"

  shasum -a 256 "${DMG_PATH}" > "${DMG_PATH}.sha256"
  echo "==> Created: ${DMG_PATH}"
  echo "==> SHA-256: $(cat "${DMG_PATH}.sha256")"
fi

echo "==> Done! Standalone app ready at ${APP_BUNDLE}"
