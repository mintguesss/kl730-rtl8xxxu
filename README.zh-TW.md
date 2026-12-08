<div align="center">

# kl730-rtl8xxxu

**Kneron KNEO Pi（KL730）USB Wi-Fi 支援**

將上游 Linux `rtl8xxxu` 驅動程式移植至 Kneron 原廠核心 `6.1.0-1`。

[![Build](https://github.com/mintguesss/kl730-rtl8xxxu/actions/workflows/build.yml/badge.svg)](https://github.com/mintguesss/kl730-rtl8xxxu/actions/workflows/build.yml)
[![Release](https://img.shields.io/github/v/release/mintguesss/kl730-rtl8xxxu)](https://github.com/mintguesss/kl730-rtl8xxxu/releases/latest)
[![License: GPL-2.0](https://img.shields.io/badge/license-GPL--2.0-blue.svg)](LICENSE)
![Platform](https://img.shields.io/badge/platform-KNEO%20Pi%20%C2%B7%20arm64-informational)

[English](README.md) · 繁體中文

</div>

---

## 概述

KNEO Pi 出廠搭載 Kneron 原廠核心（`6.1.0-1`，以 Linux 6.1.170 為基礎）。此核心內建 802.11 協定堆疊（`cfg80211`、`mac80211`），但**沒有編入任何 Wi-Fi 網卡驅動程式**，系統中也沒有 `/lib/modules`。

Kneron 另外在板載 NAND 的 `/mnt/flash/kneo_pi/wifi/` 提供三個 802.11ac 驅動程式，並以 udev 規則僅針對三款指定網卡自動載入。除此之外的 USB Wi-Fi 網卡，包括價格低廉、取得容易的 802.11n 網卡，雖然可由 `lsusb` 辨識，卻始終不會出現 `wlan0` 介面。

本專案即為補足此一缺口。專案以 Linux v6.3 的上游 `rtl8xxxu` 驅動程式為基礎，依原廠核心的設定完整重建編譯環境，產生的模組可直接載入原廠核心，不需重新燒錄或更換核心。

```console
$ lsusb | grep 7392:b811
Bus 003 Device 002: ID 7392:b811 Edimax Technology Co., Ltd Edimax N150 Adapter
$ nmcli -t device | grep wlan0
wlan0:wifi:connected:HITRON-86B0
```

## 目錄

- [相容性](#相容性)
- [安裝](#安裝)
- [安裝驗證](#安裝驗證)
- [運作原理](#運作原理)
- [參考資料](#參考資料)
- [疑難排解](#疑難排解)
- [限制](#限制)
- [參與貢獻](#參與貢獻)
- [授權](#授權)

## 相容性

### 開發板與核心

| 項目 | 需求 |
|---|---|
| 開發板 | Kneron KNEO Pi（KL730） |
| 核心 | Kneron 原廠核心，`uname -r` 為 `6.1.0-1` |
| 作業系統 | 已於 Arch Linux ARM 測試。其他以原廠核心開機的發行版理應適用。 |
| 韌體 | `linux-firmware` 中的 `rtlwifi/*.bin`（Arch 套件：`linux-firmware-realtek`） |

[Releases](https://github.com/mintguesss/kl730-rtl8xxxu/releases) 提供的預先編譯模組僅能載入 `6.1.0-1` 核心。若使用其他版本的原廠核心，請依下文說明自行編譯。

### 網卡

能否使用取決於網卡的 USB ID，與品牌無關。本模組可辨識五個 Realtek 晶片系列，共 **25 組 USB ID**，均為 2.4 GHz 802.11n。

| 晶片 | ID 數 | 代表產品 | 狀態 |
|---|:---:|---|---|
| RTL8188EU | 15 | Edimax EW-7811Un V2、TP-Link TL-WN722N v2 與 TL-WN727N v5.21、ASUS USB-N10 Nano B1、D-Link DWA-121/123/125 | ✅ 已實測：Edimax EW-7811Un V2 |
| RTL8192EU | 4 | TP-Link TL-WN822N v4、D-Link DWA-131 rev E1 | 上游支援 |
| RTL8723AU | 3 | Realtek 通用 ID | 上游支援 |
| RTL8723BU | 2 | Edimax `7392:a611`（僅 Wi-Fi，未啟用藍牙） | 上游支援 |
| RTL8188FU | 1 | Realtek 通用 ID | 上游支援 |

<details>
<summary><b>完整 USB ID 清單</b></summary>

| USB ID | 晶片 | 產品 |
|---|---|---|
| `0bda:8724` | RTL8723AU | Realtek 通用 |
| `0bda:1724` | RTL8723AU | Realtek 通用 |
| `0bda:0724` | RTL8723AU | Realtek 通用 |
| `0bda:818b` | RTL8192EU | Realtek 通用 |
| `2357:0108` | RTL8192EU | TP-Link TL-WN822N v4 |
| `2001:3319` | RTL8192EU | D-Link DWA-131 rev E1 |
| `2357:0109` | RTL8192EU | TP-Link |
| `0bda:b720` | RTL8723BU | Realtek 通用 |
| `7392:a611` | RTL8723BU | Edimax |
| `0bda:f179` | RTL8188FU | Realtek 通用 |
| `0bda:8179` | RTL8188EU | Realtek 通用 |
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
| `7392:b811` | RTL8188EU | **Edimax EW-7811Un V2（已實測）** |
| `0bda:ffef` | RTL8188EU | Rosewill USB-N150 Nano |

產品名稱取自上游驅動程式裝置表中的註解。

</details>

**檢查網卡是否支援。** 先以 `lsusb` 取得網卡 ID（例如 `7392:b811`），再查詢模組。有輸出即表示支援：

```bash
modinfo -F alias rtl8xxxu.ko | grep -i 'v7392pB811'    # 格式為 v<廠商>p<產品>；請改用實際的 .ko 路徑
```

**不在本專案範圍內：**

- **802.11ac 與 5 GHz 網卡**（RTL8811AU、RTL8821CU、RTL88x2BU）：`rtl8xxxu` 不支援這些晶片。其中三款網卡由 Kneron 隨附的驅動程式直接支援：TP-Link Archer T2U Nano（`2357:011e`）、TP-Link `2357:012e`、Realtek `0bda:c820`。
- **RTL8188CU 與 RTL8192CU**：上游將這些 ID 標記為未測試，因此未編入。
- **非 Realtek 晶片**（MediaTek、Atheros、Intel 等）。

## 安裝

兩種方式完成後，模組都會安裝於 `/lib/modules/$(uname -r)/extra/`，並於開機時自動載入。

### 方式 A：使用預先編譯的模組

適用於 `uname -r` 為 `6.1.0-1` 的情況。

```bash
git clone https://github.com/mintguesss/kl730-rtl8xxxu
cd kl730-rtl8xxxu
curl -LO https://github.com/mintguesss/kl730-rtl8xxxu/releases/latest/download/rtl8xxxu.ko
su -c "$PWD/install.sh $PWD/rtl8xxxu.ko"
```

### 方式 B：自行編譯

在開發板上編譯約需 10 分鐘，會下載約 130 MB，需要約 1.5 GB 可用空間。

```bash
su -c 'pacman -S --needed base-devel bc'   # 若尚未安裝編譯工具
git clone https://github.com/mintguesss/kl730-rtl8xxxu
cd kl730-rtl8xxxu
./build.sh
su -c "$PWD/install.sh"
```

### 連線至無線網路

```bash
su -c 'nmcli --ask device wifi connect "<SSID>"'
```

NetworkManager 會保存連線資訊，重新開機後自動連線。

## 安裝驗證

| 檢查項目 | 指令 | 預期結果 |
|---|---|---|
| 模組已載入 | `lsmod \| grep rtl8xxxu` | 列出 `rtl8xxxu` |
| 網路介面存在 | `ip -br link \| grep wlan` | 列出 `wlan0` |
| 韌體已載入 | `dmesg \| grep -i rtl8xxxu` | 出現 `Firmware revision …` |
| 網路連通 | `ping -I wlan0 -c 3 1.1.1.1` | 封包遺失率 0% |

## 運作原理

```mermaid
flowchart LR
    A["Linux 6.1.170<br/>（kernel.org，sha256 驗證）"] --> C
    B["/proc/config.gz<br/>（原廠核心設定）"] --> C
    C["準備好的核心樹<br/>版本字串 = 6.1.0-1"] --> E
    D["v6.3 rtl8xxxu<br/>＋ 6.1 相容 patch"] --> E
    E["rtl8xxxu.ko"] --> F{"vermagic 與<br/>符號檢查"}
    F --> G["/lib/modules/6.1.0-1/extra<br/>開機自動載入"]
```

核心模組在核心內部執行，其使用的所有資料結構都必須與核心完全一致。`build.sh` 從三個面向重現原廠核心的編譯環境：

1. **相同的原始碼**：原廠核心以 Linux 6.1.170 為基礎。腳本自 kernel.org 下載同一版本，並驗證 SHA-256。
2. **相同的設定**：以 `make olddefconfig` 套用開發板本身的 `/proc/config.gz`。與原廠設定的差異僅限 Kneron 自有的板級驅動程式，均不影響網路與 USB 的資料結構。
3. **相同的版本字串**：改寫 `SUBLEVEL` 與 `EXTRAVERSION`，使模組的 vermagic 為 `6.1.0-1 SMP preempt mod_unload aarch64`，與執行中的核心相同。

原廠核心未啟用 `CONFIG_MODVERSIONS`，也未啟用模組簽章，因此載入時唯一的檢查是 vermagic。`build.sh` 另外確認模組引用的每個符號都由執行中的核心匯出，無法載入的模組會在編譯階段就被攔下。

### 設計考量

| 決策 | 理由 |
|---|---|
| 採用 `rtl8xxxu`，不採用 staging 的 `r8188eu` | `r8188eu` 需要 `CONFIG_WIRELESS_EXT`，原廠核心未啟用。啟用此選項會改變 `struct net_device` 的配置，以此編譯的模組會破壞核心記憶體。 |
| 採用 Linux v6.3 的驅動程式 | `rtl8xxxu` 自 v6.3 起才支援 RTL8188EU。 |
| 僅一行的 patch | 6.1 與 v6.3 之間，此驅動程式依賴的 mac80211 介面只差 `ieee80211_handle_wake_tx_queue`。移除後，6.1 改走傳統的 `.tx` 路徑。詳見 [`patches/`](patches/)。 |
| 編譯時才下載原始碼 | 驅動程式自 kernel.org 下載，並以 [`driver.sha256`](driver.sha256) 驗證，本專案不包含任何複製的核心程式碼。 |
| 預設 `JOBS=2` | 連接較多 USB 裝置時，開發板曾在全速平行編譯下斷電。 |

## 參考資料

### 腳本

| 腳本 | 執行身分 | 說明 |
|---|---|---|
| `build.sh` | 一般使用者 | 編譯 `out/rtl8xxxu.ko`，並執行上述檢查 |
| `install.sh [path.ko]` | root | 安裝至 `/lib/modules/$(uname -r)/extra/`，透過 `/etc/modules-load.d/rtl8xxxu.conf` 設定開機載入，並立即載入模組 |
| `uninstall.sh` | root | 卸載並移除模組及開機設定 |

### 編譯參數

`build.sh` 讀取下列環境變數。

| 變數 | 預設值 | 說明 |
|---|---|---|
| `JOBS` | `2` | 平行編譯數 |
| `CONFIG` | 開發板上為 `/proc/config.gz`，其他環境為 `configs/kneo-pi-6.1.0-1.config` | 核心設定檔 |
| `TARGET_RELEASE` | 開發板上為 `uname -r`，其他環境為 `6.1.0-1` | 要對齊的核心版本字串 |
| `KERNEL_VERSION` | `6.1.170` | 上游核心原始碼版本 |
| `DRIVER_TAG` | `v6.3` | 驅動程式來源的核心標籤 |
| `WORK`、`OUT` | `./work`、`./out` | 工作目錄與輸出目錄 |

也可以在任何 arm64 Linux 主機上編譯。CI 即以此方式編譯：

```bash
CONFIG=configs/kneo-pi-6.1.0-1.config TARGET_RELEASE=6.1.0-1 ./build.sh
```

## 疑難排解

| 現象 | 原因與處理方式 |
|---|---|
| `module is for '…', running kernel is '…'` | 核心版本不符，請以 `./build.sh` 重新編譯。 |
| 編譯時出現大量 `modpost: "…" undefined!` 警告 | 屬正常現象。原廠未公開 `Module.symvers`，編譯完成後的符號檢查會涵蓋此部分。 |
| `depmod: WARNING: could not open modules.order` | 不影響使用。原廠核心的模組存放於 `/lib/modules` 以外的位置。 |
| `dmesg` 出現 `This Realtek USB WiFi dongle (…) is untested!` | 僅為提示訊息。上游對所有 RTL8188EU 網卡都會顯示此訊息。 |
| `regulatory.db failed with error -2` | 未安裝 `wireless-regdb`。核心改用全球通用的管制區域設定，不影響連線。 |
| 編譯或插拔裝置時開發板重新開機 | 供電不足。請改用較大的電源、移除不需要的 USB 裝置，並維持 `JOBS=2`。連接 USB 裝置前，請先關閉開發板電源。 |
| 系統走有線網路而非 Wi-Fi | 兩者同時連線時，NetworkManager 優先使用有線網路（路由 metric 100，Wi-Fi 為 600）。 |

## 限制

- **核心更新**：模組與原廠核心版本綁定。核心更新後，請重新執行 `./build.sh` 與 `install.sh`。
- **僅支援 2.4 GHz**：所有支援的晶片均為 802.11n 單頻裝置。
- **測試範圍**：目前僅 Edimax EW-7811Un V2 經實機測試。其他網卡雖由上游驅動程式支援，但尚未在本開發板上驗證。

## 參與貢獻

歡迎回報其他網卡的測試結果。請開立 issue 並附上下列資訊：

- `lsusb` 與 `uname -r` 的輸出
- `dmesg | grep -i rtl8xxxu` 的相關內容
- 是否能成功連線並傳輸資料

確認可用的網卡將加入相容性列表。

## 授權

本專案採用 [GNU General Public License v2.0](LICENSE) 授權，與 Linux 核心及 `rtl8xxxu` 驅動程式相同。

`rtl8xxxu` 由 Jes Sorensen 與 Linux 無線社群開發。本專案僅包含編譯工具與相容性 patch。
