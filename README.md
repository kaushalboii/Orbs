<p align="center">
  <img src="docs/assets/orbs-icon.png" width="112" height="112" alt="Orbs App Icon" />
</p>

<h1 align="center">Orbs</h1>

<p align="center">
  <strong>Weightless. Pure Liquid Glass.</strong><br />
  A 100% offline, ultra-minimal macOS file &amp; image converter you can summon over <em>any</em> app with <strong>⌃⌘O</strong>.
</p>

<p align="center">
  <a href="https://kaushalboii.github.io/Orbs/">Live Interactive Web App</a> ·
  <a href="https://github.com/kaushalboii/Orbs/releases/tag/v1.0.19">Download v1.0.19 DMG</a> ·
  <a href="INSTALL.md">Install Guide</a> ·
  <a href="RELEASE_NOTES.md">Release Notes</a> ·
  <a href="SECURITY.md">Security</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/version-1.0.19-111111?style=flat-square" alt="v1.0.19" />
  <img src="https://img.shields.io/badge/arch-Universal%20arm64%20%2B%20x86__64-222222?style=flat-square" alt="Universal Binary" />
  <img src="https://img.shields.io/badge/hotkey-%E2%8C%83%E2%8C%98O%20Global-333333?style=flat-square" alt="Global Hotkey" />
  <img src="https://img.shields.io/badge/Liquid%20Glass-macOS%2026%20Native-444444?style=flat-square" alt="Liquid Glass" />
  <img src="https://img.shields.io/badge/tests-39%2F39%20passed-555555?style=flat-square" alt="39/39 tests passed" />
</p>

---

<p align="center">
  <img src="docs/assets/orbs-hero-light.png" alt="Orbs Pure Liquid Glass — Light Appearance" width="100%" />
</p>

<p align="center">
  <img src="docs/assets/orbs-hero-dark.png" alt="Orbs Pure Liquid Glass — Dark Appearance" width="100%" />
</p>

---

## Highlights in v1.0.19

- **True Native macOS 26 Liquid Glass (`Glass.regular`):** Renders Apple's signature Liquid Glass via `NSHostingController` inside a unified `GlassEffectContainer` — zero nested/double-stacked glass, zero milky fills. Graceful `NSVisualEffectView` fallback on macOS 14–15, plus **Low-Power Glass** (also auto-honors macOS **Low Power Mode** & **Reduce Transparency**).
- **Universal Binary (Apple Silicon + Intel):** Native fat binary (`arm64` + `x86_64`) compiled with Xcode 26 SDK (`macosx26.5` in GitHub Releases, `macosx26.4` locally) supporting macOS 14.0+ on both Apple Silicon and Intel Macs.
- **16 Formats + On-Device Vision Background Removal:** Primary 8-slice wheel (`PNG`, `JPG`, `SVG`, `HEIC`, `AVIF`, `PDF`, `TIFF`, `ICNS`) + 8 extra formats under **`More…`** (`GIF`, `BMP`, `ICO`, `WEBP`, `PSD`, `TGA`, `JP2`, `EXR`) + local `VNGenerateForegroundInstanceMaskRequest` transparency cutout.
- **Live Customization:** Switch **Glass Style** (`Regular`, `Clear`, `Tinted`), **Orb Size** (`S`, `M`, `L`), **Idle Opacity** (`45%`–`100%`), and **Low-Power Glass** directly in **`Options…`** (and with 1:1 parity on the live website!).
- **Zero-Battery Menu-Bar Agent (`0.0% CPU` · Zero GPU Idle):** Runs quietly in the macOS Menu Bar beside Control Center (like Blip) with `LSUIElement = true`, native **Open at Login** (`SMAppService.mainApp`), and optional **Show in Dock**. When hidden, Orbs tears down its `NSHostingController` & Metal Liquid Glass surfaces completely and waits on a kernel event-driven Carbon `⌃⌘O` hotkey (zero timers, zero polling, zero GPU wakeups).
- **Privacy & Security Hardened:** Ships official `PrivacyInfo.xcprivacy` (`NSPrivacyTracking = false`, zero collected data), magic-byte header verification, decompression-bomb protection (`24,000 px` / `120 MP` / `250 MB`), traversal sanitization, bounded concurrency, and atomic temp-file writes.
- **100% Offline & Zero Developer Account:** Zero network calls, zero external dependencies, ad-hoc signed (`CODE_SIGN_IDENTITY="-"`), packaged into `Orbs-1.0.19.dmg`.

---

## First-Run Setup & State Machine

<p align="center">
  <img src="docs/assets/orbs-onboarding-glass.png" alt="Orbs First-Run Liquid Glass Setup Card" width="96%" />
</p>

```
idle → hoveringFiles → ready(files) → converting(progress) → completed(results) | error(message)
```

### Light Appearance
![Orbs State Machine — Light Appearance](docs/assets/orbs-states-light.png)

### Dark Appearance
![Orbs State Machine — Dark Appearance](docs/assets/orbs-states-dark.png)

### Options Popover
<p align="center">
  <img src="docs/assets/orbs-options-popover.png" alt="Orbs Minimal Options Popover" width="88%" />
</p>

---

## Keyboard Shortcuts & Controls

| Action | Shortcut / Gesture |
| --- | --- |
| Summon / Hide Orbs over **any app** | **`⌃⌘O`** (`Control + Command + O`) |
| Convert from clipboard / screenshot | **`⌘V`** or Menu Bar → **`Convert Clipboard`** |
| Move floating orb anywhere | Drag the center orb |
| Open file picker | Click idle orb or **`⌘O`** |
| Open files via Dock | Drag images, SVGs, or PDFs (when `Show in Dock` is enabled) |
| Convert immediately | Click any slice, drag-release, or press **`1`–`8`** |
| Copy converted result to clipboard | Click **`Copy`** or press **`⌘C`** |
| Show completed result in Finder | Click **`Show in Finder`** or press **`Return`** |
| Background removal & options | Click **`Remove Background`**, **`More`**, or **`Options`** |
| Recent outputs | Menu Bar → **`Recent`** (last 5 outputs, in-memory) |
| Cancel / Reset / Hibernate to Menu Bar | **`Esc`** or click **`×`** |

---

## Supported Formats (Verified on macOS 26.2)

| Format | UTI | Native Encode (macOS 26.2) | Lossy Quality | Alpha Handling |
| --- | --- | :---: | :---: | --- |
| **PNG** | `public.png` | Available | — | Preserved |
| **JPG** | `public.jpeg` | Available | Yes (`85%` default) | White matte composite |
| **SVG** | `public.svg-image` | Available | — | Preserved (SVG 1.1 wrap) |
| **HEIC** | `public.heic` | Available | Yes (`85%` default) | Preserved |
| **AVIF** | `public.avif` | Available | Yes (`85%` default) | Preserved |
| **PDF** | `com.adobe.pdf` | Available | — | Aspect-fitted single page + PDF→PNG |
| **TIFF** | `public.tiff` | Available | — | Preserved |
| **ICNS** | `com.apple.icns` | Available | — | Square 512px icon fitting |
| **GIF** | `com.compuserve.gif` | Available (`More…`) | — | Indexed |
| **BMP** | `com.microsoft.bmp` | Available (`More…`) | — | White matte composite |
| **ICO** | `com.microsoft.ico` | Available (`More…`) | — | Square ≤256px fitting |
| **WEBP** | `org.webmproject.webp` | Unavailable *(gracefully flagged)* | Yes | Read supported; dynamically checked via ImageIO |
| **PSD** | `com.adobe.photoshop-image` | Available (`More…`) | — | Preserved |
| **TGA** | `com.truevision.tga-image` | Available (`More…`) | — | Preserved |
| **JP2** | `public.jpeg-2000` | Available (`More…`) | Yes | White matte composite |
| **EXR** | `com.ilm.openexr-image` | Available (`More…`) | — | HDR preserved |

---

## Live Interactive Website

Try **Orbs** in your browser at **[kaushalboii.github.io/Orbs](https://kaushalboii.github.io/Orbs/)**:
- **Real SVG optical Liquid Glass lens** (`feDisplacementMap` computed via exact Snell's law bezel math) with drifting studio bokeh & calibration lines.
- **Pure monochrome white** design matching your system **Auto / Light / Dark** appearance.
- **1:1 Customization:** `Regular / Clear / Tinted` glass, `S / M / L` orb size, `Idle Opacity`, `Low-Power` mode, and `Pearl / Mist / Graphite / Obsidian` studio backdrops.
- **Working workflow:** Drag sample or real files, **`Batch (3 files)`**, live **size-savings deltas**, alpha-cutout **preview lightbox**, **`Save All Files`**, **`Welcome Window`**, **`Orbs` menu bar dropdown**, and **▶ Watch Live Tour**.

---

## Build, Sign & Install (Zero Developer Account)

```bash
git clone https://github.com/kaushalboii/Orbs.git
cd Orbs
chmod +x build_and_package.sh
./build_and_package.sh
cp -R dist/Orbs.app /Applications/
xattr -cr /Applications/Orbs.app
```

See [INSTALL.md](INSTALL.md) for the GUI **Privacy & Security → Open Anyway** trust flow.

---

## Verification

Verified on **macOS 26.2 (25C56)** · **Xcode 26.4** · **Swift 6.3** (Universal `x86_64` + `arm64`):

- **Architecture:** `lipo -info` → **`x86_64 arm64`** (fat Universal Binary).
- **Signature & Manifest:** `codesign --verify --deep --strict` → `valid on disk`; `plutil -lint` passed on bundled `PrivacyInfo.xcprivacy` and `Info.plist`.
- **Local DMG Artifact:** `dist/Orbs-1.0.19.dmg`
  - **SHA-256:** `0c6cf2dbccef69f2a64ccbc3c7a768e8753450b239474a0bebf64dd1bc7e644d`
- **GitHub Actions CI Release:** Built with **Xcode 26.6 (`macosx26.5` SDK)** — verified native macOS 26 `Glass.regular` / `Glass.clear` symbols present inside the released DMG.
- **Smoke Test:** Launched `dist/Orbs.app` cleanly and exited gracefully.
- **Engine & Security Suite (`scripts/verify_engine.swift`):** **39 / 39 passed** (all 16 formats, dynamic `WEBP` check, white alpha matte, Display P3, EXIF orientation swap & keep/strip, resize presets, collision-safe naming, `PDF→PNG`, allotted save location, traversal sanitization, `30000×30000` bomb guard, spoofed PDF magic-byte check, atomic cleanup).

---

## License

Released under the [MIT License](LICENSE) by [kaushalboii](https://github.com/kaushalboii).
