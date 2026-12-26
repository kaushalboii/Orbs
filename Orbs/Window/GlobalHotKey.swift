import Foundation
import Carbon
import AppKit

/// System-wide global hotkey listener using Carbon `RegisterEventHotKey`.
/// Requires **zero Accessibility permissions** and works seamlessly over any active or
/// full-screen macOS application.
///
/// Default shortcut: **⌃⌘O** (`Control + Command + O`).
@MainActor
public final class GlobalHotKey {
    public typealias Handler = @MainActor () -> Void

    public let keyCode: UInt32
    public let carbonModifiers: UInt32
    public let displayShortcut: String

    nonisolated(unsafe) private var hotKeyRef: EventHotKeyRef?
    nonisolated(unsafe) private var eventHandlerRef: EventHandlerRef?
    private var handler: Handler?

    private static let signature: OSType = 0x4F524253 // 'ORBS'
    private static var activeInstance: GlobalHotKey?

    public init(
        keyCode: UInt32 = UInt32(kVK_ANSI_O),
        carbonModifiers: UInt32 = UInt32(controlKey | cmdKey),
        displayShortcut: String = "⌃⌘O"
    ) {
        self.keyCode = keyCode
        self.carbonModifiers = carbonModifiers
        self.displayShortcut = displayShortcut
    }

    public func register(handler: @escaping Handler) {
        unregister()
        self.handler = handler
        Self.activeInstance = self

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let callback: EventHandlerUPP = { _, event, _ in
            guard let event else { return OSStatus(eventNotHandledErr) }
            var hotKeyID = EventHotKeyID()
            let status = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )
            if status == noErr, hotKeyID.signature == GlobalHotKey.signature {
                Task { @MainActor in
                    GlobalHotKey.activeInstance?.handler?()
                }
                return noErr
            }
            return OSStatus(eventNotHandledErr)
        }

        InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &eventType,
            nil,
            &eventHandlerRef
        )

        let hotKeyID = EventHotKeyID(signature: Self.signature, id: 1)
        RegisterEventHotKey(
            keyCode,
            carbonModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
    }

    public func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }
        if Self.activeInstance === self {
            Self.activeInstance = nil
        }
    }

    deinit {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
        }
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
        }
    }
}
