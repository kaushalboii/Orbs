import AppKit
import SwiftUI

/// Frameless, transparent, floating `NSPanel` tailored for the Orbs radial-wheel interface.
/// Keeps the center orb anchored in screen space as the window dynamically breathes to fit
/// the expanded wheel and drop shadows without clipping.
@MainActor
public final class FloatingGlassWindow: NSPanel {
    public init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        isOpaque = false
        backgroundColor = .clear
        hasShadow = false // SwiftUI / Liquid Glass surfaces render precise shaped shadows without rectangular box artifacts.
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        acceptsMouseMovedEvents = true
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
    }

    public override var canBecomeKey: Bool { true }
    public override var canBecomeMain: Bool { true }

    /// Smoothly resizes the panel around its current center point so the orb stays pinned
    /// on the desktop during expand/contract transitions.
    public func resizeKeepingCenter(to newSize: CGSize, animated: Bool = true) {
        let currentFrame = frame
        let center = CGPoint(x: currentFrame.midX, y: currentFrame.midY)
        let targetOrigin = CGPoint(
            x: (center.x - newSize.width / 2.0).rounded(),
            y: (center.y - newSize.height / 2.0).rounded()
        )
        var targetFrame = NSRect(origin: targetOrigin, size: newSize)

        // Keep the orb comfortably inside the active screen's visible frame.
        if let screenFrame = (screen ?? NSScreen.main)?.visibleFrame {
            targetFrame.origin.x = min(max(targetFrame.origin.x, screenFrame.minX + 12), screenFrame.maxX - targetFrame.width - 12)
            targetFrame.origin.y = min(max(targetFrame.origin.y, screenFrame.minY + 12), screenFrame.maxY - targetFrame.height - 12)
        }

        guard abs(currentFrame.width - targetFrame.width) > 0.5 ||
              abs(currentFrame.height - targetFrame.height) > 0.5 else {
            return
        }

        if animated {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.28
                ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
                animator().setFrame(targetFrame, display: true)
            }
        } else {
            setFrame(targetFrame, display: true)
        }
    }
}

/// AppKit `NSVisualEffectView` bridge used as the graceful fallback on macOS 14–15
/// and anywhere explicit behind-window HUD/popover vibrancy is desired.
public struct VisualEffectView: NSViewRepresentable {
    public var material: NSVisualEffectView.Material
    public var blendingMode: NSVisualEffectView.BlendingMode
    public var state: NSVisualEffectView.State

    public init(
        material: NSVisualEffectView.Material = .hudWindow,
        blendingMode: NSVisualEffectView.BlendingMode = .behindWindow,
        state: NSVisualEffectView.State = .active
    ) {
        self.material = material
        self.blendingMode = blendingMode
        self.state = state
    }

    public func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = state
        view.isEmphasized = false
        return view
    }

    public func updateNSView(_ view: NSVisualEffectView, context: Context) {
        view.material = material
        view.blendingMode = blendingMode
        view.state = state
    }
}

/// Adaptive Liquid Glass surface modifier:
/// - On **macOS 26+**: applies native SwiftUI `glassEffect(_:in:)` for true optical refraction.
/// - On **macOS 14–15**: falls back gracefully to `NSVisualEffectView` (`.hudWindow`/`.popover`) + `.ultraThinMaterial`.
public struct OrbsGlassBackground<S: InsettableShape>: View {
    @Environment(\.colorScheme) private var colorScheme
    public let shape: S
    public var interactive: Bool
    public var emphasis: Double

    public init(shape: S, interactive: Bool = true, emphasis: Double = 0.0) {
        self.shape = shape
        self.interactive = interactive
        self.emphasis = emphasis
    }

    public var body: some View {
        let hairline = colorScheme == .dark
            ? Color.white.opacity(0.22 + emphasis * 0.24)
            : Color.black.opacity(0.08 + emphasis * 0.14)

        let tintFill = colorScheme == .dark
            ? Color.white.opacity(0.05 + emphasis * 0.14)
            : Color.white.opacity(0.32 + emphasis * 0.28)

        Group {
            if #available(macOS 26.0, *) {
                shape
                    .fill(tintFill)
                    .glassEffect(
                        interactive ? .regular.interactive() : .regular,
                        in: shape
                    )
            } else {
                ZStack {
                    VisualEffectView(
                        material: emphasis > 0.3 ? .popover : .hudWindow,
                        blendingMode: .behindWindow,
                        state: .active
                    )
                    .clipShape(shape)

                    shape.fill(.ultraThinMaterial)
                    shape.fill(tintFill)
                }
            }
        }
        .overlay {
            shape.strokeBorder(hairline, lineWidth: 0.5)
        }
    }
}

public extension View {
    /// Applies Orbs' matte monochrome Liquid Glass material clipped to `shape`.
    func orbsGlass<S: InsettableShape>(
        in shape: S,
        interactive: Bool = true,
        emphasis: Double = 0.0
    ) -> some View {
        background {
            OrbsGlassBackground(shape: shape, interactive: interactive, emphasis: emphasis)
        }
    }
}
