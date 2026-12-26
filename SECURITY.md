# Security Policy — Orbs

Orbs is designed to be **100% offline, local, and minimal by construction**.

---

## Built-In Security & Safety Protections

### 1. Zero Network Activity
- Zero cloud uploads, zero telemetry, zero analytics, zero remote API calls.
- All decoding, resizing, encoding, PDF, media, and Shortcuts processing run strictly locally using Apple's native frameworks (`ImageIO`, `CoreGraphics`, `PDFKit`, `Vision`, `AVFoundation`, `AppIntents`, `UniformTypeIdentifiers`, `AppKit`, `Carbon`).
- The web companion (`docs/`) enforces a strict **Content Security Policy** (`connect-src 'none'`), preventing dropped files from ever leaving the user's browser.

### 2. Input Validation & Hardening (`FileSecurityGuard.swift`)
- **Regular-file check:** Resolves symlinks and rejects directories, device nodes, FIFOs, and sockets.
- **Magic-byte header validation:** Verifies actual container signatures (`CGImageSourceGetType` / `%PDF-` header) rather than trusting file extensions, blocking renamed scripts or executables before decoding.
- **Decompression-bomb protection:** Reads pixel dimensions from image headers prior to full decode and rejects images exceeding `24,000 px` on any edge or `120 MP` total pixels.
- **File size bound:** Rejects inputs larger than `250 MB` to prevent memory exhaustion.
- **Filename sanitization:** Strips path separators (`/`, `\`, `:`), control characters, and `..` traversal tokens from output filenames.

### 3. Atomic & Collision-Safe File Writes
- Every converted file is written to a temporary sibling file (`.orbs-tmp-<UUID>.<ext>`), validated for non-zero integrity (and `PDFDocument` page integrity for PDFs), and atomically moved into place.
- Failed or cancelled conversions never leave half-written corrupted outputs behind.
- Output naming never silently overwrites existing files (`photo.jpg`, `photo 2.jpg`, …).

### 4. Metadata Privacy Control
- Users can toggle **Preserve Metadata** directly from the Options popover to keep or strip EXIF camera, GPS, and identifying metadata tags while preserving physical pixel orientation.
- Includes Apple's official **`PrivacyInfo.xcprivacy`** privacy manifest (`NSPrivacyTracking = false`, `NSPrivacyCollectedDataTypes = []`, `NSPrivacyAccessedAPICategoryUserDefaults` reason `CA92.1`).

### 5. Supply-Chain & Binary Integrity
- Zero third-party Swift/CocoaPods/SPM/JS dependencies.
- Release DMGs include verified **`.sha256`** checksums:
  ```bash
  shasum -a 256 -c Orbs-1.0.20.dmg.sha256
  ```
- Ad-hoc signature verification:
  ```bash
  codesign --verify --deep --strict --verbose=2 /Applications/Orbs.app
  ```
- We **never** instruct users to disable SIP or global Gatekeeper (`spctl --master-disable`).

---

## Reporting a Vulnerability

If you discover a security issue in Orbs, please open a private security advisory on GitHub or report it via the repository's **Security → Advisories** tab: https://github.com/kaushalboii/Orbs/security
