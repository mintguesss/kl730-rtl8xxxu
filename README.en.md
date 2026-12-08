# kl730-rtl8xxxu

**USB Wi-Fi for the Kneron KNEO Pi (KL730).**

The KNEO Pi ships a Kneron vendor kernel, `6.1.0-1` (based on Linux 6.1.170). It has cfg80211 and mac80211 built in, but **no Wi-Fi adapter drivers are compiled into the kernel**, and there is no `/lib/modules`.

Kneron does ship three out-of-tree 802.11ac drivers on the NAND (`/mnt/flash/kneo_pi/wifi/`: `8811au`, `8821cu`, `88x2bu`). `/etc/udev/rules.d/90-usb-wifi.rules` loads them only for three specific adapters: TP-Link Archer T2U Nano `2357:011e`, TP-Link `2357:012e` and Realtek `0bda:c820`. **Any other adapter, including the cheap and common 802.11n dongles (RTL8188EU and friends), shows up in `lsusb`, but `wlan0` never appears.**

This repo fills that gap. It backports the upstream `rtl8xxxu` driver from Linux v6.3 to 6.1 and builds it as a module with the board's own kernel config, so it loads into the stock kernel.

## Quick start (on the board)

```bash
git clone https://github.com/mintguesss/kl730-rtl8xxxu
cd kl730-rtl8xxxu
./build.sh                    # ~10 min, downloads 130 MB of kernel source, needs ~1.5 GB
su -c "$PWD/install.sh"       # install and load at boot
su -c 'nmcli --ask device wifi connect "your SSID"'
```

If you don't want to build it, download a prebuilt `rtl8xxxu.ko` from [Releases](https://github.com/mintguesss/kl730-rtl8xxxu/releases) and run `su -c "./install.sh /path/to/rtl8xxxu.ko"`. **It only loads into a kernel whose `uname -r` is `6.1.0-1`**; `install.sh` checks this first.

## Adapters

| Status | Adapter | Chip |
|---|---|---|
| ✅ Tested | Edimax N150 (EW-7811Un V2, `7392:b811`) | RTL8188EU |
| Should work, untested | Other RTL8188EU/8188FU/8188CU/8192CU/8192EU/8723AU/8723BU adapters | see `modinfo -F alias out/rtl8xxxu.ko` |
| Not needed | TP-Link Archer T2U Nano, TP-Link `2357:012e`, Realtek `0bda:c820` | Kneron ships drivers (RTL8811AU/88x2BU/8821CU) |

On load, the kernel prints `This Realtek USB WiFi dongle (...) is untested!`. Upstream rtl8xxxu always prints this for RTL8188EU, and it is harmless. If you test another adapter, please open an issue so it can be added to the table.

## How it works

- **Why not the staging `r8188eu` driver?** It needs `CONFIG_WIRELESS_EXT`, which the vendor kernel lacks. That option changes the layout of `struct net_device`, so a module built with it turned on would corrupt memory.
- **Why rtl8xxxu from v6.3?** RTL8188EU support landed in rtl8xxxu in v6.3. Between v6.3 and 6.1, the mac80211 API used by this driver differs only in `wake_tx_queue`; see [`patches/`](patches/).
- **Why does the module load?** The vendor kernel has neither `MODVERSIONS` nor module signing, so the only check is the vermagic string (`6.1.0-1 SMP preempt mod_unload aarch64`). `build.sh` does three things:
  1. Runs `olddefconfig` on the board's `/proc/config.gz`. The only differences are Kneron board drivers, which do not affect networking or USB structures.
  2. Sets `SUBLEVEL`/`EXTRAVERSION` to match `uname -r`.
  3. Checks the resulting vermagic. On the board, it also verifies that every symbol the module imports is exported by the running kernel.

`build.sh` options: `JOBS` (default 2), `CONFIG`, `TARGET_RELEASE`, `KERNEL_VERSION`, `WORK`, `OUT`. It also builds on any arm64 Linux box with `CONFIG=configs/kneo-pi-6.1.0-1.config ./build.sh`, which is how CI builds it.

## Caveats

- **Rebuild after a Kneron kernel update** (when `uname -r` or the config changes).
- **Power:** with a USB hub and power-hungry devices attached, the board has browned out during hot-plugging and `make -j4`, zeroing files that had just been written. Power off before plugging USB devices. `build.sh` runs `sync` after each stage.
- When both Ethernet and Wi-Fi are connected, NetworkManager routes through Ethernet by default.

## License

GPL-2.0, the same as the driver and the Linux kernel. The driver sources are not vendored in this repo: `build.sh` downloads them from kernel.org and verifies them against [`driver.sha256`](driver.sha256).
