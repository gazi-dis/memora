# Memora

**Memora** is a fast, native macOS menu bar & floating widget application for managing your **clipboard history** and **screenshot history**, complete with a **built-in text & image/screenshot editor**, **top-right copy popup & sound feedback**, **customizable global keyboard shortcuts**, **launch at login**, and **multi-language support**.

Built natively with Swift, AppKit, and SwiftUI as a **Universal Binary** supporting both **Apple Silicon (M1/M2/M3/M4 — `arm64`)** and **Intel (`x86_64`)** Macs running macOS 13.0 or later.

---

## Screenshots

### Floating Clipboard & Screenshot Widget
Quickly search, filter (**All**, **Text**, **Images & Shots**, **Pinned**), pin, copy, or open items in the editor from anywhere using `⌘⇧V`.

<p align="center">
  <img src="docs/screenshots/widget-history.png" alt="Memora Floating Widget History" width="46%" />
  &nbsp;&nbsp;
  <img src="docs/screenshots/widget-pinned.png" alt="Memora Floating Widget Pinned Filter" width="46%" />
</p>

### Built-in Image & Text Editors
Annotate screenshots with **Pen**, **Highlight**, **Arrow**, **Rectangle**, **Circle**, **Text**, **Blur** (redaction), and **Crop**, or transform copied text (**UPPER**, **lower**, **Trim**, **Format JSON**) and copy or save back to history in one click.

<p align="center">
  <img src="docs/screenshots/editor-image.jpg" alt="Memora Image and Screenshot Editor" width="54%" />
  &nbsp;&nbsp;
  <img src="docs/screenshots/editor-text.png" alt="Memora Text Editor" width="42%" />
</p>

### Settings, Notifications & Global Shortcuts
Configure language, launch at login, separate copy notifications (top-right popup & sound effect for text/images), and custom global keyboard shortcuts.

<p align="center">
  <img src="docs/screenshots/settings-general.png" alt="Memora General Settings" width="31%" />
  &nbsp;
  <img src="docs/screenshots/settings-notifications.png" alt="Memora Notification Settings" width="31%" />
  &nbsp;
  <img src="docs/screenshots/settings-shortcuts.png" alt="Memora Shortcut Settings" width="31%" />
</p>

---

## Features

- **Universal Binary (`arm64` + `x86_64`)**: Runs natively on both Apple Silicon and Intel Macs with minimal memory footprint.
- **Clipboard History**:
  - Automatically records copied text and images from any application.
  - Instant search, category filters (**All**, **Text**, **Images & Shots**, **Pinned**), and pin/favorite support.
  - Persistent local storage in `~/Library/Application Support/Memora/`.
  - One-click copy back to clipboard.
- **Screenshot History**:
  - Automatically detects and archives macOS screenshots (including custom `com.apple.screencapture` locations, Desktop, and `~/Pictures/Screenshots`).
  - Quick capture actions directly from the menu bar, floating widget, or global shortcut (Area & Fullscreen).
- **Copy Popup & Sound Feedback**:
  - Displays a sleek non-intrusive popup in the top-right corner and plays a short copy sound effect when text or images are copied.
  - Independently toggleable in **Settings → Notifications** for text, images/screenshots, popup, and sound.
- **Floating Quick-Access Widget**:
  - Frosted-glass floating HUD (`NSPanel`) accessible from any Space or full-screen app via a global shortcut.
  - Press `Esc` or click outside to dismiss.
- **Built-in Editor**:
  - **Text Editor**: Edit copied snippets, transform case (`UPPER` / `lower`), trim whitespace, format JSON, view character/line counts, save back to history, or copy immediately.
  - **Screenshot & Image Editor**: Annotate with **Pen**, **Highlighter**, **Arrow**, **Rectangle**, **Circle**, **Text**, **Blur/Pixelate** (redact sensitive info), and **Crop**. Supports custom colors, stroke sizes, Undo/Clear, **Copy to Clipboard**, **Save to History**, and **Export PNG**.
- **Customizable Global Shortcuts**:
  - Record your own key combinations directly in **Settings → Shortcuts** (no Accessibility permission required).
  - Default shortcuts:
    - Toggle Floating Widget: `⌘⇧V`
    - Capture Area Screenshot: `⌥⇧S`
    - Open Editor (Latest Item): `⌘⇧E`
- **Launch at Login**:
  - Enable automatic startup on login via **Settings → General** (managed via `~/Library/LaunchAgents/com.gazi.memora.plist`).
- **Multi-Language Interface**:
  - Default language is **English**, with instant switching in Settings across 10 widely used languages:
    `English`, `Türkçe`, `Deutsch`, `Français`, `Español`, `Português`, `Русский`, `العربية`, `日本語`, `简体中文`.

---

## Installation (DMG)

1. Download **`Memora-1.0.0-universal.dmg`** directly from this repository ([Memora-1.0.0-universal.dmg](Memora-1.0.0-universal.dmg)) or the [GitHub Releases](https://github.com/gazi-dis/memora/releases) page.
2. Open the `.dmg` file and drag **Memora.app** into **Applications**.
3. Launch **Memora** from Applications. *(If macOS Gatekeeper warns about an unsigned/ad-hoc app on first launch, right-click `Memora.app` → **Open**, or run `xattr -cr /Applications/Memora.app`.)*

---

## Building from Source (Universal Binary & DMG)

### Requirements
- macOS 13.0+
- Xcode Command Line Tools (`xcode-select --install`) or Xcode

### Build `Memora.app` & `.dmg`

```bash
git clone https://github.com/gazi-dis/memora.git
cd memora
chmod +x build.sh scripts/create_dmg.sh
./build.sh
./scripts/create_dmg.sh
```

- `./build.sh` compiles both `arm64` and `x86_64` release binaries, merges them with `lipo` into a Universal Binary, generates `AppIcon.icns`, bundles `build/Memora.app`, and ad-hoc signs it.
- `./scripts/create_dmg.sh` packages `build/Memora.app` into `Memora-1.0.0-universal.dmg` with a `SHA256SUMS.txt` checksum file.

You can verify the Universal Binary architectures with:

```bash
lipo -info build/Memora.app/Contents/MacOS/Memora
# Architectures in the fat file: ... are: x86_64 arm64
```

---

## Project Structure

```text
memora/
├── Package.swift
├── build.sh
├── LICENSE
├── README.md
├── Memora-1.0.0-universal.dmg
├── SHA256SUMS.txt
├── docs/
│   └── screenshots/
├── Resources/
│   └── Info.plist
├── scripts/
│   ├── create_dmg.sh
│   └── generate_icon.swift
└── Sources/
    └── Memora/
        ├── MemoraApp.swift
        ├── Models/
        ├── Services/
        └── Views/
            ├── About/
            ├── Editor/
            ├── FloatingWidget/
            └── Settings/
```

---

## Contact & Links

- **GitHub**: [https://github.com/gazi-dis/memora](https://github.com/gazi-dis/memora)
- **Developer Email**: [gazidis60@gmail.com](mailto:gazidis60@gmail.com)

---

## License

MIT License — see [LICENSE](LICENSE) for details.
