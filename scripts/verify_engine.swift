import Foundation
import CoreGraphics
import ImageIO
import PDFKit
import AVFoundation
import UniformTypeIdentifiers

// End-to-end verification harness compiled directly with Orbs Models + Engine.
// Tests every conversion path, transparency compositing, orientation preservation,
// color profile handling, resizing, EXIF keep/strip, collision-safe naming, and error cases.

let fm = FileManager.default
let tmp = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("orbs-verify-\(UUID().uuidString)")
try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
defer { try? fm.removeItem(at: tmp) }

var passed = 0
var failed = 0

func assertCheck(_ condition: Bool, _ label: String, detail: String = "") {
    if condition {
        print("  [PASS] \(label)")
        passed += 1
    } else {
        print("  [FAIL] \(label) \(detail)")
        failed += 1
    }
}

func makeSamplePNG(url: URL, width: Int, height: Int, transparentCorner: Bool = true, colorSpace: CGColorSpace? = CGColorSpace(name: CGColorSpace.displayP3)) throws {
    let cs = colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!
    guard let ctx = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { throw NSError(domain: "Test", code: 1) }

    if !transparentCorner {
        ctx.setFillColor(CGColor(colorSpace: cs, components: [0.18, 0.19, 0.21, 1.0])!)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
    }

    // Centered circle with subtle monochrome gradient look
    ctx.setFillColor(CGColor(colorSpace: cs, components: [0.85, 0.87, 0.90, 1.0])!)
    ctx.fillEllipse(in: CGRect(x: width / 4, y: height / 4, width: width / 2, height: height / 2))

    ctx.setFillColor(CGColor(colorSpace: cs, components: [0.22, 0.24, 0.26, 1.0])!)
    ctx.fillEllipse(in: CGRect(x: width * 3 / 8, y: height * 3 / 8, width: width / 4, height: height / 4))

    guard let img = ctx.makeImage(),
          let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        throw NSError(domain: "Test", code: 2)
    }
    CGImageDestinationAddImage(dest, img, nil)
    guard CGImageDestinationFinalize(dest) else { throw NSError(domain: "Test", code: 3) }
}

func makeOrientedJPEGWithEXIF(url: URL, width: Int, height: Int, orientation: UInt32) throws {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    guard let ctx = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: cs,
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    ) else { throw NSError(domain: "Test", code: 4) }
    ctx.setFillColor(CGColor(colorSpace: cs, components: [0.12, 0.12, 0.14, 1.0])!)
    ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
    ctx.setFillColor(CGColor(colorSpace: cs, components: [0.92, 0.92, 0.95, 1.0])!)
    ctx.fill(CGRect(x: 0, y: 0, width: width / 2, height: height / 3))

    guard let img = ctx.makeImage(),
          let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else {
        throw NSError(domain: "Test", code: 5)
    }
    let props: [CFString: Any] = [
        kCGImagePropertyOrientation: orientation,
        kCGImagePropertyExifDictionary: [
            kCGImagePropertyExifUserComment: "Orbs Verification Shot"
        ],
        kCGImagePropertyTIFFDictionary: [
            kCGImagePropertyTIFFMake: "Apple",
            kCGImagePropertyTIFFModel: "Orbs Test Camera",
            kCGImagePropertyTIFFOrientation: orientation
        ],
        kCGImageDestinationLossyCompressionQuality: 0.9
    ]
    CGImageDestinationAddImage(dest, img, props as CFDictionary)
    guard CGImageDestinationFinalize(dest) else { throw NSError(domain: "Test", code: 6) }
}

func topLeftPixelRGB(url: URL) -> (UInt8, UInt8, UInt8)? {
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
          let img = CGImageSourceCreateImageAtIndex(src, 0, nil),
          let ctx = CGContext(
              data: nil,
              width: img.width,
              height: img.height,
              bitsPerComponent: 8,
              bytesPerRow: img.width * 4,
              space: CGColorSpace(name: CGColorSpace.sRGB)!,
              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
          ) else { return nil }
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: img.width, height: img.height))
    guard let data = ctx.data else { return nil }
    let ptr = data.assumingMemoryBound(to: UInt8.self)
    return (ptr[0], ptr[1], ptr[2])
}

print("=== Orbs Engine End-to-End Verification ===")
print("Available ImageIO destination types: \(ConversionFormat.availableImageIODestinationTypes.count)")
for fmt in ConversionFormat.allCases {
    print("  - \(fmt.displayName) (\(fmt.utType.identifier)): \(fmt.isEncoderAvailable ? "AVAILABLE" : "UNAVAILABLE")")
}

let plugin = ImageConverterPlugin()

// 1. Display P3 transparent PNG -> all available formats
let samplePNG = tmp.appendingPathComponent("alpha_p3.png")
try makeSamplePNG(url: samplePNG, width: 640, height: 480, transparentCorner: true, colorSpace: CGColorSpace(name: CGColorSpace.displayP3))
let pngItem = ImageConverterPlugin.inspect(url: samplePNG)!
assertCheck(pngItem.formatLabel == "PNG", "Inspect detects PNG formatLabel")
assertCheck(pngItem.pixelSize == CGSize(width: 640, height: 480), "Inspect reads exact 640x480 size")
assertCheck(pngItem.thumbnailData != nil && !pngItem.thumbnailData!.isEmpty, "Inspect generates thumbnail")

print("\n-- Format Matrix Conversions (from transparent Display P3 PNG) --")
var reserved = Set<String>()
for fmt in ConversionFormat.allCases where fmt != .png && !fmt.isMedia {
    if fmt.isEncoderAvailable {
        let outURL = ConversionRegistry.uniqueOutputURL(for: samplePNG, targetFormat: fmt, reservedPaths: &reserved)
        let ctx = ConversionContext(item: pngItem, targetFormat: fmt, options: ConversionOptions(), outputURL: outURL)
        do {
            let res = try plugin.convert(ctx)
            assertCheck(fm.fileExists(atPath: res.outputURL.path) && res.outputBytes > 0, "PNG -> \(fmt.displayName) produced \(res.outputBytes) bytes")
            if fmt == .jpg || fmt == .bmp {
                if let rgb = topLeftPixelRGB(url: res.outputURL) {
                    assertCheck(rgb.0 > 245 && rgb.1 > 245 && rgb.2 > 245, "PNG -> \(fmt.displayName) composites transparent corner onto white (\(rgb.0),\(rgb.1),\(rgb.2))")
                }
            }
            if fmt == .pdf {
                let doc = PDFDocument(url: res.outputURL)
                assertCheck(doc?.pageCount == 1, "PNG -> PDF yields valid 1-page PDFKit document")
            }
        } catch {
            assertCheck(false, "PNG -> \(fmt.displayName) threw error", detail: "\(error)")
        }
    } else {
        let outURL = ConversionRegistry.uniqueOutputURL(for: samplePNG, targetFormat: fmt, reservedPaths: &reserved)
        let ctx = ConversionContext(item: pngItem, targetFormat: fmt, options: ConversionOptions(), outputURL: outURL)
        var threwUnavailable = false
        do {
            _ = try plugin.convert(ctx)
        } catch ConversionError.formatUnavailable {
            threwUnavailable = true
        } catch {}
        assertCheck(threwUnavailable, "\(fmt.displayName) cleanly throws formatUnavailable without crashing")
    }
}

// 2. Orientation + EXIF Keep vs Strip
print("\n-- Orientation & Metadata Handling --")
let exifJPG = tmp.appendingPathComponent("oriented_exif.jpg")
try makeOrientedJPEGWithEXIF(url: exifJPG, width: 800, height: 400, orientation: 6) // 90 deg CW -> logical 400x800
let jpgItem = ImageConverterPlugin.inspect(url: exifJPG)!
assertCheck(jpgItem.pixelSize == CGSize(width: 400, height: 800), "Inspect respects EXIF orientation swap (400x800)")

let keepURL = tmp.appendingPathComponent("keep_exif.jpg")
_ = try plugin.convert(ConversionContext(
    item: jpgItem,
    targetFormat: .jpg,
    options: ConversionOptions(quality: 0.85, resizePreset: .original, preserveMetadata: true),
    outputURL: keepURL
))
let keepSrc = CGImageSourceCreateWithURL(keepURL as CFURL, nil)!
let keepProps = (CGImageSourceCopyPropertiesAtIndex(keepSrc, 0, nil) as? [CFString: Any]) ?? [:]
let keepExif = keepProps[kCGImagePropertyExifDictionary] as? [CFString: Any]
assertCheck((keepExif?[kCGImagePropertyExifUserComment] as? String) == "Orbs Verification Shot", "Keep EXIF preserves user comment metadata")

let stripURL = tmp.appendingPathComponent("strip_exif.jpg")
_ = try plugin.convert(ConversionContext(
    item: jpgItem,
    targetFormat: .jpg,
    options: ConversionOptions(quality: 0.85, resizePreset: .original, preserveMetadata: false),
    outputURL: stripURL
))
let stripSrc = CGImageSourceCreateWithURL(stripURL as CFURL, nil)!
let stripProps = (CGImageSourceCopyPropertiesAtIndex(stripSrc, 0, nil) as? [CFString: Any]) ?? [:]
let stripExif = stripProps[kCGImagePropertyExifDictionary] as? [CFString: Any]
assertCheck(stripExif?[kCGImagePropertyExifUserComment] == nil, "Strip EXIF removes identifying comment metadata")
let stripW = (stripProps[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue ?? 0
let stripH = (stripProps[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue ?? 0
assertCheck(stripW == 400 && stripH == 800, "Strip EXIF bakes orientation physically into pixels (\(stripW)x\(stripH))")

// 3. Resize Presets
print("\n-- Resize Presets --")
let largePNG = tmp.appendingPathComponent("large_4k.png")
try makeSamplePNG(url: largePNG, width: 3840, height: 2160, transparentCorner: false)
let largeItem = ImageConverterPlugin.inspect(url: largePNG)!

for (preset, expected) in [
    (ResizePreset.percent75, CGSize(width: 2880, height: 1620)),
    (ResizePreset.percent50, CGSize(width: 1920, height: 1080)),
    (ResizePreset.p1080, CGSize(width: 1920, height: 1080))
] {
    let outURL = tmp.appendingPathComponent("resize_\(preset.rawValue).png")
    _ = try plugin.convert(ConversionContext(
        item: largeItem,
        targetFormat: .png,
        options: ConversionOptions(quality: 0.85, resizePreset: preset, preserveMetadata: true),
        outputURL: outURL
    ))
    let rItem = ImageConverterPlugin.inspect(url: outURL)!
    assertCheck(rItem.pixelSize == expected, "Resize preset \(preset.label) yields \(Int(expected.width))x\(Int(expected.height))")
}

// 4. Collision-safe naming
print("\n-- Collision-Safe Naming --")
let freshURL = tmp.appendingPathComponent("collision_sample.png")
var collSet = Set<String>()
let u1 = ConversionRegistry.uniqueOutputURL(for: freshURL, targetFormat: .jpg, reservedPaths: &collSet)
try Data([1, 2, 3]).write(to: u1)
let u2 = ConversionRegistry.uniqueOutputURL(for: freshURL, targetFormat: .jpg, reservedPaths: &collSet)
let u3 = ConversionRegistry.uniqueOutputURL(for: freshURL, targetFormat: .jpg, reservedPaths: &collSet)
assertCheck(u1.lastPathComponent == "collision_sample.jpg" && u2.lastPathComponent == "collision_sample 2.jpg" && u3.lastPathComponent == "collision_sample 3.jpg", "Sequential numbering uses 'name.ext', 'name 2.ext', 'name 3.ext' (\(u1.lastPathComponent), \(u2.lastPathComponent), \(u3.lastPathComponent))")

// 5. Error handling (empty & corrupted files)
print("\n-- Error Handling --")
let emptyURL = tmp.appendingPathComponent("zero.png")
try Data().write(to: emptyURL)
let emptyItem = ImageConverterPlugin.inspect(url: emptyURL)!
var emptyErr: ConversionError?
do {
    _ = try plugin.convert(ConversionContext(item: emptyItem, targetFormat: .jpg, options: ConversionOptions(), outputURL: tmp.appendingPathComponent("zero_out.jpg")))
} catch let e as ConversionError { emptyErr = e }
assertCheck(emptyErr == .emptyFile("zero.png"), "Zero-byte file cleanly reports emptyFile error")

let badURL = tmp.appendingPathComponent("corrupt.png")
try Data("not-an-image".utf8).write(to: badURL)
let badItem = ImageConverterPlugin.inspect(url: badURL)!
var badErr: ConversionError?
do {
    _ = try plugin.convert(ConversionContext(item: badItem, targetFormat: .jpg, options: ConversionOptions(), outputURL: tmp.appendingPathComponent("corrupt_out.jpg")))
} catch let e as ConversionError { badErr = e }
assertCheck(badErr == .unreadableFile("corrupt.png"), "Corrupted file cleanly reports unreadableFile error")

// 6. PDF -> PNG roundtrip
print("\n-- PDF -> PNG Roundtrip --")
let roundtripPDF = tmp.appendingPathComponent("alpha_p3.pdf")
let pdfItem = ImageConverterPlugin.inspect(url: roundtripPDF)!
let pdfOutPNG = tmp.appendingPathComponent("from_pdf.png")
_ = try plugin.convert(ConversionContext(item: pdfItem, targetFormat: .png, options: ConversionOptions(), outputURL: pdfOutPNG))
assertCheck(fm.fileExists(atPath: pdfOutPNG.path), "PDF -> PNG roundtrip succeeds natively via PDFKit")

// 7. Trigonometric hit-test sanity
print("\n-- Registry Uniform Format Hiding --")
let targetsForPNG = ConversionRegistry.standard.availableTargets(for: [pngItem])
assertCheck(!targetsForPNG.contains(.png), "Uniform PNG drop hides PNG slice from radial wheel")
let targetsForMixed = ConversionRegistry.standard.availableTargets(for: [pngItem, jpgItem])
assertCheck(targetsForMixed.contains(.png) && targetsForMixed.contains(.jpg), "Mixed drop keeps full target wheel")

// 8. Allotted custom output directory
print("\n-- Allotted Save Location --")
let allottedDir = tmp.appendingPathComponent("AllottedOutput", isDirectory: true)
var customReserved = Set<String>()
let allottedOut = ConversionRegistry.uniqueOutputURL(for: samplePNG, targetFormat: .jpg, outputDirectory: allottedDir, reservedPaths: &customReserved)
_ = try plugin.convert(ConversionContext(item: pngItem, targetFormat: .jpg, options: ConversionOptions(), outputURL: allottedOut))
assertCheck(fm.fileExists(atPath: allottedOut.path) && allottedOut.deletingLastPathComponent().lastPathComponent == "AllottedOutput", "Saves converted output inside allotted folder with collision-safe naming")

// 9. Security Guard checks
print("\n-- Security Hardening (FileSecurityGuard) --")
let cleanName = FileSecurityGuard.sanitizeBaseFileName("../../etc/passwd:evil")
assertCheck(!cleanName.contains("..") && !cleanName.contains("/") && !cleanName.contains(":"), "Sanitizes path traversal characters (\(cleanName))")

var bombRejected = false
do {
    try FileSecurityGuard.validateDimensions(width: 30000, height: 30000, fileName: "bomb.png")
} catch ConversionError.imageDimensionsTooLarge {
    bombRejected = true
} catch {}
assertCheck(bombRejected, "Rejects decompression-bomb pixel dimensions (30000x30000)")

let spoofPDF = tmp.appendingPathComponent("fake.pdf")
try Data("#!/bin/sh\necho pwned".utf8).write(to: spoofPDF)
var spoofRejected = false
do {
    try FileSecurityGuard.validateHeader(at: spoofPDF, declaredUTType: .pdf)
} catch ConversionError.invalidFileSignature {
    spoofRejected = true
} catch {}
assertCheck(spoofRejected, "Rejects spoofed PDF with shell-script magic bytes")

let leftoverDir = tmp.appendingPathComponent("AtomicCheck", isDirectory: true)
try fm.createDirectory(at: leftoverDir, withIntermediateDirectories: true)
let failTarget = leftoverDir.appendingPathComponent("partial.jpg")
var atomicFailed = false
do {
    try FileSecurityGuard.writeAtomically(to: failTarget) { tempURL in
        try Data([1, 2, 3]).write(to: tempURL)
        throw ConversionError.encodingFailed("partial.jpg")
    }
} catch { atomicFailed = true }
let leftovers = (try? fm.contentsOfDirectory(atPath: leftoverDir.path)) ?? []
assertCheck(atomicFailed && leftovers.isEmpty, "Atomic write leaves zero partial/temp files on failure")

// 10. AVFoundation Media Plugin roundtrip (WAV -> M4A -> WAV)
print("\n-- Media Plugin (AVFoundation WAV <-> M4A) --")
let wavURL = tmp.appendingPathComponent("orbs_tone.wav")
let sampleFrames: AVAudioFrameCount = 22050
do {
    let audioFmt = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!
    let audioFile = try AVAudioFile(forWriting: wavURL, settings: audioFmt.settings)
    let pcmBuf = AVAudioPCMBuffer(pcmFormat: audioFmt, frameCapacity: sampleFrames)!
    pcmBuf.frameLength = sampleFrames
    for ch in 0..<2 {
        let ptr = pcmBuf.floatChannelData![ch]
        for i in 0..<Int(sampleFrames) {
            ptr[i] = Float(sin(2.0 * .pi * 440.0 * Double(i) / 44100.0) * 0.25)
        }
    }
    try audioFile.write(from: pcmBuf)
}

let mediaPlugin = MediaConverterPlugin()
if let wavItem = MediaConverterPlugin.inspect(url: wavURL) {
    assertCheck(ImageConverterPlugin.inspect(url: wavURL) == nil, "ImageConverterPlugin ignores media files cleanly")
    let m4aOut = tmp.appendingPathComponent("orbs_tone.m4a")
    let m4aRes = try mediaPlugin.convert(ConversionContext(item: wavItem, targetFormat: .m4a, options: ConversionOptions(), outputURL: m4aOut))
    let m4aFrames = (try? AVAudioFile(forReading: m4aOut).length) ?? 0
    assertCheck(fm.fileExists(atPath: m4aRes.outputURL.path) && m4aFrames == Int64(sampleFrames), "WAV -> M4A produced \(m4aRes.outputBytes) bytes (\(m4aFrames) frames)")

    if let m4aItem = MediaConverterPlugin.inspect(url: m4aOut) {
        let wavRound = tmp.appendingPathComponent("orbs_tone_round.wav")
        let wavRes = try mediaPlugin.convert(ConversionContext(item: m4aItem, targetFormat: .wav, options: ConversionOptions(), outputURL: wavRound))
        let wavFrames = (try? AVAudioFile(forReading: wavRound).length) ?? 0
        assertCheck(fm.fileExists(atPath: wavRes.outputURL.path) && wavFrames >= Int64(sampleFrames), "M4A -> WAV roundtrip produced \(wavRes.outputBytes) bytes (\(wavFrames) frames)")
    } else {
        assertCheck(false, "MediaConverterPlugin.inspect reads generated M4A")
    }
} else {
    assertCheck(false, "MediaConverterPlugin.inspect reads generated WAV")
}

print("\n=== SUMMARY: \(passed) passed, \(failed) failed ===")
if failed > 0 { exit(1) }
