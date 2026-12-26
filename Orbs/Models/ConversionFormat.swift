import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Complete offline conversion format catalog for Orbs.
/// Encoder availability is verified dynamically at runtime via ImageIO so unavailable
/// codecs (such as native WebP encoding on systems without a WebP destination) never crash.
public enum ConversionFormat: String, CaseIterable, Identifiable, Sendable, Hashable {
    // Primary 8 radial-wheel slices (all natively supported on macOS 26.2)
    case png
    case jpg
    case svg
    case heic
    case avif
    case pdf
    case tiff
    case icns

    // Extended formats available from the "More" wheel menu & Options popover
    case gif
    case bmp
    case ico
    case webp
    case psd
    case tga
    case jp2
    case exr

    // Native AVFoundation audio & video formats
    case mp4
    case mov
    case m4a
    case wav

    public var id: String { rawValue }

    /// The 8 crisp slices displayed directly on the radial wheel for images & PDFs.
    public static let wheelFormats: [ConversionFormat] = [
        .png, .jpg, .svg, .heic, .avif, .pdf, .tiff, .icns
    ]

    /// Radial-wheel targets shown automatically when a video file is dropped.
    public static let videoWheelFormats: [ConversionFormat] = [
        .gif, .m4a, .wav, .mp4, .mov, .png
    ]

    /// Radial-wheel targets shown automatically when an audio file is dropped.
    public static let audioWheelFormats: [ConversionFormat] = [
        .m4a, .wav
    ]

    /// Additional image formats revealed cleanly in the "More" menu.
    public static let extraFormats: [ConversionFormat] = [
        .gif, .bmp, .ico, .webp, .psd, .tga, .jp2, .exr
    ]

    public var isMedia: Bool {
        switch self {
        case .mp4, .mov, .m4a, .wav: return true
        default: return false
        }
    }

    public var displayName: String {
        switch self {
        case .png:  return "PNG"
        case .jpg:  return "JPG"
        case .svg:  return "SVG"
        case .heic: return "HEIC"
        case .avif: return "AVIF"
        case .pdf:  return "PDF"
        case .tiff: return "TIFF"
        case .icns: return "ICNS"
        case .gif:  return "GIF"
        case .bmp:  return "BMP"
        case .ico:  return "ICO"
        case .webp: return "WEBP"
        case .psd:  return "PSD"
        case .tga:  return "TGA"
        case .jp2:  return "JP2"
        case .exr:  return "EXR"
        case .mp4:  return "MP4"
        case .mov:  return "MOV"
        case .m4a:  return "M4A"
        case .wav:  return "WAV"
        }
    }

    public var fileExtension: String { rawValue }

    public var utType: UTType {
        switch self {
        case .png:  return .png
        case .jpg:  return .jpeg
        case .svg:  return .svg
        case .heic: return .heic
        case .avif: return UTType("public.avif") ?? UTType(filenameExtension: "avif") ?? .image
        case .pdf:  return .pdf
        case .tiff: return .tiff
        case .icns: return .icns
        case .gif:  return .gif
        case .bmp:  return .bmp
        case .ico:  return .ico
        case .webp: return .webP
        case .psd:  return UTType("com.adobe.photoshop-image") ?? .image
        case .tga:  return UTType("com.truevision.tga-image") ?? .image
        case .jp2:  return UTType("public.jpeg-2000") ?? .image
        case .exr:  return UTType("com.ilm.openexr-image") ?? .image
        case .mp4:  return .mpeg4Movie
        case .mov:  return .quickTimeMovie
        case .m4a:  return .mpeg4Audio
        case .wav:  return .wav
        }
    }

    public var supportsLossyQuality: Bool {
        switch self {
        case .jpg, .heic, .avif, .webp, .jp2:
            return true
        default:
            return false
        }
    }

    public var isOpaque: Bool {
        switch self {
        case .jpg, .bmp, .jp2:
            return true
        default:
            return false
        }
    }

    public var subtitle: String {
        switch self {
        case .png:  return "Lossless"
        case .jpg:  return "Compact"
        case .svg:  return "Vector"
        case .heic: return "High Efficiency"
        case .avif: return "Compact"
        case .pdf:  return "Document"
        case .tiff: return "Archival"
        case .icns: return "App Icon"
        case .gif:  return "Image"
        case .bmp:  return "Bitmap"
        case .ico:  return "Icon"
        case .webp: return "Web"
        case .psd:  return "Photoshop"
        case .tga:  return "Raster"
        case .jp2:  return "JPEG 2000"
        case .exr:  return "HDR"
        case .mp4:  return "Video"
        case .mov:  return "QuickTime"
        case .m4a:  return "Audio"
        case .wav:  return "Lossless Audio"
        }
    }

    public var isEncoderAvailable: Bool {
        if self == .pdf || self == .svg || isMedia {
            return true // Rendered natively via CoreGraphics, SVG 1.1, or AVFoundation.
        }
        return Self.availableImageIODestinationTypes.contains(utType.identifier)
    }

    public static let availableImageIODestinationTypes: Set<String> = {
        guard let types = CGImageDestinationCopyTypeIdentifiers() as? [String] else {
            return []
        }
        return Set(types)
    }()

    /// Primary radial-wheel targets excluding uniform source format when applicable.
    public static func wheelTargets(excluding sourceFormat: ConversionFormat?) -> [ConversionFormat] {
        guard let sourceFormat else { return wheelFormats }
        let filtered = wheelFormats.filter { $0 != sourceFormat }
        if filtered.count < wheelFormats.count, let replacement = extraFormats.first(where: { $0.isEncoderAvailable && !filtered.contains($0) }) {
            return filtered + [replacement]
        }
        return filtered
    }

    public static func targets(excluding sourceFormat: ConversionFormat?) -> [ConversionFormat] {
        guard let sourceFormat else { return allCases }
        return allCases.filter { $0 != sourceFormat }
    }

    public static func from(utType: UTType) -> ConversionFormat? {
        if utType.conforms(to: .png) { return .png }
        if utType.conforms(to: .jpeg) { return .jpg }
        if utType.conforms(to: .svg) { return .svg }
        if utType.conforms(to: .heic) || utType.conforms(to: .heif) { return .heic }
        if utType.identifier == "public.avif" { return .avif }
        if utType.conforms(to: .pdf) { return .pdf }
        if utType.conforms(to: .tiff) { return .tiff }
        if utType.conforms(to: .icns) { return .icns }
        if utType.conforms(to: .gif) { return .gif }
        if utType.conforms(to: .bmp) { return .bmp }
        if utType.conforms(to: .ico) { return .ico }
        if utType.conforms(to: .webP) { return .webp }
        if utType.identifier == "com.adobe.photoshop-image" { return .psd }
        if utType.identifier == "com.truevision.tga-image" { return .tga }
        if utType.identifier == "public.jpeg-2000" { return .jp2 }
        if utType.identifier == "com.ilm.openexr-image" { return .exr }
        if utType.conforms(to: .mpeg4Movie) { return .mp4 }
        if utType.conforms(to: .quickTimeMovie) { return .mov }
        if utType.conforms(to: .mpeg4Audio) { return .m4a }
        if utType.conforms(to: .wav) { return .wav }
        return nil
    }

    public static func from(fileExtension ext: String) -> ConversionFormat? {
        switch ext.lowercased() {
        case "png": return .png
        case "jpg", "jpeg", "jpe": return .jpg
        case "svg", "svgz": return .svg
        case "heic", "heif": return .heic
        case "avif": return .avif
        case "pdf": return .pdf
        case "tif", "tiff": return .tiff
        case "icns": return .icns
        case "gif": return .gif
        case "bmp", "dib": return .bmp
        case "ico": return .ico
        case "webp": return .webp
        case "psd": return .psd
        case "tga": return .tga
        case "jp2", "j2k": return .jp2
        case "exr": return .exr
        case "mp4", "m4v": return .mp4
        case "mov": return .mov
        case "m4a": return .m4a
        case "wav": return .wav
        default: return nil
        }
    }
}
