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
            return CGSize(width: 404, height: 472)
        }
        let s = orbSize.wheelScale
        switch state {
        case .ready:
            // Generous margin on all 4 sides for lifted slices, Liquid Glass shadows & pill bar.
            return CGSize(width: max(480, (512 * s).rounded()), height: max(516, (548 * s).rounded()))
        case .completed:
            return CGSize(width: max(388, (360 * s).rounded()), height: max(300, (290 * s).rounded()))
        case .error:
            return CGSize(width: max(300, (290 * s).rounded()), height: max(280, (276 * s).rounded()))
        case .idle, .hoveringFiles, .converting:
            // Plenty of room for 132pt orb + outer pulse ring + Liquid Glass shadow + bottom shortcut pill.
            return CGSize(width: max(260, (276 * s).rounded()), height: max(284, (296 * s).rounded()))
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
                    ZStack {
                        Group {
                            #if compiler(>=6.2)
                            if #available(macOS 26.0, *) {
                                // spacing: 0 batches Liquid Glass cleanly WITHOUT melting adjacent
                                // radial slices into one merged donut ring.
                                GlassEffectContainer(spacing: 0) {
                                    wheelAndOrbStack(isExpanded: isExpanded)
                                }
                            } else {
                                wheelAndOrbStack(isExpanded: isExpanded)
                            }
                            #else
                            wheelAndOrbStack(isExpanded: isExpanded)
                            #endif
                        }
                        .frame(
                            width: isExpanded ? RadialWheelView.canvasSize : (CenterOrbView.diameter + 48),
                            height: isExpanded ? RadialWheelView.canvasSize : (CenterOrbView.diameter + 48)
                        )

                        // Render crisp SF Pro format names completely OUTSIDE GlassEffectContainer
                        // so macOS 26 glass compositing can NEVER blur or hide them behind slices.
                        if isExpanded {
                            RadialWheelLabelsLayer(
                                formats: manager.targetFormats,
                                hoveredFormat: manager.hoveredFormat
                            )
                            .scaleEffect(manager.preferences.orbSize.wheelScale)
                            .animation(.spring(response: 0.34, dampingFraction: 0.80), value: manager.preferences.orbSize)
                            .transition(.opacity)
                            .zIndex(20)
                        }

                        VStack {
                            Spacer()
                            bottomBar
                                .padding(.bottom, 18)
                        }
                        .zIndex(30)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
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
            // Pure floating orb only — zero extra capsule clutter beneath idle state.
            EmptyView()

        case .ready:
            HStack(spacing: 8) {
                if !manager.hasMediaFiles {
                    Button {
                        manager.options.removeBackground.toggle()
                        Haptics.performAlignment()
                    } label: {
                        Label(
                            "Remove Background",
                            systemImage: manager.options.removeBackground ? "person.crop.circle.badge.checkmark" : "person.crop.circle"
                        )
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Color.primary)
                    }
                    .orbsGlassButton(
                        prominent: manager.options.removeBackground,
                        lowPower: manager.preferences.effectiveLowPower
                    )
                    .controlSize(.small)
                }

                if !manager.extraFormats.isEmpty {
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
                        Text("More")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.primary)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.visible)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .orbsLiquidGlass(in: Capsule(), style: .regular, interactive: true, emphasis: 0.0, lowPower: manager.preferences.effectiveLowPower)
                    .fixedSize()
                }

                Button {
                    manager.isOptionsPresented.toggle()
                } label: {
                    Label("Options", systemImage: "slider.horizontal.3")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.primary)
                }
                .orbsGlassButton(
                    prominent: manager.isOptionsPresented,
                    lowPower: manager.preferences.effectiveLowPower
                )
                .controlSize(.small)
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
                        Label("Show in Finder", systemImage: "folder")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .orbsGlassButton(prominent: true, lowPower: manager.preferences.effectiveLowPower)
                    .controlSize(.regular)

                    Button {
                        manager.copyResultToClipboard()
                    } label: {
                        Label(
                            manager.didCopyResult ? "Copied" : "Copy",
                            systemImage: manager.didCopyResult ? "checkmark" : "doc.on.doc"
                        )
                        .font(.system(size: 12, weight: .medium))
                    }
                    .orbsGlassButton(prominent: false, lowPower: manager.preferences.effectiveLowPower)
                    .controlSize(.regular)

                    Button("Done") {
                        manager.reset()
                    }
                    .orbsGlassButton(prominent: false, lowPower: manager.preferences.effectiveLowPower)
                    .controlSize(.regular)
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
            .orbsLiquidGlass(in: Capsule(), style: .regular, interactive: true, emphasis: 0.14, lowPower: manager.preferences.effectiveLowPower)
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
            // Account for orbSize.wheelScale so polar hit-testing stays pixel-exact at S, M, and L.
            let scale = max(0.5, manager.preferences.orbSize.wheelScale)
            let cx = containerSize.width / 2.0
            let cy = containerSize.height / 2.0
            let unscaledPoint = CGPoint(
                x: RadialWheelView.canvasSize / 2.0 + (info.location.x - cx) / scale,
                y: RadialWheelView.canvasSize / 2.0 + (info.location.y - cy) / scale
            )
            let hit = RadialWheelView.hitTest(
                point: unscaledPoint,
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
