# kl730-rtl8xxxu

[![build](https://github.com/mintguesss/kl730-rtl8xxxu/actions/workflows/build.yml/badge.svg)](https://github.com/mintguesss/kl730-rtl8xxxu/actions/workflows/build.yml)
[![License: GPL-2.0](https://img.shields.io/badge/license-GPL--2.0-blue.svg)](LICENSE)

**讓 Kneron KNEO Pi（KL730）用 USB Wi-Fi 網卡上網。**

[English](README.en.md)

KNEO Pi 出廠的核心是 Kneron 自己編的 `6.1.0-1`（基於 Linux 6.1.170），802.11 底層（cfg80211、mac80211）都有，但核心裡**沒有編進任何 Wi-Fi 網卡驅動**，也沒有 `/lib/modules`。

Kneron 另外在 NAND 的 `/mnt/flash/kneo_pi/wifi/` 放了三個 802.11ac 驅動（`8811au`、`8821cu`、`88x2bu`），由 `/etc/udev/rules.d/90-usb-wifi.rules` 只針對三張指定網卡自動載入：TP-Link Archer T2U Nano `2357:011e`、TP-Link `2357:012e`、Realtek `0bda:c820`。**其他網卡，尤其是常見又便宜的 802.11n 網卡（RTL8188EU 等），插上後 `lsusb` 認得到，但永遠不會出現 `wlan0`。**

這個 repo 補的就是這一塊：把上游 Linux v6.3 的 `rtl8xxxu` 驅動移植回 6.1，用和板子完全相同的核心設定編成模組，插上就能用。

```
$ lsusb | grep Edimax
Bus 003 Device 002: ID 7392:b811 Edimax Technology Co., Ltd Edimax N150 Adapter
$ ip -br link | grep wlan
wlan0            UP             08:be:ac:0e:0d:22 <BROADCAST,MULTICAST,UP,LOWER_UP>
```

## 快速開始（在板子上）

```bash
git clone https://github.com/mintguesss/kl730-rtl8xxxu
cd kl730-rtl8xxxu
./build.sh                    # 約 10 分鐘；會下載 130 MB 核心原始碼，需要約 1.5 GB 空間
su -c "$PWD/install.sh"       # 安裝並設定開機自動載入
su -c 'nmcli --ask device wifi connect "你的 SSID"'
```

不想自己編的話，可以從 [Releases](https://github.com/mintguesss/kl730-rtl8xxxu/releases) 下載 `rtl8xxxu.ko`，然後 `su -c "./install.sh /path/to/rtl8xxxu.ko"`。**它只能用在 `uname -r` 是 `6.1.0-1` 的核心**，`install.sh` 會先檢查。

## 支援的網卡

| 狀態 | 網卡 | 晶片 |
|---|---|---|
| ✅ 實測可用 | Edimax N150（EW-7811Un V2，`7392:b811`） | RTL8188EU |
| 理論上可用，未測 | 其他 RTL8188EU／8188FU／8188CU／8192CU／8192EU／8723AU／8723BU 網卡 | 見 `modinfo -F alias out/rtl8xxxu.ko` |
| 不需要這個 repo | TP-Link Archer T2U Nano、TP-Link `2357:012e`、Realtek `0bda:c820` | Kneron 出廠就有驅動（RTL8811AU／88x2BU／8821CU） |

載入時核心會印 `This Realtek USB WiFi dongle (...) is untested!`，這是上游 rtl8xxxu 對 RTL8188EU 一直都有的提醒，不影響使用。

測過別的網卡歡迎開 issue 回報，會補進表格。

## 為什麼這樣做

- **為什麼不用 staging 的 `r8188eu`？** 它需要 `CONFIG_WIRELESS_EXT`，Kneron 的核心沒開。這個選項會改變 `struct net_device` 的欄位，硬開來編的模組載入後會踩壞記憶體。
- **為什麼是 v6.3 的 rtl8xxxu？** RTL8188EU 是 v6.3 才加進 rtl8xxxu 的。v6.3 和 6.1 的 mac80211 介面只差一個 `wake_tx_queue`，見 [`patches/`](patches/)。
- **模組為什麼能直接載入？** 這個核心沒開 `MODVERSIONS` 和模組簽章，只檢查 vermagic（`6.1.0-1 SMP preempt mod_unload aarch64`）。`build.sh` 會：
  1. 用板子的 `/proc/config.gz` 跑 `olddefconfig`。差異只有 Kneron 自家的板級驅動，網路和 USB 的結構不受影響。
  2. 把 `SUBLEVEL`／`EXTRAVERSION` 改成 `uname -r`，讓 vermagic 一致。
  3. 編完檢查 vermagic，在板子上還會確認模組用到的每個核心符號，執行中的核心都有匯出。

## 指令與參數

| 指令 | 說明 |
|---|---|
| `./build.sh` | 編譯，輸出 `out/rtl8xxxu.ko` |
| `su -c ./install.sh [ko]` | 安裝到 `/lib/modules/$(uname -r)/extra/`，寫入 `/etc/modules-load.d/rtl8xxxu.conf` 並載入 |
| `su -c ./uninstall.sh` | 卸載並移除 |

`build.sh` 可以用環境變數調整：

| 變數 | 預設 | 說明 |
|---|---|---|
| `JOBS` | `2` | 平行編譯數。KNEO Pi 接了很多 USB 裝置時，`-j4` 曾讓板子斷電重開 |
| `CONFIG` | 板子上用 `/proc/config.gz`，否則用 `configs/kneo-pi-6.1.0-1.config` | 核心設定 |
| `TARGET_RELEASE` | 板子上用 `uname -r`，否則用 `6.1.0-1` | 要對齊的核心版本字串 |
| `KERNEL_VERSION` | `6.1.170` | 下載的上游核心版本 |
| `WORK`、`OUT` | `./work`、`./out` | 工作目錄和輸出目錄 |

也可以在其他 arm64 Linux 上編：`CONFIG=configs/kneo-pi-6.1.0-1.config ./build.sh`（CI 就是這樣編的）。

## 注意事項

- **Kneron 更新核心之後要重編。** `uname -r` 或核心設定變了，就重跑 `./build.sh` 和 `install.sh`。
- **供電。** KNEO Pi 接了 USB hub 和其他高耗電裝置時，曾經在熱插拔和全速編譯時斷電，而且剛寫入的檔案變成 0 byte。插拔 USB 前先斷電；`build.sh` 每個階段都會 `sync`。
- **網路線和 Wi-Fi 同時接著時**，NetworkManager 預設走網路線（metric 100 比 600 優先）。
- 開機時的 `regulatory.db failed with error -2` 是缺 `wireless-regdb`，會用全球通用的頻道設定，不影響連線。

## 授權

GPL-2.0，和驅動原始碼及 Linux 核心相同。驅動原始碼不放在這個 repo，`build.sh` 會從 kernel.org 下載，並用 [`driver.sha256`](driver.sha256) 驗證。
