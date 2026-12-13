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

# d1xks (Korean Note10 5G): the stock Korean firmware ships Samsung's essential apps as
# preloads that are installed as data apps on every first boot and factory reset, so they are
# always there, stay updatable from the Galaxy Store and can be removed. Do the same through
# /system/preload, which PrePackageInstaller installs on first boot (the KernelSU manager uses
# it too). A /system/app copy of Notes is ignored here, because the donor lists Notes in
# system_to_data_app_list.xml.
if [[ "$TARGET_CODENAME" == "d1xks" ]]; then
    # Samsung Internet (330 MB) does not fit the 9000 MiB system partition; the Galaxy Store
    # installs it during setup like the stock firmware's other store-managed apps.
    # Package : preload folder. Each is fetched from the Galaxy Store and must be signed by
    # Samsung (certificate DN with O=Samsung Corporation).
    PRELOAD_APPS="
com.sec.android.app.clockpackage:ClockPackage
com.samsung.android.calendar:SamsungCalendar
com.sec.android.app.popupcalculator:SecCalculator
com.sec.android.app.voicenote:VoiceNote
com.samsung.android.app.reminder:SamsungReminder
"
    ADD_PRELOAD_APK()
    {
        local PKG="$1" NAME="$2" APK="$3"
        local DST="$WORK_DIR/system/system/preload/$NAME/$PKG-impulse==/base.apk"
        mkdir -p "$(dirname "$DST")"
        cp -f "$APK" "$DST" || return 1
        LOG "- Preloading $PKG ($("${APKSIGNER:-apksigner}" verify --print-certs "$APK" 2>/dev/null | \
            sed -n 's/^Signer #1 certificate SHA-256 digest: \(.\{12\}\).*/\1/p'))"
    }

    ADD_PRELOAD_APK "com.samsung.android.app.notes" "Notes40_Removable" "$NOTES_CACHE" || return 1
    while IFS=":" read -r PKG NAME; do
        [ -n "$PKG" ] || continue
        CACHE="$OUT_DIR/downloads/store-$PKG.apk"
        if [[ ! -f "$CACHE" ]]; then
            URL="$(GET_GALAXY_STORE_DOWNLOAD_URL "$PKG")" || return 1
            [[ "$URL" == https://* ]] || { ABORT "$PKG requires an HTTPS download"; return 1; }
            DOWNLOAD_FILE "$URL" "$CACHE.part" || return 1
            "${APKSIGNER:-apksigner}" verify --print-certs "$CACHE.part" 2>/dev/null | \
                grep -q "^Signer #1 certificate DN: .*O=Samsung Corporation" || \
                { ABORT "$PKG from the Galaxy Store is not signed by Samsung"; return 1; }
            mv "$CACHE.part" "$CACHE"
        fi
        "${APKSIGNER:-apksigner}" verify "$CACHE" >/dev/null || return 1
        ADD_PRELOAD_APK "$PKG" "$NAME" "$CACHE" || return 1
    done <<< "$PRELOAD_APPS"

    # Metadata and the preload count list, rebuilt over every preload (KernelSU included).
    sed -i "/system\/preload/d" "$WORK_DIR/configs/fs_config-system" \
        && sed -i "/system\/preload/d" "$WORK_DIR/configs/file_context-system"
    while read -r i; do
        FILE="$(echo -n "$i" | sed "s.$WORK_DIR/system/..")"
        [ -d "$i" ] && echo "$FILE 0 0 755 capabilities=0x0" >> "$WORK_DIR/configs/fs_config-system"
        [ -f "$i" ] && echo "$FILE 0 0 644 capabilities=0x0" >> "$WORK_DIR/configs/fs_config-system"
        FILE="$(echo -n "$FILE" | sed 's/[.+]/\\&/g')"
        echo "/$FILE u:object_r:system_file:s0" >> "$WORK_DIR/configs/file_context-system"
    done <<< "$(find "$WORK_DIR/system/system/preload")"
    rm -f "$WORK_DIR/system/system/etc/vpl_apks_count_list.txt"
    while read -r i; do
        echo "$i" | sed "s.$WORK_DIR/system.." >> "$WORK_DIR/system/system/etc/vpl_apks_count_list.txt"
    done <<< "$(find "$WORK_DIR/system/system/preload" -name "*.apk" | sort)"

    unset -f ADD_PRELOAD_APK
    unset PRELOAD_APPS PKG NAME CACHE URL FILE i
    unset NOTES_SAMSUNG_CERT_SHA256 NOTES_VERSION NOTES_SHA256 NOTES_CACHE NOTES_URL
    return 0
fi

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
