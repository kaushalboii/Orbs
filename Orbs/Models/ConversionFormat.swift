import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Supported MVP target formats for the Orbs radial wheel.
/// Encoder availability is verified dynamically at runtime via ImageIO so unavailable
/// codecs (such as native WebP encoding on systems without a WebP destination) never crash.
public enum ConversionFormat: String, CaseIterable, Identifiable, Sendable, Hashable {
    case png
    case jpg
    case webp
    case heic
    case tiff
    case bmp
    case gif
    case pdf

    public var id: String { rawValue }

    /// Short uppercase label rendered inside a radial wheel slice.
    public var displayName: String {
        switch self {
        case .png:  return "PNG"
        case .jpg:  return "JPG"
        case .webp: return "WEBP"
        case .heic: return "HEIC"
        case .tiff: return "TIFF"
        case .bmp:  return "BMP"
        case .gif:  return "GIF"
        case .pdf:  return "PDF"
        }
    }

    /// Canonical lowercase output file extension.
    public var fileExtension: String {
        switch self {
        case .png:  return "png"
        case .jpg:  return "jpg"
        case .webp: return "webp"
        case .heic: return "heic"
        case .tiff: return "tiff"
        case .bmp:  return "bmp"
        case .gif:  return "gif"
        case .pdf:  return "pdf"
        }
    }

    /// Primary `UTType` used for encoding and registry keying.
    public var utType: UTType {
        switch self {
        case .png:  return .png
        case .jpg:  return .jpeg
        case .webp: return .webP
        case .heic: return .heic
        case .tiff: return .tiff
        case .bmp:  return .bmp
        case .gif:  return .gif
        case .pdf:  return .pdf
        }
    }

    /// True when the encoder respects lossy compression quality (`kCGImageDestinationLossyCompressionQuality`).
    public var supportsLossyQuality: Bool {
        switch self {
        case .jpg, .webp, .heic:
            return true
        case .png, .tiff, .bmp, .gif, .pdf:
            return false
        }
    }

    /// True when alpha transparency cannot be preserved and must be composited onto white.
    public var isOpaque: Bool {
        switch self {
        case .jpg, .bmp:
            return true
        case .png, .webp, .heic, .tiff, .gif, .pdf:
            return false
        }
    }

    /// Subtle descriptive subtitle for accessibility tooltips and web docs.
    public var subtitle: String {
        switch self {
        case .png:  return "Lossless"
        case .jpg:  return "Compact photo"
        case .webp: return "Web image"
        case .heic: return "Apple HEIF"
        case .tiff: return "Archival"
        case .bmp:  return "Bitmap"
        case .gif:  return "Indexed"
        case .pdf:  return "Document"
        }
    }

    /// Dynamically checks whether the current macOS system can encode this format locally
    /// using native Apple frameworks (`ImageIO` / `PDFKit` / `CoreGraphics`).
    public var isEncoderAvailable: Bool {
        if self == .pdf {
            return true // Rendered natively via CoreGraphics PDF context / PDFKit.
        }
        return Self.availableImageIODestinationTypes.contains(utType.identifier)
    }

    /// Cached set of destination UTI strings reported by `CGImageDestinationCopyTypeIdentifiers()`.
    public static let availableImageIODestinationTypes: Set<String> = {
        guard let types = CGImageDestinationCopyTypeIdentifiers() as? [String] else {
            return []
        }
        return Set(types)
    }()

    /// Formats available for display in the radial wheel, hiding the source format when
    /// only a single uniform input format is dropped.
    public static func targets(excluding sourceFormat: ConversionFormat?) -> [ConversionFormat] {
        guard let sourceFormat else {
            return allCases
        }
        return allCases.filter { $0 != sourceFormat }
    }

    /// Resolves a `UTType` to the closest `ConversionFormat`, if supported.
    public static func from(utType: UTType) -> ConversionFormat? {
        if utType.conforms(to: .png) { return .png }
        if utType.conforms(to: .jpeg) { return .jpg }
        if utType.conforms(to: .webP) { return .webp }
        if utType.conforms(to: .heic) || utType.conforms(to: .heif) { return .heic }
        if utType.conforms(to: .tiff) { return .tiff }
        if utType.conforms(to: .bmp) { return .bmp }
        if utType.conforms(to: .gif) { return .gif }
        if utType.conforms(to: .pdf) { return .pdf }
        return nil
    }

    /// Fallback lookup using a lowercase file extension.
    public static func from(fileExtension ext: String) -> ConversionFormat? {
        switch ext.lowercased() {
        case "png": return .png
        case "jpg", "jpeg", "jpe": return .jpg
        case "webp": return .webp
        case "heic", "heif": return .heic
        case "tif", "tiff": return .tiff
        case "bmp", "dib": return .bmp
        case "gif": return .gif
        case "pdf": return .pdf
        default: return nil
        }
    }
}
