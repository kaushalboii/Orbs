import AppKit
import SwiftUI

/// Frameless, transparent, weightless overlay `NSPanel` for Orbs.
/// Floats above every macOS app — including full-screen Spaces — and can be summoned
/// right at the cursor with **⌃⌘O** (`Control + Command + O`) or dragged freely.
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

    public func resizeKeepingCenter(to newSize: CGSize, animated: Bool = false) {
        let currentFrame = frame
        let center = CGPoint(x: currentFrame.midX, y: currentFrame.midY)
        let targetFrame = clampedFrame(centeredAt: center, size: newSize, preferredScreen: screen)

        guard abs(currentFrame.width - targetFrame.width) > 0.5 ||
              abs(currentFrame.height - targetFrame.height) > 0.5 else {
            return
        }

        // Apply immediately without animating NSPanel.frame so macOS 26's Liquid Glass
        // Metal backing surface never stays stuck clipped at the previous window size.
        setFrame(targetFrame, display: true)
        if let cv = contentView {
            cv.frame = NSRect(origin: .zero, size: targetFrame.size)
            cv.needsLayout = true
            cv.layoutSubtreeIfNeeded()
        }
        invalidateShadow()
    }

    public func summonAtCursor(size: CGSize) {
        let mouseLocation = NSEvent.mouseLocation
        let activeScreen = NSScreen.screens.first { $0.frame.contains(mouseLocation) } ?? NSScreen.main
        let targetFrame = clampedFrame(centeredAt: mouseLocation, size: size, preferredScreen: activeScreen)
        setFrame(targetFrame, display: true)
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

/// AppKit `NSVisualEffectView` fallback used ONLY on macOS 14–15 or Xcode 16 toolchains.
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

/// Pure, unadorned native Apple **Liquid Glass** modifier:
/// - **macOS 26+ (Swift 6.2+)**: applies Apple's raw `.glassEffect(_:in:)` directly with
///   **zero milky gradient fills and zero fake glossy stickers** so true optical refraction,
///   edge lensing, and adaptive specular rims shine through cleanly.
/// - **macOS 14–15 / Xcode 16**: graceful `NSVisualEffectView` + `.ultraThinMaterial` fallback.
public struct PureLiquidGlassModifier<S: InsettableShape>: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let shape: S
    let style: OrbsGlassStyle
    let interactive: Bool
    let emphasis: Double
    let lowPower: Bool

    public func body(content: Content) -> some View {
        if lowPower || reduceTransparency {
            content.background { lightweightSurface }
        } else {
            #if compiler(>=6.2)
            if #available(macOS 26.0, *) {
                let base: Glass = (style == .regular) ? .regular : .clear
                let withInteract = interactive ? base.interactive() : base
                let finalGlass = emphasis > 0.25
                    ? withInteract.tint(Color.primary.opacity(colorScheme == .dark ? 0.14 : 0.08))
                    : withInteract
                content.glassEffect(finalGlass, in: shape)
            } else {
                content.background { fallbackSurface }
            }
            #else
            content.background { fallbackSurface }
            #endif
        }
    }

    @ViewBuilder
    private var lightweightSurface: some View {
        ZStack {
            shape.fill(
                colorScheme == .dark
                    ? Color(white: 0.13, opacity: 0.90)
                    : Color(white: 0.97, opacity: 0.90)
            )
            shape.strokeBorder(
                colorScheme == .dark ? Color.white.opacity(0.20) : Color.black.opacity(0.10),
                lineWidth: 0.6
            )
        }
    }

    @ViewBuilder
    private var fallbackSurface: some View {
        ZStack {
            VisualEffectView(
                material: style == .regular ? .popover : .hudWindow,
                blendingMode: .behindWindow,
                state: .active
            )
            .clipShape(shape)

            shape.fill(.ultraThinMaterial)
            shape.strokeBorder(
                colorScheme == .dark ? Color.white.opacity(0.24) : Color.black.opacity(0.10),
                lineWidth: 0.6
            )
        }
    }
}

public extension View {
    /// Applies Apple's native **Liquid Glass** `.buttonStyle(.glass)` / `.glassProminent`
    /// on macOS 26+, falling back cleanly on macOS 14–15 or when Low-Power / Reduce Transparency is active.
    @ViewBuilder
    func orbsGlassButton(prominent: Bool = false, lowPower: Bool = false) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *), !lowPower {
            if prominent {
                self.buttonStyle(.glassProminent)
            } else {
                self.buttonStyle(.glass)
            }
        } else {
            self.buttonStyle(.plain)
                .padding(.horizontal, 11)
                .padding(.vertical, 5)
                .orbsLiquidGlass(in: Capsule(), style: .regular, interactive: true, emphasis: prominent ? 0.42 : 0.0, lowPower: lowPower)
        }
        #else
        self.buttonStyle(.plain)
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .orbsLiquidGlass(in: Capsule(), style: .regular, interactive: true, emphasis: prominent ? 0.42 : 0.0, lowPower: lowPower)
        #endif
    }

    /// Applies **pure, native macOS Liquid Glass** with zero milky fills obscuring refraction.
    /// Automatically falls back to lightweight surfaces when `lowPower` or macOS Reduce Transparency is active.
    func orbsLiquidGlass<S: InsettableShape>(
        in shape: S,
        style: OrbsGlassStyle = .clear,
        interactive: Bool = true,
        emphasis: Double = 0.0,
        lowPower: Bool = false
    ) -> some View {
        modifier(
            PureLiquidGlassModifier(
                shape: shape,
                style: style,
                interactive: interactive,
                emphasis: emphasis,
                lowPower: lowPower
            )
        )
    }

    func orbsGlass<S: InsettableShape>(
        in shape: S,
        interactive: Bool = true,
        emphasis: Double = 0.0,
        lowPower: Bool = false
    ) -> some View {
        orbsLiquidGlass(in: shape, style: .clear, interactive: interactive, emphasis: emphasis, lowPower: lowPower)
    }
}
