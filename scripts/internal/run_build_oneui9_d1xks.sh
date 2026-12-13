#!/usr/bin/env bash
# One UI 9 test build for the Galaxy Note10 5G Korea (SM-N971N, d1xks) in the builder container.
# Same donor pins as run_build_oneui9_survey.sh (d2s). Unofficial: signed with the AOSP test keys.
#
#   LOCAL_KERNEL_ZIP=<path inside this checkout to the d1xks ExtremeKRNL-layout zip>
#   IMPULSE_DEBUG_ADB_KEY=<optional adbkey.pub inside this checkout, enables boot-loop logcat>
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

: "${LOCAL_KERNEL_ZIP:?set LOCAL_KERNEL_ZIP to the d1xks kernel zip}"
export LOCAL_KERNEL_ZIP
export IMPULSE_TARGET=d1xks ALLOW_TEST_KEYS=true
export APKTOOL_PARALLEL_JOBS=1 APKTOOL_THREAD_COUNT=2
export PATCH_DRIFT_POLICY=skip
export FIRMWARE_PIN_SM_S721B_EUX="S721BXXSFEZJ1/S721BOXMFEZJ1/S721BXXSFEZJ1/S721BXXSFEZJ1"
export IMPULSE_DONOR_BUILD="S721BXXSFEZJ1/S721BOXMFEZJ1/S721BXXSFEZJ1"
export IMPULSE_DONOR_API=37 IMPULSE_DONOR_RELEASE=17
export FIRMWARE_PIN_SM_S711B_EUX="S711BXXSGGZF2/S711BOXMGGZF2/S711BXXSGGZF2/S711BXXSGGZF2"

echo "building $(git rev-parse --short HEAD) for d1xks"; date
exec ./scripts/build_in_container.sh --force
