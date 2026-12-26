# Orbs v1.0.3 — Konverter, OpenShelf & Arc Bug-Fix Release

**Weightless. Hardened. Precision-tuned.**
Orbs **v1.0.3** incorporates key interaction, windowing, metadata, and reliability fixes informed by studying **Konverter**, **OpenShelf**, and **Arc: Radial Menu Shortcuts**, alongside our **Spatial Liquid Glass UI**, **`FileSecurityGuard`** hardening, and **3D scroll-driven GitHub Pages showcase**.

---

## Bug Fixes in v1.0.3

- **Live Drag Hit-Testing (`OrbHubView.swift`):** Switched `OrbDropDelegate` from stale target window size to live **`GeometryReader`** container size so dragging over curved slices stays accurate even mid-spring resize.
- **Non-Activating Overlay Behavior (`FloatingGlassWindow.swift`, `OrbsApp.swift`):** `⌃⌘O` summons Orbit via `orderFrontRegardless()` with explicit `isMovable = true` & `ignoresMouseEvents = false` (OpenShelf/Arc pattern) — floating above full-screen apps without stealing focus from your active app until clicked, and removed the duplicate menu-bar shortcut binding.
- **Gesture Cleanliness (`RadialWheelView.swift`):** Replaced conflicting `DragGesture(minimumDistance: 0)` with clean `.onTapGesture(coordinateSpace: .local)` + `onContinuousHover` so clicking slices and dragging the window background never fight each other.
- **Honest Batch Feedback (`FileItem.swift`, `OrbState.swift`, `CenterOrbView.swift`, `ConversionManager.swift`):**
  - Shows combined batch size (`Mixed · 12.4 MB`) in the center orb (inspired by Konverter).
  - Shows net space saved/delta (`JPG · −64%`) upon single-file completion.
  - Deduplicates identical dropped file paths so duplicates aren't re-converted accidentally.
  - Surfaces partial batch failures (`2 skipped`) instead of silently hiding them.
- **ImageIO & PDF Accuracy (`ImageConverterEngine.swift`):**
  - Updates `kCGImagePropertyExifPixelXDimension` / `PixelYDimension` when preserving metadata across resizes.
  - Renders PDF thumbnails onto an opaque crisp white page card instead of dark-mode transparent washout.
  - Added **`AVIF`** to supported input types in both the engine and `NSOpenPanel`.
- **Website Cleanup (`docs/scene3d.js`):** Removed dead glint block in 3D card rendering.

---

## Artifacts & Verification (macOS 26.2 · Xcode 26.4 · Swift 6.3 · arm64)

- ✅ `xcodebuild` `Release` build succeeded (Swift 6 strict concurrency)
- ✅ `codesign --verify --deep --strict` passed (`valid on disk`)
- ✅ Local DMG SHA-256: `18585a2e478108354de7965e6c0ed5a2a6c55c0b4ca701fb8473d050cb71bac9`
- ✅ **31 / 31** automated engine & security tests passed
- ✅ Source code (`zip` & `tar.gz`) attached automatically by GitHub
