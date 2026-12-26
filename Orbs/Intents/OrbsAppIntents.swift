import Foundation
import AppIntents
import UniformTypeIdentifiers

/// AppIntent format enum exposed cleanly inside macOS Shortcuts, Siri, and Spotlight.
@available(macOS 13.0, *)
public enum OrbsShortcutFormat: String, AppEnum {
    case png, jpg, svg, heic, avif, pdf, tiff, icns, gif, bmp, ico

    public static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Format")
    public static let caseDisplayRepresentations: [OrbsShortcutFormat: DisplayRepresentation] = [
        .png: "PNG",
        .jpg: "JPG",
        .svg: "SVG",
        .heic: "HEIC",
        .avif: "AVIF",
        .pdf: "PDF",
        .tiff: "TIFF",
        .icns: "ICNS",
        .gif: "GIF",
        .bmp: "BMP",
        .ico: "ICO"
    ]

    var conversionFormat: ConversionFormat {
        ConversionFormat(rawValue: rawValue) ?? .png
    }
}

/// Shortcuts & Siri action: **Convert Image with Orbs**.
@available(macOS 13.0, *)
public struct ConvertImageIntent: AppIntent {
    public static let title: LocalizedStringResource = "Convert Image with Orbs"
    public static let description = IntentDescription("Converts an image or PDF privately offline using Orbs.")
    public static let openAppWhenRun = false

    @Parameter(title: "File")
    public var file: IntentFile

    @Parameter(title: "Format", default: .png)
    public var format: OrbsShortcutFormat

    @Parameter(title: "Remove Background", default: false)
    public var removeBackground: Bool

    public init() {}

    public func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {
        let ext = file.fileURL?.pathExtension ?? file.type?.preferredFilenameExtension ?? "png"
        let tempIn = FileManager.default.temporaryDirectory
            .appendingPathComponent("orbs-intent-in-\(UUID().uuidString).\(ext)")
        defer { try? FileManager.default.removeItem(at: tempIn) }
        try file.data.write(to: tempIn, options: .atomic)

        guard let item = ImageConverterPlugin.inspect(url: tempIn) else {
            throw ConversionError.unreadableFile(file.filename)
        }

        let target = format.conversionFormat
        var reserved = Set<String>()
        let tempOut = ConversionRegistry.uniqueOutputURL(
            for: tempIn,
            targetFormat: target,
            outputDirectory: FileManager.default.temporaryDirectory,
            reservedPaths: &reserved
        )
        defer { try? FileManager.default.removeItem(at: tempOut) }

        var options = ConversionOptions()
        options.removeBackground = removeBackground

        let plugin = ImageConverterPlugin()
        let result = try plugin.convert(
            ConversionContext(item: item, targetFormat: target, options: options, outputURL: tempOut)
        )
        let outData = try Data(contentsOf: result.outputURL)
        let baseName = (file.filename as NSString).deletingPathExtension
        let outFile = IntentFile(
            data: outData,
            filename: "\(baseName).\(target.fileExtension)",
            type: target.utType
        )
        return .result(value: outFile)
    }
}

/// Shortcuts & Siri action: **Remove Background with Orbs**.
@available(macOS 13.0, *)
public struct RemoveBackgroundIntent: AppIntent {
    public static let title: LocalizedStringResource = "Remove Background with Orbs"
    public static let description = IntentDescription("Removes an image background privately on-device using Apple Vision.")
    public static let openAppWhenRun = false

    @Parameter(title: "Image")
    public var image: IntentFile

    public init() {}

    public func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {
        let ext = image.fileURL?.pathExtension ?? image.type?.preferredFilenameExtension ?? "png"
        let tempIn = FileManager.default.temporaryDirectory
            .appendingPathComponent("orbs-intent-bg-\(UUID().uuidString).\(ext)")
        defer { try? FileManager.default.removeItem(at: tempIn) }
        try image.data.write(to: tempIn, options: .atomic)

        guard let item = ImageConverterPlugin.inspect(url: tempIn) else {
            throw ConversionError.unreadableFile(image.filename)
        }

        var reserved = Set<String>()
        let tempOut = ConversionRegistry.uniqueOutputURL(
            for: tempIn,
            targetFormat: .png,
            outputDirectory: FileManager.default.temporaryDirectory,
            reservedPaths: &reserved
        )
        defer { try? FileManager.default.removeItem(at: tempOut) }

        var options = ConversionOptions()
        options.removeBackground = true

        let plugin = ImageConverterPlugin()
        let result = try plugin.convert(
            ConversionContext(item: item, targetFormat: .png, options: options, outputURL: tempOut)
        )
        let outData = try Data(contentsOf: result.outputURL)
        let baseName = (image.filename as NSString).deletingPathExtension
        let outFile = IntentFile(
            data: outData,
            filename: "\(baseName)-nobg.png",
            type: .png
        )
        return .result(value: outFile)
    }
}

/// Media format enum exposed inside macOS Shortcuts for offline AVFoundation conversions.
@available(macOS 13.0, *)
public enum OrbsMediaShortcutFormat: String, AppEnum {
    case gif, m4a, wav, mp4, mov, png

    public static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Media Format")
    public static let caseDisplayRepresentations: [OrbsMediaShortcutFormat: DisplayRepresentation] = [
        .gif: "GIF",
        .m4a: "M4A",
        .wav: "WAV",
        .mp4: "MP4",
        .mov: "MOV",
        .png: "PNG (Poster Frame)"
    ]

    var conversionFormat: ConversionFormat {
        ConversionFormat(rawValue: rawValue) ?? .m4a
    }
}

/// Shortcuts & Siri action: **Convert Audio or Video with Orbs**.
@available(macOS 13.0, *)
public struct ConvertMediaIntent: AppIntent {
    public static let title: LocalizedStringResource = "Convert Audio or Video with Orbs"
    public static let description = IntentDescription("Converts a video or audio file privately offline using AVFoundation.")
    public static let openAppWhenRun = false

    @Parameter(title: "Media File")
    public var file: IntentFile

    @Parameter(title: "Format", default: .m4a)
    public var format: OrbsMediaShortcutFormat

    public init() {}

    public func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {
        let ext = file.fileURL?.pathExtension ?? file.type?.preferredFilenameExtension ?? "mp4"
        let tempIn = FileManager.default.temporaryDirectory
            .appendingPathComponent("orbs-intent-media-\(UUID().uuidString).\(ext)")
        defer { try? FileManager.default.removeItem(at: tempIn) }
        try file.data.write(to: tempIn, options: .atomic)

        guard let item = MediaConverterPlugin.inspect(url: tempIn) else {
            throw ConversionError.unreadableFile(file.filename)
        }

        let target = format.conversionFormat
        var reserved = Set<String>()
        let tempOut = ConversionRegistry.uniqueOutputURL(
            for: tempIn,
            targetFormat: target,
            outputDirectory: FileManager.default.temporaryDirectory,
            reservedPaths: &reserved
        )
        defer { try? FileManager.default.removeItem(at: tempOut) }

        let plugin = MediaConverterPlugin()
        let result = try plugin.convert(
            ConversionContext(item: item, targetFormat: target, options: ConversionOptions(), outputURL: tempOut)
        )
        let outData = try Data(contentsOf: result.outputURL)
        let baseName = (file.filename as NSString).deletingPathExtension
        let outFile = IntentFile(
            data: outData,
            filename: "\(baseName).\(target.fileExtension)",
            type: target.utType
        )
        return .result(value: outFile)
    }
}

/// Registers Orbs actions automatically in macOS Shortcuts, Siri, and Spotlight.
@available(macOS 13.0, *)
public struct OrbsShortcuts: AppShortcutsProvider {
    public static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: ConvertImageIntent(),
            phrases: ["Convert image with \(.applicationName)"],
            shortTitle: "Convert Image",
            systemImageName: "camera.aperture"
        )
        AppShortcut(
            intent: RemoveBackgroundIntent(),
            phrases: ["Remove background with \(.applicationName)"],
            shortTitle: "Remove Background",
            systemImageName: "person.crop.circle"
        )
        AppShortcut(
            intent: ConvertMediaIntent(),
            phrases: ["Convert media with \(.applicationName)"],
            shortTitle: "Convert Media",
            systemImageName: "waveform"
        )
    }
}
