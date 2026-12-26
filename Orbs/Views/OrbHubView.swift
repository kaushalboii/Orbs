import SwiftUI
import UniformTypeIdentifiers

/// Root view coordinating the center orb, radial wheel, drag-and-drop bridge,
/// quick-access options popover, completion action pills, and inline error feedback.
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

    public static func windowSize(for state: OrbState) -> CGSize {
        switch state {
        case .ready:
            return CGSize(width: 420, height: 452)
        case .completed:
            return CGSize(width: 300, height: 268)
        case .error:
            return CGSize(width: 260, height: 244)
        case .idle, .hoveringFiles, .converting:
            return CGSize(width: 230, height: 230)
        }
    }

    public var body: some View {
        let isExpanded = manager.state.isWheelExpanded

        ZStack {
            // Radial wheel fans smoothly behind the center orb in `ready` state.
            ZStack {
                if isExpanded {
                    RadialWheelView(
                        formats: manager.targetFormats,
                        hoveredFormat: manager.hoveredFormat,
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

                // Core circular orb hub
                CenterOrbView(
                    state: manager.state,
                    hoveredFormat: manager.hoveredFormat,
                    isDraggingOver: manager.isDraggingOver,
                    onTapIdle: { manager.openFilePanel() },
                    onDismiss: { manager.reset() },
                    onCancel: { manager.cancelConversion() }
                )
            }
            .frame(width: RadialWheelView.canvasSize, height: RadialWheelView.canvasSize)

            // Bottom contextual controls (options trigger, completion pills, inline error)
            VStack {
                Spacer()
                bottomBar
                    .padding(.bottom, isExpanded ? 14 : 18)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .animation(.spring(response: 0.36, dampingFraction: 0.78), value: manager.state)
        .animation(.spring(response: 0.36, dampingFraction: 0.78), value: manager.hoveredFormat)
        .onDrop(of: [.fileURL], delegate: OrbDropDelegate(manager: manager))
        .onChange(of: manager.state) { _, newState in
            onDesiredWindowSizeChange?(Self.windowSize(for: newState))
        }
        .contextMenu {
            Button("Open Files…") {
                manager.openFilePanel()
            }
            if case .ready = manager.state {
                Button("Conversion Options…") {
                    manager.isOptionsPresented.toggle()
                }
                Button("Reset") {
                    manager.reset()
                }
            }
            if case .completed = manager.state {
                Button("Reveal in Finder") {
                    manager.revealResultsInFinder()
                }
                Button("Reset") {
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
    private var bottomBar: some View {
        switch manager.state {
        case .ready:
            Button {
                manager.isOptionsPresented.toggle()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 10.5, weight: .medium))
                    Text("\(manager.options.qualityPercent)% · \(manager.options.resizePreset.label)")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .monospacedDigit()
                }
                .foregroundStyle(Color.primary.opacity(0.82))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .orbsGlass(in: Capsule(), interactive: true, emphasis: manager.isOptionsPresented ? 0.45 : 0.08)
            }
            .buttonStyle(.plain)
            .popover(isPresented: $manager.isOptionsPresented, arrowEdge: .bottom) {
                OptionsPopoverView(options: $manager.options)
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))

        case .completed:
            HStack(spacing: 8) {
                Button {
                    manager.revealResultsInFinder()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "folder")
                            .font(.system(size: 10.5, weight: .medium))
                        Text("Reveal in Finder")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .foregroundStyle(Color.primary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .orbsGlass(in: Capsule(), interactive: true, emphasis: 0.25)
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
                        .orbsGlass(in: Capsule(), interactive: true, emphasis: 0.0)
                }
                .buttonStyle(.plain)
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))

        case .error(let message):
            HStack(spacing: 6) {
                Text(message)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Color.primary.opacity(0.82))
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
            .orbsGlass(in: Capsule(), interactive: true, emphasis: 0.12)
            .transition(.opacity.combined(with: .scale(scale: 0.94)))

        case .idle, .hoveringFiles, .converting:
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

    init(manager: ConversionManager) {
        self.manager = manager
    }

    func validateDrop(info: DropInfo) -> Bool {
        info.hasItemsConforming(to: [.fileURL])
    }

    func dropEntered(info: DropInfo) {
        manager.setHoveringFiles(true)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        if case .ready = manager.state {
            // Track polar slice hover while dragging files over the expanded wheel.
            let windowSize = OrbHubView.windowSize(for: manager.state)
            let localPoint = CGPoint(
                x: info.location.x - (windowSize.width - RadialWheelView.canvasSize) / 2.0,
                y: info.location.y - (windowSize.height - RadialWheelView.canvasSize) / 2.0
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

        // Capture target slice immediately if user released directly on a wheel segment.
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
