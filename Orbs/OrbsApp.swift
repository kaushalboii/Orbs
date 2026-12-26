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
            Button("Convert Clipboard") {
                appDelegate.showOrbitAndConvertClipboard()
            }
            if !appDelegate.manager.recentResults.isEmpty {
                Menu("Recent") {
                    ForEach(appDelegate.manager.recentResults) { result in
                        Button(result.outputURL.lastPathComponent) {
                            appDelegate.manager.revealURL(result.outputURL)
                        }
                    }
                }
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
            Divider()
            Button("Quit Orbs") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q", modifiers: [.command])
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
    private var lastPanelCenter: CGPoint?

    var isOverlayVisible: Bool {
        panel?.isVisible ?? false
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Run quietly as a zero-idle menu-bar agent (like Blip) unless user opts into Show in Dock.
        NSApp.setActivationPolicy(manager.preferences.showInDock ? .regular : .accessory)
        NSApp.servicesProvider = self
        NSUpdateDynamicServices()
        registerGlobalHotKey()
        // Zero-GPU hibernate: only allocate the Liquid Glass panel & Metal surfaces
        // on very first setup or when the user summons Orbs with ⌃⌘O.
        if !manager.preferences.hasCompletedSetup {
            showOrbitOverlay(atCursor: false)
        }
    }

    /// Finder Right-Click → Services → **Open in Orbs**.
    @objc func openInOrbsService(
        _ pboard: NSPasteboard,
        userData: String?,
        error: AutoreleasingUnsafeMutablePointer<NSString?>
    ) {
        guard let urls = pboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
              !urls.isEmpty else {
            return
        }
        if !manager.preferences.hasCompletedSetup {
            manager.preferences.hasCompletedSetup = true
        }
        showOrbitOverlay(atCursor: false)
        manager.handleDroppedURLs(urls)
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
        removeEscapeMonitor()
        panel?.orderOut(nil)
        panel?.contentViewController = nil
        panel = nil
    }

    func toggleOrbitOverlay() {
        if let panel, panel.isVisible && !manager.isDraggingOver {
            hideAndHibernateOverlay()
        } else {
            showOrbitOverlay(atCursor: manager.preferences.summonAtCursor)
        }
    }

    /// Hides the floating panel and releases its `NSHostingController` / Metal Liquid Glass
    /// backing textures so idle GPU and CPU usage stay at true zero until summoned again.
    func hideAndHibernateOverlay() {
        guard let panel else { return }
        lastPanelCenter = CGPoint(x: panel.frame.midX, y: panel.frame.midY)
        panel.orderOut(nil)
        removeEscapeMonitor()
        if !manager.state.isConverting {
            panel.contentViewController = nil
            panel.close()
            self.panel = nil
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
            if let lastPanelCenter {
                let origin = CGPoint(
                    x: (lastPanelCenter.x - desiredSize.width / 2.0).rounded(),
                    y: (lastPanelCenter.y - desiredSize.height / 2.0).rounded()
                )
                panel.setFrame(NSRect(origin: origin, size: desiredSize), display: true)
            }
            panel.resizeKeepingCenter(to: desiredSize, animated: false)
            panel.orderFrontRegardless()
        }
        installEscapeMonitor()
        Haptics.performAlignment()
    }

    func showOrbitAndOpenPicker() {
        showOrbitOverlay(atCursor: false)
        manager.openFilePanel()
    }

    func showOrbitAndConvertClipboard() {
        showOrbitOverlay(atCursor: false)
        manager.importFromClipboard()
    }

    private func setupFloatingWindow() {
        let initialSize = OrbHubView.windowSize(
            for: manager.state,
            showingOnboarding: !manager.preferences.hasCompletedSetup,
            orbSize: manager.preferences.orbSize
        )
        let screenFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let center = lastPanelCenter ?? CGPoint(x: screenFrame.midX, y: screenFrame.midY)
        let origin = CGPoint(
            x: (center.x - initialSize.width / 2.0).rounded(),
            y: (center.y - initialSize.height / 2.0).rounded()
        )

        let window = FloatingGlassWindow(contentRect: NSRect(origin: origin, size: initialSize))
        let rootView = OrbHubView(manager: manager) { [weak window] newSize in
            window?.resizeKeepingCenter(to: newSize, animated: false)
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
        self.panel = window
    }

    private func registerGlobalHotKey() {
        globalHotKey.register { [weak self] in
            self?.toggleOrbitOverlay()
        }
    }

    private func installEscapeMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

            // Esc — dismiss options, cancel, reset, or hibernate cleanly back to menu bar.
            if event.keyCode == 53 {
                Task { @MainActor in
                    if case .idle = self.manager.state, !self.manager.isOptionsPresented {
                        self.hideAndHibernateOverlay()
                    } else {
                        self.manager.handleEscape()
                    }
                }
                return nil
            }

            // ⌘V — import image/file straight from clipboard onto the radial wheel.
            if mods == .command, event.charactersIgnoringModifiers?.lowercased() == "v" {
                Task { @MainActor in
                    self.manager.importFromClipboard()
                }
                return nil
            }

            // ⌘C — copy converted output straight to clipboard.
            if mods == .command, event.charactersIgnoringModifiers?.lowercased() == "c",
               case .completed = self.manager.state {
                Task { @MainActor in
                    self.manager.copyResultToClipboard()
                }
                return nil
            }

            // Return / Enter — reveal completed output in Finder immediately.
            if (event.keyCode == 36 || event.keyCode == 76), case .completed = self.manager.state {
                Task { @MainActor in
                    self.manager.revealResultsInFinder()
                }
                return nil
            }

            // 1–8 — instant one-key radial slice conversion when wheel is expanded.
            if mods.isEmpty,
               case .ready = self.manager.state,
               let char = event.charactersIgnoringModifiers,
               let digit = Int(char),
               (1...8).contains(digit) {
                Task { @MainActor in
                    self.manager.convertToSlice(index: digit - 1)
                }
                return nil
            }

            return event
        }
    }

    private func removeEscapeMonitor() {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
    }
}
