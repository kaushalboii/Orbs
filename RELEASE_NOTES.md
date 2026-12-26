# Orbs v1.0.4 — Pure Native Liquid Glass, 16 Formats & Vision BG Remover

**Pure Liquid Glass. Every format. On-device background removal.**

---

## What's New in v1.0.4

- **True Pure Native macOS 26 Liquid Glass:** Removed every milky gradient fill, fake white specular `Ellipse()`, and extra manual border obscuring Apple's real `.glassEffect(.clear.interactive())`. Wrapped **both** `RadialWheelView` and `CenterOrbView` inside a single unified `GlassEffectContainer(spacing: 10)` so the wheel optically merges and morphs directly out of the glass orb.
- **16 Formats (Primary 8 + `More` Menu):**
  - **Primary Wheel:** `PNG`, `JPG`, `SVG`, `HEIC`, `AVIF`, `PDF`, `TIFF`, `ICNS`
  - **`More` Menu:** `GIF`, `BMP`, `ICO`, `WEBP` *(dynamically checked)*, `PSD`, `TGA`, `JP2`, `EXR`
  - Full `SVG` input/output, square `ICNS` (`512×512`) & `ICO` (`≤256×256`) fitting, `AVIF` native encoding!
- **On-Device Background Remover (`BackgroundRemover.swift`):** Uses Apple's **`Vision`** Neural Engine (`VNGenerateForegroundInstanceMaskRequest` + `CoreImage` `CIBlendWithMask`) — 100% offline, zero uploads, toggleable via the **`BG Off`** pill or Options popover!
- **Upgraded Live Website (`https://kaushalboii.github.io/Orbs/`):** Crisp alpine SVG wallpaper behind real cursor-tracked Liquid Glass, live **working client-side BG removal** with transparency checkerboard preview, real **SVG / ICO / BMP / PDF / PNG / JPG / WEBP** conversions, draggable desktop sample files, and `⌃⌘O` summon toggle!

---

## Verification Summary (macOS 26.2 · Xcode 26.4 · Swift 6.3 · arm64)

- ✅ `xcodebuild` `Release` build succeeded (Swift 6 strict concurrency, zero errors)
- ✅ `codesign --verify --deep --strict` passed (`valid on disk`)
- ✅ Local DMG SHA-256: `87211f947f5bae668422a8e39740f830110b703cab27d82799e1dc7ad5574874`
- ✅ **39 / 39** automated engine, format & security tests passed (`scripts/verify_engine.swift`)
- ℹ️ Build note: GitHub Actions `macos-latest` runner currently ships Xcode `< 26`, so CI builds safely use the `NSVisualEffectView` fallback; build locally with Xcode 26+ (`VERSION=1.0.4 ./build_and_package.sh`) to enable native macOS 26 `glassEffect`.
