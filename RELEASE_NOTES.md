# Orbs v1.0.6 — Live Pulse Rings, Optical Specular Rims & Guided Tour

Polishes native Liquid Glass interaction feedback in the macOS app, fixes popover overlap bugs on the website, upgrades the desktop wallpaper & optics, and adds an interactive 6-step **Watch Live Tour**.

## What Changed in v1.0.6

- **Native macOS App (`Orbs.app`):**
  - Wired concentric breathing pulse rings in `CenterOrbView.swift` during file drag-hover.
  - Added subtle inner specular highlight rims on hovered radial wheel slices in `RadialWheelView.swift`.
  - Displayed live background-removal status directly on the center orb caption (`No Background` / `→ WEBP · Cutout`).
  - Standardized remaining micro-labels (`idle` shortcut capsule, batch count badge, `Cancel`, saved delta, partial-failure note) to native SF Pro.
- **Website & Live Software Workspace:**
  - Fixed `[hidden]` CSS override bug so `More…` and the `Orbs` menu bar dropdown stay closed until clicked.
  - Repositioned `More…` (4×2 tray below the pill bar) and `Options…` (floating beside the wheel) so neither covers the center orb.
  - Upgraded the macOS desktop backdrop with luminous aurora + sculpted horizon depth layers so Liquid Glass optical refraction shines in both Light and Dark appearances.
  - Added **Watch Live Tour** — an automated 6-step animated walkthrough right inside the live macOS window.

---

# Orbs v1.0.5 — Apple macOS HIG Typography, Terminology & Liquid Glass

Aligned every string, font size, control height, menu label, and Liquid Glass material across both the **macOS app** and the **live website** with Apple's native macOS Human Interface Guidelines.

---

## What Changed in v1.0.5

- **Exact Apple macOS Wording:**
  - `Drop Files`, `Show / Hide Orbs`, `Open…`, `Destination` (`Downloads/Orbs`, `Same as Original`, `Choose…`), `Show in Finder`, `Preserve Metadata`, `Remove Background`, `Image Size`, `Options…`, `More…`, `Unavailable`, `Try Again`, `Continue`, `Show Welcome Window…`, `Keyboard Shortcut` (`⌃⌘O`).
- **Exact Apple SF Pro System Font Scale:**
  - Replaced custom `.rounded` utility labels with default **`SF Pro`** (`20pt` bold welcome title, `13pt` standard macOS control labels, `11pt` helper captions, `12pt` wheel slice labels, `276pt` standard popover width, `26px` menu bar height).
- **Pure Native Apple Liquid Glass Rules:**
  - `.clear.interactive()` for floating radial hub & slices over desktop content; `.regular` for text-bearing popovers & onboarding.
- **Full v1.0.4 Capabilities Included:**
  - 16 offline formats (`PNG`, `JPG`, `SVG`, `HEIC`, `AVIF`, `PDF`, `TIFF`, `ICNS`, `GIF`, `BMP`, `ICO`, `WEBP` dynamic check, `PSD`, `TGA`, `JP2`, `EXR`), Apple **`Vision`** on-device background removal, `FileSecurityGuard` hardening, and global `⌃⌘O` overlay.

---

## Verification (macOS 26.2 · Xcode 26.4 · Swift 6.3 · arm64)

- ✅ `xcodebuild` `Release` build succeeded (Swift 6 strict concurrency)
- ✅ `codesign --verify --deep --strict` passed (`valid on disk`)
- ✅ Local DMG SHA-256: `cbefeaea6d4ef3ea89cb3c6733520ef770ed036e2ed625b3bdfed50242eb0367`
- ✅ **39 / 39** engine & security tests passed
