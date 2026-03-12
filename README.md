# m1s-uboot

The ODROID-M1S (Rockchip RK3566) **bootloader** builds, split out into their own
repo. The board's pre-kernel stack — SPL + DDR init + BL31 (ATF) + OP-TEE +
U-Boot proper — is kernel-agnostic and interchangeable, so **one bootloader
serves both the mainline and the Hardkernel kernels**. Each kernel just supplies
its own DTB + `boot.scr` on the boot partition.

The **mainline** U-Boot is the canonical bootloader. The Hardkernel vendor build
is kept as a documented alternative / reference.

Every source repo, commit, toolchain path and defconfig is pinned in
[`params.conf`](params.conf); the scripts only *read* it.

## What's here

| Script | Builds | Toolchain | Output (`out/…`) | Flash offsets |
|---|---|---|---|---|
| `build-uboot.sh` (canonical) | mainline U-Boot (rk3566) | host `aarch64-linux-gnu-` | `uboot-mainline/` → `idbloader.img`, `u-boot.itb` | 64 / 16384 |
| `build-hk-uboot.sh` (alt) | HK vendor U-Boot 2017.09 | Linaro 7.4-2019.02 | `uboot-hk/` → `idblock.bin`, `uboot.img` | 64 / 2048 |

Both verified building out of the box; the boot stack is interchangeable HK↔mainline
(project memory `m1s_uboot_ruled_out_2026-05-19`).

## Source resolution

`$<NAME>_SRC` override → sibling `../<dir>` → clone the pinned repo@commit into
`./work/<dir>`. The source checkouts live in the gitignored `work/` (`u-boot`,
`rkbin`, `hk-uboot`, `hk-rkbin`); `out/` is gitignored too.

## Prerequisites

```sh
# Fedora
sudo dnf install gcc-aarch64-linux-gnu make bison flex openssl-devel bc dtc python3 swig
# Debian/Ubuntu
sudo apt install gcc-aarch64-linux-gnu make bison flex libssl-dev bc \
    device-tree-compiler python3 swig
```

Plus the **Linaro 7.4-2019.02** toolchain for the HK build only (path in `params.conf`).

## Usage

```sh
./build-uboot.sh        # canonical bootloader -> out/uboot-mainline/
./build-hk-uboot.sh     # alternative          -> out/uboot-hk/
```

## Notes

- **HK board arg is `odroid_rk3566`**, not `odroid_rk3568` (M1/DDR4). Wrong
  defconfig = wrong DDR blob = board never lights the SYS LED.
- `build-hk-uboot.sh` applies two python2→python3 fixups
  (`patches/hk-uboot/`) idempotently; without them the FIT silently drops `atf-*`.
- Cross-combo caveat: mainline U-Boot ↔ mainline kernel and HK U-Boot ↔ HK kernel
  are proven; the exact cross (e.g. mainline U-Boot booting the HK 5.10 Image)
  has no architectural blocker (`booti` is stable) but boot-test it once before relying on it.
