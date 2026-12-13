#!/bin/bash
# Runs inside the builder container. One firmware at a time: download -> extract -> delete the
# Odin package, so only one raw firmware is on disk at once. Then the normal ROM build.
set -o pipefail
cd /workspace/ImpulseROM
source buildenv.sh d1xks >/dev/null || exit 1
source out/config.sh
FWS=("$SOURCE_FIRMWARE")
IFS=':' read -r -a X <<< "${SOURCE_EXTRA_FIRMWARES:-}"; FWS+=("${X[@]}")
[ -n "${MULTILIB_FIRMWARE:-}" ] && FWS+=("$MULTILIB_FIRMWARE")
FWS+=("$TARGET_FIRMWARE")
IFS=':' read -r -a X <<< "${TARGET_EXTRA_FIRMWARES:-}"; FWS+=("${X[@]}")
declare -A SEEN
for fw in "${FWS[@]}"; do
  [ -z "$fw" ] && continue; [ -n "${SEEN[$fw]:-}" ] && continue; SEEN[$fw]=1
  mc="$(echo "$fw" | cut -d/ -f1)_$(echo "$fw" | cut -d/ -f2)"
  echo "=== $fw ($mc)"
  if [ -f "$FW_DIR/$mc/.extracted" ]; then echo "already extracted"; rm -rf "$ODIN_DIR/$mc"; continue; fi
  ./scripts/download_fw.sh --ignore-source --ignore-target "$fw" || { echo "download failed: $fw"; exit 1; }
  ./scripts/extract_fw.sh --ignore-source --ignore-target "$fw" || { echo "extract failed: $fw"; exit 1; }
  [ -f "$FW_DIR/$mc/.extracted" ] && rm -rf "$ODIN_DIR/$mc" && echo "removed Odin package for $mc"
  df -h /workspace | tail -1
done
# arm64 hosts (e.g. Docker on Apple silicon): the Conscrypt jar bundled with signapk only has
# x86_64 natives, so make it optional and fall back to the default JCE + Bouncy Castle providers.
SIGNAPK_SRC=external/signapk/signapk/src/main/java/com/android/signapk/SignApk.java
if [ "$(uname -m)" = aarch64 ] && ! grep -q "Conscrypt unavailable" "$SIGNAPK_SRC"; then
  sed -i 's#^\( *\)Security.insertProviderAt(new OpenSSLProvider(), 1);#\1try { Security.insertProviderAt(new OpenSSLProvider(), 1); } catch (Throwable t) { System.err.println("signapk: Conscrypt unavailable on this platform, using the default JCE providers"); }#' "$SIGNAPK_SRC"
  grep -q "Conscrypt unavailable" "$SIGNAPK_SRC" || { echo "signapk patch failed"; exit 1; }
  rm -f out/tools/bin/signapk.jar
fi
./external/make.sh >/dev/null 2>&1 || ./external/make.sh || exit 1
./scripts/make_rom.sh --force
echo "make_rom exit: $?"
ls -l out/*.zip 2>/dev/null
