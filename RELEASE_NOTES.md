# Orbs v1.0.0 — Initial Verified Release

**Drop. Aim. Convert.**
The first standalone, verified release of **Orbs** — a 100% offline, ultra-minimal macOS file and image converter centered around a single radial-wheel interface with native macOS **Liquid Glass** aesthetics.

---

## Artifacts & Checksums

| File | Size | SHA-256 |
| --- | --- | --- |
| `Orbs-1.0.0.dmg` | 1.0 MB | `da6b6683aebf63b27c5199fb9b7c7a51bfb99b56f195a33ef6ca0f5535cb146c` |

Verify after downloading:
```bash
shasum -a 256 -c Orbs-1.0.0.dmg.sha256
```

---

## Highlights

- **Native Liquid Glass Interface:** Uses macOS 26 `glassEffect(_:in:)` and `GlassEffectContainer` with an automatic `NSVisualEffectView` (`.hudWindow` / `.popover`) + `.ultraThinMaterial` fallback for macOS 14–15.
- **Exact Polar Hit-Testing:** Curved annular slices (`innerRadius: 82pt`, `outerRadius: 158pt`) hit-tested via `atan2` + `hypot`, lifted outward on hover with subtle trackpad haptics.
- **Full State Machine:** `idle` → `hoveringFiles` → `ready(files)` → `converting(progress)` → `completed(results)` | `error(message)`.
- **Click or Drag-to-Slice:** Click any slice to convert immediately, or drag files straight onto a slice and release.
- **Minimal Options Popover:** Quality slider (default `85%`), Resize presets (`Original`, `75%`, `50%`, `1080p`), and EXIF toggle (`Keep EXIF` / `Strip EXIF`).
- **Extensible Plugin Engine:** Protocol-oriented `ConversionPlugin` / `ConversionRegistry` keyed by `UTType`.
- **100% Offline & Safe:** Zero network calls, zero uploads, zero external dependencies, collision-safe output naming (`name.ext`, `name 2.ext`, …), and memory-bounded parallel `TaskGroup` execution with `autoreleasepool`.
- **Zero-Account Ad-Hoc Signing:** Signed with `CODE_SIGN_IDENTITY="-"` and packaged via `build_and_package.sh`.

---

## Verification Matrix (macOS 26.2 · Xcode 26.4 · Swift 6.3 · arm64)

- ✅ `xcodebuild` Release build succeeded cleanly (Swift 6 strict concurrency)
- ✅ `codesign --verify --deep --strict --verbose=2 dist/Orbs.app` passed
- ✅ Standalone DMG packaged and checksummed (`Orbs-1.0.0.dmg`)
- ✅ App launch & quit smoke test passed
- ✅ **26 / 26** automated engine tests passed (`scripts/verify_engine.swift`):
  - `PNG`, `JPG`, `HEIC`, `TIFF`, `BMP`, `GIF`, `PDF` encode/decode verified
  - White alpha compositing verified for `JPG` and `BMP`
  - `WEBP` gracefully flagged unavailable (ImageIO has no native WebP encoder on macOS 26.2)
  - EXIF orientation preservation & Keep/Strip metadata verified
  - Resize presets (`75%`, `50%`, `1080p`) verified
  - Collision-safe naming & error handling verified

---

## First-Launch Trust (Ad-Hoc Signed App)

1. Mount **`Orbs-1.0.0.dmg`** and drag **`Orbs.app`** into **`Applications`**.
2. If macOS Gatekeeper prompts on first launch, run:
   ```bash
   xattr -cr /Applications/Orbs.app
   ```
   **or** open **System Settings → Privacy & Security → Open Anyway**.
