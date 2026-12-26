import Foundation
import CoreGraphics
import CoreImage
import Vision
import UniformTypeIdentifiers

/// 100% offline subject/background remover powered by Apple's native `Vision` Neural Engine
/// framework (`VNGenerateForegroundInstanceMaskRequest`) + `CoreImage` compositing.
/// Zero cloud uploads, zero third-party models, zero external dependencies.
public enum BackgroundRemover {
    /// Removes the background from `cgImage`, returning a crisp transparent RGBA `CGImage`.
    public static func removeBackground(from cgImage: CGImage) throws -> CGImage {
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        let request = VNGenerateForegroundInstanceMaskRequest()

        do {
            try handler.perform([request])
        } catch {
            throw ConversionError.backgroundRemovalFailed
        }

        guard let observation = request.results?.first,
              !observation.allInstances.isEmpty else {
            throw ConversionError.noSubjectDetected
        }

        let maskBuffer: CVPixelBuffer
        do {
            maskBuffer = try observation.generateScaledMaskForImage(
                forInstances: observation.allInstances,
                from: handler
            )
        } catch {
            throw ConversionError.backgroundRemovalFailed
        }

        let ciInput = CIImage(cgImage: cgImage)
        let ciMask = CIImage(cvPixelBuffer: maskBuffer)
        let ciClear = CIImage(color: .clear).cropped(to: ciInput.extent)

        guard let blend = CIFilter(name: "CIBlendWithMask") else {
            throw ConversionError.backgroundRemovalFailed
        }
        blend.setValue(ciInput, forKey: kCIInputImageKey)
        blend.setValue(ciClear, forKey: kCIInputBackgroundImageKey)
        blend.setValue(ciMask, forKey: kCIInputMaskImageKey)

        guard let output = blend.outputImage else {
            throw ConversionError.backgroundRemovalFailed
        }

        let ciContext = CIContext(options: [.useSoftwareRenderer: false])
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let result = ciContext.createCGImage(output, from: ciInput.extent, format: .RGBA8, colorSpace: colorSpace) else {
            throw ConversionError.backgroundRemovalFailed
        }
        return result
    }
}
