import AppKit
import SwiftUI

/// Frameless, transparent, weightless overlay `NSPanel` for Orbs.
/// Floats effortlessly above every macOS app — including full-screen Spaces — and can be
/// summoned anywhere at the cursor with **⌃⌘O** (`Control + Command + O`) or dragged freely.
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
        hasShadow = false // Native Liquid Glass renders exact shaped refraction & shadows.
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
        // Float above normal and full-screen windows across all Spaces.
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.floatingWindow)) + 2)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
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
        var targetFrame = clampedFrame(centeredAt: center, size: newSize, preferredScreen: screen)

        guard abs(currentFrame.width - targetFrame.width) > 0.5 ||
              abs(currentFrame.height - targetFrame.height) > 0.5 else {
            return
        }

        if animated {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.30
                ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
                animator().setFrame(targetFrame, display: true)
            }
        } else {
            setFrame(targetFrame, display: true)
        }
    }

    /// Summons the floating Orbit overlay cleanly at the current mouse cursor location
    /// (clamped inside the active screen's visible frame).
    public func summonAtCursor(size: CGSize) {
        let mouseLocation = NSEvent.mouseLocation
        let activeScreen = NSScreen.screens.first { $0.frame.contains(mouseLocation) } ?? NSScreen.main
        let targetFrame = clampedFrame(centeredAt: mouseLocation, size: size, preferredScreen: activeScreen)
        setFrame(targetFrame, display: true)
        orderFrontRegardless()
        makeKey()
    }

    private func clampedFrame(centeredAt center: CGPoint, size: CGSize, preferredScreen: NSScreen?) -> NSRect {
        var targetFrame = NSRect(
            x: (center.x - size.width / 2.0).rounded(),
            y: (center.y - size.height / 2.0).rounded(),
            width: size.width,
            height: size.height
        )
        if let screenFrame = (preferredScreen ?? NSScreen.main)?.visibleFrame {
            targetFrame.origin.x = min(max(targetFrame.origin.x, screenFrame.minX + 12), screenFrame.maxX - targetFrame.width - 12)
            targetFrame.origin.y = min(max(targetFrame.origin.y, screenFrame.minY + 12), screenFrame.maxY - targetFrame.height - 12)
        }
        return targetFrame
    }
}

/// AppKit `NSVisualEffectView` bridge used solely as a graceful translucent fallback on
/// macOS 14–15 where native macOS 26 `glassEffect` is unavailable.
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

/// Style hint controlling refraction clarity across Orbs' pure Liquid Glass surfaces.
public enum OrbsGlassStyle: Sendable {
    /// Crystal-clear optical glass (ideal for the floating orb & radial slices).
    case clear
    /// Slightly frosted regular glass (ideal for text-bearing popovers & onboarding).
    case regular
}

/// Pure native macOS Liquid Glass surface:
/// - **macOS 26+**: renders **100% native** SwiftUI `glassEffect(_:in:)` with zero muddy opaque fills,
///   crisp specular caustic rim highlights, and optical interactivity.
/// - **macOS 14–15**: graceful `NSVisualEffectView` (`.hudWindow`/`.popover`, `.behindWindow`) +
///   `.ultraThinMaterial` fallback with matching specular hairline borders.
public struct OrbsGlassBackground<S: InsettableShape>: View {
    @Environment(\.colorScheme) private var colorScheme
    public let shape: S
    public var style: OrbsGlassStyle
    public var interactive: Bool
    public var emphasis: Double

    public init(
        shape: S,
        style: OrbsGlassStyle = .clear,
        interactive: Bool = true,
        emphasis: Double = 0.0
    ) {
        self.shape = shape
        self.style = style
        self.interactive = interactive
        self.emphasis = emphasis
    }

    public var body: some View {
        let clampedEmphasis = max(0.0, emphasis)
        let hairlineAlpha = colorScheme == .dark
            ? (0.24 + clampedEmphasis * 0.34)
            : (0.10 + clampedEmphasis * 0.22)

        Group {
            #if compiler(>=6.2)
            if #available(macOS 26.0, *) {
                let baseGlass: Glass = (style == .clear) ? .clear : .regular
                let configured = interactive ? baseGlass.interactive() : baseGlass
                let tinted = clampedEmphasis > 0.05
                    ? configured.tint(Color.white.opacity(colorScheme == .dark ? clampedEmphasis * 0.20 : clampedEmphasis * 0.28))
                    : configured

                shape
                    .fill(Color.white.opacity(colorScheme == .dark ? 0.015 + clampedEmphasis * 0.06 : 0.04 + clampedEmphasis * 0.10))
                    .glassEffect(tinted, in: shape)
            } else {
                fallbackGlassSurface(clampedEmphasis: clampedEmphasis)
            }
            #else
            fallbackGlassSurface(clampedEmphasis: clampedEmphasis)
            #endif
        }
        .overlay {
            // Luminous optical caustic rim highlight around every glass element
            shape.strokeBorder(
                LinearGradient(
                    colors: [
                        Color.white.opacity(colorScheme == .dark ? min(0.72, hairlineAlpha + 0.18) : min(0.95, 0.72 + clampedEmphasis * 0.2)),
                        Color.white.opacity(colorScheme == .dark ? hairlineAlpha * 0.45 : 0.28),
                        colorScheme == .dark
                            ? Color.white.opacity(hairlineAlpha * 0.62)
                            : Color.black.opacity(hairlineAlpha * 0.65)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 0.65
            )
        }
    }

    @ViewBuilder
    private func fallbackGlassSurface(clampedEmphasis: Double) -> some View {
        ZStack {
            VisualEffectView(
                material: style == .regular ? .popover : .hudWindow,
                blendingMode: .behindWindow,
                state: .active
            )
            .clipShape(shape)

            shape.fill(.ultraThinMaterial)
            shape.fill(
                colorScheme == .dark
                    ? Color.white.opacity(0.03 + clampedEmphasis * 0.12)
                    : Color.white.opacity(0.22 + clampedEmphasis * 0.24)
            )
        }
    }
}

public extension View {
    /// Applies Orbs' pure monochrome **Liquid Glass** material clipped to `shape`.
    func orbsLiquidGlass<S: InsettableShape>(
        in shape: S,
        style: OrbsGlassStyle = .clear,
        interactive: Bool = true,
        emphasis: Double = 0.0
    ) -> some View {
        background {
            OrbsGlassBackground(shape: shape, style: style, interactive: interactive, emphasis: emphasis)
        }
    }

    /// Backwards-compatible alias kept for clean readability.
    func orbsGlass<S: InsettableShape>(
        in shape: S,
        interactive: Bool = true,
        emphasis: Double = 0.0
    ) -> some View {
        orbsLiquidGlass(in: shape, style: .clear, interactive: interactive, emphasis: emphasis)
    }
}
