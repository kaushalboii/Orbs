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
  <a href="https://github.com/kaushalboii/Orbs/releases">Download v1.0.3 DMG</a> ·
  <a href="INSTALL.md">Install Guide</a> ·
  <a href="RELEASE_NOTES.md">Release Notes</a> ·
  <a href="#verification">Verification</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/version-1.1.0-111111?style=flat-square" alt="v1.0.3" />
  <img src="https://img.shields.io/badge/hotkey-%E2%8C%83%E2%8C%98O%20Global-222222?style=flat-square" alt="Global Hotkey" />
  <img src="https://img.shields.io/badge/Liquid%20Glass-macOS%2026%20Native-333333?style=flat-square" alt="Liquid Glass" />
  <img src="https://img.shields.io/badge/Swift-6%20Strict%20Concurrency-444444?style=flat-square" alt="Swift 6" />
  <img src="https://img.shields.io/badge/tests-27%2F27%20passed-555555?style=flat-square" alt="31/31 tests passed" />
</p>

---

<p align="center">
  <img src="docs/assets/orbs-hero-light.png" alt="Orbs Pure Liquid Glass — Light Appearance" width="100%" />
</p>

<p align="center">
  <img src="docs/assets/orbs-hero-dark.png" alt="Orbs Pure Liquid Glass — Dark Appearance" width="100%" />
</p>

---

## Highlights in v1.0.3

- **100% Pure Liquid Glass Everywhere:** Center orb, radial slices, dismiss `×` button, action pills, error badge, options popover, and onboarding card all render in native macOS 26 `glassEffect(.clear.interactive())` / `.regular` with caustic specular rim highlights (plus a graceful `NSVisualEffectView` fallback on macOS 14–15).
- **Summon Over Any App with `⌃⌘O`:** Zero-permission Carbon `RegisterEventHotKey` toggles the floating Orbit overlay right at your cursor — even over full-screen Spaces — and lets you drag it anywhere freely.
- **First-Run Allotted Save Folder Setup:** Choose your default output folder once on first launch: **`~/Downloads/Orbs`** (auto-created), **`Same as Source`**, or **any custom folder** on your Mac. Change it anytime from the Options popover or the Menu Bar Extra.
- **Exact Polar Hit-Testing:** Curved annular slices (`innerRadius: 82pt`, `outerRadius: 158pt`) hit-tested with `atan2` + `hypot`, lifted outward on hover with subtle trackpad haptics.
- **100% Offline & Zero Dependencies:** Built exclusively on Apple's `ImageIO`, `CoreGraphics`, `PDFKit`, `UniformTypeIdentifiers`, `Carbon`, and `AppKit`.
- **No Developer Account Required:** Ad-hoc signed (`CODE_SIGN_IDENTITY="-"`), verified with `codesign --verify --deep --strict`, and packaged into `Orbs-1.0.3.dmg`.

---

## First-Run Setup & Global Orbit

<p align="center">
  <img src="docs/assets/orbs-onboarding-glass.png" alt="Orbs First-Run Liquid Glass Setup Card" width="96%" />
</p>

---

## Explicit State Machine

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
| Summon / Hide Orbit over **any app** | **`⌃⌘O`** (`Control + Command + O`) |
| Move floating Orbit anywhere | Drag the center orb |
| Open file picker | Click idle orb or **`⌘O`** |
| Convert immediately | Click any slice **or** drag file onto slice & release |
| Quick Options & Save Location | Click bottom pill (`85% · Original`), right-click, or Menu Bar Extra |
| Cancel batch / Reset orb | **`Esc`** or click **`×`** |

---

## Supported Formats (Verified on macOS 26.2)

| Format | UTI | Native Encode (macOS 26.2) | Lossy Quality | Alpha Handling |
| --- | --- | :---: | :---: | --- |
| **PNG** | `public.png` | Available | — | Preserved |
| **JPG** | `public.jpeg` | Available | Yes (`85%` default) | White matte composite |
| **WEBP** | `org.webmproject.webp` | Unavailable *(gracefully flagged)* | Yes | Read supported; no ImageIO WebP encoder on macOS 26.2 |
| **HEIC** | `public.heic` | Available | Yes (`85%` default) | Preserved |
| **TIFF** | `public.tiff` | Available | — | Preserved |
| **BMP** | `com.microsoft.bmp` | Available | — | White matte composite |
| **GIF** | `com.compuserve.gif` | Available | — | Indexed |
| **PDF** | `com.adobe.pdf` | Available | — | Aspect-fitted single page + PDF→PNG |

---

## Architecture

```mermaid
flowchart LR
    HK["GlobalHotKey (⌃⌘O Carbon)"] --> AD["OrbsAppDelegate + MenuBarExtra"]
    AD --> FGW["FloatingGlassWindow (Full-Screen Overlay NSPanel)"]
    FGW --> OHV["OrbHubView"]
    OHV --> OGV["OnboardingGlassView (First-Run Folder Setup)"]
    OHV --> COV["CenterOrbView"]
    OHV --> RWV["RadialWheelView (atan2 / hypot)"]
    OHV --> OPV["OptionsPopoverView"]
    OHV --> CM["ConversionManager (@Observable)"]
    CM --> PREF["AppPreferences (Allotted Folder + Cursor Mode)"]
    CM --> CR["ConversionRegistry (UTType)"]
    CR --> ICP["ImageConverterPlugin (ImageIO · CoreGraphics · PDFKit)"]
```

---

## Build, Sign & Install (Zero Developer Account)

```bash
git clone https://github.com/kaushalboii/Orbs.git
cd Orbs
chmod +x build_and_package.sh
VERSION=1.0.3 ./build_and_package.sh
cp -R dist/Orbs.app /Applications/
xattr -cr /Applications/Orbs.app
```

See [INSTALL.md](INSTALL.md) for the GUI **Privacy & Security → Open Anyway** trust flow.

---

## Verification

Verified on **macOS 26.2 (25C56)** · **Xcode 26.4** · **Swift 6.3 (`arm64`)**:

- **Build:** `Release` configuration, Swift 6 strict concurrency, zero errors.
- **Signature:** `codesign --verify --deep --strict --verbose=2 dist/Orbs.app` → `valid on disk`, `satisfies its Designated Requirement`.
- **DMG Artifact:** `dist/Orbs-1.0.3.dmg` (`1.0 MB`)
  - **SHA-256:** `18585a2e478108354de7965e6c0ed5a2a6c55c0b4ca701fb8473d050cb71bac9`
- **Smoke Test:** Launched `dist/Orbs.app` cleanly and exited gracefully.
- **Engine Suite (`scripts/verify_engine.swift`):** **31 / 31 passed** (format matrix, white alpha matte, Display P3, EXIF orientation swap & keep/strip, resize presets `75%`/`50%`/`1080p`, collision-safe naming, empty/corrupted errors, `PDF→PNG` roundtrip, uniform format hiding, and allotted custom output folder saving).

---

## License

Released under the [MIT License](LICENSE) by [kaushalboii](https://github.com/kaushalboii).
