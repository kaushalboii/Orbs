import Foundation
import AppKit
import Observation
import ServiceManagement

/// Configures where converted files are saved by default.
public enum SaveLocationMode: Sendable, Equatable {
    case sameAsSource
    case defaultOrbsFolder
    case customFolder(URL)

    public var shortLabel: String {
        switch self {
        case .sameAsSource:
            return "Same as Original"
        case .defaultOrbsFolder:
            return "Downloads/Orbs"
        case .customFolder(let url):
            return url.lastPathComponent.isEmpty ? url.path : url.lastPathComponent
        }
    }

    public var detailLabel: String {
        switch self {
        case .sameAsSource:
            return "Save next to each original file"
        case .defaultOrbsFolder:
            return "Save in ~/Downloads/Orbs"
        case .customFolder(let url):
            return url.path.replacingOccurrences(of: NSHomeDirectory(), with: "~")
        }
    }

    /// Standard pre-configured default folder (`~/Downloads/Orbs`).
    public static var standardDefaultFolder: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Downloads", isDirectory: true)
            .appendingPathComponent("Orbs", isDirectory: true)
    }

    /// Resolves the output directory for a given source file, creating the allotted folder if needed.
    public func resolveDirectory(for sourceURL: URL, fileManager: FileManager = .default) -> URL {
        switch self {
        case .sameAsSource:
            return sourceURL.deletingLastPathComponent()

        case .defaultOrbsFolder:
            let dir = Self.standardDefaultFolder
            if !fileManager.fileExists(atPath: dir.path) {
                try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
            }
            return dir

        case .customFolder(let url):
            if !fileManager.fileExists(atPath: url.path) {
                do {
                    try fileManager.createDirectory(at: url, withIntermediateDirectories: true)
                    return url
                } catch {
                    return sourceURL.deletingLastPathComponent()
                }
            }
            return url
        }
    }
}

/// Controls the floating orb diameter (`Compact`, `Standard`, `Large`).
public enum OrbSizePreset: String, CaseIterable, Identifiable, Sendable {
    case compact
    case standard
    case large

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .compact: return "S"
        case .standard: return "M"
        case .large: return "L"
        }
    }

    public var diameter: CGFloat {
        switch self {
        case .compact: return 112
        case .standard: return 132
        case .large: return 152
        }
    }

    public var wheelScale: CGFloat {
        diameter / 132.0
    }
}

/// Controls the optical Liquid Glass look (`Regular`, `Clear`, `Tinted`).
/// `Regular` is Apple's signature macOS 26 Liquid Glass with full optical lensing and adaptive specular rims.
public enum OrbGlassPreset: String, CaseIterable, Identifiable, Sendable {
    case regular
    case clear
    case tinted

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .regular: return "Regular"
        case .clear: return "Clear"
        case .tinted: return "Tinted"
        }
    }
}

/// Persistent user settings backed by `UserDefaults`.
@MainActor
@Observable
public final class AppPreferences {
    private enum Keys {
        static let hasCompletedSetup = "orbs.hasCompletedSetup"
        static let saveMode = "orbs.saveLocationMode"
        static let customFolderPath = "orbs.customFolderPath"
        static let summonAtCursor = "orbs.summonAtCursor"
        static let orbSize = "orbs.orbSize"
        static let glassPreset = "orbs.glassPreset"
        static let idleOpacity = "orbs.idleOpacity"
        static let lowPowerGlass = "orbs.lowPowerGlass"
        static let showInDock = "orbs.showInDock"
    }

    /// Shows Orbs in the Dock & Cmd+Tab switcher when enabled; defaults to `false`
    /// so Orbs stays quietly in the macOS Menu Bar like Blip / Raycast.
    public var showInDock: Bool {
        didSet {
            UserDefaults.standard.set(showInDock, forKey: Keys.showInDock)
            NSApp.setActivationPolicy(showInDock ? .regular : .accessory)
        }
    }

    /// Synchronized directly with macOS Login Items (`SMAppService.mainApp`).
    public var launchAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            do {
                if newValue {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                // Gracefully ignore when launched from transient/non-Applications folders.
            }
        }
    }

    public var hasCompletedSetup: Bool {
        didSet { UserDefaults.standard.set(hasCompletedSetup, forKey: Keys.hasCompletedSetup) }
    }

    public var saveLocationMode: SaveLocationMode {
        didSet { persistSaveMode() }
    }

    public var summonAtCursor: Bool {
        didSet { UserDefaults.standard.set(summonAtCursor, forKey: Keys.summonAtCursor) }
    }

    public var orbSize: OrbSizePreset {
        didSet { UserDefaults.standard.set(orbSize.rawValue, forKey: Keys.orbSize) }
    }

    public var glassPreset: OrbGlassPreset {
        didSet { UserDefaults.standard.set(glassPreset.rawValue, forKey: Keys.glassPreset) }
    }

    public var idleOpacity: Double {
        didSet { UserDefaults.standard.set(idleOpacity, forKey: Keys.idleOpacity) }
    }

    /// Manually enables lighter glass rendering for older Intel / low-power Macs.
    public var lowPowerGlass: Bool {
        didSet { UserDefaults.standard.set(lowPowerGlass, forKey: Keys.lowPowerGlass) }
    }

    /// Automatically true when user enables Low Power Mode, Reduce Transparency, or `lowPowerGlass`.
    public var effectiveLowPower: Bool {
        lowPowerGlass
            || ProcessInfo.processInfo.isLowPowerModeEnabled
            || NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
    }

    public init() {
        let defaults = UserDefaults.standard
        self.hasCompletedSetup = defaults.bool(forKey: Keys.hasCompletedSetup)
        self.summonAtCursor = defaults.object(forKey: Keys.summonAtCursor) as? Bool ?? true
        self.orbSize = OrbSizePreset(rawValue: defaults.string(forKey: Keys.orbSize) ?? "") ?? .standard
        self.glassPreset = OrbGlassPreset(rawValue: defaults.string(forKey: Keys.glassPreset) ?? "") ?? .regular
        let savedOpacity = defaults.object(forKey: Keys.idleOpacity) as? Double ?? 1.0
        self.idleOpacity = min(1.0, max(0.45, savedOpacity))
        self.lowPowerGlass = defaults.bool(forKey: Keys.lowPowerGlass)
        self.showInDock = defaults.bool(forKey: Keys.showInDock)

        let modeKey = defaults.string(forKey: Keys.saveMode) ?? "defaultOrbs"
        switch modeKey {
        case "sameAsSource":
            self.saveLocationMode = .sameAsSource
        case "custom":
            if let path = defaults.string(forKey: Keys.customFolderPath), !path.isEmpty {
                self.saveLocationMode = .customFolder(URL(fileURLWithPath: path, isDirectory: true))
            } else {
                self.saveLocationMode = .defaultOrbsFolder
            }
        default:
            self.saveLocationMode = .defaultOrbsFolder
        }
    }

    private func persistSaveMode() {
        let defaults = UserDefaults.standard
        switch saveLocationMode {
        case .sameAsSource:
            defaults.set("sameAsSource", forKey: Keys.saveMode)
            defaults.removeObject(forKey: Keys.customFolderPath)
        case .defaultOrbsFolder:
            defaults.set("defaultOrbs", forKey: Keys.saveMode)
            defaults.removeObject(forKey: Keys.customFolderPath)
        case .customFolder(let url):
            defaults.set("custom", forKey: Keys.saveMode)
            defaults.set(url.path, forKey: Keys.customFolderPath)
        }
    }

    /// Presents a native folder picker to allot a custom output directory.
    public func pickCustomSaveFolder() -> Bool {
        let panel = NSOpenPanel()
        panel.title = "Choose Default Save Location for Orbs"
        panel.prompt = "Select Folder"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        if case .customFolder(let existing) = saveLocationMode {
            panel.directoryURL = existing
        } else {
            panel.directoryURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads")
        }
        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK, let url = panel.url {
            saveLocationMode = .customFolder(url)
            return true
        }
        return false
    }

    /// Opens the currently allotted default save folder in Finder.
    public func openAllottedFolderInFinder() {
        let targetURL: URL
        switch saveLocationMode {
        case .defaultOrbsFolder:
            let dir = SaveLocationMode.standardDefaultFolder
            if !FileManager.default.fileExists(atPath: dir.path) {
                try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            }
            targetURL = dir
        case .customFolder(let url):
            targetURL = url
        case .sameAsSource:
            targetURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads")
        }
        NSWorkspace.shared.open(targetURL)
    }
}
