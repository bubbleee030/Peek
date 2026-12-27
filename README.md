<div align="center">

<img src="docs/images/logo.png" width="128" alt="Peek app icon">

# Peek

### See *inside* folders and archives — just press space.

Finder shows you a big useless icon when you Quick Look a folder or a `.zip`.
**Peek** fixes that one thing: hit **space** and get a real listing of what's
inside. Everything else still uses macOS's native Quick Look, untouched.

**English** · [繁體中文](README.zh-TW.md)

[![Download](https://img.shields.io/badge/Download-Peek%202.0.0-007AFF?style=for-the-badge&logo=apple&logoColor=white)](https://github.com/bubbleee030/Peek/releases/latest)
&nbsp;
![Platform](https://img.shields.io/badge/macOS-13%2B-000000?style=for-the-badge&logo=apple&logoColor=white)
![Permissions](https://img.shields.io/badge/Permissions-none-2EA44F?style=for-the-badge)

<img src="docs/images/demo.gif" width="780" alt="Selecting a folder in Finder and pressing space: Peek lists its contents, opens a subfolder, then the arrow keys move through two archives">

</div>

---

## What it does

| | |
|---|---|
| **Folders** | Real Finder icons, sizes and dates, folders first. Open subfolders in place. |
| **Archives** | `.zip` · `.zipx` · `.tar` · `.tar.gz` · `.tar.xz` · `.tar.bz2` · `.7z` · `.iso`, and single `.gz` · `.xz` · `.bz2` files. Listed **without extracting**, as a folder tree. `.rar` is included but not tested yet. |
| **Older archives** | Names from older Windows zips (Big5, Shift-JIS, GB18030, EUC-KR) are decoded instead of garbled. |
| **Damaged archives** | Shows what can still be read, and says the list is incomplete. |
| **Native** | Peek is a Quick Look extension, so the space key, arrow keys and window are macOS's own. |
| **Private** | No Accessibility, Automation or Full Disk Access. Sandboxed, and nothing runs in the background. |

---

## Download & install

1. **[⬇️ Download the latest release](https://github.com/bubbleee030/Peek/releases/latest)**, open the `.dmg` and drag **Peek** into **Applications**.
2. Open Peek once. It **isn't notarized by Apple**, so macOS blocks the first launch: go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway**. On macOS 13 and 14 you can right-click Peek and choose **Open** instead.
3. Select a folder or archive in Finder and press **space**.

**Only seeing a big icon?** Turn on **Peek** in **System Settings → General → Login Items & Extensions → Quick Look**.

### Updating from Peek 1

Quit Peek 1 before replacing it. Peek 2 doesn't use the permissions Peek 1 needed, so you can remove Peek from **Privacy & Security → Accessibility** (called **System & App Protection Override** on macOS 27.3 and later) and from **Automation**.

The menu-bar icon, the zoom switch and the "arrows scroll the preview" mode are gone, because macOS now runs the preview window.

---

## Good to know

- A folder's total size covers the files directly inside it, not its subfolders.
- Compressed tarballs have to be decompressed to be listed. Peek stops after about 3 seconds and shows the first part.
- `.zst` archives aren't supported: macOS has no built-in decoder that a sandboxed app can use.

---

## Build from source

**Requirements:** macOS 13+, Xcode 16+, and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```bash
git clone https://github.com/bubbleee030/Peek.git
cd Peek

# Run the core logic tests
cd PeekCore && swift test && cd ..

# Generate the Xcode project and open it
cd App && xcodegen generate && open Peek.xcodeproj
# In Xcode: pick your Team for both targets under Signing & Capabilities, then ⌘R.
```

---

## How it works

- **`PeekCore`** (Swift package): the unit-tested core. `FolderSource` reads folders, `ArchiveSource` lists archives through the system `libarchive`, and `NameDecoder` handles names that aren't Unicode.
- **`App/PeekQuickLook`**: the Quick Look preview extension, with a SwiftUI list.
- **`App/Peek`**: a small app that carries the extension and explains how to turn it on.

Peek 1 caught the space key with an event tap instead. Its design notes are in [`docs/superpowers/`](docs/superpowers/).

---

<div align="center">
<sub>Not affiliated with Apple. “Quick Look” and “Finder” are trademarks of Apple Inc.</sub>
</div>
