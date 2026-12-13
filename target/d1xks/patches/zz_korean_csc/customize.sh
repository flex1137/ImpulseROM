# The curated carrier set of unica/mods/csc has no Korean carriers, so a Note10 5G whose EFS
# sales code is KOO/SKC/KTC/LUC falls back to the EUX default: no Korea in the setup wizard
# country list and European carrier defaults. Carry the Korean carriers over from the stock
# SM-N971N firmware.
#
# Android 12 keeps them in product/omc (single/KOO, SKC, KTC, LUC, with system/ and conf/);
# One UI 9 reads optics/configs/carriers/single/<CODE>/conf/{system/,omc.info,customer.xml}.
# Only those four files are moved, the same set unica/mods/csc ships for every carrier.
#
# Device patches run after the debloat has emptied optics/configs and before unica/mods/csc
# merges its carrier set back in; that module then applies the shared CSC feature tweaks
# (call recording etc.) to the Korean cscfeature.xml files too.
TARGET_OMC="$FW_DIR/$(cut -d "/" -f 1 <<< "$TARGET_FIRMWARE")_$(cut -d "/" -f 2 <<< "$TARGET_FIRMWARE")/product/omc"
[ -d "$TARGET_OMC" ] || ABORT "Stock OMC not found: ${TARGET_OMC//$SRC_DIR\//}"

FS_CONFIG="$WORK_DIR/configs/fs_config-optics"
FILE_CONTEXT="$WORK_DIR/configs/file_context-optics"
# The owner, modes and label that apply_modules.sh gives module optics content.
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
# Only KOO (unlocked Korea): its carrier list already covers SK Telecom, KT and LG U+
# (MCC 450), so every Korean SIM resolves to KOO and the device never switches to an
# operator CSC (SKC/KTC/LUC).
for CODE in KOO; do
    SRC=""
    for CANDIDATE in "$TARGET_OMC/single/$CODE" "$TARGET_OMC/$CODE"; do
        [ -f "$CANDIDATE/system/cscfeature.xml" ] && { SRC="$CANDIDATE"; break; }
    done
    [ -n "$SRC" ] || { LOG "- $CODE not in the stock OMC, skipping"; continue; }

    REL="configs/carriers/single/$CODE"
    if [ -e "$WORK_DIR/optics/$REL" ]; then
        LOG "- /optics/$REL already present, keeping it"
        continue
    fi
    LOG "- Adding /optics/$REL from ${SRC//$SRC_DIR\//}"
    DST="$WORK_DIR/optics/$REL/conf"
    mkdir -p "$DST/system"
    for F in cscfeature.xml customer_carrier_feature.json; do
        [ -f "$SRC/system/$F" ] && cp -a "$SRC/system/$F" "$DST/system/$F"
    done
    for F in omc.info customer.xml; do
        [ -f "$SRC/conf/$F" ] && cp -a "$SRC/conf/$F" "$DST/$F"
    done
    [ -f "$DST/system/cscfeature.xml" ] || ABORT "cscfeature.xml missing for $CODE"

    PARENT="optics"
    for SEG in configs carriers single "$CODE" conf conf/system; do
        if [[ "$SEG" == conf/system ]]; then PARENT="optics/$REL/conf/system"; else PARENT="$PARENT/$SEG"; fi
        ADD_OPTICS_META "$PARENT" "$DIR_META"
    done
    while read -r P; do
        [ -f "$P" ] && ADD_OPTICS_META "optics/${P#"$WORK_DIR/optics/"}" "$FILE_META"
    done <<< "$(find "$WORK_DIR/optics/$REL" -type f)"
    KR_FOUND=$((KR_FOUND + 1))
done
[ "$KR_FOUND" -gt 0 ] || ABORT "No KOO CSC found in the stock OMC"
LOG "- Added $KR_FOUND Korean carrier(s)"
LOG_STEP_OUT

unset TARGET_OMC FS_CONFIG FILE_CONTEXT DIR_META FILE_META LABEL KR_FOUND CODE SRC CANDIDATE REL DST F PARENT SEG P
unset -f ADD_OPTICS_META
