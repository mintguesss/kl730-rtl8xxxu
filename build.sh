#!/usr/bin/env bash
# Build the rtl8xxxu USB Wi-Fi driver for the Kneron KL730 vendor kernel
# (KNEO Pi). Run it on the board as a normal user, or on any arm64 Linux
# box with configs/kneo-pi-6.1.0-1.config.
#
#   ./build.sh                 # on the board: uses /proc/config.gz and uname -r
#   JOBS=4 ./build.sh          # more parallel jobs (the board may brown out)
#   CONFIG=configs/kneo-pi-6.1.0-1.config TARGET_RELEASE=6.1.0-1 ./build.sh
#
# Output: out/rtl8xxxu.ko
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK="${WORK:-$HERE/work}"
OUT="${OUT:-$HERE/out}"
KERNEL_VERSION="${KERNEL_VERSION:-6.1.170}"   # upstream base of the vendor kernel
DRIVER_TAG="${DRIVER_TAG:-v6.3}"              # first release with RTL8188EU in rtl8xxxu
JOBS="${JOBS:-2}"
KERNEL_URL="https://cdn.kernel.org/pub/linux/kernel/v6.x"
DRIVER_URL="https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git/plain/drivers/net/wireless/realtek/rtl8xxxu"
DRIVER_FILES=(Kconfig Makefile rtl8xxxu.h rtl8xxxu_8188e.c rtl8xxxu_8188f.c
              rtl8xxxu_8192c.c rtl8xxxu_8192e.c rtl8xxxu_8723a.c rtl8xxxu_8723b.c
              rtl8xxxu_core.c rtl8xxxu_regs.h)

log()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mwarning:\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }

on_board=0
if [ -r /proc/config.gz ] && [ "$(uname -m)" = aarch64 ]; then
    on_board=1
fi

# --- inputs -----------------------------------------------------------------
if [ -z "${CONFIG:-}" ]; then
    if [ "$on_board" = 1 ]; then
        CONFIG=/proc/config.gz
    else
        CONFIG="$HERE/configs/kneo-pi-6.1.0-1.config"
    fi
fi
[ -r "$CONFIG" ] || die "kernel config not found: $CONFIG"
CONFIG="$(cd "$(dirname "$CONFIG")" && pwd)/$(basename "$CONFIG")"   # we cd later

if [ -z "${TARGET_RELEASE:-}" ]; then
    if [ "$on_board" = 1 ]; then TARGET_RELEASE="$(uname -r)"; else TARGET_RELEASE=6.1.0-1; fi
fi
[[ "$TARGET_RELEASE" =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)(.*)$ ]] \
    || die "cannot parse kernel release '$TARGET_RELEASE'"
t_ver="${BASH_REMATCH[1]}" t_patch="${BASH_REMATCH[2]}"
t_sub="${BASH_REMATCH[3]}" t_extra="${BASH_REMATCH[4]}"
[ "$t_ver.$t_patch" = "${KERNEL_VERSION%.*}" ] \
    || die "target kernel $TARGET_RELEASE is not a ${KERNEL_VERSION%.*} kernel; set KERNEL_VERSION"

missing=()
for tool in curl tar xz make gcc bc flex bison perl patch sha256sum; do
    command -v "$tool" >/dev/null || missing+=("$tool")
done
[ ${#missing[@]} -eq 0 ] || die "missing tools: ${missing[*]} (Arch: pacman -S --needed base-devel bc)"

log "target kernel $TARGET_RELEASE, source $KERNEL_VERSION, driver $DRIVER_TAG, config $CONFIG, jobs $JOBS"
mkdir -p "$WORK" "$OUT"
cd "$WORK"

# --- kernel source ------------------------------------------------------------
tarball="linux-$KERNEL_VERSION.tar.xz"
if [ ! -f "$tarball.ok" ]; then
    log "downloading $tarball"
    if [ -t 2 ]; then progress=--progress-bar; else progress=--silent; fi
    curl -fL --show-error "$progress" --retry 3 -o "$tarball" "$KERNEL_URL/$tarball"
    curl -fsSL "$KERNEL_URL/sha256sums.asc" | grep " $tarball\$" > "$tarball.sha256" \
        || die "no checksum for $tarball on kernel.org"
    sha256sum -c "$tarball.sha256"
    touch "$tarball.ok"
fi

src="$WORK/linux-$KERNEL_VERSION"
if [ ! -f "$src/.extracted" ]; then
    log "extracting $tarball"
    rm -rf "$src"
    tar xf "$tarball"
    sync
    touch "$src/.extracted"
fi

# --- prepare the tree so modules match the running kernel ----------------------
log "preparing kernel tree as $TARGET_RELEASE"
case "$CONFIG" in
    *.gz) zcat "$CONFIG" > "$src/.config" ;;
    *)    cp "$CONFIG" "$src/.config" ;;
esac
sed -i -e "s/^SUBLEVEL = .*/SUBLEVEL = $t_sub/" \
       -e "s/^EXTRAVERSION =.*/EXTRAVERSION = $t_extra/" "$src/Makefile"
make -C "$src" -s olddefconfig
make -C "$src" -s -j"$JOBS" modules_prepare
got_release="$(make -C "$src" -s kernelrelease)"
[ "$got_release" = "$TARGET_RELEASE" ] \
    || die "prepared tree reports $got_release, expected $TARGET_RELEASE"

# Options the vendor kernel has that make modules unloadable if they differ.
for opt in MODVERSIONS MODULE_SIG; do
    if grep -q "^CONFIG_$opt=y" "$src/.config"; then
        warn "CONFIG_$opt=y in this config; the module may be rejected"
    fi
done
grep -q '^CONFIG_MAC80211=y' "$src/.config" || die "kernel config has no built-in mac80211"
grep -q '^CONFIG_CFG80211=y' "$src/.config" || die "kernel config has no built-in cfg80211"

# --- driver -------------------------------------------------------------------
drv="$WORK/rtl8xxxu"
log "fetching rtl8xxxu from Linux $DRIVER_TAG"
rm -rf "$drv"
mkdir -p "$drv"
for f in "${DRIVER_FILES[@]}"; do
    curl -fsSL --retry 3 -o "$drv/$f" "$DRIVER_URL/$f?h=$DRIVER_TAG"
done
if [ "$DRIVER_TAG" = v6.3 ]; then
    (cd "$drv" && sha256sum --quiet -c "$HERE/driver.sha256") \
        || die "driver sources do not match driver.sha256"
else
    warn "DRIVER_TAG=$DRIVER_TAG: skipping checksum check, patches may not apply"
fi
for p in "$HERE"/patches/*.patch; do
    log "applying $(basename "$p")"
    patch -d "$drv" -p1 --forward --quiet < "$p"
done

log "building rtl8xxxu.ko"
echo "    (modpost will warn that kernel symbols are 'undefined': the vendor"
echo "     Module.symvers is not available. The symbol check below covers it.)"
make -C "$src" M="$drv" CONFIG_RTL8XXXU=m -j"$JOBS" modules
sync
install -m 644 "$drv/rtl8xxxu.ko" "$OUT/rtl8xxxu.ko"
sync

# --- checks -------------------------------------------------------------------
vermagic="$(modinfo -F vermagic "$OUT/rtl8xxxu.ko" 2>/dev/null || true)"
log "vermagic: $vermagic"
case "$vermagic" in
    "$TARGET_RELEASE "*) ;;
    *) die "vermagic does not start with $TARGET_RELEASE" ;;
esac

if [ "$on_board" = 1 ] && [ "$(uname -r)" = "$TARGET_RELEASE" ]; then
    need="$(mktemp)" have="$(mktemp)"
    trap 'rm -f "$need" "$have"' EXIT
    nm -u "$OUT/rtl8xxxu.ko" | awk '{print $2}' | sort -u > "$need"
    awk '{print $3}' /proc/kallsyms | sort -u > "$have"
    unresolved="$(comm -23 "$need" "$have")"
    if [ -n "$unresolved" ]; then
        die "the running kernel does not export: $(echo "$unresolved" | tr '\n' ' ')"
    fi
    log "all $(wc -l < "$need") imported symbols exist in the running kernel"
fi

log "done: $OUT/rtl8xxxu.ko"
echo "    install with:  su -c '$HERE/install.sh'"
