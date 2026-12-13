# Samsung Notes is absent from the donor image. Do not enable the legacy
# module's unpinned downloads of unrelated apps for this device.
if [[ ! "$TARGET_CODENAME" =~ ^(d2s|d1xks)$ ]]; then
    ABORT "Impulse bundled apps are only validated for d2s and d1xks" || return 1
fi

NOTES_VERSION="4.4.45.37"
NOTES_SHA256="daed1eff8c8ee9dfb8afe2771e39e893a8808f3230d6d522a8aa647db09b8667"
NOTES_CACHE="$OUT_DIR/downloads/SamsungNotes-$NOTES_VERSION.apk"
# Certificate of Samsung's platform apps (CN=Samsung Cert), as on the stock Notes40.apk.
NOTES_SAMSUNG_CERT_SHA256="34df0e7a9f1cf1892e45c056b4973cd81ccf148a4050d11aea4ac5a65f900a42"
mkdir -p "$(dirname "$NOTES_CACHE")"
if [[ ! -f "$NOTES_CACHE" ]]; then
    NOTES_URL="$(GET_GALAXY_STORE_DOWNLOAD_URL "com.samsung.android.app.notes")" || return 1
    [[ "$NOTES_URL" == https://* ]] || { ABORT "Notes requires an HTTPS download"; return 1; }
    DOWNLOAD_FILE "$NOTES_URL" "$NOTES_CACHE.part" || return 1
    if ! printf '%s  %s\n' "$NOTES_SHA256" "$NOTES_CACHE.part" | sha256sum --check --strict -; then
        # NOTES_ACCEPT_SAMSUNG_SIGNED=true: accept the version the store serves now, but only
        # when it carries Samsung's platform-app signer (the same certificate as the stock
        # Note10 Notes40.apk). The build is then no longer byte-reproducible for Notes.
        if [[ "${NOTES_ACCEPT_SAMSUNG_SIGNED:-false}" == "true" ]] && \
                "${APKSIGNER:-apksigner}" verify --print-certs "$NOTES_CACHE.part" 2>/dev/null | \
                grep -qx "Signer #1 certificate SHA-256 digest: $NOTES_SAMSUNG_CERT_SHA256"; then
            LOG "\033[0;33m! Using the Samsung-signed Notes the store serves now (not $NOTES_VERSION)\033[0m"
            NOTES_SHA256="$(sha256sum "$NOTES_CACHE.part" | cut -d ' ' -f 1)"
            printf '%s' "$NOTES_SHA256" > "$NOTES_CACHE.accepted-sha256"
        else
            ABORT "Samsung Store no longer serves the pinned Notes version; supply the verified $NOTES_CACHE" || return 1
        fi
    fi
    mv "$NOTES_CACHE.part" "$NOTES_CACHE"
fi
[[ -f "$NOTES_CACHE.accepted-sha256" ]] && NOTES_SHA256="$(cat "$NOTES_CACHE.accepted-sha256")"
printf '%s  %s\n' "$NOTES_SHA256" "$NOTES_CACHE" | sha256sum --check --strict - || return 1
"${APKSIGNER:-apksigner}" verify "$NOTES_CACHE" || return 1

# Keep Samsung's signature and install as a regular system app, like the
# stock d2s Notes40 package. Store updates remain possible; no data is reset.
NOTES_INPUT="$OUT_DIR/notes-input"
mkdir -p "$NOTES_INPUT/system/app/Notes40"
cp "$NOTES_CACHE" "$NOTES_INPUT/system/app/Notes40/Notes40.apk"
ADD_TO_WORK_DIR "$NOTES_INPUT" "system" "system/app/Notes40/Notes40.apk" \
    0 0 644 "u:object_r:system_file:s0" || return 1
# PackageManager does not unpack JNI payloads into a read-only system app's
# directory. Supply the primary ABI next to the unchanged signed APK.
mkdir -p "$NOTES_INPUT/system/app/Notes40/lib/arm64"
unzip -o -q -j "$NOTES_CACHE" 'lib/arm64-v8a/*.so' \
    -d "$NOTES_INPUT/system/app/Notes40/lib/arm64" || return 1
for NOTES_LIB in "$NOTES_INPUT/system/app/Notes40/lib/arm64/"*.so; do
    [[ -s "$NOTES_LIB" ]] || { ABORT "Missing Notes arm64 native payload"; return 1; }
    ADD_TO_WORK_DIR "$NOTES_INPUT" "system" \
        "system/app/Notes40/lib/arm64/$(basename "$NOTES_LIB")" \
        0 0 644 "u:object_r:system_file:s0" || return 1
done
# The donor lists Notes in system_to_data_app_list.xml: packages there are expected to arrive
# as data apps (the Galaxy Store installs them during setup), and PackageManager ignores a
# /system copy of them, so the bundled Notes40 never registered. Drop that one entry so it is a
# regular, store-updatable system app (Calendar, Clock etc. keep the stock behaviour).
S2D_LIST="$WORK_DIR/system/system/etc/system_to_data_app_list.xml"
if [[ -f "$S2D_LIST" ]] && grep -q '"com.samsung.android.app.notes"' "$S2D_LIST"; then
    LOG "- Removing Samsung Notes from system_to_data_app_list.xml"
    sed -i '/"com\.samsung\.android\.app\.notes"/d' "$S2D_LIST"
fi
unset S2D_LIST
unset NOTES_SAMSUNG_CERT_SHA256 NOTES_VERSION NOTES_SHA256 NOTES_CACHE NOTES_URL NOTES_INPUT NOTES_LIB
