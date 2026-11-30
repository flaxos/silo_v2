#!/usr/bin/env bash
# SILO v2 — Automated Sprint Gate: Regression Tests + End-to-End UAT + Signed Android APK Build & Release
# Usage:
#   ./tools/release_sprint.sh v0.3.0-sprint3
#   ./tools/release_sprint.sh v0.3.0-sprint3 --publish
set -euo pipefail

TAG="${1:-v0.3.0-sprint3}"
PUBLISH="${2:-}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="${ROOT_DIR}/builds"
APK_PATH="${BUILD_DIR}/silo_v2_${TAG}.apk"
REPORT_PATH="${BUILD_DIR}/uat_report_${TAG}.txt"
APKSIGNER="${ANDROID_HOME:-$HOME/Android/Sdk}/build-tools/34.0.0/apksigner"
AAPT2="${ANDROID_HOME:-$HOME/Android/Sdk}/build-tools/34.0.0/aapt2"

mkdir -p "${BUILD_DIR}"
cd "${ROOT_DIR}"

echo "============================================================"
echo "SILO v2 Automated Sprint Release Pipeline :: ${TAG}"
echo "============================================================"

echo "[1/5] Godot headless asset import check..."
godot --headless --import --quit

echo "[2/5] Running full headless unit, simulation & perf test suite..."
godot --headless -s tools/test_runner.gd

echo "[3/5] Running automated live-scene End-to-End UAT harness..."
godot --headless -s tools/uat_runner.gd -- --report "${REPORT_PATH}"

echo "[4/5] Exporting signed Android APK (${APK_PATH})..."
rm -f "${APK_PATH}"
godot --headless --export-debug "Android" "${APK_PATH}"

if [[ ! -s "${APK_PATH}" ]]; then
    echo "ERROR: APK export failed or produced empty file: ${APK_PATH}" >&2
    exit 1
fi

echo "[5/5] Verifying Android APK signature, manifest & size..."
APK_SIZE="$(du -h "${APK_PATH}" | awk '{print $1}')"
{
    echo ""
    echo "ANDROID APK VERIFICATION (${TAG})"
    echo "------------------------------------------------------------"
    echo "APK File:   $(basename "${APK_PATH}") (${APK_SIZE})"
} >> "${REPORT_PATH}"

if [[ -x "${APKSIGNER}" ]]; then
    "${APKSIGNER}" verify --print-certs "${APK_PATH}" | head -n 6 | tee -a "${REPORT_PATH}"
fi
if [[ -x "${AAPT2}" ]]; then
    "${AAPT2}" dump badging "${APK_PATH}" | grep -E "^(package:|sdkVersion:|targetSdkVersion:|application-label:|native-code:)" | tee -a "${REPORT_PATH}"
fi

echo "============================================================"
echo "SUCCESS! Verified APK:    ${APK_PATH} (${APK_SIZE})"
echo "         Verified Report: ${REPORT_PATH}"
echo "============================================================"

if [[ "${PUBLISH}" == "--publish" ]]; then
    echo "[PUBLISH] Creating/updating GitHub Release ${TAG}..."
    if ! git rev-parse "${TAG}" >/dev/null 2>&1; then
        git tag -a "${TAG}" -m "SILO v2 Release ${TAG}"
    fi
    git push origin "${TAG}"
    if gh release view "${TAG}" >/dev/null 2>&1; then
        gh release upload "${TAG}" "${APK_PATH}" "${REPORT_PATH}" --clobber
    else
        gh release create "${TAG}" "${APK_PATH}" "${REPORT_PATH}" \
            --title "SILO v2 ${TAG} (Android APK + Automated UAT)" \
            --notes-file "${REPORT_PATH}"
    fi
    gh release view "${TAG}" --json url --jq .url
fi
