import Foundation
import CoreGraphics
import ImageIO
import PDFKit
import UniformTypeIdentifiers
import AppKit

/// Native offline image & Image→PDF converter built exclusively on Apple frameworks:
/// `ImageIO`, `CoreGraphics`, `PDFKit`, `UniformTypeIdentifiers`, and `AppKit`.
public struct ImageConverterPlugin: ConversionPlugin {
    public let id = "com.kaushalboii.orbs.plugin.image"

    public let supportedInputTypes: [UTType] = [
        .image,
        .png,
        .jpeg,
        .webP,
        .heic,
        .heif,
        .tiff,
        .bmp,
        .gif,
        .rawImage,
        .svg,
        .pdf,
        UTType(filenameExtension: "avif") ?? .image
    ]

    public init() {}

    public func supportedTargets(for inputType: UTType) -> [ConversionFormat] {
        // Every image/PDF input exposes all image formats so availability badges
        // (such as WEBP when ImageIO lacks a native WebP encoder) render accurately.
        return ConversionFormat.allCases.filter { !$0.isMedia }
    }

    public func canConvert(from inputType: UTType, to targetFormat: ConversionFormat) -> Bool {
        let readable = supportedInputTypes.contains { inputType.conforms(to: $0) }
        return readable && targetFormat.isEncoderAvailable
    }

    public func convert(_ context: ConversionContext) throws -> ConversionResult {
        try Task.checkCancellation()

        let fileManager = FileManager.default

        // Security validation: regular file check, symlink resolution, size & magic-byte header verification.
        let (sourceURL, inputBytes) = try FileSecurityGuard.validateRegularFile(at: context.item.url, fileManager: fileManager)
        try FileSecurityGuard.validateHeader(at: sourceURL, declaredUTType: context.item.utType)

        // Validate destination directory write access.
        let outputDir = context.outputURL.deletingLastPathComponent()
        guard fileManager.isWritableFile(atPath: outputDir.path) else {
            throw ConversionError.noWriteAccess(outputDir.lastPathComponent)
        }

        // Ensure encoder exists on this OS build.
        guard context.targetFormat.isEncoderAvailable else {
            throw ConversionError.formatUnavailable(context.targetFormat)
        }

        return try autoreleasepool {
            // Decode source image (or first page of PDF if converting PDF -> image).
            let decoded = try loadSourceImage(from: sourceURL, utType: context.item.utType)
            try FileSecurityGuard.validateDimensions(
                width: decoded.image.width,
                height: decoded.image.height,
                fileName: sourceURL.lastPathComponent
            )
            try Task.checkCancellation()

            // Determine orientation-aware logical size.
            let rawOrientation = decoded.orientation
            let orientedBase = applyOrientationIfNeeded(
                decoded.image,
                orientation: rawOrientation,
                forceBake: context.options.resizePreset != .original ||
                           context.targetFormat.isOpaque ||
                           context.targetFormat == .pdf ||
                           !context.options.preserveMetadata
            )

            // Resize according to user preset without upscaling.
            let currentSize = CGSize(width: orientedBase.image.width, height: orientedBase.image.height)
            let targetSize = context.options.resizePreset.targetSize(for: currentSize)
            var workingImage: CGImage
            if targetSize != currentSize {
                workingImage = try resizeImage(
                    orientedBase.image,
                    to: targetSize,
                    opaqueBackground: false
                )
            } else {
                workingImage = orientedBase.image
            }

            // Optional on-device Background Removal via Apple Vision (Neural Engine / offline).
            if context.options.removeBackground {
                workingImage = try BackgroundRemover.removeBackground(from: workingImage)
            }

            // Format-specific geometry requirements (ICNS = square 512, ICO = square max 256).
            if context.targetFormat == .icns {
                workingImage = try fitSquareCanvas(workingImage, size: 512)
            } else if context.targetFormat == .ico {
                let side = min(256, max(workingImage.width, workingImage.height))
                let icoSize = side >= 128 ? 256 : (side >= 64 ? 128 : (side >= 32 ? 64 : 32))
                workingImage = try fitSquareCanvas(workingImage, size: icoSize)
            }

            let resizedImage: CGImage
            if context.targetFormat.isOpaque && hasAlphaChannel(workingImage) {
                // Properly composite transparent sources onto pure white for opaque targets (JPG/BMP/JP2).
                resizedImage = try compositeOntoWhite(workingImage)
            } else {
                resizedImage = workingImage
            }

            try Task.checkCancellation()

            // Encode target format locally using atomic write-then-move so partial files never persist.
            try FileSecurityGuard.writeAtomically(to: context.outputURL, fileManager: fileManager) { tempURL in
                switch context.targetFormat {
                case .pdf:
                    try writePDF(image: resizedImage, to: tempURL, sourceName: sourceURL.lastPathComponent)
                case .svg:
                    try writeSVG(image: resizedImage, to: tempURL, sourceName: sourceURL.lastPathComponent)
                default:
                    try writeImageIO(
                        image: resizedImage,
                        to: tempURL,
                        format: context.targetFormat,
                        options: context.options,
                        sourceProperties: decoded.properties,
                        appliedOrientation: (orientedBase.bakedOrientation || context.options.removeBackground) ? .up : rawOrientation
                    )
                }
            }

            let outAttrs = (try? fileManager.attributesOfItem(atPath: context.outputURL.path)) ?? [:]
            let outputBytes = (outAttrs[.size] as? NSNumber)?.int64Value ?? 0

            return ConversionResult(
                sourceURL: sourceURL,
                outputURL: context.outputURL,
                targetFormat: context.targetFormat,
                inputBytes: inputBytes,
                outputBytes: outputBytes
            )
        }
    }

    // MARK: - Inspection & Thumbnails

    /// Fast metadata & thumbnail reader executed off the main actor when files are dropped.
    public static func inspect(url: URL, maxThumbnailPixels: Int = 280) -> FileItem? {
        let fm = FileManager.default
        let resolvedURL = url.standardizedFileURL
        guard fm.fileExists(atPath: resolvedURL.path) else { return nil }

        let attrs = (try? fm.attributesOfItem(atPath: resolvedURL.path)) ?? [:]
        let isDir = (attrs[.type] as? FileAttributeType) == .typeDirectory
        if isDir { return nil }

        let sizeBytes = (attrs[.size] as? NSNumber)?.int64Value ?? 0
        let ext = resolvedURL.pathExtension.lowercased()
        let resourceValues = try? resolvedURL.resourceValues(forKeys: [.contentTypeKey])
        let utType = resourceValues?.contentType ?? UTType(filenameExtension: ext) ?? .data
        if MediaConverterPlugin.isMediaType(utType) { return nil }

        let formatLabel: String = {
            if let known = ConversionFormat.from(utType: utType) ?? ConversionFormat.from(fileExtension: ext) {
                return known.displayName
            }
            if !ext.isEmpty {
                return ext.uppercased()
            }
            return "FILE"
        }()

        var pixelSize: CGSize?
        var thumbnailData: Data?

        autoreleasepool {
            if utType.conforms(to: .pdf), let pdfDoc = PDFDocument(url: resolvedURL), let page = pdfDoc.page(at: 0) {
                let bounds = page.bounds(for: .mediaBox)
                pixelSize = bounds.size
                // Render PDF thumbnail onto a clean white page card (avoids dark-mode transparency washout).
                let maxSide = CGFloat(maxThumbnailPixels)
                let scale = min(maxSide / max(1, bounds.width), maxSide / max(1, bounds.height))
                let tw = max(1, Int((bounds.width * scale).rounded()))
                let th = max(1, Int((bounds.height * scale).rounded()))
                let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
                if let ctx = CGContext(
                    data: nil, width: tw, height: th, bitsPerComponent: 8, bytesPerRow: 0,
                    space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                ) {
                    ctx.setFillColor(CGColor(gray: 1.0, alpha: 1.0))
                    ctx.fill(CGRect(x: 0, y: 0, width: tw, height: th))
                    ctx.scaleBy(x: scale, y: scale)
                    page.draw(with: .mediaBox, to: ctx)
                    if let cgThumb = ctx.makeImage() {
                        thumbnailData = pngData(from: cgThumb)
                    }
                }
            } else if let source = CGImageSourceCreateWithURL(resolvedURL as CFURL, nil) {
                if let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] {
                    let w = (props[kCGImagePropertyPixelWidth] as? NSNumber)?.doubleValue ?? 0
                    let h = (props[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue ?? 0
                    if w > 0, h > 0 {
                        let orientation = (props[kCGImagePropertyOrientation] as? NSNumber)?.uint32Value ?? 1
                        let swapped = (5...8).contains(orientation)
                        pixelSize = swapped ? CGSize(width: h, height: w) : CGSize(width: w, height: h)
                    }
                }
                let thumbOpts: [CFString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: maxThumbnailPixels,
                    kCGImageSourceShouldCacheImmediately: true
                ]
                if let cgThumb = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOpts as CFDictionary) {
                    thumbnailData = pngData(from: cgThumb)
                }
            }
        }

        return FileItem(
            url: resolvedURL,
            fileName: resolvedURL.lastPathComponent,
            fileExtension: ext,
            utType: utType,
            formatLabel: formatLabel,
            fileSizeBytes: sizeBytes,
            pixelSize: pixelSize,
            thumbnailData: thumbnailData
        )
    }

    // MARK: - Decoding

    private struct DecodedSource {
        let image: CGImage
        let properties: [CFString: Any]
        let orientation: CGImagePropertyOrientation
    }

    private func loadSourceImage(from url: URL, utType: UTType) throws -> DecodedSource {
        if utType.conforms(to: .pdf) {
            guard let doc = PDFDocument(url: url), let page = doc.page(at: 0) else {
                throw ConversionError.unreadableFile(url.lastPathComponent)
            }
            let bounds = page.bounds(for: .mediaBox)
            let scale: CGFloat = 2.0
            let width = max(1, Int((bounds.width * scale).rounded()))
            let height = max(1, Int((bounds.height * scale).rounded()))
            let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

            guard let ctx = CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else {
                throw ConversionError.unreadableFile(url.lastPathComponent)
            }
            ctx.setFillColor(CGColor(gray: 1.0, alpha: 1.0))
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
            ctx.scaleBy(x: scale, y: scale)
            page.draw(with: .mediaBox, to: ctx)

            guard let cgImage = ctx.makeImage() else {
                throw ConversionError.unreadableFile(url.lastPathComponent)
            }
            return DecodedSource(image: cgImage, properties: [:], orientation: .up)
        }

        let sourceOptions: [CFString: Any] = [
            kCGImageSourceShouldCache: false,
            kCGImageSourceShouldCacheImmediately: false
        ]
        if utType.conforms(to: .svg) {
            guard let nsImage = NSImage(contentsOf: url) else {
                throw ConversionError.unreadableFile(url.lastPathComponent)
            }
            let baseSize = nsImage.size
            let targetW = max(1, Int((baseSize.width > 0 ? baseSize.width : 1024).rounded()))
            let targetH = max(1, Int((baseSize.height > 0 ? baseSize.height : 1024).rounded()))
            let cs = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
            guard let ctx = CGContext(
                data: nil, width: targetW, height: targetH, bitsPerComponent: 8, bytesPerRow: 0,
                space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else {
                throw ConversionError.unreadableFile(url.lastPathComponent)
            }
            let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = nsCtx
            nsImage.draw(in: CGRect(x: 0, y: 0, width: targetW, height: targetH))
            NSGraphicsContext.restoreGraphicsState()
            guard let rendered = ctx.makeImage() else {
                throw ConversionError.unreadableFile(url.lastPathComponent)
            }
            return DecodedSource(image: rendered, properties: [:], orientation: .up)
        }

        guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions as CFDictionary) else {
            throw ConversionError.unreadableFile(url.lastPathComponent)
        }

        let props = (CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]) ?? [:]
        let rawOrientationVal = (props[kCGImagePropertyOrientation] as? NSNumber)?.uint32Value ?? 1
        let orientation = CGImagePropertyOrientation(rawValue: rawOrientationVal) ?? .up

        guard let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw ConversionError.unreadableFile(url.lastPathComponent)
        }

        return DecodedSource(image: image, properties: props, orientation: orientation)
    }

    // MARK: - Orientation, Color Space & Alpha Compositing

    private func preferredColorSpace(for image: CGImage) -> CGColorSpace {
        if let cs = image.colorSpace, cs.model == .rgb, cs.supportsOutput {
            return cs
        }
        return CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
    }

    private func hasAlphaChannel(_ image: CGImage) -> Bool {
        switch image.alphaInfo {
        case .first, .last, .premultipliedFirst, .premultipliedLast, .alphaOnly:
            return true
        case .none, .noneSkipFirst, .noneSkipLast:
            return false
        @unknown default:
            return false
        }
    }

    private func applyOrientationIfNeeded(
        _ image: CGImage,
        orientation: CGImagePropertyOrientation,
        forceBake: Bool
    ) -> (image: CGImage, bakedOrientation: Bool) {
        guard orientation != .up, forceBake else {
            return (image, orientation == .up)
        }

        let w = CGFloat(image.width)
        let h = CGFloat(image.height)
        let swapped = (orientation == .left || orientation == .leftMirrored || orientation == .right || orientation == .rightMirrored)
        let targetW = Int(swapped ? h : w)
        let targetH = Int(swapped ? w : h)
        let colorSpace = preferredColorSpace(for: image)
        let alphaInfo: CGImageAlphaInfo = hasAlphaChannel(image) ? .premultipliedLast : .noneSkipLast

        guard let ctx = CGContext(
            data: nil,
            width: targetW,
            height: targetH,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: alphaInfo.rawValue
        ) else {
            return (image, false)
        }

        var transform = CGAffineTransform.identity
        switch orientation {
        case .down, .downMirrored:
            transform = transform.translatedBy(x: w, y: h).rotated(by: .pi)
        case .left, .leftMirrored:
            transform = transform.translatedBy(x: h, y: 0).rotated(by: .pi / 2)
        case .right, .rightMirrored:
            transform = transform.translatedBy(x: 0, y: w).rotated(by: -.pi / 2)
        default:
            break
        }
        switch orientation {
        case .upMirrored, .downMirrored:
            transform = transform.translatedBy(x: w, y: 0).scaledBy(x: -1, y: 1)
        case .leftMirrored, .rightMirrored:
            transform = transform.translatedBy(x: h, y: 0).scaledBy(x: -1, y: 1)
        default:
            break
        }

        ctx.interpolationQuality = .high
        ctx.concatenate(transform)
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))

        guard let baked = ctx.makeImage() else {
            return (image, false)
        }
        return (baked, true)
    }

    private func compositeOntoWhite(_ image: CGImage) throws -> CGImage {
        let colorSpace = preferredColorSpace(for: image)
        guard let ctx = CGContext(
            data: nil,
            width: image.width,
            height: image.height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else {
            throw ConversionError.encodingFailed("alpha composite")
        }
        ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 1.0]) ?? CGColor(gray: 1.0, alpha: 1.0))
        ctx.fill(CGRect(x: 0, y: 0, width: image.width, height: image.height))
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))

        guard let result = ctx.makeImage() else {
            throw ConversionError.encodingFailed("alpha composite")
        }
        return result
    }

    private func resizeImage(_ image: CGImage, to size: CGSize, opaqueBackground: Bool) throws -> CGImage {
        let width = max(1, Int(size.width.rounded()))
        let height = max(1, Int(size.height.rounded()))
        let colorSpace = preferredColorSpace(for: image)
        let shouldFlatten = opaqueBackground && hasAlphaChannel(image)
        let alphaInfo: CGImageAlphaInfo = (hasAlphaChannel(image) && !shouldFlatten) ? .premultipliedLast : .noneSkipLast

        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: alphaInfo.rawValue
        ) else {
            throw ConversionError.encodingFailed("resize")
        }

        if shouldFlatten {
            ctx.setFillColor(CGColor(colorSpace: colorSpace, components: [1.0, 1.0, 1.0, 1.0]) ?? CGColor(gray: 1.0, alpha: 1.0))
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        guard let resized = ctx.makeImage() else {
            throw ConversionError.encodingFailed("resize")
        }
        return resized
    }

    // MARK: - Encoding

    private func writeImageIO(
        image: CGImage,
        to outputURL: URL,
        format: ConversionFormat,
        options: ConversionOptions,
        sourceProperties: [CFString: Any],
        appliedOrientation: CGImagePropertyOrientation
    ) throws {
        guard let destination = CGImageDestinationCreateWithURL(
            outputURL as CFURL,
            format.utType.identifier as CFString,
            1,
            nil
        ) else {
            throw ConversionError.formatUnavailable(format)
        }

        var destProps: [CFString: Any] = [:]

        if options.preserveMetadata {
            // Preserve color/EXIF/IPTC/TIFF dictionaries while keeping pixel size & orientation consistent.
            if var exif = sourceProperties[kCGImagePropertyExifDictionary] as? [CFString: Any] {
                exif[kCGImagePropertyExifPixelXDimension] = image.width
                exif[kCGImagePropertyExifPixelYDimension] = image.height
                destProps[kCGImagePropertyExifDictionary] = exif
            }
            if let iptc = sourceProperties[kCGImagePropertyIPTCDictionary] {
                destProps[kCGImagePropertyIPTCDictionary] = iptc
            }
            if var tiff = sourceProperties[kCGImagePropertyTIFFDictionary] as? [CFString: Any] {
                tiff[kCGImagePropertyTIFFOrientation] = appliedOrientation.rawValue
                destProps[kCGImagePropertyTIFFDictionary] = tiff
            }
            if let gps = sourceProperties[kCGImagePropertyGPSDictionary] {
                destProps[kCGImagePropertyGPSDictionary] = gps
            }
            if let dpiW = sourceProperties[kCGImagePropertyDPIWidth] {
                destProps[kCGImagePropertyDPIWidth] = dpiW
            }
            if let dpiH = sourceProperties[kCGImagePropertyDPIHeight] {
                destProps[kCGImagePropertyDPIHeight] = dpiH
            }
            if let profile = sourceProperties[kCGImagePropertyProfileName] {
                destProps[kCGImagePropertyProfileName] = profile
            }
            destProps[kCGImagePropertyOrientation] = appliedOrientation.rawValue
        } else {
            // Strip identifying EXIF/GPS/IPTC tags cleanly while preserving orientation == up.
            destProps[kCGImagePropertyOrientation] = CGImagePropertyOrientation.up.rawValue
        }

        if format.supportsLossyQuality {
            destProps[kCGImageDestinationLossyCompressionQuality] = options.quality
        }

        CGImageDestinationAddImage(destination, image, destProps as CFDictionary)

        if !CGImageDestinationFinalize(destination) {
            try? FileManager.default.removeItem(at: outputURL)
            throw ConversionError.encodingFailed(outputURL.lastPathComponent)
        }
    }

    private func writePDF(image: CGImage, to outputURL: URL, sourceName: String) throws {
        // Fit image nicely onto a page matching its orientation with crisp aspect-ratio scaling.
        let imgW = CGFloat(image.width)
        let imgH = CGFloat(image.height)
        guard imgW > 0, imgH > 0 else {
            throw ConversionError.encodingFailed(sourceName)
        }

        // Use US Letter oriented to match the image aspect ratio so photos fill the page gracefully.
        let isLandscape = imgW > imgH
        let pageSize = isLandscape ? CGSize(width: 792, height: 612) : CGSize(width: 612, height: 792)
        let margin: CGFloat = 24
        let drawableRect = CGRect(
            x: margin,
            y: margin,
            width: pageSize.width - margin * 2,
            height: pageSize.height - margin * 2
        )

        let scale = min(drawableRect.width / imgW, drawableRect.height / imgH)
        let fittedSize = CGSize(width: imgW * scale, height: imgH * scale)
        let targetRect = CGRect(
            x: drawableRect.midX - fittedSize.width / 2,
            y: drawableRect.midY - fittedSize.height / 2,
            width: fittedSize.width,
            height: fittedSize.height
        )

        var mediaBox = CGRect(origin: .zero, size: pageSize)
        guard let consumer = CGDataConsumer(url: outputURL as CFURL),
              let pdfContext = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else {
            throw ConversionError.encodingFailed(sourceName)
        }

        pdfContext.beginPDFPage(nil)
        pdfContext.setFillColor(CGColor(gray: 1.0, alpha: 1.0))
        pdfContext.fill(mediaBox)
        pdfContext.interpolationQuality = .high
        pdfContext.draw(image, in: targetRect)
        pdfContext.endPDFPage()
        pdfContext.closePDF()

        // Confirm output exists via PDFKit sanity check.
        guard FileManager.default.fileExists(atPath: outputURL.path),
              let check = PDFDocument(url: outputURL),
              check.pageCount == 1 else {
            try? FileManager.default.removeItem(at: outputURL)
            throw ConversionError.encodingFailed(sourceName)
        }
    }

    private func fitSquareCanvas(_ image: CGImage, size: Int) throws -> CGImage {
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw ConversionError.encodingFailed("icon resize")
        }
        ctx.clear(CGRect(x: 0, y: 0, width: size, height: size))
        let w = CGFloat(image.width), h = CGFloat(image.height)
        let s = CGFloat(size)
        let scale = min(s / max(1, w), s / max(1, h))
        let dw = w * scale, dh = h * scale
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: (s - dw) / 2, y: (s - dh) / 2, width: dw, height: dh))
        guard let out = ctx.makeImage() else {
            throw ConversionError.encodingFailed("icon resize")
        }
        return out
    }

    private func writeSVG(image: CGImage, to outputURL: URL, sourceName: String) throws {
        guard let png = Self.pngData(from: image) else {
            throw ConversionError.encodingFailed(sourceName)
        }
        let b64 = png.base64EncodedString()
        let w = image.width
        let h = image.height
        let svg = """
        <?xml version="1.0" encoding="UTF-8"?>
        <svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 \(w) \(h)" width="\(w)" height="\(h)">
          <image width="\(w)" height="\(h)" xlink:href="data:image/png;base64,\(b64)" href="data:image/png;base64,\(b64)" />
        </svg>
        """
        guard let data = svg.data(using: .utf8) else {
            throw ConversionError.encodingFailed(sourceName)
        }
        try data.write(to: outputURL)
    }

    private static func pngData(from cgImage: CGImage) -> Data? {
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data as CFMutableData, UTType.png.identifier as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(dest, cgImage, nil)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return data as Data
    }
}
