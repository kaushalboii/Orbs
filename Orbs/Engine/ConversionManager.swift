import Foundation
import AppKit
import UniformTypeIdentifiers
import Observation

/// Central `@MainActor` coordinator owning the Orbs state machine, radial hover state,
/// options popover, drag-and-drop ingestion, and concurrent batch conversions.
@MainActor
@Observable
public final class ConversionManager {
    public private(set) var state: OrbState = .idle
    public var options = ConversionOptions()
    public var hoveredFormat: ConversionFormat?
    public var isOptionsPresented = false
    /// Indicates an active drag cursor is hovering directly over the app window.
    public var isDraggingOver = false
    /// Non-nil when part of a batch succeeded and some files were skipped with an error.
    public var partialFailureNote: String?
    /// Last 5 converted outputs (in-memory only — zero disk database, zero idle cost).
    public private(set) var recentResults: [ConversionResult] = []
    /// Brief confirmation flag toggled after copying a converted output to the clipboard.
    public private(set) var didCopyResult = false

    public let registry: ConversionRegistry
    public let preferences: AppPreferences

    private var conversionTask: Task<Void, Never>?
    private var inspectTask: Task<Void, Never>?

    /// True when the currently staged batch contains video or audio files.
    public var hasMediaFiles: Bool {
        state.readyFiles.contains { MediaConverterPlugin.isMediaType($0.utType) }
    }

    /// Dynamic radial-wheel slices computed for the currently staged files (images, video, or audio).
    public var targetFormats: [ConversionFormat] {
        let files = state.readyFiles
        if files.isEmpty {
            return ConversionFormat.wheelFormats
        }
        if files.contains(where: { MediaConverterPlugin.isVideoType($0.utType) }) {
            let source = files.uniformSourceFormat
            return ConversionFormat.videoWheelFormats.filter { $0 != source }
        }
        if files.allSatisfy({ MediaConverterPlugin.isMediaType($0.utType) && !MediaConverterPlugin.isVideoType($0.utType) }) {
            let source = files.uniformSourceFormat
            return ConversionFormat.audioWheelFormats.filter { $0 != source }
        }
        return ConversionFormat.wheelTargets(excluding: files.uniformSourceFormat)
    }

    /// Extended image formats accessible cleanly from the "More" menu (`GIF`, `BMP`, `ICO`, `WEBP`, `PSD`, `TGA`, `JP2`, `EXR`).
    public var extraFormats: [ConversionFormat] {
        if hasMediaFiles { return [] }
        let source = state.readyFiles.uniformSourceFormat
        return ConversionFormat.extraFormats.filter { $0 != source }
    }

    public init(
        registry: ConversionRegistry = .standard,
        preferences: AppPreferences = AppPreferences()
    ) {
        self.registry = registry
        self.preferences = preferences
    }

    // MARK: - Drag & Hover Lifecycle

    public func setHoveringFiles(_ hovering: Bool) {
        isDraggingOver = hovering
        switch state {
        case .idle, .completed, .error:
            if hovering {
                state = .hoveringFiles
                Haptics.performAlignment()
            } else if case .hoveringFiles = state {
                state = .idle
            }
        case .hoveringFiles:
            if !hovering {
                state = .idle
            }
        case .ready, .converting:
            // Keep wheel open when dragging files into an already-expanded orb or mid-batch.
            break
        }
    }

    public func updateHoveredSlice(_ format: ConversionFormat?) {
        guard hoveredFormat != format else { return }
        hoveredFormat = format
        if format != nil {
            Haptics.performAlignment()
        }
    }

    // MARK: - File Ingestion

    public func openFilePanel() {
        guard !state.isConverting else { return }
        let panel = NSOpenPanel()
        panel.title = "Choose files for Orbs"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [
            .image, .png, .jpeg, .svg, .webP, .heic, .heif, .tiff, .bmp, .gif, .icns, .ico, .pdf,
            UTType("public.avif") ?? .image,
            .movie, .video, .mpeg4Movie, .quickTimeMovie,
            .audio, .mp3, .mpeg4Audio, .wav, .aiff
        ]
        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK, !panel.urls.isEmpty {
            handleDroppedURLs(panel.urls)
        }
    }

    public func handleDroppedURLs(_ urls: [URL], immediateTarget: ConversionFormat? = nil) {
        isDraggingOver = false
        guard !urls.isEmpty else {
            if case .hoveringFiles = state { state = .idle }
            return
        }

        inspectTask?.cancel()
        // Deduplicate URLs so dropping the same file twice won't create redundant copies.
        var seen = Set<String>()
        let incomingURLs = urls.filter { seen.insert($0.standardizedFileURL.path).inserted }
        let registryRef = registry

        inspectTask = Task {
            let items: [FileItem] = await Task.detached(priority: .userInitiated) {
                var collected: [FileItem] = []
                for url in incomingURLs {
                    if let item = ImageConverterPlugin.inspect(url: url) ?? MediaConverterPlugin.inspect(url: url) {
                        collected.append(item)
                    }
                }
                return collected
            }.value

            guard !Task.isCancelled else { return }

            guard !items.isEmpty else {
                state = .error("Couldn't read file")
                Haptics.performAlignment()
                return
            }

            // Reject unsupported non-image files cleanly instead of showing a broken wheel.
            let supported = items.filter { registryRef.canRead(utType: $0.utType) }
            guard !supported.isEmpty else {
                state = .error("Unsupported format")
                return
            }

            hoveredFormat = nil
            state = .ready(supported)
            Haptics.performAlignment()

            // Support drag-to-slice-and-release immediately if a slice was locked during drop.
            if let immediateTarget, immediateTarget.isEncoderAvailable {
                startConversion(to: immediateTarget)
            }
        }
    }

    // MARK: - Conversion Execution

    public func startConversion(to format: ConversionFormat) {
        guard case .ready(let files) = state, !files.isEmpty else { return }
        guard format.isEncoderAvailable else {
            state = .error("\(format.displayName) encoder unavailable")
            Haptics.performAlignment()
            return
        }

        isOptionsPresented = false
        hoveredFormat = nil
        Haptics.performAlignment()

        // Reserve collision-safe output paths up front so parallel TaskGroup workers never race.
        var reserved = Set<String>()
        var contexts: [ConversionContext] = []
        contexts.reserveCapacity(files.count)

        for item in files {
            let allottedDir = preferences.saveLocationMode.resolveDirectory(for: item.url)
            let outputURL = ConversionRegistry.uniqueOutputURL(
                for: item.url,
                targetFormat: format,
                outputDirectory: allottedDir,
                reservedPaths: &reserved
            )
            contexts.append(
                ConversionContext(
                    item: item,
                    targetFormat: format,
                    options: options,
                    outputURL: outputURL
                )
            )
        }

        let total = contexts.count
        let registryRef = registry
        state = .converting(ConversionProgress(targetFormat: format, completedCount: 0, totalCount: total))

        conversionTask?.cancel()
        conversionTask = Task { [weak self] in
            var results: [ConversionResult] = []
            var firstError: String?
            var completed = 0

            let maxConcurrent = ProcessInfo.processInfo.isLowPowerModeEnabled
                ? 1
                : max(1, min(4, ProcessInfo.processInfo.activeProcessorCount / 2))

            await withTaskGroup(of: Result<ConversionResult, ConversionError>.self) { group in
                var nextIndex = 0

                func enqueueNext() {
                    guard nextIndex < contexts.count, !Task.isCancelled else { return }
                    let context = contexts[nextIndex]
                    nextIndex += 1
                    group.addTask {
                        if Task.isCancelled {
                            return .failure(.cancelled)
                        }
                        guard let plugin = registryRef.plugin(for: context.item.utType, targetFormat: context.targetFormat) else {
                            return .failure(.unsupportedInput(context.item.fileName))
                        }
                        do {
                            let result = try plugin.convert(context)
                            return .success(result)
                        } catch is CancellationError {
                            return .failure(.cancelled)
                        } catch let convError as ConversionError {
                            return .failure(convError)
                        } catch {
                            return .failure(.encodingFailed(context.item.fileName))
                        }
                    }
                }

                for _ in 0..<min(maxConcurrent, contexts.count) {
                    enqueueNext()
                }

                for await outcome in group {
                    if Task.isCancelled {
                        group.cancelAll()
                        break
                    }
                    switch outcome {
                    case .success(let res):
                        results.append(res)
                    case .failure(let err):
                        if err != .cancelled, firstError == nil {
                            firstError = err.errorDescription
                        }
                    }
                    completed += 1
                    self?.state = .converting(
                        ConversionProgress(targetFormat: format, completedCount: completed, totalCount: total)
                    )
                    enqueueNext()
                }
            }

            guard let self else { return }
            if Task.isCancelled {
                // Cleanly return to ready state with original files if user hit Esc / Stop.
                self.state = .ready(files)
                return
            }

            if !results.isEmpty {
                let failedCount = total - results.count
                self.partialFailureNote = failedCount > 0 ? "\(failedCount) skipped" : nil
                self.didCopyResult = false
                self.recentResults = Array((results + self.recentResults).prefix(5))
                self.state = .completed(results)
                Haptics.performCompletion()
            } else {
                self.partialFailureNote = nil
                self.state = .error(firstError ?? "Conversion failed")
                Haptics.performAlignment()
            }
        }
    }

    /// Reads copied files or image/screenshot data from the system clipboard and stages them on the wheel.
    public func importFromClipboard() {
        guard !state.isConverting else { return }
        let pb = NSPasteboard.general

        if let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
           !urls.isEmpty {
            handleDroppedURLs(urls)
            return
        }

        // Handle raw screenshot / copied web image data (PNG or TIFF).
        let imageData: Data?
        let ext: String
        if let png = pb.data(forType: .png) {
            imageData = png
            ext = "png"
        } else if let tiff = pb.data(forType: .tiff),
                  let rep = NSBitmapImageRep(data: tiff),
                  let png = rep.representation(using: .png, properties: [:]) {
            imageData = png
            ext = "png"
        } else {
            imageData = nil
            ext = "png"
        }

        guard let data = imageData, !data.isEmpty else {
            state = .error("No image on clipboard")
            Haptics.performAlignment()
            return
        }

        let stamp = Int(Date().timeIntervalSince1970)
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("Clipboard-\(stamp).\(ext)")
        do {
            try data.write(to: tempURL, options: .atomic)
            handleDroppedURLs([tempURL])
        } catch {
            state = .error("Couldn't read clipboard")
            Haptics.performAlignment()
        }
    }

    /// Copies the converted output(s) to the system clipboard (file URL for Finder + image data for apps).
    public func copyResultToClipboard() {
        let urls = state.completedResults
            .map(\.outputURL)
            .filter { FileManager.default.fileExists(atPath: $0.path) }
        guard let first = urls.first else { return }

        let pb = NSPasteboard.general
        pb.clearContents()
        var objects: [NSPasteboardWriting] = urls.map { $0 as NSURL }
        if urls.count == 1, let image = NSImage(contentsOf: first) {
            objects.append(image)
        }
        pb.writeObjects(objects)

        didCopyResult = true
        Haptics.performAlignment()
    }

    /// Converts immediately to radial wheel slice at 1-based keyboard index (`1`–`8`).
    public func convertToSlice(index: Int) {
        guard case .ready = state else { return }
        let targets = targetFormats
        guard index >= 0, index < targets.count else { return }
        let format = targets[index]
        guard format.isEncoderAvailable else { return }
        startConversion(to: format)
    }

    public func revealURL(_ url: URL) {
        guard FileManager.default.fileExists(atPath: url.path) else {
            preferences.openAllottedFolderInFinder()
            return
        }
        NSApp.activate(ignoringOtherApps: true)
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    public func cancelConversion() {
        guard state.isConverting else { return }
        conversionTask?.cancel()
        conversionTask = nil
    }

    public func reset() {
        inspectTask?.cancel()
        conversionTask?.cancel()
        isOptionsPresented = false
        hoveredFormat = nil
        isDraggingOver = false
        partialFailureNote = nil
        didCopyResult = false
        state = .idle
    }

    public func handleEscape() {
        if isOptionsPresented {
            isOptionsPresented = false
            return
        }
        switch state {
        case .converting:
            cancelConversion()
        case .ready, .completed, .error, .hoveringFiles:
            reset()
        case .idle:
            break
        }
    }

    public func revealResultsInFinder() {
        let existing = state.completedResults
            .map(\.outputURL)
            .filter { FileManager.default.fileExists(atPath: $0.path) }
        if !existing.isEmpty {
            NSApp.activate(ignoringOtherApps: true)
            NSWorkspace.shared.activateFileViewerSelecting(existing)
        } else {
            preferences.openAllottedFolderInFinder()
        }
    }
}
