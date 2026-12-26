import SwiftUI

/// Annular pie slice geometry with rounded visual breathing gaps between segments.
public struct SliceShape: InsettableShape {
    public var startAngle: Angle
    public var endAngle: Angle
    public var innerRadius: CGFloat
    public var outerRadius: CGFloat
    public var insetAmount: CGFloat = 0

    public init(
        startAngle: Angle,
        endAngle: Angle,
        innerRadius: CGFloat,
        outerRadius: CGFloat,
        insetAmount: CGFloat = 0
    ) {
        self.startAngle = startAngle
        self.endAngle = endAngle
        self.innerRadius = innerRadius
        self.outerRadius = outerRadius
        self.insetAmount = insetAmount
    }

    public func inset(by amount: CGFloat) -> SliceShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    public func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let rIn = max(1, innerRadius + insetAmount)
        let rOut = max(rIn + 1, outerRadius - insetAmount)

        var path = Path()
        path.addArc(
            center: center,
            radius: rOut,
            startAngle: startAngle,
            endAngle: endAngle,
            clockwise: false
        )
        path.addArc(
            center: center,
            radius: rIn,
            startAngle: endAngle,
            endAngle: startAngle,
            clockwise: true
        )
        path.closeSubpath()
        return path
    }
}

/// Interactive radial format wheel surrounding the center orb.
/// Uses exact trigonometric hit-testing (`atan2` + `hypot`) so pointer hover and
/// drag-to-slice-and-release follow every curved annular segment with zero bounding-box overlap.
///
/// NOTE (macOS 26 Liquid Glass): Glass shapes are rendered via `RadialWheelGlassLayer`
/// inside `GlassEffectContainer`, while text labels are rendered via `RadialWheelLabelsLayer`
/// **outside** `GlassEffectContainer` so system glass compositing never blurs or occludes labels.
public struct RadialWheelView: View {
    @Environment(\.colorScheme) private var colorScheme

    public static let innerRadius: CGFloat = 88
    public static let outerRadius: CGFloat = 162
    public static let canvasSize: CGFloat = (outerRadius + 24) * 2
    public static let hoverLift: CGFloat = 6
    private static let gapDegrees: Double = 5.6

    public let formats: [ConversionFormat]
    public let hoveredFormat: ConversionFormat?
    public let glassPreset: OrbGlassPreset
    public let lowPower: Bool
    public let onHoverChange: (ConversionFormat?) -> Void
    public let onSelect: (ConversionFormat) -> Void

    public init(
        formats: [ConversionFormat],
        hoveredFormat: ConversionFormat?,
        glassPreset: OrbGlassPreset = .regular,
        lowPower: Bool = false,
        onHoverChange: @escaping (ConversionFormat?) -> Void,
        onSelect: @escaping (ConversionFormat) -> Void
    ) {
        self.formats = formats
        self.hoveredFormat = hoveredFormat
        self.glassPreset = glassPreset
        self.lowPower = lowPower
        self.onHoverChange = onHoverChange
        self.onSelect = onSelect
    }

    public var body: some View {
        ZStack {
            ForEach(Array(formats.enumerated()), id: \.element.id) { index, format in
                let angles = Self.angles(forIndex: index, count: formats.count)
                let isHovered = hoveredFormat == format
                let available = format.isEncoderAvailable
                let midRadians = (angles.start.radians + angles.end.radians) / 2.0
                let liftOffset: CGFloat = (isHovered && available) ? Self.hoverLift : 0

                let sliceShape = SliceShape(
                    startAngle: angles.start,
                    endAngle: angles.end,
                    innerRadius: Self.innerRadius,
                    outerRadius: Self.outerRadius
                )

                sliceShape
                    .fill(Color.clear)
                    .frame(width: Self.canvasSize, height: Self.canvasSize)
                    .orbsLiquidGlass(
                        in: sliceShape,
                        style: glassPreset == .clear ? .clear : .regular,
                        interactive: available,
                        emphasis: isHovered && available ? 0.48 : (glassPreset == .tinted ? 0.36 : 0.0),
                        lowPower: lowPower
                    )
                    .offset(
                        x: cos(midRadians) * liftOffset,
                        y: sin(midRadians) * liftOffset
                    )
                    .scaleEffect(isHovered && available ? 1.045 : 1.0)
                    .opacity(available ? 1.0 : 0.42)
                    .animation(.spring(response: 0.30, dampingFraction: 0.76), value: isHovered)
                    .help(available ? "Convert to \(format.displayName)" : "\(format.displayName) encoder unavailable on this macOS version")
            }
        }
        .frame(width: Self.canvasSize, height: Self.canvasSize)
        .contentShape(Circle())
        .onContinuousHover(coordinateSpace: .local) { phase in
            switch phase {
            case .active(let point):
                let hit = Self.hitTest(
                    point: point,
                    in: CGSize(width: Self.canvasSize, height: Self.canvasSize),
                    formats: formats
                )
                onHoverChange(hit)
            case .ended:
                onHoverChange(nil)
            }
        }
        .onTapGesture(coordinateSpace: .local) { point in
            if let hit = Self.hitTest(
                point: point,
                in: CGSize(width: Self.canvasSize, height: Self.canvasSize),
                formats: formats
            ), hit.isEncoderAvailable {
                onSelect(hit)
            }
        }
    }

    // MARK: - Exact Trigonometric Geometry & Hit-Testing

    /// Computes start/end angles for slice `index`, anchored symmetrically from top (`-90°`).
    public static func angles(forIndex index: Int, count: Int) -> (start: Angle, end: Angle) {
        guard count > 0 else { return (.zero, .zero) }
        let span = 360.0 / Double(count)
        let startDeg = -90.0 + Double(index) * span + gapDegrees / 2.0
        let endDeg = -90.0 + Double(index + 1) * span - gapDegrees / 2.0
        return (.degrees(startDeg), .degrees(endDeg))
    }

    /// Maps a local point inside the radial wheel canvas to its exact annular slice using
    /// polar distance (`hypot`) and angle (`atan2`).
    public static func hitTest(point: CGPoint, in size: CGSize, formats: [ConversionFormat]) -> ConversionFormat? {
        guard !formats.isEmpty else { return nil }
        let dx = Double(point.x - size.width / 2.0)
        let dy = Double(point.y - size.height / 2.0)
        let distance = hypot(dx, dy)

        // Allow generous outer tolerance matching hovered radial lift.
        guard distance >= Double(innerRadius - 2), distance <= Double(outerRadius + hoverLift + 4) else {
            return nil
        }

        // Convert atan2 output (-pi...pi, 0 = right, +pi/2 = down) to [0, 360) measured clockwise from top (-90°).
        var deg = atan2(dy, dx) * 180.0 / .pi
        deg += 90.0
        while deg < 0 { deg += 360.0 }
        while deg >= 360.0 { deg -= 360.0 }

        let span = 360.0 / Double(formats.count)
        let index = Int(floor(deg / span))
        guard index >= 0, index < formats.count else { return nil }

        // Respect thin visual gap margin between slices.
        let localInSlice = deg - Double(index) * span
        let halfGap = gapDegrees / 2.0
        if localInSlice < halfGap * 0.4 || localInSlice > span - halfGap * 0.4 {
            return nil
        }
        return formats[index]
    }
}

/// Crisp SF Pro format labels rendered **outside** `GlassEffectContainer` so macOS 26
/// Liquid Glass compositing never blurs, washes out, or hides slice names.
public struct RadialWheelLabelsLayer: View {
    @Environment(\.colorScheme) private var colorScheme
    public let formats: [ConversionFormat]
    public let hoveredFormat: ConversionFormat?

    public init(formats: [ConversionFormat], hoveredFormat: ConversionFormat?) {
        self.formats = formats
        self.hoveredFormat = hoveredFormat
    }

    public var body: some View {
        ZStack {
            ForEach(Array(formats.enumerated()), id: \.element.id) { index, format in
                let angles = RadialWheelView.angles(forIndex: index, count: formats.count)
                let isHovered = hoveredFormat == format
                let available = format.isEncoderAvailable
                let midRadians = (angles.start.radians + angles.end.radians) / 2.0
                let liftOffset: CGFloat = (isHovered && available) ? RadialWheelView.hoverLift : 0
                let labelRadius = (RadialWheelView.innerRadius + RadialWheelView.outerRadius) / 2.0 + liftOffset

                VStack(spacing: 1.5) {
                    Text(format.displayName)
                        .font(.system(
                            size: 12.5,
                            weight: isHovered && available ? .bold : .semibold
                        ))
                        .tracking(0.25)
                        .foregroundStyle(
                            available
                                ? (colorScheme == .dark ? Color.white : Color.black)
                                : Color.primary.opacity(0.45)
                        )
                        .shadow(
                            color: colorScheme == .dark ? Color.black.opacity(0.55) : Color.white.opacity(0.65),
                            radius: 2,
                            y: 0.5
                        )

                    if !available {
                        Text("Unavailable")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(Color.primary.opacity(0.52))
                    } else if isHovered {
                        Text(format.subtitle)
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(colorScheme == .dark ? Color.white.opacity(0.82) : Color.black.opacity(0.72))
                            .transition(.opacity)
                    }
                }
                .allowsHitTesting(false)
                .position(
                    x: RadialWheelView.canvasSize / 2.0 + cos(midRadians) * labelRadius,
                    y: RadialWheelView.canvasSize / 2.0 + sin(midRadians) * labelRadius
                )
                .animation(.spring(response: 0.30, dampingFraction: 0.76), value: isHovered)
            }
        }
        .frame(width: RadialWheelView.canvasSize, height: RadialWheelView.canvasSize)
        .allowsHitTesting(false)
    }
}
