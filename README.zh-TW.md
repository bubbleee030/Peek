<div align="center">

<img src="docs/images/logo.png" width="128" alt="Peek 圖示">

# Peek

### 按一下空白鍵，就能看到檔案夾和壓縮檔*裡面*有什麼。

在 Finder 用「快速查看」看檔案夾或 `.zip` 時，macOS 只會顯示一個大圖示。
裝了 **Peek**，按下**空白鍵**就會列出裡面的檔案。

[English](README.md) · **繁體中文**

[![下載](https://img.shields.io/badge/%E4%B8%8B%E8%BC%89-Peek%202.0.0-007AFF?style=for-the-badge&logo=apple&logoColor=white)](https://github.com/bubbleee030/Peek/releases/latest)
&nbsp;
![平台](https://img.shields.io/badge/macOS-13%2B-000000?style=for-the-badge&logo=apple&logoColor=white)
![權限](https://img.shields.io/badge/%E9%9A%B1%E7%A7%81%E6%AC%8A%E9%99%90-%E4%B8%8D%E9%9C%80%E8%A6%81-2EA44F?style=for-the-badge)

<img src="docs/images/demo.zh-TW.gif" width="780" alt="在 Finder 選取檔案夾後按空白鍵，Peek 列出內容、展開子檔案夾，再用方向鍵查看兩個壓縮檔">

</div>

---

## 功能

| | |
|---|---|
| **檔案夾** | 顯示 Finder 的圖示、檔案大小和日期，檔案夾排在前面，子檔案夾可以直接展開。 |
| **壓縮檔** | 支援 `.zip`、`.zipx`、`.tar`、`.tar.gz`、`.tar.xz`、`.tar.bz2`、`.7z`、`.iso`，以及單一檔案的 `.gz`、`.xz`、`.bz2`。**不必解壓縮**，就能照檔案夾層級查看。`.rar` 也已加入，但還沒測試過。 |
| **舊壓縮檔** | 舊版 Windows 壓縮檔裡的 Big5、Shift-JIS、GB18030 和 EUC-KR 檔名能正常顯示，不再是亂碼。 |
| **損壞的壓縮檔** | 列出還讀得到的內容，並註明清單不完整。 |
| **原生體驗** | Peek 是「快速查看」延伸功能，空白鍵、方向鍵和視窗都由 macOS 處理。 |
| **隱私** | 不需要「輔助使用」、「自動化」或「完全取用磁碟」權限。在沙盒中執行，也不會常駐背景。 |

---

## 下載與安裝

1. **[⬇️ 下載最新版本](https://github.com/bubbleee030/Peek/releases/latest)**，打開 `.dmg`，把 **Peek** 拖進「應用程式」。
2. 打開 Peek 一次。Peek **沒有經過 Apple 公證**，第一次打開會被 macOS 擋下。請到**系統設定 → 隱私權與安全性**，往下捲動並按一下**強制打開**。macOS 13 和 14 也可以在 Peek 上按右鍵，再選**打開**。
3. 在 Finder 選取檔案夾或壓縮檔，按下**空白鍵**。

**還是只看到大圖示？** 到**系統設定 → 一般 → 登入項目與延伸功能 → 快速查看**，把 **Peek** 打開。

### 從 Peek 1 更新

請先結束 Peek 1 再換成新版。Peek 2 用不到 Peek 1 的權限，可以到**隱私權與安全性**，把 Peek 從**輔助使用**（macOS 27.3 起改名為**覆蓋系統與App防護**）和**自動化**移除。

預覽視窗改由 macOS 處理，所以選單列圖示、縮放效果開關和「用方向鍵捲動預覽」模式都已移除。

---

## 使用前請留意

- 檔案夾的總大小只計算第一層的檔案，不包含子檔案夾。
- `.tar.gz` 這類壓縮檔要先解壓縮才能列出內容，所以 Peek 讀取約 3 秒後就會停止，先顯示讀到的部分。
- 不支援 `.zst`，因為 macOS 沒有內建沙盒 App 能用的解碼器。

---

## 從原始碼編譯

**需要：** macOS 13 以上、Xcode 16 以上，以及 [XcodeGen](https://github.com/yonaskolb/XcodeGen)（`brew install xcodegen`）。

```bash
git clone https://github.com/bubbleee030/Peek.git
cd Peek

# 執行核心測試
cd PeekCore && swift test && cd ..

# 產生 Xcode 專案並打開
cd App && xcodegen generate && open Peek.xcodeproj
# 在 Xcode 的 Signing & Capabilities 為兩個 target 選擇 Team，再按 ⌘R。
```

---

## 運作方式

- **`PeekCore`**（Swift 套件）：有單元測試的核心。`FolderSource` 讀取檔案夾，`ArchiveSource` 透過系統的 `libarchive` 列出壓縮檔內容，`NameDecoder` 處理不是 Unicode 的檔名。
- **`App/PeekQuickLook`**：「快速查看」預覽延伸功能，清單用 SwiftUI 製作。
- **`App/Peek`**：用來安裝延伸功能的小 App，也說明如何開啟它。

Peek 1 用的是攔截空白鍵的做法，設計筆記放在 [`docs/superpowers/`](docs/superpowers/)（英文）。

---

<div align="center">
<sub>Peek 與 Apple 無關。Quick Look 和 Finder 是 Apple Inc. 的商標。</sub>
</div>
