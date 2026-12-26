import SwiftUI
import AppKit

/// The compact `132pt` circular glass hub at the core of Orbs.
/// Adapts seamlessly across every state in `OrbState`:
/// `idle`, `hoveringFiles`, `ready`, `converting`, `completed`, and `error`.
public struct CenterOrbView: View {
    @Environment(\.colorScheme) private var colorScheme

    public static let diameter: CGFloat = 132

    public let state: OrbState
    public let hoveredFormat: ConversionFormat?
    public let isDraggingOver: Bool
    public let removeBackground: Bool
    public let glassPreset: OrbGlassPreset
    public let idleOpacity: Double
    public let lowPower: Bool
    public let onTapIdle: () -> Void
    public let onDismiss: () -> Void
    public let onCancel: () -> Void

    @State private var pulsePhase = false
    @State private var checkmarkTrim: CGFloat = 0
    @State private var hoverCancel = false

    public init(
        state: OrbState,
        hoveredFormat: ConversionFormat?,
        isDraggingOver: Bool,
        removeBackground: Bool = false,
        glassPreset: OrbGlassPreset = .regular,
        idleOpacity: Double = 1.0,
        lowPower: Bool = false,
        onTapIdle: @escaping () -> Void,
        onDismiss: @escaping () -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.state = state
        self.hoveredFormat = hoveredFormat
        self.isDraggingOver = isDraggingOver
        self.removeBackground = removeBackground
        self.glassPreset = glassPreset
        self.idleOpacity = idleOpacity
        self.lowPower = lowPower
        self.onTapIdle = onTapIdle
        self.onDismiss = onDismiss
        self.onCancel = onCancel
    }

    public var body: some View {
        let isHovering = state.isHovering || isDraggingOver
        let scale: CGFloat = isHovering ? 1.06 : 1.0
        let resolvedStyle: OrbsGlassStyle = glassPreset == .clear ? .clear : .regular
        let resolvedEmphasis: Double = isHovering ? 0.35 : (glassPreset == .tinted ? 0.42 : 0.0)
        let targetOpacity: Double = (state == .idle && !isHovering) ? idleOpacity : 1.0

        ZStack {
            // Concentric breathing pulse ring during drag-hover
            if isHovering && !lowPower {
                Circle()
                    .strokeBorder(
                        colorScheme == .dark ? Color.white.opacity(0.36) : Color.black.opacity(0.18),
                        lineWidth: 1.2
                    )
                    .frame(width: Self.diameter + 8, height: Self.diameter + 8)
                    .scaleEffect(pulsePhase ? 1.26 : 0.98)
                    .opacity(pulsePhase ? 0.0 : 0.85)
                    .animation(.easeOut(duration: 1.15).repeatForever(autoreverses: false), value: pulsePhase)
            }

            // Pure native Liquid Glass sphere (zero milky overlays, zero fake white sticker!)
            contentForState
                .frame(width: Self.diameter, height: Self.diameter)
                .contentShape(Circle())
                .orbsLiquidGlass(
                    in: Circle(),
                    style: resolvedStyle,
                    interactive: true,
                    emphasis: resolvedEmphasis,
                    lowPower: lowPower
                )
                .overlay {
                    // Progress arc hugging outer glass edge during conversion
                    if case .converting(let progress) = state {
                        ZStack {
                            Circle()
                                .stroke(Color.primary.opacity(0.12), lineWidth: 2.5)
                                .padding(3)
                            Circle()
                                .trim(from: 0, to: max(0.06, progress.fraction))
                                .stroke(
                                    Color.primary.opacity(0.92),
                                    style: StrokeStyle(lineWidth: 2.5, lineCap: .round)
                                )
                                .rotationEffect(.degrees(-90))
                                .padding(3)
                                .animation(.spring(response: 0.34, dampingFraction: 0.80), value: progress.fraction)
                        }
                    }
                }
        }
        .scaleEffect(scale)
        .opacity(targetOpacity)
        .animation(.spring(response: 0.36, dampingFraction: 0.78), value: scale)
        .animation(.easeInOut(duration: 0.22), value: targetOpacity)
        .overlay(alignment: .topTrailing) {
            if case .ready = state {
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 8.5, weight: .semibold))
                        .foregroundStyle(Color.primary.opacity(0.78))
                        .frame(width: 20, height: 20)
                        .background {
                            Circle()
                                .fill(Color.clear)
                                .orbsLiquidGlass(in: Circle(), style: .regular, interactive: true, emphasis: 0.2, lowPower: lowPower)
                        }
                }
                .buttonStyle(.plain)
                .offset(x: 4, y: -4)
                .help("Clear (Esc)")
                .transition(.scale(scale: 0.7).combined(with: .opacity))
            }
        }
        .onTapGesture {
            switch state {
            case .idle, .error:
                onTapIdle()
            case .converting:
                onCancel()
            default:
                break
            }
        }
        .onChange(of: state) { _, newValue in
            pulsePhase = newValue.isHovering && !lowPower

            if case .completed = newValue {
                checkmarkTrim = 0
                withAnimation(.spring(response: 0.42, dampingFraction: 0.76).delay(0.05)) {
                    checkmarkTrim = 1
                }
            } else {
                checkmarkTrim = 0
            }
        }
        .onChange(of: isDraggingOver) { _, dragging in
            pulsePhase = (state.isHovering || dragging) && !lowPower
        }
        .onDisappear {
            pulsePhase = false
        }
        .onAppear {
            if state.isHovering { pulsePhase = true }
            if state.isCompleted { checkmarkTrim = 1 }
        }
    }

    @ViewBuilder
    private var contentForState: some View {
        switch state {
        case .idle:
            idleContent

        case .hoveringFiles:
            hoverContent

        case .ready(let files):
            readyContent(files: files)

        case .converting(let progress):
            convertingContent(progress: progress)

        case .completed(let results):
            completedContent(results: results)

        case .error(let message):
            errorContent(message: message)
        }
    }

    // MARK: - State Subviews

    private var idleContent: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color.white.opacity(colorScheme == .dark ? 0.22 : 0.48),
                                Color.white.opacity(colorScheme == .dark ? 0.04 : 0.08),
                                Color.clear
                            ],
                            center: UnitPoint(x: 0.34, y: 0.26),
                            startRadius: 0,
                            endRadius: 28
                        )
                    )
                    .frame(width: 56, height: 56)
                Circle()
                    .strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.75)
                    .frame(width: 56, height: 56)
                Circle()
                    .strokeBorder(Color.primary.opacity(0.32), lineWidth: 1)
                    .frame(width: 44, height: 44)
                Image(systemName: "camera.aperture")
                    .font(.system(size: 21, weight: .ultraLight))
                    .foregroundStyle(Color.primary.opacity(0.90))
            }
            Text("Orbs")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color.secondary)
        }
        .accessibilityLabel("Orbs — Drop files or click to select")
    }

    private var hoverContent: some View {
        VStack(spacing: 7) {
            Image(systemName: "arrow.down.circle")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(Color.primary.opacity(0.92))
            Text("Drop to Convert")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.primary)
        }
    }

    private func readyContent(files: [FileItem]) -> some View {
        VStack(spacing: 6) {
            ZStack(alignment: .topTrailing) {
                thumbnailStack(files: files)

                if files.count > 1 {
                    Text("\(files.count)")
                        .font(.system(size: 10, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(colorScheme == .dark ? Color.black : Color.white)
                        .padding(.horizontal, 5.5)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.primary))
                        .offset(x: 8, y: -6)
                }
            }

            if let hovered = hoveredFormat {
                let targetText = hovered.isEncoderAvailable ? hovered.displayName : "Not Supported"
                Text(targetText)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(hovered.isEncoderAvailable ? .primary : .secondary)
                    .lineLimit(1)
                    .transition(.opacity)
            } else {
                Text(removeBackground
                     ? "Background Removed"
                     : (files.count > 1 ? "\(files.detectedFormatSummary) · \(files.formattedTotalSize)" : files.detectedFormatSummary))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(removeBackground ? .primary : .secondary)
                    .lineLimit(1)
            }
        }
        .animation(.spring(response: 0.25, dampingFraction: 0.82), value: hoveredFormat)
    }

    @ViewBuilder
    private func thumbnailStack(files: [FileItem]) -> some View {
        let primaryImage = files.first?.thumbnailImage
        let isBatch = files.count > 1

        ZStack {
            if isBatch {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.14 : 0.08))
                    .frame(width: 52, height: 52)
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.18), lineWidth: 0.5)
                    )
                    .rotationEffect(.degrees(-8))
                    .offset(x: -5, y: 2)

                if files.count > 2 {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color.primary.opacity(colorScheme == .dark ? 0.10 : 0.06))
                        .frame(width: 52, height: 52)
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.5)
                        )
                        .rotationEffect(.degrees(7))
                        .offset(x: 5, y: 2)
                }
            }

            Group {
                if let primaryImage {
                    Image(nsImage: primaryImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 56, height: 56)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                } else {
                    let placeholderSymbol: String = {
                        guard let utType = files.first?.utType else { return "photo" }
                        if utType.conforms(to: .audio) { return "waveform" }
                        if utType.conforms(to: .movie) || utType.conforms(to: .video) { return "film" }
                        if utType.conforms(to: .pdf) { return "doc.text" }
                        return "photo"
                    }()
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.primary.opacity(0.08))
                        .frame(width: 56, height: 56)
                        .overlay {
                            Image(systemName: placeholderSymbol)
                                .font(.system(size: 20, weight: .light))
                                .foregroundStyle(Color.secondary)
                        }
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(
                        colorScheme == .dark ? Color.white.opacity(0.28) : Color.black.opacity(0.12),
                        lineWidth: 0.5
                    )
            }
            .shadow(color: Color.black.opacity(0.18), radius: 6, y: 3)
        }
        .frame(width: 68, height: 60)
    }

    private func convertingContent(progress: ConversionProgress) -> some View {
        VStack(spacing: 5) {
            if hoverCancel {
                Image(systemName: "stop.fill")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Color.primary.opacity(0.88))
                Text("Cancel")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Color.secondary)
            } else {
                Text(progress.totalCount > 1 ? progress.batchLabel : "\(progress.percentage)%")
                    .font(.system(size: 21, weight: .regular))
                    .monospacedDigit()
                    .foregroundStyle(Color.primary)

                Text(progress.targetFormat.displayName)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.secondary)
            }
        }
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.14)) {
                hoverCancel = hovering
            }
        }
        .help("Click or press Esc to cancel")
    }

    private func completedContent(results: [ConversionResult]) -> some View {
        VStack(spacing: 6) {
            CheckmarkShape()
                .trim(from: 0, to: checkmarkTrim)
                .stroke(
                    Color.primary,
                    style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round)
                )
                .frame(width: 30, height: 22)

            Text(results.count == 1
                 ? (results.spaceDeltaLabel.map { "\(results[0].targetFormat.displayName) · \($0)" } ?? results[0].targetFormat.displayName)
                 : "\(results.count) Saved")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(Color.secondary)
                .lineLimit(1)
        }
    }

    private func errorContent(message: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: "exclamationmark.circle")
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(Color.primary.opacity(0.75))
            Text("Try Again")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color.secondary)
        }
        .help(message)
    }
}

/// Crisp vector checkmark drawn cleanly inside the completed orb.
private struct CheckmarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + rect.width * 0.08, y: rect.minY + rect.height * 0.54))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.38, y: rect.minY + rect.height * 0.88))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.94, y: rect.minY + rect.height * 0.14))
        return path
    }
}
