import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

/// Local offline security guard protecting Orbs against malformed, spoofed,
/// oversized, or decompression-bomb inputs while ensuring atomic output writes.
public enum FileSecurityGuard {
    /// Maximum allowed input file size (`250 MB`).
    public static let maxFileSizeBytes: Int64 = 250 * 1024 * 1024
    /// Maximum allowed single edge dimension in pixels (`24,000 px`).
    public static let maxPixelDimension: Int = 24_000
    /// Maximum allowed total decoded pixels (`120 MP`) to prevent memory exhaustion.
    public static let maxTotalPixels: Int64 = 120_000_000

    /// Validates that `url` points to a real, readable, non-empty regular file within size bounds
    /// (never a FIFO, socket, device node, or directory).
    public static func validateRegularFile(at url: URL, fileManager: FileManager = .default) throws -> (resolvedURL: URL, sizeBytes: Int64) {
        let resolvedURL = url.resolvingSymlinksInPath().standardizedFileURL

        guard fileManager.fileExists(atPath: resolvedURL.path),
              fileManager.isReadableFile(atPath: resolvedURL.path) else {
            throw ConversionError.unreadableFile(url.lastPathComponent)
        }

        let attrs = try fileManager.attributesOfItem(atPath: resolvedURL.path)
        guard let fileType = attrs[.type] as? FileAttributeType, fileType == .typeRegular else {
            throw ConversionError.unsafeFile(url.lastPathComponent)
        }

        let sizeBytes = (attrs[.size] as? NSNumber)?.int64Value ?? 0
        if sizeBytes <= 0 {
            throw ConversionError.emptyFile(url.lastPathComponent)
        }
        if sizeBytes > maxFileSizeBytes {
            throw ConversionError.fileTooLarge(url.lastPathComponent)
        }

        return (resolvedURL, sizeBytes)
    }

    /// Inspects file magic bytes / container header before full decoding so renamed
    /// executables or scripts (e.g. `payload.sh` renamed to `photo.png`) are rejected immediately.
    public static func validateHeader(at url: URL, declaredUTType: UTType) throws {
        if declaredUTType.conforms(to: .pdf) {
            let handle = try FileHandle(forReadingFrom: url)
            defer { try? handle.close() }
            let magic = try handle.read(upToCount: 5) ?? Data()
            guard magic == Data("%PDF-".utf8) else {
                throw ConversionError.invalidFileSignature(url.lastPathComponent)
            }
            return
        }

        if declaredUTType.conforms(to: .svg) || url.pathExtension.lowercased() == "svg" {
            let handle = try FileHandle(forReadingFrom: url)
            defer { try? handle.close() }
            let head = try handle.read(upToCount: 512) ?? Data()
            let text = String(decoding: head, as: UTF8.self).lowercased()
            guard text.contains("<svg") else {
                throw ConversionError.invalidFileSignature(url.lastPathComponent)
            }
            return
        }

        guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
              let detectedTypeID = CGImageSourceGetType(source) as String?,
              let detectedUTType = UTType(detectedTypeID) else {
            throw ConversionError.unreadableFile(url.lastPathComponent)
        }

        let allowedContainers: [UTType] = [
            .image, .png, .jpeg, .webP, .heic, .heif, .tiff, .bmp, .gif, .icns, .ico, .rawImage, .svg, .pdf,
            UTType("public.avif"), UTType("com.adobe.photoshop-image"),
            UTType("com.truevision.tga-image"), UTType("public.jpeg-2000"),
            UTType("com.ilm.openexr-image")
        ].compactMap { $0 }
        guard allowedContainers.contains(where: { detectedUTType.conforms(to: $0) }) else {
            throw ConversionError.invalidFileSignature(url.lastPathComponent)
        }

        // Check header dimensions before allocating full pixel buffers (decompression-bomb protection).
        if let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] {
            let w = (props[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue ?? 0
            let h = (props[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue ?? 0
            if w > 0 && h > 0 {
                try validateDimensions(width: w, height: h, fileName: url.lastPathComponent)
            }
        }
    }

    /// Rejects extreme pixel dimensions that could exhaust system memory during decoding or resizing.
    public static func validateDimensions(width: Int, height: Int, fileName: String) throws {
        guard width > 0, height > 0 else {
            throw ConversionError.unreadableFile(fileName)
        }
        let totalPixels = Int64(width) * Int64(height)
        if width > maxPixelDimension || height > maxPixelDimension || totalPixels > maxTotalPixels {
            throw ConversionError.imageDimensionsTooLarge(fileName)
        }
    }

    /// Strips path separators, traversal sequences (`..`), and control characters from output basenames.
    public static func sanitizeBaseFileName(_ raw: String) -> String {
        let disallowed = CharacterSet(charactersIn: "/\\:").union(.controlCharacters)
        let stripped = raw.components(separatedBy: disallowed).joined(separator: "_")
        let cleaned = stripped
            .replacingOccurrences(of: "..", with: "_")
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ".")))
        return cleaned.isEmpty ? "orb-output" : String(cleaned.prefix(180))
    }

    /// Writes output into a temporary sibling file first, runs optional verification, and
    /// atomically moves it into `finalURL`. Cleans up temp files on any error or cancellation.
    public static func writeAtomically(
        to finalURL: URL,
        fileManager: FileManager = .default,
        body: (URL) throws -> Void
    ) throws {
        let dir = finalURL.deletingLastPathComponent()
        let tempURL = dir.appendingPathComponent(".orbs-tmp-\(UUID().uuidString).\(finalURL.pathExtension)")
        defer {
            if fileManager.fileExists(atPath: tempURL.path) {
                try? fileManager.removeItem(at: tempURL)
            }
        }

        try body(tempURL)
        try Task.checkCancellation()

        let attrs = (try? fileManager.attributesOfItem(atPath: tempURL.path)) ?? [:]
        let bytes = (attrs[.size] as? NSNumber)?.int64Value ?? 0
        guard bytes > 0 else {
            throw ConversionError.encodingFailed(finalURL.lastPathComponent)
        }

        // Prevent overwriting if another file raced into finalURL between reservation and move.
        if fileManager.fileExists(atPath: finalURL.path) {
            throw ConversionError.noWriteAccess(finalURL.lastPathComponent)
        }
        try fileManager.moveItem(at: tempURL, to: finalURL)
    }
}
