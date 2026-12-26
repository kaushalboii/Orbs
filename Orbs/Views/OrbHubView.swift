import SwiftUI
import UniformTypeIdentifiers

/// Root view coordinating the pure Liquid Glass onboarding setup, center orb,
/// radial wheel, drag-and-drop bridge, quick-access options popover, and action pills.
public struct OrbHubView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable public var manager: ConversionManager
    public var onDesiredWindowSizeChange: ((CGSize) -> Void)?

    public init(
        manager: ConversionManager,
        onDesiredWindowSizeChange: ((CGSize) -> Void)? = nil
    ) {
        self.manager = manager
        self.onDesiredWindowSizeChange = onDesiredWindowSizeChange
    }

    public static func windowSize(
        for state: OrbState,
        showingOnboarding: Bool = false,
        orbSize: OrbSizePreset = .standard
    ) -> CGSize {
        if showingOnboarding {
            return CGSize(width: 372, height: 432)
        }
        let s = orbSize.wheelScale
        switch state {
        case .ready:
            return CGSize(width: (448 * s).rounded(), height: (466 * s).rounded())
        case .completed:
            return CGSize(width: max(312, (280 * s).rounded()), height: max(274, (256 * s).rounded()))
        case .error:
            return CGSize(width: 272, height: 248)
        case .idle, .hoveringFiles, .converting:
            return CGSize(width: max(224, (244 * s).rounded()), height: max(224, (244 * s).rounded()))
        }
    }

    public var body: some View {
        GeometryReader { geo in
            let showingOnboarding = !manager.preferences.hasCompletedSetup
            let isExpanded = manager.state.isWheelExpanded && !showingOnboarding

            ZStack {
                if showingOnboarding {
                    OnboardingGlassView(preferences: manager.preferences) {
                        onDesiredWindowSizeChange?(Self.windowSize(for: manager.state, showingOnboarding: false, orbSize: manager.preferences.orbSize))
                    }
                    .transition(.scale(scale: 0.90).combined(with: .opacity))
                } else {
                    Group {
                        #if compiler(>=6.2)
                        if #available(macOS 26.0, *) {
                            GlassEffectContainer(spacing: 10) {
                                wheelAndOrbStack(isExpanded: isExpanded)
                            }
                        } else {
                            wheelAndOrbStack(isExpanded: isExpanded)
                        }
                        #else
                        wheelAndOrbStack(isExpanded: isExpanded)
                        #endif
                    }
                    .frame(width: RadialWheelView.canvasSize, height: RadialWheelView.canvasSize)

                    VStack {
                        Spacer()
                        bottomBar
                            .padding(.bottom, isExpanded ? 14 : 16)
                    }
                    .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .animation(.spring(response: 0.36, dampingFraction: 0.78), value: manager.state)
            .animation(.spring(response: 0.36, dampingFraction: 0.78), value: manager.hoveredFormat)
            .animation(.spring(response: 0.38, dampingFraction: 0.80), value: showingOnboarding)
            .onDrop(of: [.fileURL], delegate: OrbDropDelegate(manager: manager, containerSize: geo.size))
        }
        .onChange(of: manager.state) { _, newState in
            onDesiredWindowSizeChange?(Self.windowSize(for: newState, showingOnboarding: !manager.preferences.hasCompletedSetup, orbSize: manager.preferences.orbSize))
        }
        .onChange(of: manager.preferences.hasCompletedSetup) { _, completed in
            onDesiredWindowSizeChange?(Self.windowSize(for: manager.state, showingOnboarding: !completed, orbSize: manager.preferences.orbSize))
        }
        .onChange(of: manager.preferences.orbSize) { _, newSize in
            onDesiredWindowSizeChange?(Self.windowSize(for: manager.state, showingOnboarding: !manager.preferences.hasCompletedSetup, orbSize: newSize))
        }
        .contextMenu {
            Button("Open…") {
                manager.openFilePanel()
            }
            Menu("Destination: \(manager.preferences.saveLocationMode.shortLabel)") {
                Button("Downloads/Orbs") {
                    manager.preferences.saveLocationMode = .defaultOrbsFolder
                }
                Button("Same as Original") {
                    manager.preferences.saveLocationMode = .sameAsSource
                }
                Divider()
                Button("Choose…") {
                    _ = manager.preferences.pickCustomSaveFolder()
                }
                Button("Show in Finder") {
                    manager.preferences.openAllottedFolderInFinder()
                }
            }
            if case .ready = manager.state {
                Button("Options…") {
                    manager.isOptionsPresented.toggle()
                }
                Button("Clear") {
                    manager.reset()
                }
            }
            if case .completed = manager.state {
                Button("Show in Finder") {
                    manager.revealResultsInFinder()
                }
                Button("Done") {
                    manager.reset()
                }
            }
            Divider()
            Button("Show Welcome Window…") {
                manager.preferences.hasCompletedSetup = false
            }
            Button("Quit Orbs") {
                NSApplication.shared.terminate(nil)
            }
        }
    }

    @ViewBuilder
    private func wheelAndOrbStack(isExpanded: Bool) -> some View {
        ZStack {
            if isExpanded {
                RadialWheelView(
                    formats: manager.targetFormats,
                    hoveredFormat: manager.hoveredFormat,
                    glassPreset: manager.preferences.glassPreset,
                    lowPower: manager.preferences.effectiveLowPower,
                    onHoverChange: { format in
                        manager.updateHoveredSlice(format)
                    },
                    onSelect: { format in
                        manager.startConversion(to: format)
                    }
                )
                .transition(
                    .scale(scale: 0.42)
                        .combined(with: .opacity)
                )
            }

            CenterOrbView(
                state: manager.state,
                hoveredFormat: manager.hoveredFormat,
                isDraggingOver: manager.isDraggingOver,
                removeBackground: manager.options.removeBackground,
                glassPreset: manager.preferences.glassPreset,
                idleOpacity: manager.preferences.idleOpacity,
                lowPower: manager.preferences.effectiveLowPower,
                onTapIdle: { manager.openFilePanel() },
                onDismiss: { manager.reset() },
                onCancel: { manager.cancelConversion() }
            )
        }
        .scaleEffect(manager.preferences.orbSize.wheelScale)
        .animation(.spring(response: 0.34, dampingFraction: 0.80), value: manager.preferences.orbSize)
    }

    @ViewBuilder
    private var bottomBar: some View {
        switch manager.state {
        case .idle:
            Text("⌃⌘O · \(manager.preferences.saveLocationMode.shortLabel)")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(Color.secondary.opacity(0.82))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .orbsLiquidGlass(in: Capsule(), style: .regular, interactive: false, emphasis: 0.0, lowPower: manager.preferences.effectiveLowPower)

        case .ready:
            HStack(spacing: 6) {
                Button {
                    manager.options.removeBackground.toggle()
                    Haptics.performAlignment()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: manager.options.removeBackground ? "person.crop.circle.badge.checkmark" : "person.crop.circle")
                            .font(.system(size: 11, weight: .medium))
                        Text("Remove Background")
                            .font(.system(size: 11, weight: manager.options.removeBackground ? .semibold : .medium))
                    }
                    .foregroundStyle(Color.primary.opacity(manager.options.removeBackground ? 1.0 : 0.85))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .orbsLiquidGlass(in: Capsule(), style: .regular, interactive: true, emphasis: manager.options.removeBackground ? 0.45 : 0.0, lowPower: manager.preferences.effectiveLowPower)
                }
                .buttonStyle(.plain)

                Menu {
                    ForEach(manager.extraFormats) { fmt in
                        Button {
                            manager.startConversion(to: fmt)
                        } label: {
                            Text(fmt.isEncoderAvailable ? "\(fmt.displayName) — \(fmt.subtitle)" : "\(fmt.displayName) (Unavailable)")
                        }
                        .disabled(!fmt.isEncoderAvailable)
                    }
                } label: {
                    HStack(spacing: 3) {
                        Text("More…")
                            .font(.system(size: 11, weight: .medium))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                    }
                    .foregroundStyle(Color.primary.opacity(0.88))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .orbsLiquidGlass(in: Capsule(), style: .regular, interactive: true, emphasis: 0.0, lowPower: manager.preferences.effectiveLowPower)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                Button {
                    manager.isOptionsPresented.toggle()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 11, weight: .medium))
                        Text("Options…")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .foregroundStyle(Color.primary.opacity(0.88))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .orbsLiquidGlass(in: Capsule(), style: .regular, interactive: true, emphasis: manager.isOptionsPresented ? 0.45 : 0.0, lowPower: manager.preferences.effectiveLowPower)
                }
                .buttonStyle(.plain)
                .popover(isPresented: $manager.isOptionsPresented, arrowEdge: .bottom) {
                    OptionsPopoverView(options: $manager.options, preferences: manager.preferences)
                }
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))

        case .completed:
            VStack(spacing: 5) {
                HStack(spacing: 8) {
                    Button {
                        manager.revealResultsInFinder()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "folder")
                                .font(.system(size: 10.5, weight: .medium))
                            Text("Show in Finder")
                                .font(.system(size: 12, weight: .medium))
                        }
                        .foregroundStyle(Color.primary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .orbsLiquidGlass(in: Capsule(), style: .regular, interactive: true, emphasis: 0.28, lowPower: manager.preferences.effectiveLowPower)
                    }
                    .buttonStyle(.plain)

                    Button {
                        manager.reset()
                    } label: {
                        Text("Done")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Color.secondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .orbsLiquidGlass(in: Capsule(), style: .regular, interactive: true, emphasis: 0.0, lowPower: manager.preferences.effectiveLowPower)
                    }
                    .buttonStyle(.plain)
                }
                if let note = manager.partialFailureNote {
                    Text(note)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Color.secondary)
                }
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))

        case .error(let message):
            HStack(spacing: 6) {
                Text(message)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Color.primary.opacity(0.88))
                    .lineLimit(1)
                Button {
                    manager.reset()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 8.5, weight: .semibold))
                        .foregroundStyle(Color.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .orbsLiquidGlass(in: Capsule(), style: .clear, interactive: true, emphasis: 0.14)
            .transition(.opacity.combined(with: .scale(scale: 0.94)))

        case .hoveringFiles, .converting:
            EmptyView()
        }
    }
}

/// AppKit/SwiftUI drop delegate supporting:
/// 1. Dragging files onto the idle orb to fan out the radial wheel.
/// 2. Dragging directly onto a radial slice and releasing to convert immediately.
@MainActor
private final class OrbDropDelegate: DropDelegate {
    private let manager: ConversionManager
    private let containerSize: CGSize

    init(manager: ConversionManager, containerSize: CGSize) {
        self.manager = manager
        self.containerSize = containerSize
    }

    func validateDrop(info: DropInfo) -> Bool {
        info.hasItemsConforming(to: [.fileURL])
    }

    func dropEntered(info: DropInfo) {
        if manager.preferences.hasCompletedSetup {
            manager.setHoveringFiles(true)
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        if case .ready = manager.state {
            // Use live GeometryReader container size so polar hit-testing stays exact even mid-animation.
            let localPoint = CGPoint(
                x: info.location.x - (containerSize.width - RadialWheelView.canvasSize) / 2.0,
                y: info.location.y - (containerSize.height - RadialWheelView.canvasSize) / 2.0
            )
            let hit = RadialWheelView.hitTest(
                point: localPoint,
                in: CGSize(width: RadialWheelView.canvasSize, height: RadialWheelView.canvasSize),
                formats: manager.targetFormats
            )
            manager.updateHoveredSlice(hit)
        }
        return DropProposal(operation: .copy)
    }

    func dropExited(info: DropInfo) {
        manager.setHoveringFiles(false)
        manager.updateHoveredSlice(nil)
    }

    func performDrop(info: DropInfo) -> Bool {
        let providers = info.itemProviders(for: [.fileURL])
        guard !providers.isEmpty else {
            manager.setHoveringFiles(false)
            return false
        }

        // Auto-complete setup gracefully if a user drops files right away.
        if !manager.preferences.hasCompletedSetup {
            manager.preferences.hasCompletedSetup = true
        }

        let immediateTarget: ConversionFormat?
        if case .ready = manager.state {
            immediateTarget = manager.hoveredFormat
        } else {
            immediateTarget = nil
        }

        Task { @MainActor in
            var urls: [URL] = []
            for provider in providers {
                if let url = await Self.loadFileURL(from: provider) {
                    urls.append(url)
                }
            }
            if !urls.isEmpty {
                manager.handleDroppedURLs(urls, immediateTarget: immediateTarget)
            } else {
                manager.setHoveringFiles(false)
            }
        }
        return true
    }

    private static func loadFileURL(from provider: NSItemProvider) async -> URL? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                if let data = item as? Data,
                   let url = URL(dataRepresentation: data, relativeTo: nil) {
                    continuation.resume(returning: url)
                } else if let url = item as? URL {
                    continuation.resume(returning: url)
                } else if let nsString = item as? NSString,
                          let url = URL(string: nsString as String) {
                    continuation.resume(returning: url)
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }
}
