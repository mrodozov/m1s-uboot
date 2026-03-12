#!/usr/bin/env bash
# Build Hardkernel's vendor U-Boot 2017.09 for the ODROID-M1S (RK3566).
#
# Output (in out/uboot-hk/):
#   idblock.bin  -> dd to SD/eMMC seek=64   bs=512   (SPL)
#   uboot.img    -> dd to SD/eMMC seek=2048 bs=512   (FIT: U-Boot + BL31 + OP-TEE)
#
# Built via Rockchip's vendor ./make.sh with board arg `odroid_rk3566`
# (NOT odroid_rk3568 — that's the M1 with DDR4). Two python2->python3 fixups
# (patches/hk-uboot/) are required on a modern host, else the FIT silently
# drops the atf-* entries and the board never even lights the SYS LED.
#
# Toolchain: Linaro GCC 7.4-2019.02 (newer gcc miscompiles this 2017.09 tree).
# All repos/commits/toolchain/board come from params.conf.

set -euo pipefail
RECIPES_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_common.sh
source "$RECIPES_DIR/_common.sh"

[[ -d "$LINARO_TOOLCHAIN_BIN" ]] || {
    echo "ERROR: Linaro toolchain not found: $LINARO_TOOLCHAIN_BIN" >&2
    echo "       (see params.conf LINARO_TOOLCHAIN_BIN)" >&2
    exit 1
}
export PATH="$LINARO_TOOLCHAIN_BIN:$PATH"
need_tool "${LINARO_CROSS_COMPILE}gcc"
need_tool python3
need_tool dtc

HK_UBOOT_SRC="$(resolve_src HK_UBOOT_SRC "$HK_UBOOT_DIR" "$HK_UBOOT_REPO" \
    "$HK_UBOOT_COMMIT" "$HK_UBOOT_BRANCH" recursive)"
OUT="${OUT:-$OUT_BASE/uboot-hk}"

# rkbin ships as a submodule on a clean clone; the project's sibling tree has it
# as a plain dir. Ensure it's populated either way.
if [[ ! -d "$HK_UBOOT_SRC/rkbin/tools" ]]; then
    echo "==> Initialising rkbin submodule"
    git -C "$HK_UBOOT_SRC" submodule update --init rkbin
fi

echo "==> HK U-Boot src : $HK_UBOOT_SRC"
echo "==> Toolchain     : $(${LINARO_CROSS_COMPILE}gcc --version | head -1)"
echo "==> Board         : $HK_UBOOT_BOARD (loader INI: $HK_UBOOT_LOADER_INI)"

# python2 -> python3 fixups (idempotent: skipped if already present)
apply_patch_once "$RECIPES_DIR/patches/hk-uboot/0001-python2-to-python3.patch" "$HK_UBOOT_SRC"

pushd "$HK_UBOOT_SRC" >/dev/null
    ./make.sh "$HK_UBOOT_BOARD"
popd >/dev/null

# make.sh drops idblock.bin + uboot.img in the source tree root.
mkdir -p "$OUT"
for f in idblock.bin uboot.img; do
    [[ -f "$HK_UBOOT_SRC/$f" ]] || { echo "ERROR: expected output $f not produced" >&2; exit 1; }
    cp -f "$HK_UBOOT_SRC/$f" "$OUT/"
done

echo ""
echo "==> Output in $OUT:"
ls -lh "$OUT"/idblock.bin "$OUT"/uboot.img
echo ""
echo "Flash:"
echo "  dd if=$OUT/idblock.bin of=/dev/sdX seek=64   bs=512 conv=notrunc,fsync"
echo "  dd if=$OUT/uboot.img   of=/dev/sdX seek=2048 bs=512 conv=notrunc,fsync"
