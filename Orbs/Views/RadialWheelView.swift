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
public struct RadialWheelView: View {
    @Environment(\.colorScheme) private var colorScheme

    public static let innerRadius: CGFloat = 82
    public static let outerRadius: CGFloat = 158
    public static let canvasSize: CGFloat = (outerRadius + 24) * 2
    public static let hoverLift: CGFloat = 6
    private static let gapDegrees: Double = 3.2

    public let formats: [ConversionFormat]
    public let hoveredFormat: ConversionFormat?
    public let onHoverChange: (ConversionFormat?) -> Void
    public let onSelect: (ConversionFormat) -> Void

    public init(
        formats: [ConversionFormat],
        hoveredFormat: ConversionFormat?,
        onHoverChange: @escaping (ConversionFormat?) -> Void,
        onSelect: @escaping (ConversionFormat) -> Void
    ) {
        self.formats = formats
        self.hoveredFormat = hoveredFormat
        self.onHoverChange = onHoverChange
        self.onSelect = onSelect
    }

    public var body: some View {
        ZStack {
            #if compiler(>=6.2)
            // Native macOS 26 GlassEffectContainer merges optical refraction smoothly across slices.
            if #available(macOS 26.0, *) {
                GlassEffectContainer(spacing: 4) {
                    slicesLayer
                }
            } else {
                slicesLayer
            }
            #else
            slicesLayer
            #endif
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
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .local)
                .onChanged { value in
                    let hit = Self.hitTest(
                        point: value.location,
                        in: CGSize(width: Self.canvasSize, height: Self.canvasSize),
                        formats: formats
                    )
                    onHoverChange(hit)
                }
                .onEnded { value in
                    if let hit = Self.hitTest(
                        point: value.location,
                        in: CGSize(width: Self.canvasSize, height: Self.canvasSize),
                        formats: formats
                    ) {
                        onSelect(hit)
                    }
                }
        )
    }

    private var slicesLayer: some View {
        ZStack {
            ForEach(Array(formats.enumerated()), id: \.element.id) { index, format in
                let angles = Self.angles(forIndex: index, count: formats.count)
                let isHovered = hoveredFormat == format
                let available = format.isEncoderAvailable
                let midRadians = (angles.start.radians + angles.end.radians) / 2.0
                let liftOffset: CGFloat = (isHovered && available) ? Self.hoverLift : 0
                let labelRadius = (Self.innerRadius + Self.outerRadius) / 2.0 + liftOffset

                let sliceShape = SliceShape(
                    startAngle: angles.start,
                    endAngle: angles.end,
                    innerRadius: Self.innerRadius,
                    outerRadius: Self.outerRadius
                )

                ZStack {
                    sliceShape
                        .fill(Color.clear)
                        .orbsGlass(
                            in: sliceShape,
                            interactive: available,
                            emphasis: isHovered && available ? 0.55 : (available ? 0.0 : -0.04)
                        )
                        .shadow(
                            color: Color.black.opacity(
                                isHovered && available
                                    ? (colorScheme == .dark ? 0.42 : 0.16)
                                    : (colorScheme == .dark ? 0.24 : 0.07)
                            ),
                            radius: isHovered ? 14 : 8,
                            x: 0,
                            y: isHovered ? 5 : 3
                        )
                        .offset(
                            x: cos(midRadians) * liftOffset,
                            y: sin(midRadians) * liftOffset
                        )
                        // Subtle 3D spatial tilt lifting hovered slice toward the viewer
                        .rotation3DEffect(
                            .degrees(isHovered && available ? 9.0 : 0.0),
                            axis: (x: -sin(midRadians), y: cos(midRadians), z: 0),
                            perspective: 0.55
                        )
                        .scaleEffect(isHovered && available ? 1.035 : 1.0)
                        .opacity(available ? 1.0 : 0.44)

                    VStack(spacing: 1.5) {
                        Text(format.displayName)
                            .font(.system(
                                size: 12.5,
                                weight: isHovered && available ? .semibold : .medium,
                                design: .rounded
                            ))
                            .tracking(0.5)
                            .foregroundStyle(
                                available
                                    ? Color.primary.opacity(isHovered ? 1.0 : 0.84)
                                    : Color.secondary.opacity(0.68)
                            )

                        if !available {
                            Text("N/A")
                                .font(.system(size: 7.5, weight: .semibold, design: .rounded))
                                .tracking(0.4)
                                .foregroundStyle(Color.secondary.opacity(0.75))
                        } else if isHovered {
                            Text(format.subtitle)
                                .font(.system(size: 8.5, weight: .regular, design: .rounded))
                                .foregroundStyle(Color.secondary)
                                .transition(.opacity)
                        }
                    }
                    .position(
                        x: Self.canvasSize / 2.0 + cos(midRadians) * labelRadius,
                        y: Self.canvasSize / 2.0 + sin(midRadians) * labelRadius
                    )
                }
                .animation(.spring(response: 0.30, dampingFraction: 0.76), value: isHovered)
                .help(available ? "Convert to \(format.displayName)" : "\(format.displayName) encoder unavailable on this macOS version")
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
