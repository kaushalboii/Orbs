# Installing Orbs (No Developer Account Required)

Orbs is distributed as a standalone, **ad-hoc signed** macOS application. It runs 100% offline with zero network calls, zero telemetry, and no Apple Developer ID certificate requirement.

---

## Option 1 — Install from `.dmg`

1. Download **`Orbs-1.0.10.dmg`** from the [Releases](https://github.com/kaushalboii/Orbs/releases/tag/v1.0.10) page.
2. Double-click the `.dmg` to mount it.
3. Drag **`Orbs.app`** into the **`Applications`** shortcut.
4. Eject the **Orbs** disk image.

## Option 2 — Build from Source (Zero Account Login)

```bash
git clone https://github.com/kaushalboii/Orbs.git
cd Orbs
chmod +x build_and_package.sh
./build_and_package.sh
cp -R dist/Orbs.app /Applications/
```

The script compiles a clean Universal (`arm64` + `x86_64`) `Release` build via `xcodebuild` using ad-hoc signing (`CODE_SIGN_IDENTITY="-"`, `DEVELOPMENT_TEAM=""`), copies `PrivacyInfo.xcprivacy`, verifies Universal architectures with `lipo -info`, re-signs `Orbs.app` with `codesign --force --deep --sign -`, verifies signature integrity, and produces `dist/Orbs-1.0.10.dmg`.

---

## First-Launch Gatekeeper Trust

Because Orbs is ad-hoc signed without a paid Apple Developer ID notarization certificate, macOS Gatekeeper may display:

> *"Orbs cannot be opened because Apple cannot check it for malicious software."*

Choose **either** of these safe, standard steps:

### A. Clear quarantine attribute (Fastest)
```bash
xattr -cr /Applications/Orbs.app
```
Then open **Orbs** normally from `/Applications` or Spotlight (`⌘Space`).

### B. System Settings (No Terminal)
1. Try opening **Orbs.app** once and click **Done** / **Cancel**.
2. Open **System Settings → Privacy & Security**.
3. Scroll down to the Security section and click **Open Anyway** next to **Orbs**.
4. Confirm with your Mac password or Touch ID.

> **Security Note:** You never need to disable System Integrity Protection (SIP) or run `spctl --master-disable` to use Orbs.

---

## Verify Checksum (Optional)

```bash
shasum -a 256 -c Orbs-1.0.10.dmg.sha256
```

## Requirements

- **macOS 14.0 (Sonoma)** or later (`NSVisualEffectView` fallback; **Low-Power Glass** available for older/low-power Macs)
- **macOS 26 (Tahoe)** for native **`Glass.regular` Liquid Glass** rendering (included in both local & GitHub Release DMGs)
- **Universal Binary:** Native support for **Apple Silicon (`arm64`)** and **Intel (`x86_64`)** Macs
