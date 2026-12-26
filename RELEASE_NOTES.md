# Orbs v1.1.0 — Pure Liquid Glass & Global Orbit Overlay

**Weightless. Pure glass.**
Orbs **v1.1.0** elevates the app and web experience to pure native **Liquid Glass** across every surface, introduces a system-wide **`⌃⌘O`** global hotkey to summon the floating Orbit over any active or full-screen macOS app, and adds first-run **allotted default save folder** setup.

---

## Artifacts & Checksums

| File | Size | SHA-256 |
| --- | --- | --- |
| `Orbs-1.1.0.dmg` | 1.0 MB | `eef372ab32afe572d7d9afcd220a823d83f3ef1cce78376d2a8fc1a4b69a736d` |

Verify after downloading:
```bash
shasum -a 256 -c Orbs-1.1.0.dmg.sha256
```

---

## What's New in v1.1.0

- **100% Pure Liquid Glass UI:** Every surface — center orb, radial slices, dismiss `×` button, action pills, error badge, options popover, and onboarding card — uses native macOS 26 `glassEffect(.clear.interactive())` / `.regular` inside `GlassEffectContainer` with luminous caustic rim highlights (and a graceful `NSVisualEffectView` fallback on macOS 14–15).
- **Global Overlay Hotkey (`⌃⌘O`):** Powered by zero-permission Carbon `RegisterEventHotKey`. Press **Control + Command + O** from **any app** (including full-screen Spaces) to summon or hide the floating Orbit right at your cursor, and drag it anywhere freely.
- **First-Run Save Location Setup:** Minimal Liquid Glass onboarding asks where converted files should be saved — **`~/Downloads/Orbs`** (default, auto-created), **`Same as Source`**, or **any custom folder** via `NSOpenPanel`. Editable anytime from the Options popover or Menu Bar Extra.
- **Menu Bar Extra (`camera.aperture`):** Quick access to `Summon / Hide Orbit (⌃⌘O)`, `Open Files…`, `Save To` folder switcher, `Summon at Cursor` toggle, `Run Setup Again…`, and `Quit`.
- **Antigravity Liquid Glass Website (`docs/`):** Redesigned light-first floating Liquid Glass web experience with draggable **`⌃⌘O` overlay mode**, File System Access API folder picker, live offline conversion (`PNG`, `JPG`, `WEBP`, `BMP`, `PDF`), and interactive onboarding preview.

---

## Verification Summary (macOS 26.2 · Xcode 26.4 · Swift 6.3 · arm64)

- ✅ `xcodebuild` `Release` build succeeded (Swift 6 strict concurrency, zero errors)
- ✅ `codesign --verify --deep --strict --verbose=2 dist/Orbs.app` → `valid on disk`, `satisfies its Designated Requirement`
- ✅ Packaged & checksummed `dist/Orbs-1.1.0.dmg`
- ✅ App launch & clean quit smoke test passed
- ✅ **27 / 27** automated engine tests passed (`scripts/verify_engine.swift`), including allotted custom output folder saving
- ℹ️ On macOS 26.2, `CGImageDestinationCopyTypeIdentifiers()` does not include a native `WEBP` encoder, so `WEBP` is gracefully flagged `N/A` and throws `ConversionError.formatUnavailable` without crashing.

---

## First-Launch Trust (Ad-Hoc Signed)

1. Mount **`Orbs-1.1.0.dmg`** and drag **`Orbs.app`** into **`/Applications`**.
2. If Gatekeeper prompts on first launch, run:
   ```bash
   xattr -cr /Applications/Orbs.app
   ```
   or open **System Settings → Privacy & Security → Open Anyway**.
