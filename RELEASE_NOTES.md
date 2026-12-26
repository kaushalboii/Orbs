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
