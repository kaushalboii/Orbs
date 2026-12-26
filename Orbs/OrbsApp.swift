import SwiftUI
import AppKit

/// Orbs — 100% offline, pure Liquid Glass macOS file & image converter.
/// Press **⌃⌘O** from any app (even full-screen) to summon or hide the floating Orbit overlay.
@main
struct OrbsApp: App {
    @NSApplicationDelegateAdaptor(OrbsAppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("Orbs", systemImage: "camera.aperture") {
            Text("Orbs is Active · ⌃⌘O")
                .font(.system(size: 11))
            Divider()
            Button(appDelegate.isOverlayVisible ? "Hide Orbs" : "Show Orbs") {
                appDelegate.toggleOrbitOverlay()
            }
            Button("Open…") {
                appDelegate.showOrbitAndOpenPicker()
            }
            Divider()
            Menu("Destination: \(appDelegate.manager.preferences.saveLocationMode.shortLabel)") {
                Button("Downloads/Orbs") {
                    appDelegate.manager.preferences.saveLocationMode = .defaultOrbsFolder
                }
                Button("Same as Original") {
                    appDelegate.manager.preferences.saveLocationMode = .sameAsSource
                }
                Divider()
                Button("Choose…") {
                    _ = appDelegate.manager.preferences.pickCustomSaveFolder()
                }
                Button("Show in Finder") {
                    appDelegate.manager.preferences.openAllottedFolderInFinder()
                }
            }
            Toggle("Open at Pointer", isOn: Bindable(appDelegate.manager.preferences).summonAtCursor)
            Toggle("Open at Login", isOn: Bindable(appDelegate.manager.preferences).launchAtLogin)
            Toggle("Show in Dock", isOn: Bindable(appDelegate.manager.preferences).showInDock)
            Button("Show Welcome Window…") {
                appDelegate.manager.preferences.hasCompletedSetup = false
                appDelegate.showOrbitOverlay(atCursor: false)
            }
            Divider()
            Button("Quit Orbs") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q", modifiers: [.command])
        }

        Settings {
            EmptyView()
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open…") {
                    appDelegate.showOrbitAndOpenPicker()
                }
                .keyboardShortcut("o", modifiers: [.command])

                Button("Show / Hide Orbs") {
                    appDelegate.toggleOrbitOverlay()
                }

                Button("Reset") {
                    appDelegate.manager.handleEscape()
                }
                .keyboardShortcut(.escape, modifiers: [])
            }
        }
    }
}

@MainActor
final class OrbsAppDelegate: NSObject, NSApplicationDelegate {
    let manager = ConversionManager()
    private let globalHotKey = GlobalHotKey()
    private var panel: FloatingGlassWindow?
    private var keyMonitor: Any?

    var isOverlayVisible: Bool {
        panel?.isVisible ?? false
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Run quietly as a menu-bar agent (like Blip) unless user opts into Show in Dock.
        NSApp.setActivationPolicy(manager.preferences.showInDock ? .regular : .accessory)
        setupFloatingWindow(showImmediately: !manager.preferences.hasCompletedSetup)
        installEscapeMonitor()
        registerGlobalHotKey()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showOrbitOverlay(atCursor: false)
        return true
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        if !manager.preferences.hasCompletedSetup {
            manager.preferences.hasCompletedSetup = true
        }
        showOrbitOverlay(atCursor: false)
        manager.handleDroppedURLs(urls)
    }

    func applicationWillTerminate(_ notification: Notification) {
        globalHotKey.unregister()
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
        }
    }

    func toggleOrbitOverlay() {
        guard let panel else {
            setupFloatingWindow()
            return
        }
        if panel.isVisible && !manager.isDraggingOver {
            panel.orderOut(nil)
        } else {
            showOrbitOverlay(atCursor: manager.preferences.summonAtCursor)
        }
    }

    func showOrbitOverlay(atCursor: Bool) {
        if panel == nil {
            setupFloatingWindow()
        }
        guard let panel else { return }
        let desiredSize = OrbHubView.windowSize(
            for: manager.state,
            showingOnboarding: !manager.preferences.hasCompletedSetup,
            orbSize: manager.preferences.orbSize
        )
        if atCursor {
            panel.summonAtCursor(size: desiredSize)
        } else {
            panel.resizeKeepingCenter(to: desiredSize, animated: false)
            panel.orderFrontRegardless()
        }
        Haptics.performAlignment()
    }

    func showOrbitAndOpenPicker() {
        showOrbitOverlay(atCursor: false)
        manager.openFilePanel()
    }

    private func setupFloatingWindow(showImmediately: Bool = true) {
        let initialSize = OrbHubView.windowSize(
            for: manager.state,
            showingOnboarding: !manager.preferences.hasCompletedSetup,
            orbSize: manager.preferences.orbSize
        )
        let screenFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let origin = CGPoint(
            x: (screenFrame.midX - initialSize.width / 2.0).rounded(),
            y: (screenFrame.midY - initialSize.height / 2.0).rounded()
        )

        let window = FloatingGlassWindow(contentRect: NSRect(origin: origin, size: initialSize))
        let rootView = OrbHubView(manager: manager) { [weak window] newSize in
            window?.resizeKeepingCenter(to: newSize, animated: true)
        }

        // Use NSHostingController with empty sizingOptions so AppKit never locks
        // the borderless panel to an undersized frame, and enforce contentView frame explicitly.
        let controller = NSHostingController(rootView: rootView)
        controller.sizingOptions = []
        window.contentViewController = controller
        window.setContentSize(initialSize)
        window.setFrame(NSRect(origin: origin, size: initialSize), display: true)
        if let cv = window.contentView {
            cv.frame = NSRect(origin: .zero, size: initialSize)
            cv.needsLayout = true
            cv.layoutSubtreeIfNeeded()
        }
        if showImmediately {
            window.orderFrontRegardless()
            window.makeKey()
        } else {
            window.orderOut(nil)
        }
        self.panel = window
    }

    private func registerGlobalHotKey() {
        globalHotKey.register { [weak self] in
            self?.toggleOrbitOverlay()
        }
    }

    private func installEscapeMonitor() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // Escape key
                Task { @MainActor in
                    guard let self else { return }
                    if case .idle = self.manager.state, !self.manager.isOptionsPresented {
                        self.panel?.orderOut(nil)
                    } else {
                        self.manager.handleEscape()
                    }
                }
                return nil
            }
            return event
        }
    }
}
