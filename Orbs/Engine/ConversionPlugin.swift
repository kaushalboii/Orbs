import Foundation
import UniformTypeIdentifiers

/// Domain errors mapped to calm, concise user-facing inline labels.
public enum ConversionError: LocalizedError, Sendable, Equatable {
    case unsupportedInput(String)
    case formatUnavailable(ConversionFormat)
    case unreadableFile(String)
    case emptyFile(String)
    case fileTooLarge(String)
    case unsafeFile(String)
    case invalidFileSignature(String)
    case imageDimensionsTooLarge(String)
    case noSubjectDetected
    case backgroundRemovalFailed
    case noWriteAccess(String)
    case encodingFailed(String)
    case cancelled

    public var errorDescription: String? {
        switch self {
        case .unsupportedInput:
            return "Unsupported format"
        case .formatUnavailable(let format):
            return "\(format.displayName) encoder unavailable"
        case .unreadableFile:
            return "Couldn't read file"
        case .emptyFile:
            return "File is empty"
        case .fileTooLarge:
            return "File too large (max 250 MB)"
        case .unsafeFile:
            return "Unsafe file type"
        case .invalidFileSignature:
            return "Invalid file header"
        case .imageDimensionsTooLarge:
            return "Image dimensions too large"
        case .noSubjectDetected:
            return "No subject detected"
        case .backgroundRemovalFailed:
            return "BG removal failed"
        case .noWriteAccess:
            return "No write access"
        case .encodingFailed:
            return "Conversion failed"
        case .cancelled:
            return "Cancelled"
        }
    }

    public var detailedReason: String {
        switch self {
        case .unsupportedInput(let name): return "No converter registered for \(name)"
        case .formatUnavailable(let format): return "macOS ImageIO cannot encode \(format.displayName) on this system"
        case .unreadableFile(let name): return "Couldn't decode \(name)"
        case .emptyFile(let name): return "\(name) is zero bytes"
        case .fileTooLarge(let name): return "\(name) exceeds 250 MB safety limit"
        case .unsafeFile(let name): return "\(name) is not a regular readable file"
        case .invalidFileSignature(let name): return "\(name) header does not match a valid image or PDF"
        case .imageDimensionsTooLarge(let name): return "\(name) exceeds 24,000 px / 120 MP safety limit"
        case .noSubjectDetected: return "Vision could not isolate a foreground subject"
        case .backgroundRemovalFailed: return "On-device background removal failed"
        case .noWriteAccess(let dir): return "Cannot write to \(dir)"
        case .encodingFailed(let name): return "Failed while encoding \(name)"
        case .cancelled: return "Conversion cancelled by user"
        }
    }
}

/// Execution context passed to every `ConversionPlugin`.
public struct ConversionContext: Sendable {
    public let item: FileItem
    public let targetFormat: ConversionFormat
    public let options: ConversionOptions
    public let outputURL: URL

    public init(
        item: FileItem,
        targetFormat: ConversionFormat,
        options: ConversionOptions,
        outputURL: URL
    ) {
        self.item = item
        self.targetFormat = targetFormat
        self.options = options
        self.outputURL = outputURL
    }
}

/// Extensible plugin contract keyed by `UTType`.
/// New media categories (Audio, Video, Documents, Archives) can conform to this protocol
/// and register with `ConversionRegistry` with zero UI rewrites.
public protocol ConversionPlugin: Sendable {
    /// Human-readable category identifier (e.g. `"Image"`, `"Audio"`, `"Video"`).
    var id: String { get }
    /// Input `UTType`s this plugin can inspect and decode.
    var supportedInputTypes: [UTType] { get }
    /// Output formats this plugin can emit given an input `UTType`.
    func supportedTargets(for inputType: UTType) -> [ConversionFormat]
    /// Returns true if this plugin can convert `inputType` into `targetFormat`.
    func canConvert(from inputType: UTType, to targetFormat: ConversionFormat) -> Bool
    /// Performs the offline local conversion and writes to `context.outputURL`.
    func convert(_ context: ConversionContext) throws -> ConversionResult
}

/// Thread-safe registry mapping `UTType`s to conversion plugins.
public final class ConversionRegistry: Sendable {
    private let plugins: [any ConversionPlugin]

    public init(plugins: [any ConversionPlugin]) {
        self.plugins = plugins
    }

    /// Default registry configured with all built-in offline Apple-framework plugins.
    public static let standard = ConversionRegistry(plugins: [
        ImageConverterPlugin(),
        MediaConverterPlugin()
    ])

    /// Resolves the first plugin capable of reading the given `UTType`.
    public func plugin(for inputType: UTType) -> (any ConversionPlugin)? {
        plugins.first { plugin in
            plugin.supportedInputTypes.contains { inputType.conforms(to: $0) }
        }
    }

    /// Returns true when at least one registered plugin supports `inputType`.
    public func canRead(utType: UTType) -> Bool {
        plugin(for: utType) != nil
    }

    /// Resolves the plugin capable of performing `inputType -> targetFormat`.
    public func plugin(for inputType: UTType, targetFormat: ConversionFormat) -> (any ConversionPlugin)? {
        plugins.first { $0.canConvert(from: inputType, to: targetFormat) }
    }

    /// Returns all valid target formats across a batch of files, optionally hiding the
    /// uniform source format when every item shares the same type.
    public func availableTargets(for items: [FileItem]) -> [ConversionFormat] {
        guard !items.isEmpty else { return [] }
        var intersection = Set(ConversionFormat.allCases)
        for item in items {
            if let plugin = plugin(for: item.utType) {
                intersection.formIntersection(plugin.supportedTargets(for: item.utType))
            } else {
                intersection.removeAll()
                break
            }
        }
        let ordered = ConversionFormat.targets(excluding: items.uniformSourceFormat)
        return ordered.filter { intersection.contains($0) }
    }

    /// Returns a collision-safe URL inside `outputDirectory` (defaults to `sourceURL`'s directory)
    /// using sequential suffixes (`photo.webp`, `photo 2.webp`, ...). Never overwrites existing files.
    public static func uniqueOutputURL(
        for sourceURL: URL,
        targetFormat: ConversionFormat,
        outputDirectory: URL? = nil,
        reservedPaths: inout Set<String>,
        fileManager: FileManager = .default
    ) -> URL {
        let directory = outputDirectory ?? sourceURL.deletingLastPathComponent()
        if !fileManager.fileExists(atPath: directory.path) {
            try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        let rawBaseName = sourceURL.deletingPathExtension().lastPathComponent
        let baseName = FileSecurityGuard.sanitizeBaseFileName(rawBaseName)
        let ext = targetFormat.fileExtension

        var candidate = directory.appendingPathComponent("\(baseName).\(ext)")
        var counter = 2

        while fileManager.fileExists(atPath: candidate.path) || reservedPaths.contains(candidate.path) {
            candidate = directory.appendingPathComponent("\(baseName) \(counter).\(ext)")
            counter += 1
        }
        reservedPaths.insert(candidate.path)
        return candidate
    }
}
