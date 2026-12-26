# Orbs v1.0.2 — Security Hardening & Spatial Liquid Glass

**Weightless. Hardened. Pure Glass.**
Orbs **v1.0.2** continues the initial `1.0.x` line with real offline **file-security hardening**, sculpted **Spatial Liquid Glass** UI, the global **`⌃⌘O`** overlay hotkey, allotted save folder setup, and the **real-time 3D scroll-driven website**.

---

## Downloads & Artifacts

| Asset | Notes |
| --- | --- |
| **`Orbs-1.0.2.dmg`** | Standalone ad-hoc signed macOS app + `/Applications` installer |
| **`Orbs-1.0.2.dmg.sha256`** | Verified SHA-256 checksum |
| **`Source code (zip / tar.gz)`** | Attached automatically by GitHub |

Verify checksum locally:
```bash
shasum -a 256 -c Orbs-1.0.2.dmg.sha256
```

---

## What's New in v1.0.2

- **Security Hardening (`FileSecurityGuard.swift` & `SECURITY.md`):**
  - Regular-file & symlink validation (blocks directories, FIFOs, sockets, device nodes).
  - Magic-byte header verification (`CGImageSourceGetType` / `%PDF-` signature) before decoding — rejects spoofed scripts/executables renamed `.png` / `.pdf`.
  - Decompression-bomb guard (`24,000 px` max edge / `120 MP` max pixels) & `250 MB` file-size cap.
  - Output filename sanitization (strips `/`, `\`, `:`, control chars, `..`).
  - Atomic write-then-move via hidden `.orbs-tmp-<UUID>` sibling files — zero partial/corrupted files left behind on error or cancel.
  - Website strict **Content Security Policy** (`connect-src 'none'`) + client-side size/dimension guards.
- **Spatial Liquid Glass UI + Global `⌃⌘O` Overlay + First-Run Setup:** Native macOS 26 `glassEffect` with dual prismatic Fresnel rims, 3D slice hover tilt, Carbon zero-permission `⌃⌘O` overlay over any app, Menu Bar Extra, and allotted save location setup (`~/Downloads/Orbs`, `Same as Source`, or custom folder).
- **Real-Time 3D Scroll-Driven Website (`docs/scene3d.js`):** Interactive 5-chapter extruded 3D glass film scrubbed by manual scroll + live offline converter sandbox.
- **Clean GitHub Pages Check:** Detects `has_pages` before deploying so pushes do not spam red failures while Pages is disabled in repository settings.

---

## Verification Summary (macOS 26.2 · Xcode 26.4 · Swift 6.3 · arm64)

- ✅ `xcodebuild` `Release` build succeeded (Swift 6 strict concurrency)
- ✅ `codesign --verify --deep --strict --verbose=2 dist/Orbs.app` passed
- ✅ Local DMG SHA-256: `bc95e9a15fc6ed3fb9ba467807e2db427d87a9689d9c895e6c938d46785f9374`
- ✅ **31 / 31** automated engine & security tests passed (`scripts/verify_engine.swift`)
