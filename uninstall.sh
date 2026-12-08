#!/usr/bin/env bash
# Remove the rtl8xxxu module installed by install.sh. Run as root.
set -euo pipefail

REL="$(uname -r)"
[ "$(id -u)" -eq 0 ] || { echo "run as root, e.g. su -c '$0'" >&2; exit 1; }

if grep -q '^rtl8xxxu ' /proc/modules; then
    rmmod rtl8xxxu
fi
rm -f "/lib/modules/$REL/extra/rtl8xxxu.ko" /etc/modules-load.d/rtl8xxxu.conf
depmod "$REL" 2> >(grep -v 'could not open modules\.' >&2 || true)
echo "rtl8xxxu removed"
