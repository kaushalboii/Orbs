import Foundation
import AVFoundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import AppKit

/// 100% offline, native **AVFoundation** plugin supporting video & audio conversions
/// directly inside Orbs' existing radial wheel with zero UI rewrites.
///
/// - Video inputs (`MP4`, `MOV`, `M4V`) → `GIF`, `M4A`, `WAV`, `MP4`, `MOV`, `PNG` (poster frame).
/// - Audio inputs (`MP3`, `M4A`, `WAV`, `AIFF`, `FLAC`, `AAC`) → `M4A`, `WAV`.
public struct MediaConverterPlugin: ConversionPlugin, Sendable {
    public let id = "Media"

    public let supportedInputTypes: [UTType] = [
        .movie, .video, .mpeg4Movie, .quickTimeMovie,
        .audio, .mp3, .mpeg4Audio, .wav, .aiff
    ]

    public init() {}

    public static func isMediaType(_ utType: UTType) -> Bool {
        utType.conforms(to: .movie) || utType.conforms(to: .video) || utType.conforms(to: .audio)
    }

    public static func isVideoType(_ utType: UTType) -> Bool {
        utType.conforms(to: .movie) || utType.conforms(to: .video)
    }

    public func supportedTargets(for inputType: UTType) -> [ConversionFormat] {
        if Self.isVideoType(inputType) {
            return ConversionFormat.videoWheelFormats
        }
        if inputType.conforms(to: .audio) {
            return ConversionFormat.audioWheelFormats
        }
        return []
    }

    public func canConvert(from inputType: UTType, to targetFormat: ConversionFormat) -> Bool {
        supportedTargets(for: inputType).contains(targetFormat)
    }

    /// Inspects a local audio or video file and generates a lightweight thumbnail for video inputs.
    public static func inspect(url: URL) -> FileItem? {
        guard let values = try? url.resourceValues(forKeys: [.contentTypeKey, .fileSizeKey, .nameKey]) else {
            return nil
        }
        let ext = url.pathExtension.lowercased()
        let utType = values.contentType ?? UTType(filenameExtension: ext) ?? .movie
        guard isMediaType(utType) else { return nil }

        let fileName = values.name ?? url.lastPathComponent
        let fileSize = Int64(values.fileSize ?? 0)
        let formatLabel = ext.isEmpty ? (isVideoType(utType) ? "VIDEO" : "AUDIO") : ext.uppercased()

        var thumbnailData: Data?
        if isVideoType(utType) {
            let asset = AVURLAsset(url: url)
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: 240, height: 240)
            if let cgImg = Self.generateFrame(generator: generator, at: CMTime(seconds: 0.1, preferredTimescale: 600)) {
                let rep = NSBitmapImageRep(cgImage: cgImg)
                thumbnailData = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.8])
            }
        }

        return FileItem(
            url: url,
            fileName: fileName,
            fileExtension: ext,
            utType: utType,
            formatLabel: formatLabel,
            fileSizeBytes: fileSize,
            pixelSize: nil,
            thumbnailData: thumbnailData
        )
    }

    public func convert(_ context: ConversionContext) throws -> ConversionResult {
        try Task.checkCancellation()
        let fileManager = FileManager.default
        let validated = try FileSecurityGuard.validateRegularFile(at: context.item.url, fileManager: fileManager)

        let outputDir = context.outputURL.deletingLastPathComponent()
        guard fileManager.isWritableFile(atPath: outputDir.path) else {
            throw ConversionError.noWriteAccess(outputDir.lastPathComponent)
        }

        let asset = AVURLAsset(url: validated.resolvedURL)

        let outBytes: Int64
        switch context.targetFormat {
        case .mp4:
            try FileSecurityGuard.writeAtomically(to: context.outputURL, fileManager: fileManager) { tempURL in
                try Self.exportWithSession(asset: asset, preset: AVAssetExportPresetHighestQuality, fileType: .mp4, to: tempURL)
            }
        case .mov:
            try FileSecurityGuard.writeAtomically(to: context.outputURL, fileManager: fileManager) { tempURL in
                try Self.exportWithSession(asset: asset, preset: AVAssetExportPresetHighestQuality, fileType: .mov, to: tempURL)
            }
        case .m4a:
            try FileSecurityGuard.writeAtomically(to: context.outputURL, fileManager: fileManager) { tempURL in
                if Self.isVideoType(context.item.utType) {
                    try Self.exportAudioFromVideo(asset: asset, to: tempURL, fileType: .m4a, isWAV: false)
                } else {
                    try Self.exportAudioFile(from: validated.resolvedURL, to: tempURL, isWAV: false)
                }
            }
        case .wav:
            try FileSecurityGuard.writeAtomically(to: context.outputURL, fileManager: fileManager) { tempURL in
                if Self.isVideoType(context.item.utType) {
                    try Self.exportAudioFromVideo(asset: asset, to: tempURL, fileType: .wav, isWAV: true)
                } else {
                    try Self.exportAudioFile(from: validated.resolvedURL, to: tempURL, isWAV: true)
                }
            }
        case .gif:
            try FileSecurityGuard.writeAtomically(to: context.outputURL, fileManager: fileManager) { tempURL in
                try Self.exportAnimatedGIF(asset: asset, to: tempURL)
            }
        case .png:
            try FileSecurityGuard.writeAtomically(to: context.outputURL, fileManager: fileManager) { tempURL in
                try Self.exportPosterFramePNG(asset: asset, to: tempURL)
            }
        default:
            throw ConversionError.unsupportedInput(context.item.fileName)
        }

        let attrs = (try? fileManager.attributesOfItem(atPath: context.outputURL.path)) ?? [:]
        outBytes = (attrs[.size] as? NSNumber)?.int64Value ?? 0

        return ConversionResult(
            sourceURL: context.item.url,
            outputURL: context.outputURL,
            targetFormat: context.targetFormat,
            inputBytes: validated.sizeBytes,
            outputBytes: outBytes
        )
    }

    // MARK: - Native AVFoundation Exporters

    private final class SendableBox<T>: @unchecked Sendable {
        var value: T
        init(_ value: T) { self.value = value }
    }

    private static func exportWithSession(
        asset: AVURLAsset,
        preset: String,
        fileType: AVFileType,
        to tempURL: URL
    ) throws {
        guard let session = AVAssetExportSession(asset: asset, presetName: preset) else {
            throw ConversionError.encodingFailed(tempURL.lastPathComponent)
        }
        guard session.supportedFileTypes.contains(fileType) else {
            throw ConversionError.unsupportedInput(tempURL.lastPathComponent)
        }

        let semaphore = DispatchSemaphore(value: 0)
        let okBox = SendableBox(false)
        let sessionBox = SendableBox(session)

        if #available(macOS 15.0, *) {
            Task.detached(priority: .userInitiated) {
                do {
                    try await sessionBox.value.export(to: tempURL, as: fileType)
                    okBox.value = true
                } catch {
                    okBox.value = false
                }
                semaphore.signal()
            }
        } else {
            session.outputURL = tempURL
            session.outputFileType = fileType
            session.shouldOptimizeForNetworkUse = true
            session.exportAsynchronously {
                okBox.value = (sessionBox.value.status == .completed)
                semaphore.signal()
            }
        }
        semaphore.wait()

        if !okBox.value {
            throw ConversionError.encodingFailed(tempURL.lastPathComponent)
        }
    }

    /// Pure CoreAudio (`AVAudioFile` / `ExtAudioFile`) offline transcoder for audio inputs.
    /// Reliably handles 16/24/32-bit float WAV, AIFF, MP3, FLAC, M4A, and AAC with zero `-12780` failures.
    private static func exportAudioFile(from inputURL: URL, to tempURL: URL, isWAV: Bool) throws {
        do {
            let inFile = try AVAudioFile(forReading: inputURL)
            let sampleRate = inFile.processingFormat.sampleRate
            let channels = max(1, min(2, Int(inFile.processingFormat.channelCount)))
            let settings: [String: Any]
            if isWAV {
                settings = [
                    AVFormatIDKey: kAudioFormatLinearPCM,
                    AVSampleRateKey: sampleRate > 0 ? sampleRate : 44100,
                    AVNumberOfChannelsKey: channels,
                    AVLinearPCMBitDepthKey: 16,
                    AVLinearPCMIsBigEndianKey: false,
                    AVLinearPCMIsFloatKey: false,
                    AVLinearPCMIsNonInterleaved: false
                ]
            } else {
                settings = [
                    AVFormatIDKey: kAudioFormatMPEG4AAC,
                    AVSampleRateKey: sampleRate > 0 ? sampleRate : 44100,
                    AVNumberOfChannelsKey: channels,
                    AVEncoderBitRateKey: channels == 1 ? 128_000 : 192_000
                ]
            }

            let outFile = try AVAudioFile(forWriting: tempURL, settings: settings)
            let chunkSize: AVAudioFrameCount = 8192
            guard let buffer = AVAudioPCMBuffer(pcmFormat: inFile.processingFormat, frameCapacity: chunkSize) else {
                throw ConversionError.encodingFailed(tempURL.lastPathComponent)
            }

            while inFile.framePosition < inFile.length {
                try Task.checkCancellation()
                try inFile.read(into: buffer)
                if buffer.frameLength == 0 { break }
                try outFile.write(from: buffer)
            }
            // outFile flushes and closes cleanly at end of scope.
        } catch is CancellationError {
            throw ConversionError.cancelled
        } catch let conv as ConversionError {
            throw conv
        } catch {
            throw ConversionError.encodingFailed(tempURL.lastPathComponent)
        }
    }

    /// Extracts and transcodes the audio track from a video container (`MP4`/`MOV`/`M4V`)
    /// using `AVAssetReader` + `AVAssetWriter` (with automatic `outputSettings: nil` fallback for PCM tracks).
    private static func exportAudioFromVideo(
        asset: AVURLAsset,
        to tempURL: URL,
        fileType: AVFileType,
        isWAV: Bool
    ) throws {
        let semTracks = DispatchSemaphore(value: 0)
        let box = SendableBox<AVAssetTrack?>(nil)
        let assetBox = SendableBox(asset)
        Task.detached(priority: .userInitiated) {
            box.value = try? await assetBox.value.loadTracks(withMediaType: .audio).first
            semTracks.signal()
        }
        semTracks.wait()

        guard let audioTrack = box.value else {
            throw ConversionError.encodingFailed(tempURL.lastPathComponent)
        }

        let writeSettings: [String: Any] = isWAV ? [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: 44100,
            AVNumberOfChannelsKey: 2,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsNonInterleaved: false
        ] : [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 44100,
            AVNumberOfChannelsKey: 2,
            AVEncoderBitRateKey: 192_000
        ]

        let reader = try AVAssetReader(asset: asset)
        let readSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsNonInterleaved: false
        ]
        var readerOutput = AVAssetReaderTrackOutput(track: audioTrack, outputSettings: readSettings)
        guard reader.canAdd(readerOutput) else { throw ConversionError.encodingFailed(tempURL.lastPathComponent) }
        reader.add(readerOutput)

        var activeReader = reader
        if !activeReader.startReading() {
            // Retry with passthrough settings for tracks where AVAssetReader rejects explicit PCM options.
            let fallbackReader = try AVAssetReader(asset: asset)
            let fallbackOutput = AVAssetReaderTrackOutput(track: audioTrack, outputSettings: nil)
            guard fallbackReader.canAdd(fallbackOutput) else {
                throw ConversionError.encodingFailed(tempURL.lastPathComponent)
            }
            fallbackReader.add(fallbackOutput)
            guard fallbackReader.startReading() else {
                throw ConversionError.encodingFailed(tempURL.lastPathComponent)
            }
            activeReader = fallbackReader
            readerOutput = fallbackOutput
        }

        let writer = try AVAssetWriter(outputURL: tempURL, fileType: fileType)
        let writerInput = AVAssetWriterInput(mediaType: .audio, outputSettings: writeSettings)
        guard writer.canAdd(writerInput) else {
            throw ConversionError.encodingFailed(tempURL.lastPathComponent)
        }
        writer.add(writerInput)
        guard writer.startWriting() else {
            throw ConversionError.encodingFailed(tempURL.lastPathComponent)
        }
        writer.startSession(atSourceTime: .zero)

        let done = DispatchSemaphore(value: 0)
        let queue = DispatchQueue(label: "com.kaushalboii.orbs.audio")
        let readerOutBox = SendableBox(readerOutput)
        let writerInBox = SendableBox(writerInput)
        let writerBox = SendableBox(writer)
        writerInput.requestMediaDataWhenReady(on: queue) {
            while writerInBox.value.isReadyForMoreMediaData {
                if let sample = readerOutBox.value.copyNextSampleBuffer() {
                    writerInBox.value.append(sample)
                } else {
                    writerInBox.value.markAsFinished()
                    writerBox.value.finishWriting { done.signal() }
                    break
                }
            }
        }
        done.wait()
        _ = activeReader

        if writer.status != .completed {
            throw ConversionError.encodingFailed(tempURL.lastPathComponent)
        }
    }

    private static func generateFrame(generator: AVAssetImageGenerator, at time: CMTime) -> CGImage? {
        let sem = DispatchSemaphore(value: 0)
        let imageBox = SendableBox<CGImage?>(nil)
        generator.generateCGImageAsynchronously(for: time) { cgImage, _, _ in
            imageBox.value = cgImage
            sem.signal()
        }
        sem.wait()
        return imageBox.value
    }

    private static func exportAnimatedGIF(asset: AVURLAsset, to tempURL: URL) throws {
        let semDur = DispatchSemaphore(value: 0)
        let durBox = SendableBox<Double>(0)
        let assetBox = SendableBox(asset)
        Task.detached(priority: .userInitiated) {
            if let d = try? await assetBox.value.load(.duration) {
                durBox.value = max(0, CMTimeGetSeconds(d))
            }
            semDur.signal()
        }
        semDur.wait()

        let duration = min(max(durBox.value, 0.5), 10.0)
        let fps: Double = 6.0
        let frameCount = max(2, min(36, Int(duration * fps)))
        let delay = duration / Double(frameCount)

        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 640, height: 640)
        generator.requestedTimeToleranceBefore = CMTime(seconds: 0.1, preferredTimescale: 600)
        generator.requestedTimeToleranceAfter = CMTime(seconds: 0.1, preferredTimescale: 600)

        guard let dest = CGImageDestinationCreateWithURL(
            tempURL as CFURL,
            UTType.gif.identifier as CFString,
            frameCount,
            nil
        ) else {
            throw ConversionError.encodingFailed(tempURL.lastPathComponent)
        }

        let fileProps = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary
        CGImageDestinationSetProperties(dest, fileProps)
        let frameProps = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay]] as CFDictionary

        var wroteAny = false
        for i in 0..<frameCount {
            try Task.checkCancellation()
            let t = CMTime(seconds: Double(i) * delay, preferredTimescale: 600)
            if let cgImage = Self.generateFrame(generator: generator, at: t) {
                CGImageDestinationAddImage(dest, cgImage, frameProps)
                wroteAny = true
            }
        }

        guard wroteAny, CGImageDestinationFinalize(dest) else {
            throw ConversionError.encodingFailed(tempURL.lastPathComponent)
        }
    }

    private static func exportPosterFramePNG(asset: AVURLAsset, to tempURL: URL) throws {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        let time = CMTime(seconds: 0.1, preferredTimescale: 600)
        guard let cgImage = Self.generateFrame(generator: generator, at: time) else {
            throw ConversionError.encodingFailed(tempURL.lastPathComponent)
        }
        guard let dest = CGImageDestinationCreateWithURL(
            tempURL as CFURL,
            UTType.png.identifier as CFString,
            1,
            nil
        ) else {
            throw ConversionError.encodingFailed(tempURL.lastPathComponent)
        }
        CGImageDestinationAddImage(dest, cgImage, nil)
        guard CGImageDestinationFinalize(dest) else {
            throw ConversionError.encodingFailed(tempURL.lastPathComponent)
        }
    }
}
