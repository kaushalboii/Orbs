import SwiftUI
import AppKit

/// Orbs — 100% offline, ultra-minimal macOS file & image converter with a native
/// Liquid Glass radial-wheel interface.
@main
struct OrbsApp: App {
    @NSApplicationDelegateAdaptor(OrbsAppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open Files…") {
                    appDelegate.manager.openFilePanel()
                }
                .keyboardShortcut("o", modifiers: [.command])

                Button("Reset Orb") {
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
    private var panel: FloatingGlassWindow?
    private var keyMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        setupFloatingWindow()
        installEscapeMonitor()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if let panel {
            panel.makeKeyAndOrderFront(nil)
        } else {
            setupFloatingWindow()
        }
        return true
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        panel?.makeKeyAndOrderFront(nil)
        manager.handleDroppedURLs(urls)
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
        }
    }

    private func setupFloatingWindow() {
        let initialSize = OrbHubView.windowSize(for: manager.state)
        let screenFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let origin = CGPoint(
            x: (screenFrame.midX - initialSize.width / 2.0).rounded(),
            y: (screenFrame.midY - initialSize.height / 2.0).rounded()
        )

        let window = FloatingGlassWindow(contentRect: NSRect(origin: origin, size: initialSize))
        let rootView = OrbHubView(manager: manager) { [weak window] newSize in
            window?.resizeKeepingCenter(to: newSize, animated: true)
        }

        let hostingView = NSHostingView(rootView: rootView)
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        window.contentView = hostingView
        window.makeKeyAndOrderFront(nil)
        self.panel = window
    }

    private func installEscapeMonitor() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // Escape key
                Task { @MainActor in
                    self?.manager.handleEscape()
                }
                return nil
            }
            return event
        }
    }
}
