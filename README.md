<div align="center">

# kl730-rtl8xxxu

**USB Wi-Fi support for the Kneron KNEO Pi (KL730)**

The upstream Linux `rtl8xxxu` driver, backported to the Kneron vendor kernel `6.1.0-1`.

[![Build](https://github.com/mintguesss/kl730-rtl8xxxu/actions/workflows/build.yml/badge.svg)](https://github.com/mintguesss/kl730-rtl8xxxu/actions/workflows/build.yml)
[![Release](https://img.shields.io/github/v/release/mintguesss/kl730-rtl8xxxu)](https://github.com/mintguesss/kl730-rtl8xxxu/releases/latest)
[![License: GPL-2.0](https://img.shields.io/badge/license-GPL--2.0-blue.svg)](LICENSE)
![Platform](https://img.shields.io/badge/platform-KNEO%20Pi%20%C2%B7%20arm64-informational)

English · [繁體中文](README.zh-TW.md)

</div>

---

## Overview

The KNEO Pi ships with a Kneron vendor kernel (`6.1.0-1`, based on Linux 6.1.170). The kernel includes the 802.11 stack (`cfg80211`, `mac80211`), but **no Wi-Fi adapter drivers are compiled into it**, and `/lib/modules` does not exist.

Kneron ships three additional 802.11ac drivers on the on-board NAND (`/mnt/flash/kneo_pi/wifi/`). A udev rule loads them for only three specific adapters. Any other USB Wi-Fi adapter, including the inexpensive and widely available 802.11n adapters, is enumerated by `lsusb` but never produces a `wlan0` interface.

This project closes that gap. It builds the upstream `rtl8xxxu` driver from Linux v6.3 against the exact configuration of the vendor kernel. The resulting module loads into the stock kernel without reflashing or replacing it.

```console
$ lsusb | grep 7392:b811
Bus 003 Device 002: ID 7392:b811 Edimax Technology Co., Ltd Edimax N150 Adapter
$ nmcli -t device | grep wlan0
wlan0:wifi:connected:HITRON-86B0
```

## Contents

- [Compatibility](#compatibility)
- [Installation](#installation)
- [Verifying the installation](#verifying-the-installation)
- [How it works](#how-it-works)
- [Reference](#reference)
- [Troubleshooting](#troubleshooting)
- [Limitations](#limitations)
- [Contributing](#contributing)
- [License](#license)

## Compatibility

### Board and kernel

| Item | Requirement |
|---|---|
| Board | Kneron KNEO Pi (KL730) |
| Kernel | Kneron vendor kernel, `uname -r` = `6.1.0-1` |
| Operating system | Tested on Arch Linux ARM. Any distribution that boots the vendor kernel should work. |
| Firmware | `rtlwifi/*.bin` from `linux-firmware` (Arch: `linux-firmware-realtek`) |

The prebuilt module in [Releases](https://github.com/mintguesss/kl730-rtl8xxxu/releases) loads only into kernel `6.1.0-1`. For any other vendor kernel, build from source as described below.

### Adapters

Compatibility depends on the USB ID of the adapter, not on its brand. The module recognises **25 USB IDs** across five Realtek chip families, all 2.4 GHz 802.11n.

| Chip | IDs | Notable adapters | Status |
|---|:---:|---|---|
| RTL8188EU | 15 | Edimax EW-7811Un V2, TP-Link TL-WN722N v2 and TL-WN727N v5.21, ASUS USB-N10 Nano B1, D-Link DWA-121/123/125 | ✅ Tested: Edimax EW-7811Un V2 |
| RTL8192EU | 4 | TP-Link TL-WN822N v4, D-Link DWA-131 rev E1 | Supported upstream |
| RTL8723AU | 3 | Generic Realtek IDs | Supported upstream |
| RTL8723BU | 2 | Edimax `7392:a611` (Wi-Fi only; Bluetooth is not enabled) | Supported upstream |
| RTL8188FU | 1 | Generic Realtek ID | Supported upstream |

<details>
<summary><b>Full list of supported USB IDs</b></summary>

| USB ID | Chip | Adapter |
|---|---|---|
| `0bda:8724` | RTL8723AU | Realtek generic |
| `0bda:1724` | RTL8723AU | Realtek generic |
| `0bda:0724` | RTL8723AU | Realtek generic |
| `0bda:818b` | RTL8192EU | Realtek generic |
| `2357:0108` | RTL8192EU | TP-Link TL-WN822N v4 |
| `2001:3319` | RTL8192EU | D-Link DWA-131 rev E1 |
| `2357:0109` | RTL8192EU | TP-Link |
| `0bda:b720` | RTL8723BU | Realtek generic |
| `7392:a611` | RTL8723BU | Edimax |
| `0bda:f179` | RTL8188FU | Realtek generic |
| `0bda:8179` | RTL8188EU | Realtek generic |
| `0bda:0179` | RTL8188EU | Realtek RTL8188ETV |
| `0df6:0076` | RTL8188EU | Sitecom |
| `2001:3311` | RTL8188EU | D-Link USB-GO-N150 |
| `2001:330f` | RTL8188EU | D-Link DWA-125 rev D1 |
| `2001:3310` | RTL8188EU | D-Link DWA-123 rev D1 |
| `2001:331b` | RTL8188EU | D-Link DWA-121 rev B1 |
| `07b8:8179` | RTL8188EU | Abocom |
| `056e:4008` | RTL8188EU | Elecom WDC-150SU2M |
| `2357:010c` | RTL8188EU | TP-Link TL-WN722N v2 |
| `2357:0111` | RTL8188EU | TP-Link TL-WN727N v5.21 |
| `2c4e:0102` | RTL8188EU | MERCUSYS MW150US v2 |
| `0b05:18f0` | RTL8188EU | ASUS USB-N10 Nano B1 |
| `7392:b811` | RTL8188EU | **Edimax EW-7811Un V2 (tested)** |
| `0bda:ffef` | RTL8188EU | Rosewill USB-N150 Nano |

Adapter names are taken from the comments in the upstream driver's device table.

</details>

**Checking an adapter.** Run `lsusb` to read the adapter's ID, for example `7392:b811`, then query the module. Any output means the adapter is supported:

```bash
modinfo -F alias rtl8xxxu.ko | grep -i 'v7392pB811'    # v<vendor>p<product>; use the path of your .ko
```

**Not covered by this project:**

- **802.11ac and 5 GHz adapters** (RTL8811AU, RTL8821CU, RTL88x2BU). `rtl8xxxu` does not drive these chips. Kneron's bundled drivers support three of these adapters out of the box: TP-Link Archer T2U Nano (`2357:011e`), TP-Link `2357:012e`, and Realtek `0bda:c820`.
- **RTL8188CU and RTL8192CU.** Upstream marks these IDs as untested, so they are not compiled in.
- **Non-Realtek chipsets** (MediaTek, Atheros, Intel and others).

## Installation

Both methods finish with the module installed under `/lib/modules/$(uname -r)/extra/` and loaded automatically at boot.

### Option A: prebuilt module

Use this method when `uname -r` reports `6.1.0-1`.

```bash
git clone https://github.com/mintguesss/kl730-rtl8xxxu
cd kl730-rtl8xxxu
curl -LO https://github.com/mintguesss/kl730-rtl8xxxu/releases/latest/download/rtl8xxxu.ko
su -c "$PWD/install.sh $PWD/rtl8xxxu.ko"
```

### Option B: build from source

The build runs on the board and takes about 10 minutes. It downloads about 130 MB and needs about 1.5 GB of free space.

```bash
su -c 'pacman -S --needed base-devel bc'   # build tools, if not already present
git clone https://github.com/mintguesss/kl730-rtl8xxxu
cd kl730-rtl8xxxu
./build.sh
su -c "$PWD/install.sh"
```

### Connecting to a network

```bash
su -c 'nmcli --ask device wifi connect "<SSID>"'
```

NetworkManager stores the credentials and reconnects automatically after a reboot.

## Verifying the installation

| Check | Command | Expected result |
|---|---|---|
| Module loaded | `lsmod \| grep rtl8xxxu` | `rtl8xxxu` is listed |
| Interface present | `ip -br link \| grep wlan` | `wlan0` is listed |
| Firmware loaded | `dmesg \| grep -i rtl8xxxu` | `Firmware revision …` |
| Connectivity | `ping -I wlan0 -c 3 1.1.1.1` | 0% packet loss |

## How it works

```mermaid
flowchart LR
    A["Linux 6.1.170<br/>(kernel.org, sha256)"] --> C
    B["/proc/config.gz<br/>(vendor config)"] --> C
    C["Prepared tree<br/>release = 6.1.0-1"] --> E
    D["rtl8xxxu from v6.3<br/>+ 6.1 patch"] --> E
    E["rtl8xxxu.ko"] --> F{"vermagic and<br/>symbol checks"}
    F --> G["/lib/modules/6.1.0-1/extra<br/>loaded at boot"]
```

A kernel module runs inside the kernel and must agree with it on every data structure it touches. `build.sh` reproduces the vendor kernel's build environment in three ways:

1. **Same source.** The vendor kernel is based on Linux 6.1.170. The script downloads that release from kernel.org and verifies its SHA-256 checksum.
2. **Same configuration.** The board's own `/proc/config.gz` is applied with `make olddefconfig`. The only differences from the vendor configuration are Kneron's out-of-tree board drivers. None of them affects networking or USB data structures.
3. **Same release string.** `SUBLEVEL` and `EXTRAVERSION` are rewritten so that the module's vermagic is `6.1.0-1 SMP preempt mod_unload aarch64`, identical to the running kernel.

The vendor kernel enables neither `CONFIG_MODVERSIONS` nor module signing, so vermagic is the only check performed at load time. As a safeguard, `build.sh` also confirms that every symbol the module imports is exported by the running kernel. A module that would fail to load is therefore rejected at build time.

### Design decisions

| Decision | Rationale |
|---|---|
| `rtl8xxxu` instead of staging `r8188eu` | `r8188eu` requires `CONFIG_WIRELESS_EXT`, which is disabled in the vendor kernel. Enabling it changes the layout of `struct net_device`, and a module built that way would corrupt kernel memory. |
| Driver from Linux v6.3 | v6.3 is the first release in which `rtl8xxxu` supports RTL8188EU. |
| One-line patch | Between 6.1 and v6.3, the only mac80211 API change this driver depends on is `ieee80211_handle_wake_tx_queue`. Without it, 6.1 uses the legacy `.tx` path. See [`patches/`](patches/). |
| Sources fetched at build time | The driver is downloaded from kernel.org and verified against [`driver.sha256`](driver.sha256), so the repository contains no copied kernel code. |
| `JOBS=2` by default | Under full parallel load, the board has lost power when many USB devices were attached. |

## Reference

### Scripts

| Script | Run as | Description |
|---|---|---|
| `build.sh` | user | Builds `out/rtl8xxxu.ko` and runs the checks above |
| `install.sh [path.ko]` | root | Installs to `/lib/modules/$(uname -r)/extra/`, enables loading at boot through `/etc/modules-load.d/rtl8xxxu.conf`, and loads the module |
| `uninstall.sh` | root | Unloads and removes the module and its boot configuration |

### Build options

`build.sh` reads the following environment variables.

| Variable | Default | Description |
|---|---|---|
| `JOBS` | `2` | Number of parallel compile jobs |
| `CONFIG` | `/proc/config.gz` on the board, otherwise `configs/kneo-pi-6.1.0-1.config` | Kernel configuration |
| `TARGET_RELEASE` | `uname -r` on the board, otherwise `6.1.0-1` | Kernel release string to match |
| `KERNEL_VERSION` | `6.1.170` | Upstream kernel source release |
| `DRIVER_TAG` | `v6.3` | Kernel tag to fetch the driver from |
| `WORK`, `OUT` | `./work`, `./out` | Working and output directories |

The module can also be built on any arm64 Linux host. The CI workflow builds it this way:

```bash
CONFIG=configs/kneo-pi-6.1.0-1.config TARGET_RELEASE=6.1.0-1 ./build.sh
```

## Troubleshooting

| Symptom | Cause and resolution |
|---|---|
| `module is for '…', running kernel is '…'` | The kernel version does not match. Rebuild with `./build.sh`. |
| Many `modpost: "…" undefined!` warnings during the build | Expected. The vendor `Module.symvers` is not published. The symbol check that runs after the build covers this. |
| `depmod: WARNING: could not open modules.order` | Harmless. The vendor kernel keeps its own modules outside `/lib/modules`. |
| `This Realtek USB WiFi dongle (…) is untested!` in `dmesg` | Informational. Upstream prints this for every RTL8188EU adapter. |
| `regulatory.db failed with error -2` | `wireless-regdb` is not installed. The kernel falls back to the world regulatory domain, and connectivity is not affected. |
| Board reboots during the build or when plugging in a device | Insufficient power. Use a stronger supply, remove unused USB devices, and keep `JOBS=2`. Power off the board before connecting USB devices. |
| Ethernet is used instead of Wi-Fi | NetworkManager prefers Ethernet (route metric 100) over Wi-Fi (600) while both are connected. |

## Limitations

- **Kernel updates.** The module is tied to the exact vendor kernel. Run `./build.sh` and `install.sh` again after any kernel update.
- **2.4 GHz only.** All supported chips are 802.11n single-band devices.
- **Test coverage.** Only the Edimax EW-7811Un V2 has been tested on hardware. The other adapters are supported by the upstream driver but have not been verified on this board.

## Contributing

Reports for additional adapters are welcome. Please open an issue with the following information:

- the output of `lsusb` and `uname -r`
- the relevant lines from `dmesg | grep -i rtl8xxxu`
- whether association and data transfer succeeded

Confirmed adapters will be added to the compatibility table.

## License

This project is licensed under the [GNU General Public License v2.0](LICENSE), the same license as the Linux kernel and the `rtl8xxxu` driver.

`rtl8xxxu` is developed by Jes Sorensen and the Linux wireless community. This repository contains only build tooling and a compatibility patch.
