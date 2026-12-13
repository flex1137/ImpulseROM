# The source optics (S24 FE EUX, OXM multi-CSC) has no Korean carriers, so a Note10 5G whose
# EFS sales code is KOO/SKC/KTC/LUC falls back to the EUX default: no Korea in the setup
# wizard country list and European carrier defaults. Copy the Korean carrier folders from the
# stock SM-N971N optics, at the same relative path, so the device's own sales code resolves.
# Runs before unica/mods/csc, which then applies the shared CSC feature tweaks to them too.
TARGET_OPTICS="$FW_DIR/$(cut -d "/" -f 1 <<< "$TARGET_FIRMWARE")_$(cut -d "/" -f 2 <<< "$TARGET_FIRMWARE")/optics"
[ -d "$TARGET_OPTICS/configs/carriers" ] || ABORT "Stock optics not found: ${TARGET_OPTICS//$SRC_DIR\//}"

FS_CONFIG="$WORK_DIR/configs/fs_config-optics"
FILE_CONTEXT="$WORK_DIR/configs/file_context-optics"

# Metadata of an existing source carrier folder, reused for every Korean entry so the copies
# match the rest of the optics image (owner, mode and SELinux label).
REF_DIR="$(grep -m1 -E "^optics/configs/carriers/([^/ ]+/)?[A-Z0-9]{3} " "$FS_CONFIG" | cut -d " " -f 1)"
[ -n "$REF_DIR" ] || ABORT "No reference carrier folder in fs_config-optics"
REF_FILE="$(grep -F "$REF_DIR/" "$FS_CONFIG" | grep -v " 755 " | head -n 1 | cut -d " " -f 1)"
[ -n "$REF_FILE" ] || ABORT "No reference carrier file in fs_config-optics"
DIR_META="$(grep -m1 -F "$REF_DIR " "$FS_CONFIG" | cut -d " " -f 2-)"
FILE_META="$(grep -m1 -F "$REF_FILE " "$FS_CONFIG" | cut -d " " -f 2-)"
LABEL="$(grep -m1 -F "/$REF_DIR" "$FILE_CONTEXT" | awk '{print $NF}')"
[ -n "$DIR_META" ] && [ -n "$FILE_META" ] && [ -n "$LABEL" ] || ABORT "Could not read reference optics metadata"
LOG "- Reference: $REF_DIR ($DIR_META / $FILE_META, $LABEL)"

ADD_OPTICS_META()
{
    local ENTRY="$1" META="$2"
    grep -q -F "$ENTRY " "$FS_CONFIG" || echo "$ENTRY $META" >> "$FS_CONFIG"
    grep -q -F "/$ENTRY " "$FILE_CONTEXT" || echo "/$(sed 's/[.+]/\\&/g' <<< "$ENTRY") $LABEL" >> "$FILE_CONTEXT"
}

LOG_STEP_IN "- Adding the Korean carrier CSCs"
KR_FOUND=0
for CODE in KOO SKC KTC LUC; do
    while read -r DIR; do
        [ -n "$DIR" ] || continue
        REL="${DIR#"$TARGET_OPTICS"/}"
        if [ -e "$WORK_DIR/optics/$REL" ]; then
            LOG "- $REL already present, keeping it"
            continue
        fi
        LOG "- Adding /optics/$REL from the stock SM-N971N optics"
        mkdir -p "$WORK_DIR/optics/$(dirname "$REL")"
        cp -a -T "$DIR" "$WORK_DIR/optics/$REL" || exit 1
        while read -r P; do
            ENTRY="optics/${P#"$WORK_DIR/optics/"}"
            if [ -d "$P" ]; then ADD_OPTICS_META "$ENTRY" "$DIR_META"; else ADD_OPTICS_META "$ENTRY" "$FILE_META"; fi
        done <<< "$(find "$WORK_DIR/optics/$REL")"
        KR_FOUND=$((KR_FOUND + 1))
    done <<< "$(find "$TARGET_OPTICS/configs/carriers" -mindepth 1 -maxdepth 3 -type d -name "$CODE" 2>/dev/null)"
done
[ "$KR_FOUND" -gt 0 ] || ABORT "No Korean carrier CSC (KOO/SKC/KTC/LUC) found in the stock optics"
LOG "- Added $KR_FOUND Korean carrier folder(s)"
LOG_STEP_OUT

unset TARGET_OPTICS FS_CONFIG FILE_CONTEXT REF_DIR REF_FILE DIR_META FILE_META LABEL KR_FOUND CODE DIR REL P ENTRY
unset -f ADD_OPTICS_META
