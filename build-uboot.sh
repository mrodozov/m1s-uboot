#!/usr/bin/env bash
# Build mainline U-Boot for the ODROID-M1S (Rockchip RK3566).
#
# Output (in out/uboot-mainline/):
#   idbloader.img  -> dd to SD/eMMC seek=64    bs=512
#   u-boot.itb     -> dd to SD/eMMC seek=16384 bs=512
#
# Toolchain: the host's aarch64 cross-gcc (Fedora: gcc-aarch64-linux-gnu,
#            Debian: gcc-aarch64-linux-gnu). Blobs: Rockchip rkbin (DDR + BL31).
# All repos/commits/blob globs come from params.conf.

set -euo pipefail
RECIPES_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_common.sh
source "$RECIPES_DIR/_common.sh"

CROSS_COMPILE="$HOST_CROSS_COMPILE"
need_tool "${CROSS_COMPILE}gcc"
need_tool dtc

UBOOT_SRC="$(resolve_src UBOOT_SRC "$UBOOT_DIR" "$UBOOT_REPO" "$UBOOT_COMMIT")"
RKBIN_SRC="$(resolve_src RKBIN_SRC "$RKBIN_DIR" "$RKBIN_REPO" "$RKBIN_COMMIT")"
OUT="${OUT:-$OUT_BASE/uboot-mainline}"

DDR_BIN=$(ls "$RKBIN_SRC"/$RKBIN_DDR_GLOB 2>/dev/null | sort -V | tail -1)
BL31=$(ls "$RKBIN_SRC"/$RKBIN_BL31_GLOB 2>/dev/null | sort -V | tail -1)
[[ -n "$DDR_BIN" && -n "$BL31" ]] || {
    echo "ERROR: DDR/BL31 blobs not found in $RKBIN_SRC" >&2
    echo "       expected $RKBIN_DDR_GLOB and $RKBIN_BL31_GLOB" >&2
    exit 1
}
echo "==> U-Boot src : $UBOOT_SRC"
echo "==> DDR blob   : $DDR_BIN"
echo "==> BL31       : $BL31"

mkdir -p "$OUT"
pushd "$UBOOT_SRC" >/dev/null
    make O="$OUT" CROSS_COMPILE="$CROSS_COMPILE" "$UBOOT_DEFCONFIG"
    # FIT signature support pulls in openssl/engine.h, gone in OpenSSL 3.x.
    echo "# CONFIG_FIT_SIGNATURE is not set" >> "$OUT/.config"
    make O="$OUT" CROSS_COMPILE="$CROSS_COMPILE" olddefconfig
    make O="$OUT" CROSS_COMPILE="$CROSS_COMPILE" \
        ROCKCHIP_TPL="$DDR_BIN" BL31="$BL31" -j"$(nproc)"
popd >/dev/null

echo ""
echo "==> Output in $OUT:"
ls -lh "$OUT"/idbloader.img "$OUT"/u-boot.itb 2>&1
echo ""
echo "Flash:"
echo "  dd if=$OUT/idbloader.img of=/dev/sdX seek=64    bs=512 conv=notrunc,fsync"
echo "  dd if=$OUT/u-boot.itb    of=/dev/sdX seek=16384 bs=512 conv=notrunc,fsync"
