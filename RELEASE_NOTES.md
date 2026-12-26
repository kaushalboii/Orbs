# Orbs v2.0.0 — Spatial Liquid Glass & 3D Scroll Film

**Weightless. Spatial. Pure Glass.**
Orbs **v2.0.0** elevates the macOS app to sculpted multi-layered **Spatial Liquid Glass** (with 3D slice hover tilt, dual caustic Fresnel rim highlights, and orbiting lens sheen), and introduces a **real-time 3D scroll-driven Liquid Glass film** on the website alongside the live offline converter.

---

## Downloads & Artifacts

GitHub automatically attaches **Source code (`zip` & `tar.gz`)** alongside the verified release binaries:

| Asset | Size | Notes |
| --- | --- | --- |
| **`Orbs-2.0.0.dmg`** | ~1.1 MB | Standalone ad-hoc signed macOS app + `/Applications` installer |
| **`Orbs-2.0.0.dmg.sha256`** | 115 B | Verified SHA-256 checksum |
| **`Source code (zip / tar.gz)`** | — | Full Xcode project, Swift 6 sources, tests & 3D web companion |

Verify checksum locally:
```bash
shasum -a 256 -c Orbs-2.0.0.dmg.sha256
```

---

## What's New in v2.0.0

- **Spatial Multi-Layer Liquid Glass UI:** Upgraded `FloatingGlassWindow`, `CenterOrbView`, and `RadialWheelView` with dual chromatic Fresnel rim highlights, curved upper caustic lens reflection, subtle orbiting glass halo ring, and **live 3D perspective hover tilt** (`rotation3DEffect`) on radial wheel slices.
- **Global `⌃⌘O` Overlay & Allotted Save Folder Setup:** Zero-permission Carbon `RegisterEventHotKey` summons Orbs at your cursor over any active or full-screen macOS app; first launch presents a sculpted Liquid Glass onboarding card to allot `~/Downloads/Orbs`, `Same as Source`, or any custom directory.
- **Real-Time 3D Scroll-Driven Website (`docs/scene3d.js`):** Zero-dependency 60–120fps perspective 3D engine where manually scrolling scrubs the camera orbit through 5 chapters — thick extruded 3D glass annular wedges, recessed macOS app plane, flying file cards, glowing 3D progress ring, sculpted checkmark, and allotted `~/Downloads/Orbs` tray — plus interactive mouse parallax and the live offline converter.
- **Cross-Xcode CI Compatibility:** Guarded macOS 26 `glassEffect` APIs with `#if compiler(>=6.2)` so both local Xcode 26 builds (native Liquid Glass) and Xcode 16 CI runners (`NSVisualEffectView` fallback) compile cleanly.

---

## Verification Summary (macOS 26.2 · Xcode 26.4 · Swift 6.3 · arm64)

- ✅ `xcodebuild` `Release` build succeeded (Swift 6 strict concurrency, zero errors)
- ✅ `codesign --verify --deep --strict --verbose=2 dist/Orbs.app` passed (`valid on disk`)
- ✅ Local DMG SHA-256: `c0c286980a70a2d9892306d8e86b7f06e1dca85b32acb050bde631a6c0716b15`
- ✅ **27 / 27** automated engine tests passed (`scripts/verify_engine.swift`)
- ℹ️ On macOS 26.2, `CGImageDestinationCopyTypeIdentifiers()` does not expose a native `WEBP` encoder, so `WEBP` is gracefully flagged `N/A` and throws `ConversionError.formatUnavailable` without crashing.
