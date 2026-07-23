#!/bin/sh
set -e

if [ "${CONFIGURATION}" != "Release" ] && [ "${CONFIGURATION}" != "Profile" ]; then
  exit 0
fi

FRAMEWORKS_DIR="${TARGET_BUILD_DIR}/${FRAMEWORKS_FOLDER_PATH}"
DSYM_DIR="${DWARF_DSYM_FOLDER_PATH}"

if [ ! -d "${FRAMEWORKS_DIR}" ]; then
  exit 0
fi

mkdir -p "${DSYM_DIR}"

for FRAMEWORK_DIR in "${FRAMEWORKS_DIR}"/*.framework; do
  [ -d "${FRAMEWORK_DIR}" ] || continue

  FRAMEWORK_NAME="$(basename "${FRAMEWORK_DIR}" .framework)"
  FRAMEWORK_BINARY="${FRAMEWORK_DIR}/${FRAMEWORK_NAME}"
  DSYM_OUTPUT="${DSYM_DIR}/${FRAMEWORK_NAME}.framework.dSYM"

  [ -f "${FRAMEWORK_BINARY}" ] || continue
  [ ! -d "${DSYM_OUTPUT}" ] || continue

  echo "Generating dSYM for ${FRAMEWORK_NAME}.framework"
  xcrun dsymutil "${FRAMEWORK_BINARY}" -o "${DSYM_OUTPUT}" || true
done
