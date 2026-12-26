import Foundation
import UniformTypeIdentifiers
import AppKit

/// Represents a single user-supplied file awaiting or undergoing conversion.
/// Marked `Sendable` so it crosses Swift 6 actor boundaries cleanly.
public struct FileItem: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let url: URL
    public let fileName: String
    public let fileExtension: String
    public let utType: UTType
    public let formatLabel: String
    public let fileSizeBytes: Int64
    public let pixelSize: CGSize?
    /// Lightweight pre-decoded JPEG/PNG thumbnail bytes for safe cross-actor transfer.
    public let thumbnailData: Data?

    public init(
        id: UUID = UUID(),
        url: URL,
        fileName: String,
        fileExtension: String,
        utType: UTType,
        formatLabel: String,
        fileSizeBytes: Int64,
        pixelSize: CGSize?,
        thumbnailData: Data?
    ) {
        self.id = id
        self.url = url
        self.fileName = fileName
        self.fileExtension = fileExtension
        self.utType = utType
        self.formatLabel = formatLabel
        self.fileSizeBytes = fileSizeBytes
        self.pixelSize = pixelSize
        self.thumbnailData = thumbnailData
    }

    /// Convenience accessor for rendering a SwiftUI / AppKit preview image on the main actor.
    @MainActor
    public var thumbnailImage: NSImage? {
        guard let thumbnailData else { return nil }
        return NSImage(data: thumbnailData)
    }

    /// Human-readable file size (e.g. `2.4 MB`).
    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: fileSizeBytes, countStyle: .file)
    }

    /// Matches a known MVP `ConversionFormat`, if applicable.
    public var knownFormat: ConversionFormat? {
        ConversionFormat.from(utType: utType) ?? ConversionFormat.from(fileExtension: fileExtension)
    }
}

public extension Array where Element == FileItem {
    /// Total byte count across all items in the batch.
    var totalSizeBytes: Int64 {
        reduce(0) { $0 + $1.fileSizeBytes }
    }

    /// Formatted combined batch size (inspired by Konverter's center-hub summary).
    var formattedTotalSize: String {
        ByteCountFormatter.string(fromByteCount: totalSizeBytes, countStyle: .file)
    }

    /// Quiet summary label displayed under the center orb (e.g., `HEIC`, `PNG`, or `Mixed`).
    var detectedFormatSummary: String {
        guard !isEmpty else { return "" }
        let labels = Set(map(\.formatLabel))
        if labels.count == 1, let single = labels.first {
            return single
        }
        return "Mixed"
    }

    /// If every dropped file resolves to the exact same `ConversionFormat`, return it so
    /// the radial wheel can hide redundant self-conversion slices.
    var uniformSourceFormat: ConversionFormat? {
        guard let first = first?.knownFormat else { return nil }
        return allSatisfy { $0.knownFormat == first } ? first : nil
    }
}
