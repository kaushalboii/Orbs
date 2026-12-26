import AppKit
import SwiftUI

/// Frameless, transparent, weightless spatial overlay `NSPanel` for Orbs v2.0.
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
        hasShadow = false
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovable = true
        isMovableByWindowBackground = true
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.floatingWindow)) + 2)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        acceptsMouseMovedEvents = true
        ignoresMouseEvents = false
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
    }

    public override var canBecomeKey: Bool { true }
    public override var canBecomeMain: Bool { true }

    public func resizeKeepingCenter(to newSize: CGSize, animated: Bool = true) {
        let currentFrame = frame
        let center = CGPoint(x: currentFrame.midX, y: currentFrame.midY)
        let targetFrame = clampedFrame(centeredAt: center, size: newSize, preferredScreen: screen)

        guard abs(currentFrame.width - targetFrame.width) > 0.5 ||
              abs(currentFrame.height - targetFrame.height) > 0.5 else {
            return
        }

        if animated {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.32
                ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.20, 1.0, 0.32, 1.0)
                animator().setFrame(targetFrame, display: true)
            }
        } else {
            setFrame(targetFrame, display: true)
        }
    }

    public func summonAtCursor(size: CGSize) {
        let mouseLocation = NSEvent.mouseLocation
        let activeScreen = NSScreen.screens.first { $0.frame.contains(mouseLocation) } ?? NSScreen.main
        let targetFrame = clampedFrame(centeredAt: mouseLocation, size: size, preferredScreen: activeScreen)
        setFrame(targetFrame, display: true)
        // Non-activating overlay reveal (OpenShelf / Arc pattern): floats above full-screen apps without stealing focus.
        orderFrontRegardless()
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

/// AppKit `NSVisualEffectView` bridge used solely as a translucent fallback on macOS 14–15
/// and when building on Xcode 16 toolchains prior to the macOS 26 SDK.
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

public enum OrbsGlassStyle: Sendable {
    case clear
    case regular
}

/// Spatial multi-layered Liquid Glass surface inspired by visionOS & next-gen Apple glass:
/// - **macOS 26+ (Swift 6.2+)**: real native `glassEffect(_:in:)` paired with dual optical
///   caustic rims (ice-white key highlight + cool bounce edge) and subtle internal depth lens.
/// - **macOS 14–15 / Xcode 16**: graceful `NSVisualEffectView` + `.ultraThinMaterial` fallback
///   carrying the exact same sculpted caustic rim geometry.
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
        let e = max(0.0, emphasis)
        let isDark = (colorScheme == .dark)

        Group {
            #if compiler(>=6.2)
            if #available(macOS 26.0, *) {
                let baseGlass: Glass = (style == .clear) ? .clear : .regular
                let configured = interactive ? baseGlass.interactive() : baseGlass
                let tinted = e > 0.04
                    ? configured.tint(Color.white.opacity(isDark ? e * 0.22 : e * 0.30))
                    : configured

                shape
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(isDark ? 0.09 + e * 0.10 : 0.34 + e * 0.16),
                                Color.white.opacity(isDark ? 0.015 : 0.08),
                                Color.white.opacity(isDark ? 0.04 + e * 0.04 : 0.18)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .glassEffect(tinted, in: shape)
            } else {
                fallbackGlassSurface(emphasis: e, isDark: isDark)
            }
            #else
            fallbackGlassSurface(emphasis: e, isDark: isDark)
            #endif
        }
        // Subtle prismatic internal Fresnel bevel
        .overlay {
            shape.strokeBorder(
                LinearGradient(
                    colors: [
                        Color.white.opacity(isDark ? min(0.86, 0.42 + e * 0.38) : 0.96),
                        Color(red: 0.86, green: 0.92, blue: 1.0).opacity(isDark ? 0.18 + e * 0.16 : 0.42),
                        Color.white.opacity(isDark ? 0.06 : 0.18),
                        Color(red: 0.88, green: 0.90, blue: 0.98).opacity(isDark ? 0.24 + e * 0.18 : 0.30)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: e > 0.25 ? 1.15 : 0.85
            )
        }
        // Ultra-crisp inner shadow lip for thick sculpted crystal feel
        .overlay {
            shape
                .inset(by: 1.0)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(isDark ? 0.18 : 0.55),
                            Color.clear,
                            Color.black.opacity(isDark ? 0.28 : 0.06)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.75
                )
        }
    }

    @ViewBuilder
    private func fallbackGlassSurface(emphasis e: Double, isDark: Bool) -> some View {
        ZStack {
            VisualEffectView(
                material: style == .regular ? .popover : .hudWindow,
                blendingMode: .behindWindow,
                state: .active
            )
            .clipShape(shape)

            shape.fill(.ultraThinMaterial)
            shape.fill(
                LinearGradient(
                    colors: [
                        Color.white.opacity(isDark ? 0.11 + e * 0.12 : 0.44 + e * 0.18),
                        Color.white.opacity(isDark ? 0.02 + e * 0.05 : 0.14 + e * 0.10),
                        Color.white.opacity(isDark ? 0.05 : 0.26)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
        }
    }
}

public extension View {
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

    func orbsGlass<S: InsettableShape>(
        in shape: S,
        interactive: Bool = true,
        emphasis: Double = 0.0
    ) -> some View {
        orbsLiquidGlass(in: shape, style: .clear, interactive: interactive, emphasis: emphasis)
    }
}
