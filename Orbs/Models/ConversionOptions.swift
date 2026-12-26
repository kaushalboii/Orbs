import Foundation
import CoreGraphics

/// Resize preset selectable from the quick-access options popover.
public enum ResizePreset: String, CaseIterable, Identifiable, Sendable, Hashable {
    case original
    case percent75
    case percent50
    case p1080

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .original:  return "Original"
        case .percent75: return "75%"
        case .percent50: return "50%"
        case .p1080:     return "1080p"
        }
    }

    /// Computes target pixel dimensions preserving aspect ratio without upscaling.
    public func targetSize(for source: CGSize) -> CGSize {
        guard source.width > 0, source.height > 0 else { return source }
        switch self {
        case .original:
            return source
        case .percent75:
            return CGSize(
                width: max(1, (source.width * 0.75).rounded()),
                height: max(1, (source.height * 0.75).rounded())
            )
        case .percent50:
            return CGSize(
                width: max(1, (source.width * 0.50).rounded()),
                height: max(1, (source.height * 0.50).rounded())
            )
        case .p1080:
            let longest = max(source.width, source.height)
            let shortest = min(source.width, source.height)
            let scaleLong = 1920.0 / longest
            let scaleShort = 1080.0 / shortest
            let scale = min(1.0, scaleLong, scaleShort)
            if scale >= 1.0 { return source }
            return CGSize(
                width: max(1, (source.width * scale).rounded()),
                height: max(1, (source.height * scale).rounded())
            )
        }
    }
}

/// Compact user-configurable options shared across a conversion batch.
public struct ConversionOptions: Sendable, Equatable {
    /// Lossy compression quality in `[0.1, 1.0]`. Defaults to `0.85` (`85%`).
    public var quality: Double
    /// Output scaling preset. Defaults to `.original`.
    public var resizePreset: ResizePreset
    /// Whether to preserve EXIF / IPTC / TIFF metadata tags when supported.
    public var preserveMetadata: Bool
    /// When enabled, removes the background locally via Apple `Vision` Neural Engine before encoding.
    public var removeBackground: Bool

    public init(
        quality: Double = 0.85,
        resizePreset: ResizePreset = .original,
        preserveMetadata: Bool = true,
        removeBackground: Bool = false
    ) {
        self.quality = min(max(quality, 0.1), 1.0)
        self.resizePreset = resizePreset
        self.preserveMetadata = preserveMetadata
        self.removeBackground = removeBackground
    }

    public var qualityPercent: Int {
        Int((quality * 100.0).rounded())
    }
}
