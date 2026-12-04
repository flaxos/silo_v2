#!/usr/bin/env bash
# SILO v2 — Automated Sprint Gate: Regression Tests + End-to-End UAT + Multi-Platform Release Verification
# Single authoritative verification & publishing path (requires a clean Git commit for --publish).
# Usage:
#   ./tools/release_sprint.sh v0.17.0-v3-8 --verify-only   # Full headless gates + art/blueprint/export checks (no APK)
#   ./tools/release_sprint.sh v0.17.0-v3-8                 # Full gates + local signed Android APK preview
#   ./tools/release_sprint.sh v0.17.0-v3-8 --desktop       # Full gates + Android APK + Linux/Windows desktop exports
#   ./tools/release_sprint.sh v0.17.0-v3-8 --publish       # Clean-commit check + tag + GitHub Release publish
set -euo pipefail

TAG="${1:-v0.17.0-v3-8}"
MODE="${2:-}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="${ROOT_DIR}/builds"
APK_PATH="${BUILD_DIR}/silo_v2_${TAG}.apk"
LINUX_PATH="${BUILD_DIR}/silo_v2_${TAG}_linux_x86_64.x86_64"
WIN_PATH="${BUILD_DIR}/silo_v2_${TAG}_windows_x86_64.exe"
REPORT_PATH="${BUILD_DIR}/uat_report_${TAG}.txt"
APKSIGNER="${ANDROID_HOME:-$HOME/Android/Sdk}/build-tools/34.0.0/apksigner"
AAPT2="${ANDROID_HOME:-$HOME/Android/Sdk}/build-tools/34.0.0/aapt2"

mkdir -p "${BUILD_DIR}"
cd "${ROOT_DIR}"

GIT_SHA="$(git rev-parse --short HEAD)"
GIT_FULL_SHA="$(git rev-parse HEAD)"
GIT_BRANCH="$(git rev-parse --abbrev-ref HEAD)"
GIT_DIRTY_LINES="$(git status --porcelain | grep -v '^?? \.agents/' || true)"
if [[ -z "${GIT_DIRTY_LINES}" ]]; then
    TREE_STATE="CLEAN"
else
    TREE_STATE="DIRTY (local preview only — uncommitted/untracked files present)"
fi

if [[ "${MODE}" == "--publish" ]]; then
    if [[ -n "${GIT_DIRTY_LINES}" ]]; then
        echo "ERROR: Refusing to --publish ${TAG} from a dirty working tree!" >&2
        echo "Commit or stash all changes first so the tested artifacts match the tagged commit 1:1." >&2
        echo "${GIT_DIRTY_LINES}" >&2
        exit 1
    fi
    if git rev-parse "${TAG}" >/dev/null 2>&1; then
        TAG_SHA="$(git rev-parse "${TAG}^{commit}")"
        if [[ "${TAG_SHA}" != "${GIT_FULL_SHA}" ]]; then
            echo "ERROR: Tag ${TAG} already points to ${TAG_SHA}, not HEAD (${GIT_FULL_SHA})." >&2
            exit 1
        fi
    fi
fi

echo "============================================================"
echo "SILO v2 Automated Sprint Release Pipeline :: ${TAG}"
echo "Commit: ${GIT_SHA} (${GIT_BRANCH}) | Tree: ${TREE_STATE} | Mode: ${MODE:-apk}"
echo "============================================================"

echo "[1/6] Godot headless asset import check..."
godot --headless --import --quit

echo "[2/6] Art pipeline validation & equipment catalog anchor sync..."
python3 tools/art_pipeline/compile_assets.py --validate-only
python3 tools/art_pipeline/compile_assets.py --sync-catalog-anchors

echo "[3/6] Validating all shipped blueprints via headless Blueprint CLI..."
for bp in data/blueprints/*.json; do
    echo "  -> Validating ${bp}..."
    godot --headless -s tools/blueprint_cli.gd -- validate --blueprint "res://${bp}"
done

echo "[4/6] Running full headless unit, simulation & perf test suite..."
godot --headless -s tools/test_runner.gd

echo "[5/6] Running automated live-scene End-to-End UAT harness..."
godot --headless -s tools/uat_runner.gd -- --report "${REPORT_PATH}"

if [[ "${MODE}" == "--verify-only" ]]; then
    echo "[6/6] Auditing export_presets.cfg (Android, Linux, Windows Desktop) — APK export skipped (--verify-only)..."
    for preset in 'name="Android"' 'name="Linux"' 'name="Windows Desktop"'; do
        grep -Fq "${preset}" export_presets.cfg || { echo "ERROR: Missing preset ${preset} in export_presets.cfg" >&2; exit 1; }
    done
    grep -Fq 'data/blueprints/*.json,data/scenarios/*.json' export_presets.cfg || { echo "ERROR: Missing blueprint/scenario include_filter in export_presets.cfg" >&2; exit 1; }
    echo "============================================================"
    echo "SUCCESS (--verify-only)! All automated gates + export presets verified."
    echo "  Verified Report: ${REPORT_PATH}"
    echo "============================================================"
    exit 0
fi

echo "[6/6] Exporting signed Android APK (${APK_PATH})..."
rm -f "${APK_PATH}"
godot --headless --export-debug "Android" "${APK_PATH}"

if [[ ! -s "${APK_PATH}" ]]; then
    echo "ERROR: APK export failed or produced empty file: ${APK_PATH}" >&2
    exit 1
fi

if [[ "${MODE}" == "--desktop" ]]; then
    echo "  -> Exporting Linux x86_64 (${LINUX_PATH})..."
    rm -f "${LINUX_PATH}"
    godot --headless --export-release "Linux" "${LINUX_PATH}"
    echo "  -> Exporting Windows Desktop x86_64 (${WIN_PATH})..."
    rm -f "${WIN_PATH}"
    godot --headless --export-release "Windows Desktop" "${WIN_PATH}"
fi

APK_SIZE="$(du -h "${APK_PATH}" | awk '{print $1}')"
APK_SHA256="$(sha256sum "${APK_PATH}" | awk '{print $1}')"
{
    echo ""
    echo "BUILD PROVENANCE & ANDROID APK VERIFICATION (${TAG})"
    echo "------------------------------------------------------------"
    echo "Git Commit: ${GIT_FULL_SHA} (${GIT_BRANCH})"
    echo "Git Tree:   ${TREE_STATE}"
    echo "APK File:   $(basename "${APK_PATH}") (${APK_SIZE})"
    echo "APK SHA256: ${APK_SHA256}"
} >> "${REPORT_PATH}"

if [[ -x "${APKSIGNER}" ]]; then
    "${APKSIGNER}" verify --print-certs "${APK_PATH}" | head -n 6 | tee -a "${REPORT_PATH}"
fi
if [[ -x "${AAPT2}" ]]; then
    "${AAPT2}" dump badging "${APK_PATH}" | grep -E "^(package:|sdkVersion:|targetSdkVersion:|application-label:|native-code:)" | tee -a "${REPORT_PATH}"
fi
{
    echo "------------------------------------------------------------"
    echo "SIGN-OFF STATUS: Automated tests & live-scene UAT PASSED."
    echo "                 Human desktop/Android device playtest sign-off tracked separately."
} >> "${REPORT_PATH}"

echo "============================================================"
echo "SUCCESS! Verified APK:    ${APK_PATH} (${APK_SIZE})"
echo "         Verified Report: ${REPORT_PATH}"
echo "============================================================"

if [[ "${MODE}" == "--publish" ]]; then
    echo "[PUBLISH] Tagging clean commit ${GIT_SHA} and publishing GitHub Release ${TAG}..."
    if ! git rev-parse "${TAG}" >/dev/null 2>&1; then
        git tag -a "${TAG}" -m "SILO v2 Release ${TAG} (${GIT_SHA})"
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
