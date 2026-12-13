# Sourced at the end of unica/mods/csc, after it merged its own prism/etc.
#
# The device's sales code is only accepted when prism/etc/sales_code_list.dat lists it, and each
# listed code needs its own prism/etc/carriers/single/<CODE> folder; otherwise the device falls
# back to prism/etc/sales_code.dat (EUX), with no Korea in setup. Register KOO
# (their optics CSCs come from target/d1xks/patches/zz_korean_csc) and make KOO the fallback,
# so a reset Note10 5G always comes up Korean. Each carrier folder starts as a copy of the EUX
# one (default permissions, workspace, package lists), with its own sales_code.dat.
PRISM_ETC="$WORK_DIR/prism/etc"
LIST="$PRISM_ETC/sales_code_list.dat"
TEMPLATE="$PRISM_ETC/carriers/single/EUX"
[ -f "$LIST" ] && [ -d "$TEMPLATE" ] || ABORT "prism/etc/sales_code_list.dat or the EUX carrier folder is missing"

# KOO only: its carrier list covers SK Telecom, KT and LG U+, and operator codes (SKC/KTC/LUC)
# stay unlisted, so they too fall back to KOO.
for CODE in KOO; do
    [ -d "$WORK_DIR/optics/configs/carriers/single/$CODE" ] || { LOG "- $CODE has no optics CSC, skipping"; continue; }
    grep -qx "single/$CODE" "$LIST" || echo "single/$CODE" >> "$LIST"
    DST="$PRISM_ETC/carriers/single/$CODE"
    if [ ! -d "$DST" ]; then
        cp -a "$TEMPLATE" "$DST"
        echo "$CODE" > "$DST/sales_code.dat"
        [ -f "$DST/EUX_keystrings.dat" ] && mv "$DST/EUX_keystrings.dat" "$DST/${CODE}_keystrings.dat"
        # Metadata: mirror every EUX entry under the new code.
        for CFG in fs_config-prism file_context-prism; do
            grep -F "prism/etc/carriers/single/EUX" "$WORK_DIR/configs/$CFG" | \
                sed "s#carriers/single/EUX#carriers/single/$CODE#; s#EUX_keystrings#${CODE}_keystrings#" \
                >> "$WORK_DIR/configs/$CFG"
        done
    fi
    LOG "- Registered sales code $CODE"
done

# Accept KOO only. The sales code a device carries in /efs/imei/mps_code.dat is honoured whenever
# the list has it, and Samsung's scs rewrites that file with whatever code it settled on, so a
# device that ever booted a European build (or another port) keeps an EUX/XEU/... code across
# Format Data. With KOO the only listed code, any other stored code falls back to
# sales_code.dat (KOO) and the device returns to KOO on the next boot.
{ head -n 1 "$LIST"; echo "single/KOO"; } > "$LIST.new" && mv "$LIST.new" "$LIST"
LOG "- sales_code_list.dat: $(tr '\n' ' ' < "$LIST")"
echo "KOO" > "$PRISM_ETC/sales_code.dat"
LOG "- Default sales code: KOO"

unset PRISM_ETC LIST TEMPLATE CODE DST CFG
