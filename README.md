<p align="center">
  <img src="docs/assets/orbs-icon.png" width="112" height="112" alt="Orbs App Icon" />
</p>

<h1 align="center">Orbs</h1>

<p align="center">
  <strong>Drop. Aim. Convert.</strong><br />
  A 100% offline, ultra-minimal macOS file &amp; image converter built around a single radial-wheel interface with native <strong>Liquid Glass</strong> aesthetics.
</p>

<p align="center">
  <a href="https://kaushalboii.github.io/Orbs/">Live Interactive Web App</a> ·
  <a href="https://github.com/kaushalboii/Orbs/releases">Download DMG</a> ·
  <a href="INSTALL.md">Install Guide</a> ·
  <a href="#architecture">Architecture</a> ·
  <a href="#verification">Verification</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14.0%2B%20%7C%2026%20Liquid%20Glass-111111?style=flat-square" alt="macOS 14.0+ | 26 Liquid Glass" />
  <img src="https://img.shields.io/badge/Swift-6%20Strict%20Concurrency-222222?style=flat-square" alt="Swift 6" />
  <img src="https://img.shields.io/badge/Offline-100%25%20Local-333333?style=flat-square" alt="100% Offline" />
  <img src="https://img.shields.io/badge/Dependencies-Zero-444444?style=flat-square" alt="Zero Dependencies" />
  <img src="https://img.shields.io/badge/Signing-Ad--Hoc%20(%E2%80%94)-555555?style=flat-square" alt="Ad-Hoc Signed" />
  <img src="https://img.shields.io/badge/License-MIT-666666?style=flat-square" alt="MIT License" />
</p>

---

<p align="center">
  <img src="docs/assets/orbs-hero-dark.png" alt="Orbs Radial Wheel — Dark Appearance" width="100%" />
</p>

<p align="center">
  <img src="docs/assets/orbs-hero-light.png" alt="Orbs Radial Wheel — Light Appearance" width="100%" />
</p>

---

## Why Orbs?

Most file converters bury simple tasks under noisy toolbars, subscriptions, cloud upload queues, or Electron bloat. **Orbs** strips conversion down to one tactile gesture: **drop files onto a floating glass orb, sweep onto a radial slice, and release.**

- **100% Offline & Private** — Zero network calls, zero cloud uploads, zero telemetry, zero external libraries. Powered exclusively by Apple's `ImageIO`, `CoreGraphics`, `PDFKit`, `UniformTypeIdentifiers`, and `AppKit`.
- **Native macOS Liquid Glass** — Uses macOS 26's native `glassEffect(_:in:)` & `GlassEffectContainer` APIs with a graceful `NSVisualEffectView` (`.hudWindow` / `.popover`, `.behindWindow`) + `.ultraThinMaterial` fallback on macOS 14–15.
- **Exact Trigonometric Radial Wheel** — Every annular slice is hit-tested in polar coordinates (`atan2` + `hypot`) with smooth spring physics (`response: 0.36, dampingFraction: 0.78`), outward hover lift, and trackpad haptics (`NSHapticFeedbackManager`).
- **Two Interaction Workflows** — Click any slice to convert immediately, **or** drag files directly over a slice and release.
- **Color, Orientation & Alpha Safety** — Preserves Display P3 / sRGB color profiles and EXIF orientation, composites transparent sources (`PNG`/`TIFF`) cleanly onto white for opaque outputs (`JPG`/`BMP`), and never overwrites existing files (`photo.jpg`, `photo 2.jpg`, …).
- **No Developer Account Required** — Compiles, ad-hoc signs (`CODE_SIGN_IDENTITY="-"`), verifies, and packages into a standalone `.dmg` right out of the box.

---

## State Machine & Visual Tour

The entire interface is driven by an explicit Swift enum state machine:

```
idle → hoveringFiles → ready(files) → converting(progress) → completed(results) | error(message)
```

### Dark Appearance
![Orbs State Machine — Dark Appearance](docs/assets/orbs-states-dark.png)

### Light Appearance
![Orbs State Machine — Light Appearance](docs/assets/orbs-states-light.png)

### Quick-Access Options Popover
Click the minimal pill beneath the expanded wheel (or right-click) to adjust **Quality** (lossy formats, default `85%`), **Resize** (`Original`, `75%`, `50%`, `1080p`), and **Metadata** (`Keep EXIF` / `Strip EXIF`).

<p align="center">
  <img src="docs/assets/orbs-options-popover.png" alt="Orbs Radial Wheel and Minimal Options Popover" width="88%" />
</p>

---

## Supported Formats (Verified on macOS 26.2)

Encoder availability is probed dynamically at runtime via `CGImageDestinationCopyTypeIdentifiers()`. Uniform single-format drops automatically hide redundant self-conversion slices.

| Format | UTI | Native Encode (macOS 26.2) | Lossy Quality | Alpha Handling | Notes |
| --- | --- | :---: | :---: | :---: | --- |
| **PNG** | `public.png` | Available | — | Preserved | Lossless raster |
| **JPG** | `public.jpeg` | Available | Yes (`85%` default) | White matte composite | Compact photo |
| **WEBP** | `org.webmproject.webp` | Unavailable *(gracefully flagged)* | Yes | Preserved | Read supported; ImageIO lacks WebP encoder on macOS 26.2 |
| **HEIC** | `public.heic` | Available | Yes (`85%` default) | Preserved | Apple HEIF |
| **TIFF** | `public.tiff` | Available | — | Preserved | Archival raster |
| **BMP** | `com.microsoft.bmp` | Available | — | White matte composite | Uncompressed bitmap |
| **GIF** | `com.compuserve.gif` | Available | — | Indexed | Graphics interchange |
| **PDF** | `com.adobe.pdf` | Available | — | White page fit | Native `CoreGraphics` / `PDFKit` page layout + PDF→Image |

> **Honest Native-Only Behavior:** Because Orbs strictly refuses external third-party dependencies, `WEBP` encoding is checked dynamically at runtime. On macOS versions whose `ImageIO` does not expose a WebP destination, the slice remains cleanly dimmed with an `N/A` label and throws `ConversionError.formatUnavailable` if invoked directly — never crashing.

---

## Interactive Web Companion (GitHub Pages)

Try the radial-wheel experience directly in your browser — **100% client-side, zero uploads** (powered by HTML5 Canvas for real PNG / JPG / WEBP / BMP downloads):

**[Open Live Orbs Web App → https://kaushalboii.github.io/Orbs/](https://kaushalboii.github.io/Orbs/)**

---

## Architecture

Orbs separates UI, windowing, and conversion engines behind a protocol-oriented registry keyed by `UTType`. Dropping in future categories (**Audio**, **Video**, **Documents**, **Archives**) requires **zero UI rewrites**.

```mermaid
flowchart LR
    subgraph Window["Window Layer (AppKit Bridge)"]
        FGW["FloatingGlassWindow (NSPanel)"]
        H["Haptics (NSHapticFeedbackManager)"]
    end

    subgraph Views["Views (SwiftUI + Liquid Glass)"]
        OHV["OrbHubView"]
        COV["CenterOrbView (132pt Hub)"]
        RWV["RadialWheelView (Polar Hit-Test)"]
        OPV["OptionsPopoverView"]
    end

    subgraph State["Coordinator (@MainActor @Observable)"]
        CM["ConversionManager"]
        OS["OrbState Machine"]
    end

    subgraph Engine["Extensible Engine (Swift 6 Concurrency)"]
        CR["ConversionRegistry (keyed by UTType)"]
        CP["ConversionPlugin Protocol"]
        ICP["ImageConverterPlugin"]
        FW["ImageIO · CoreGraphics · PDFKit"]
    end

    FGW --> OHV
    OHV --> COV
    OHV --> RWV
    OHV --> OPV
    OHV --> CM
    CM --> OS
    CM --> H
    CM -->|"TaskGroup + autoreleasepool"| CR
    CR --> CP
    CP -.-> ICP
    ICP --> FW
```

### Project Structure

```text
Orbs/
├── Orbs.xcodeproj/                # Xcode project (Swift 6, ad-hoc signing, macOS 14+)
├── Orbs/
│   ├── OrbsApp.swift              # App entry point, ⌘O / Esc menu commands, panel lifecycle
│   ├── Models/
│   │   ├── FileItem.swift         # Sendable file metadata + thumbnail bytes
│   │   ├── ConversionFormat.swift # MVP formats, UTType mapping, dynamic ImageIO check
│   │   ├── ConversionOptions.swift# Quality, ResizePreset (Original/75%/50%/1080p), EXIF
│   │   └── OrbState.swift         # Explicit state machine, progress & result models
│   ├── Engine/
│   │   ├── ConversionPlugin.swift # ConversionPlugin protocol + UTType ConversionRegistry
│   │   ├── ImageConverterEngine.swift # ImageIO + CoreGraphics + PDFKit pipeline
│   │   └── ConversionManager.swift# @Observable coordinator, TaskGroup, cancellation
│   ├── Views/
│   │   ├── OrbHubView.swift       # Root view, drop delegate, pills, error badge
│   │   ├── RadialWheelView.swift  # SliceShape, atan2/hypot hit-test, GlassEffectContainer
│   │   ├── CenterOrbView.swift    # 132pt orb across every state + progress/checkmark
│   │   └── OptionsPopoverView.swift # Quality slider, resize picker, EXIF toggle
│   ├── Window/
│   │   ├── FloatingGlassWindow.swift # Borderless non-activating NSPanel + glass bridge
│   │   └── Haptics.swift          # Throttled trackpad alignment haptics
│   └── Resources/
│       ├── Info.plist
│       └── Assets.xcassets/       # Monochrome AppIcon (16px–1024px) & AccentColor
├── docs/                          # GitHub Pages interactive website + showcase assets
├── scripts/
│   ├── generate_icon.swift        # Pure CoreGraphics icon generator
│   ├── render_screenshots.swift   # Dark/Light state showcase renderer
│   └── verify_engine.swift        # End-to-end conversion test suite
├── build_and_package.sh           # Zero-account ad-hoc build + codesign + DMG script
├── INSTALL.md                     # Drag-to-Applications & Gatekeeper trust guide
└── RELEASE_NOTES.md               # Verified v1.0.0 release summary
```

---

## Build, Sign & Install (No Developer Account)

```bash
git clone https://github.com/kaushalboii/Orbs.git
cd Orbs
chmod +x build_and_package.sh
./build_and_package.sh
cp -R dist/Orbs.app /Applications/
```

If macOS displays a Gatekeeper warning on first launch for the ad-hoc signed bundle, clear the quarantine attribute safely:

```bash
xattr -cr /Applications/Orbs.app
```

Or click **Open Anyway** under **System Settings → Privacy & Security**. See [INSTALL.md](INSTALL.md) for full details.

---

## Keyboard & Interaction Shortcuts

| Action | Shortcut / Gesture |
| --- | --- |
| Open file picker | Click idle orb or **`⌘O`** |
| Convert immediately | Click any wheel slice **or** drag file onto slice & release |
| Open quick options | Click bottom pill (`85% · Original`) or right-click |
| Cancel running batch | Click orb or press **`Esc`** |
| Close popover / Reset orb | Press **`Esc`** or click tiny **`×`** badge |
| Reveal outputs | Click **Reveal in Finder** pill after completion |

---

## Verification

Compiled and verified on **macOS 26.2 (25C56)** with **Xcode 26.4 / Swift 6.3 (`arm64`)**:

- **Build:** `Release` configuration, Swift 6 strict concurrency, **zero errors**, standalone `dist/Orbs.app` (`com.kaushalboii.orbs`).
- **Signing:** Ad-hoc signed (`codesign --force --deep --sign -`), verified with `codesign --verify --deep --strict --verbose=2` (`valid on disk`, `satisfies its Designated Requirement`).
- **Package:** `dist/Orbs-1.0.0.dmg` (1.0 MB, `UDZO` compressed with `/Applications` symlink).
  - **SHA-256:** `da6b6683aebf63b27c5199fb9b7c7a51bfb99b56f195a33ef6ca0f5535cb146c`
- **Smoke Test:** App launches cleanly, floats transparently above the desktop, registers under `Orbs.app/Contents/MacOS/Orbs`, and exits gracefully.
- **Automated Engine Suite (`scripts/verify_engine.swift`):** **26 / 26 checks passed**:
  - Format inspection & thumbnail generation (`PNG`, `JPG`, `PDF`)
  - Transparent Display P3 `PNG` → `JPG`, `HEIC`, `TIFF`, `BMP`, `GIF`, `PDF`
  - Pure white alpha compositing `(255, 255, 255)` for `JPG` & `BMP`
  - Graceful `ConversionError.formatUnavailable` handling for `WEBP`
  - EXIF orientation swap detection (`400×800`) & physical pixel baking when stripping EXIF
  - Metadata preservation (`Keep EXIF`) vs removal (`Strip EXIF`)
  - Resize presets (`75%` → `2880×1620`, `50%` → `1920×1080`, `1080p` → `1920×1080`)
  - Collision-safe naming (`name.ext`, `name 2.ext`, `name 3.ext`)
  - Zero-byte & corrupted file error mapping
  - `PDF` → `PNG` roundtrip via `PDFKit`
  - Uniform single-format hiding vs mixed-batch full wheel

---

## Extending Orbs with New Plugins

Implement `ConversionPlugin` and register it in `ConversionRegistry.standard`:

```swift
public struct AudioConverterPlugin: ConversionPlugin {
    public let id = "com.kaushalboii.orbs.plugin.audio"
    public let supportedInputTypes: [UTType] = [.audio]
    public func supportedTargets(for inputType: UTType) -> [ConversionFormat] { ... }
    public func canConvert(from inputType: UTType, to targetFormat: ConversionFormat) -> Bool { ... }
    public func convert(_ context: ConversionContext) throws -> ConversionResult { ... }
}
```

---

## License

Released under the [MIT License](LICENSE). Built with zero external dependencies by [kaushalboii](https://github.com/kaushalboii).
