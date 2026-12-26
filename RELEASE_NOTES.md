# Orbs v1.0.20 — Shortcuts & Siri (`AppIntents`), Finder Services, Audio/Video (`AVFoundation`) & Layered `.icon`

Expands Orbs into a full macOS system citizen with native **Shortcuts & Siri actions**, **Finder Right-Click → Services → Open in Orbs**, **AVFoundation / CoreAudio video & audio plugins**, and a native **macOS 26 Icon Composer (`.icon`)** layered Liquid Glass app icon — with zero UI clutter and **`0.0% CPU` idle**.

## What Changed in v1.0.20

- **Apple Shortcuts, Siri & Spotlight (`Orbs/Intents/OrbsAppIntents.swift`):**
  - Added **`Convert Image with Orbs`**, **`Remove Background with Orbs`**, and **`Convert Audio or Video with Orbs`** (`AppIntents` + `AppShortcutsProvider`).
  - Compiled cleanly via `appintentsmetadataprocessor` into `Contents/Resources/Metadata.appintents`.
- **Finder Right-Click → Services → `Open in Orbs` (`Info.plist`, `OrbsApp.swift`):**
  - Registered `NSServices` (`openInOrbsService`) for images, PDFs, SVGs, video, and audio files, and expanded `CFBundleDocumentTypes` for `public.movie` and `public.audio`.
- **Video & Audio Drop-In Plugin (`Orbs/Engine/MediaConverterEngine.swift`):**
  - Registered `MediaConverterPlugin` inside `ConversionRegistry.standard` with zero UI rewrites.
  - Video inputs (`MP4`, `MOV`, `M4V`) → `GIF`, `M4A`, `WAV`, `MP4`, `MOV`, `PNG` (poster frame).
  - Audio inputs (`MP3`, `M4A`, `WAV`, `AIFF`, `FLAC`, `AAC`) → `M4A`, `WAV` via pure CoreAudio `AVAudioFile` (verified exact 22,050-frame `WAV ↔ M4A` roundtrip — fixes macOS 26 `-12780` failures from `AVAssetExportPresetAppleM4A`).
  - Replaced deprecated `copyCGImage(at:actualTime:)` calls with `generateCGImageAsynchronously(for:)` (zero compiler warnings).
  - Dynamically hides `Remove Background` and empty `More` pills when media files are staged, and shows semantic `waveform` / `film` placeholders.
- **Native macOS 26 Layered Icon Composer Bundle (`Orbs/Resources/Orbs.icon`):**
  - Added `scripts/generate_layered_icon.swift` generating `Orbs.icon` (`wheel.png`, `orb.png`, `ring.png` + `icon.json`) with `glass: true`, Light/Dark specializations, and live Dock parallax — validated cleanly with `actool` 26.4 while preserving `Orbs.icns` fallback for macOS 14–15.
- **Verification:** **42 / 42** passed in `scripts/verify_engine.swift` (including exact audio frame counts).

---

# Orbs v1.0.19 — Clipboard Workflow, One-Key Slices (`1`–`8`), Copy Result & Recent Menu

Supercharges everyday speed with native clipboard paste/copy, instant keyboard slice selection, and a zero-bloat in-memory Recent menu — while staying at **`0.0% CPU` idle** in the menu bar.

## What Changed in v1.0.19

- **Convert from Clipboard (`⌘V` / Menu Bar → `Convert Clipboard`):**
  - Copy any screenshot, web image, or Finder file and press **`⌃⌘O` → `⌘V`** to expand the radial wheel instantly without saving a temp file manually.
- **Copy Converted Output (`Copy` / `⌘C`):**
  - New **`Copy`** button right beside **`Show in Finder`** and **`Done`** copies both the file reference (for Finder) and native image data (for Slack, Figma, Keynote, Messages, Discord).
- **Power-User Keyboard Shortcuts (Active Only While Visible):**
  - **`1`–`8`:** Instant one-key conversion to any radial wheel slice.
  - **`⌘V`:** Import from clipboard.
  - **`⌘C`:** Copy completed result.
  - **`Return`:** Reveal completed result in Finder.
  - **`Esc`:** Dismiss options, cancel, reset, or hibernate back to the menu bar.
- **`Recent` Submenu in Menu Bar:**
  - Keeps the last 5 converted outputs in memory (zero database, zero disk overhead) for instant one-click Finder reveal.

---

# Orbs v1.0.18 — Streamlined App, Zero Dead Code & Spotless Cleanup

Strips duplicate controls, dead helpers, empty scenes, and leftover folders so **Orbs** stays ultra-minimal and crisp.

## What Changed in v1.0.18

- **Compact, Zero-Duplicate `Options` Popover (`OptionsPopoverView.swift`):**
  - Removed duplicate **`Remove Background`** (already one click on the bottom bar), duplicate **`Open at Pointer`** (already in the Menu Bar), and extra `Idle Opacity` clutter — keeping only the 7 essential controls (`Quality`, `Image Size`, `Preserve Metadata`, `Destination`, `Glass Style`, `Orb Size`, `Reduced Glass`).
- **Cleaner Menu Bar & Right-Click Menu (`OrbsApp.swift`, `OrbHubView.swift`):**
  - Removed empty `Settings { EmptyView() }` scene and removed `Show Welcome Window…` from the daily menus.
- **Removed Dead Code & Stale Clutter:**
  - Deleted unused `orbsGlass(...)` wrapper (`FloatingGlassWindow.swift`), `detailLabel` (`AppPreferences.swift`), and `applyPreviewState(...)` (`ConversionManager.swift`).
  - Removed empty `OrbsTests/` directory and ejected stale mounted installer DMGs (`/Volumes/Orbs*`).

---

# Orbs v1.0.17 — Zero-Battery Hibernate Architecture (0.0% CPU / Zero GPU Idle)

Guarantees **0.0% CPU**, zero background timers, and zero allocated Metal/Liquid Glass textures while Orbs rests quietly in the menu bar — plus automatic animation/timer pausing on the website when scrolled away or hidden.

## What Changed in v1.0.17

- **True Zero-GPU Idle Hibernate (`OrbsApp.swift`):**
  - When hidden (at launch after setup, via **`⌃⌘O`**, or via **`Esc`**), Orbs tears down its `FloatingGlassWindow`, `NSHostingController`, and local key monitor completely — releasing all Metal/Liquid Glass backing surfaces until summoned again.
  - Uses kernel event-driven Carbon `RegisterEventHotKey` (**zero timers, zero polling, zero Accessibility permission**).
  - Remembers last panel position when `Open at Pointer` is off.
- **Hover Animation Safety (`CenterOrbView.swift`):**
  - Clears `pulsePhase` immediately on drag exit or `.onDisappear` so no repeating animation can ever stay active off-screen.
- **Website Power Saving (`app.js`, `styles.css`):**
  - Pauses studio bokeh CSS animations (`data-paused="true"`) and the menu bar clock interval automatically whenever the desktop scrolls off-screen or the browser tab is hidden.

---

# Orbs v1.0.16 — Background Menu-Bar Agent (Like Blip) & Open at Login

Runs quietly in your **macOS Menu Bar** beside Control Center with zero Dock clutter by default, shows **`Orbs is Active · ⌃⌘O`** when clicked, and includes native **Open at Login** (`SMAppService`).

## What Changed in v1.0.16

- **Menu-Bar Agent Mode (`LSUIElement = true`, `.accessory` policy):**
  - Orbs no longer sits open in the Dock or Cmd+Tab switcher all the time — it stays quietly active in the menu bar right beside Control Center (just like Blip).
  - After initial setup, the floating orb stays tucked away until you press **`⌃⌘O`**, click **`Show Orbs`** in the menu bar, or open `Orbs.app`.
  - Pressing **`Esc`** on an idle orb hides it cleanly back into the menu bar.
- **Native Open at Login (`ServiceManagement.SMAppService.mainApp`):**
  - Toggle **`Open at Login`** directly inside the menu bar dropdown with zero extra helper bundles or permissions.
- **Optional `Show in Dock` Toggle:**
  - Prefer dragging files onto the Dock icon? Toggle **`Show in Dock`** anytime from the menu bar dropdown.
- *(Includes `v1.0.15`: removed the `⌃⌘O` pill below the idle orb for a pure floating Liquid Glass orb.)*

---

# Orbs v1.0.15 — Pure Floating Idle Orb

Removes the `⌃⌘O` pill below the idle orb so only the pure floating Liquid Glass orb sits on the desktop. The global **`⌃⌘O`** shortcut continues to work anywhere.

---

# Orbs v1.0.14 — Native Apple Vibrant Labels & Natural macOS Wording

Refines every visible label inside Liquid Glass to use Apple's true semantic vibrant text hierarchy (`.primary` / `.secondary` / `.tertiary` with zero artificial drop shadows) and crisp, calm macOS wording matching Finder, Preview, and System Settings.

## What Changed in v1.0.14

- **Vibrant Native Typography on Liquid Glass (`RadialWheelView.swift`, `CenterOrbView.swift`):**
  - Replaced hardcoded white/black colors + manual drop shadows on radial wheel labels with native semantic `.primary` / `.secondary` / `.tertiary` vibrant styles so text blends seamlessly with macOS 26 Liquid Glass.
- **Authentic Apple macOS Wording (`ConversionFormat.swift`, `OrbHubView.swift`, `OptionsPopoverView.swift`, `OnboardingGlassView.swift`):**
  - Quiet idle shortcut pill (`⌃⌘O`), `Drop to Convert`, `Background Removed`, `Not Supported`, `More`, `Options`, `Get Started`, `Reduced Glass`, `Open at Pointer`, `High Efficiency` (`HEIC`), `Vector` (`SVG`), `App Icon` (`ICNS`).
  - Removed nested glass around the `⌃⌘O` keycap inside `OptionsPopoverView`.

---

# Orbs v1.0.13 — Eliminate Idle & Expanded Glass Clipping, Full Bug Audit

Mathematically eliminates the right/bottom edge cut on the idle orb and expanded radial wheel, fixes `S`/`L` drag-to-slice hit-testing, and rolls in the hardened `revealResultsInFinder()` check.

## What Changed in v1.0.13

- **Fixed Idle Orb Right/Bottom Edge Cut (`OrbHubView.swift`):**
  - Previously, `GlassEffectContainer` was fixed at `372×372` even while the panel was `244×244` (`372/2 + 66 = 252 > 244`), slicing off the orb's right & bottom edges and hiding the `⌃⌘O` pill.
  - Dynamically frames `GlassEffectContainer` to `180×180` when idle and `372×372` when expanded, with generous panel margins across every state (`idle: 276×296`, `ready: 512×548`, `completed: 340×300`, `error: 300×280`, `onboarding: 404×472`).
- **Crisp Immediate Panel Resizing (`FloatingGlassWindow.swift`, `OrbsApp.swift`):**
  - Replaced animated `animator().setFrame(...)` on borderless `NSPanel` with immediate `setFrame` + explicit `contentView.frame` + `layoutSubtreeIfNeeded()` + `invalidateShadow()` so macOS 26's Liquid Glass Metal backing never stays clipped to an older size.
- **Additional Bug Fixes:**
  - Accounted for `orbSize.wheelScale` inside `OrbDropDelegate.dropUpdated` so drag-to-slice hit-testing stays pixel-exact at **`S`**, **`M`**, and **`L`**.
  - Passed `lowPower` and `.regular` style cleanly to the `.error` pill.
  - Hardened `ConversionManager.revealResultsInFinder()` (`NSApp.activate`, `fileExists` check, folder fallback).

---

# Orbs v1.0.12 — Crisp Unblurred Wheel Labels, Single More Chevron & High-Contrast Glass Pills

Fixes blurry format names behind macOS 26 Liquid Glass slices, removes the duplicate chevron on `More…`, and sharpens bottom pill contrast.

## What Changed in v1.0.12

- **Razor-Sharp Slice Labels (`RadialWheelView.swift`, `OrbHubView.swift`):**
  - Split `RadialWheelLabelsLayer` completely **outside** `GlassEffectContainer` at `.zIndex(20)` so macOS 26's glass compositing layer never blurs, washes out, or hides `PNG`, `JPG`, `SVG`, `HEIC`, `AVIF`, `PDF`, `TIFF`, or `ICNS`.
  - Used crisp full-contrast primary ink with subtle optical drop shadow for maximum legibility over both light and dark wallpapers.
- **Fixed Double Chevron & Dimmed Pills (`OrbHubView.swift`):**
  - Removed the redundant manual `chevron.down` icon inside `More…` so only one native menu indicator renders inside its Liquid Glass capsule.
  - Applied explicit `.foregroundStyle(Color.primary)` on `Remove Background`, `More…`, and `Options…` pills so they stay bright and legible on floating panels.

---

# Orbs v1.0.11 — Fix Half-Clipped Radial Wheel & Merged Glass Slices

Fixes both visual bugs seen when expanding the radial wheel on macOS 26.2 with real Liquid Glass enabled.

## What Changed in v1.0.11

- **Fixed Half-Clipped Wheel (`OrbsApp.swift`, `OrbHubView.swift`, `FloatingGlassWindow.swift`):**
  - Set `controller.sizingOptions = []` on `NSHostingController` so AppKit stops locking the borderless panel to its `244×244` idle frame when expanding to the full `480×516` radial wheel.
  - Added generous margins around the wheel and bottom pill bar, and called `invalidateShadow()` after resizing.
- **Fixed Merged Donut Ring & Missing Labels (`OrbHubView.swift`, `RadialWheelView.swift`):**
  - Changed `GlassEffectContainer(spacing: 14)` to **`GlassEffectContainer(spacing: 0)`** (Apple's documented setting to batch glass rendering without melting adjacent slices together).
  - Increased slice gap to `5.6°` (`innerRadius: 88pt`, `outerRadius: 162pt`) so every single glass slice separates cleanly.
  - Separated the **glass wedge layer** and the **SF Pro label layer** into two explicit `ZStack` passes so every format label always renders crisply on top.

---

# Orbs v1.0.10 — Official Apple Adopting Liquid Glass API Alignment

Brings **Orbs** into full alignment with Apple's official **Adopting Liquid Glass** documentation across both SwiftUI/AppKit and the live website.

## What Changed in v1.0.10

- **Native Apple `.buttonStyle(.glass)` & `.buttonStyle(.glassProminent)` (`FloatingGlassWindow.swift`, `OrbHubView.swift`, `OnboardingGlassView.swift`):**
  - Replaced custom capsule glass wrappers on action pills (`Remove Background`, `Options…`, `Show in Finder`, `Done`) and the onboarding `Continue` button with Apple's official macOS 26 `.buttonStyle(.glass)` and `.buttonStyle(.glassProminent)` button styles.
- **Zero Overlaid / Double-Stacked Glass (`RadialWheelView.swift`, `OptionsPopoverView.swift`):**
  - Removed the manual `strokeBorder` hover overlay on `RadialWheelView` slices so Apple's native Liquid Glass specular hover rim shines unblocked.
  - Replaced the nested glass container around `Destination` inside `OptionsPopoverView` with a clean semantic translucent row inside the native macOS 26 Liquid Glass popover.
- **Reactive System Accessibility (`FloatingGlassWindow.swift`, `styles.css`):**
  - Switched `PureLiquidGlassModifier` to reactive `@Environment(\.accessibilityReduceTransparency)` so toggling **Reduce Transparency** in System Settings updates Orbs instantaneously live.
  - Added `@media (prefers-reduced-transparency: reduce)` and extended `prefers-reduced-motion` to drifting bokeh on the website.
- **Unified Functional Glass Layer (Website):**
  - Extended optical Liquid Glass refraction (`url(#orbsLiquidLens)`) to action pills alongside the center orb and every radial wheel slice.

---

# Orbs v1.0.9 — Sculpted Liquid Glass Icon, Per-Slice Wheel Refraction & Enhanced Glass Pooling

Brings real optical Liquid Glass inside the **logo**, **every radial wheel slice**, and the **idle orb aperture** across both the macOS 26.2 app and the live website.

## What Changed in v1.0.9

- **Sculpted 3D Liquid Glass App Icon (`scripts/generate_icon.swift`):**
  - Re-rendered all `AppIcon.appiconset` sizes (`16px`–`1024px`) and `docs/assets/orbs-icon.png` with smoked-glass directional radial slices, overhead caustic glow, bottom bounce light, curved crystal center orb highlight, and beveled squircle rim.
- **Website Per-Slice Optical Refraction:**
  - Added a real HTML `.wheel-glass-layer` directly behind the radial wheel SVG, clipping each slice to exact polar wedge geometry with `backdrop-filter: url(#orbsLiquidLens) blur(5px) saturate(210%)` so every single slice physically bends and refracts the studio grid, drifting bokeh, and horizon behind it.
  - Upgraded the navigation logo (`orbs-icon.png`) and center idle aperture dome with layered specular lens depth.
- **Native macOS App Polish:**
  - Added a radial optical lens sheen inside the idle center aperture (`CenterOrbView.swift`) matching the new sculpted app icon.
  - Tuned `GlassEffectContainer(spacing: 14)` in `OrbHubView.swift` for richer liquid glass pooling and morphing between the orb and expanding radial wheel slices.

---

# Orbs v1.0.8 — True macOS 26 Liquid Glass Fix, Privacy Manifest & Dock Drop

Fixes every root cause that flattened native macOS 26.2 Liquid Glass rendering, adds Apple's official `PrivacyInfo.xcprivacy` manifest, enables Dock-drop file opening, and scales the floating panel dynamically for `S` / `M` / `L` orb sizes.

## What Changed in v1.0.8

- **True Native macOS 26.2 Liquid Glass Fixes:**
  - Switched default glass style from `.clear` to Apple's signature **`Regular`** (`Glass.regular`) so full optical lensing, luminance-adaptive frost, and specular rims render identically to macOS 26 Dock, Spotlight, and Control Center.
  - Replaced manual `NSHostingView` layer setup in `OrbsApp.swift` with Apple's recommended **`NSHostingController`** so borderless panels sample the desktop backdrop cleanly.
  - Removed double-stacked `.orbsLiquidGlass` inside native macOS 26 `.popover` (`OptionsPopoverView.swift`).
  - Removed nested `.orbsLiquidGlass` inside the outer card (`OnboardingGlassView.swift`) to prevent flattened/clipped inner glass.
  - Confirmed GitHub Actions `macos-latest` now compiles with **Xcode 26.6 / macOS 26.5 SDK**, so **both** local and GitHub Release DMGs ship real native macOS 26 Liquid Glass symbols as Universal Binaries (`x86_64` + `arm64`).
- **Bug Fixes & Privacy Hardening:**
  - Scaled `OrbHubView.windowSize(...)` dynamically with `orbSize.wheelScale` so **Large (`L`)** wheels never clip at panel edges.
  - Added `Orbs/Resources/PrivacyInfo.xcprivacy` (`NSPrivacyTracking = false`, zero collected data, `UserDefaults` reason `CA92.1`), copied into every signed bundle before `codesign`.
  - Fixed empty `CFBundleIconFile` and added `CFBundleDocumentTypes` in `Info.plist` for native **Dock icon drag-and-drop**.
  - Added `avif`, `icns`, `ico`, `psd`, `tga`, `jp2`, and `exr` explicitly to `FileSecurityGuard.validateHeader`.

---

# Orbs v1.0.7 — Universal Binary (Intel + Apple Silicon), Live Customization & Monochrome Liquid Glass

Adds native **Universal Binary (`arm64` + `x86_64`)** support for both Apple Silicon and Intel Macs, bounded low-power concurrency, live appearance customization, and a pure monochrome white Liquid Glass website with zero blue accents.

## What Changed in v1.0.7

- **Universal Compatibility (`arm64` + `x86_64`):**
  - Compiled as a fat Universal Binary running natively on both **Apple Silicon (M1–M4)** and **Intel Macs** (macOS 14+).
  - Added **Low-Power Glass** mode (also automatically honors macOS **Low Power Mode** and **Reduce Transparency**) for smooth performance on older and lower-end Macs.
  - Bounded batch conversion concurrency inside `ConversionManager.swift` (`1` worker in Low Power Mode, `1–4` scaled by CPU cores) to keep RAM and CPU cool on 8 GB / dual-core Macs.
- **Live Orb Customization (`AppPreferences.swift` & `OptionsPopoverView.swift`):**
  - **Glass Style:** `Clear`, `Frosted`, or `Tinted`.
  - **Orb Size:** `S` (`112pt`), `M` (`132pt`), or `L` (`152pt`).
  - **Idle Opacity:** `45%`–`100%` (snaps crisply to `100%` on hover/drag).
  - **Low-Power Glass:** manual override for lightweight rendering.
- **Pure Monochrome White Website:**
  - Removed all blue accents across buttons, links, navigation CTA, progress hairline, and hover states — replaced with pure monochrome white / obsidian.
  - Added **Studio Monochrome Backdrops** (`Pearl`, `Mist`, `Graphite`, `Obsidian`) with drifting soft bokeh orbs behind the glass so real optical refraction is visible in real time.
  - Added a live **Customize** bar with 1:1 parity to `Orbs.app` (`Glass`, `Size`, `Opacity`, `Studio`, `Low-Power`), persisted in `localStorage`.

---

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
