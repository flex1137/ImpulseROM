# The source optics (S24 FE EUX, OXM multi-CSC) has no Korean carriers, so a Note10 5G whose
# EFS sales code is KOO/SKC/KTC/LUC falls back to the EUX default: no Korea in the setup
# wizard country list and European carrier defaults. Copy the Korean carrier folders from the
# stock SM-N971N optics, at the same relative path, so the device's own sales code resolves.
# unica/mods/csc runs later: it merges its own carrier set around these folders and applies the
# shared CSC feature tweaks (call recording etc.) to the Korean cscfeature.xml files too.
TARGET_OPTICS="$FW_DIR/$(cut -d "/" -f 1 <<< "$TARGET_FIRMWARE")_$(cut -d "/" -f 2 <<< "$TARGET_FIRMWARE")/optics"
[ -d "$TARGET_OPTICS/configs/carriers" ] || ABORT "Stock optics not found: ${TARGET_OPTICS//$SRC_DIR\//}"

FS_CONFIG="$WORK_DIR/configs/fs_config-optics"
FILE_CONTEXT="$WORK_DIR/configs/file_context-optics"

# Device patches run after the debloat has emptied optics/configs and before unica/mods/csc
# merges its curated carrier set back in, so there is no existing carrier to copy metadata
# from: use the owner, modes and label that apply_modules.sh gives module optics content.
DIR_META="0 0 755 capabilities=0x0"
FILE_META="0 0 644 capabilities=0x0"
LABEL="u:object_r:vendor_configs_file:s0"
touch "$FS_CONFIG" "$FILE_CONTEXT"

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
        PARENT="optics"
        for SEG in $(tr "/" " " <<< "$(dirname "$REL")"); do PARENT="$PARENT/$SEG"; ADD_OPTICS_META "$PARENT" "$DIR_META"; done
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

unset TARGET_OPTICS FS_CONFIG FILE_CONTEXT DIR_META FILE_META LABEL PARENT SEG KR_FOUND CODE DIR REL P ENTRY
unset -f ADD_OPTICS_META
