#!/usr/bin/env bash
# Install out/rtl8xxxu.ko (or the .ko given as $1) for the running kernel
# and load it at every boot. Run as root:  su -c ./install.sh
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KO="${1:-$HERE/out/rtl8xxxu.ko}"
REL="$(uname -r)"
DEST="/lib/modules/$REL/extra/rtl8xxxu.ko"

die() { printf 'error: %s\n' "$*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "run as root, e.g. su -c '$0'"
[ -f "$KO" ] || die "$KO not found; run ./build.sh first or pass a .ko path"

vermagic="$(modinfo -F vermagic "$KO")"
case "$vermagic" in
    "$REL "*) ;;
    *) die "module is for '${vermagic%% *}', running kernel is '$REL'; rebuild with ./build.sh" ;;
esac

if [ ! -d /usr/lib/firmware/rtlwifi ] && [ ! -d /lib/firmware/rtlwifi ]; then
    echo "warning: no rtlwifi firmware found (Arch: pacman -S linux-firmware-realtek)" >&2
fi

install -D -m 644 "$KO" "$DEST"
# The vendor kernel keeps its own modules elsewhere, so depmod complains
# about missing modules.order/modules.builtin here. That is harmless.
depmod "$REL" 2> >(grep -v 'could not open modules\.' >&2 || true)
echo rtl8xxxu > /etc/modules-load.d/rtl8xxxu.conf
echo "installed $DEST, autoload via /etc/modules-load.d/rtl8xxxu.conf"

if grep -q '^rtl8xxxu ' /proc/modules; then
    echo "rtl8xxxu is already loaded; reboot (or rmmod rtl8xxxu && modprobe rtl8xxxu) to use the new build"
else
    modprobe rtl8xxxu
    sleep 2
    echo "loaded rtl8xxxu"
fi
ip -br link | grep -E '^wl' || echo "no wlan interface yet: is a supported USB adapter plugged in?"
