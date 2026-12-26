import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let outDir = URL(fileURLWithPath: "/Users/kaushal/Downloads/Orbs/Orbs/Resources/Assets.xcassets/AppIcon.appiconset")
let webIconURL = URL(fileURLWithPath: "/Users/kaushal/Downloads/Orbs/docs/assets/orbs-icon.png")

func drawIcon(size: Int) -> CGImage? {
    let s = CGFloat(size)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high

    // macOS standard icon inset (~10% padding for 1024 canvas -> 824 squircle)
    let inset = s * 0.0976
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let radius = rect.width * 0.2237

    func roundedRectPath(_ r: CGRect, radius: CGFloat) -> CGPath {
        CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil)
    }

    // Soft outer drop shadow
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.022),
        blur: s * 0.045,
        color: CGColor(gray: 0.0, alpha: 0.32)
    )
    let basePath = roundedRectPath(rect, radius: radius)
    ctx.addPath(basePath)
    ctx.setFillColor(CGColor(gray: 0.08, alpha: 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    // Clip to squircle for internal matte obsidian glass layers
    ctx.saveGState()
    ctx.addPath(basePath)
    ctx.clip()

    // Subtle vertical monochrome gradient (matte graphite top to deep obsidian bottom)
    let bgColors = [
        CGColor(gray: 0.175, alpha: 1.0),
        CGColor(gray: 0.095, alpha: 1.0),
        CGColor(gray: 0.055, alpha: 1.0)
    ] as CFArray
    let bgLocs: [CGFloat] = [0.0, 0.52, 1.0]
    if let grad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: bgLocs) {
        ctx.drawLinearGradient(
            grad,
            start: CGPoint(x: s / 2, y: rect.maxY),
            end: CGPoint(x: s / 2, y: rect.minY),
            options: []
        )
    }

    // Subtle ambient overhead glass sheen
    let center = CGPoint(x: s / 2, y: s / 2)
    let sheenColors = [
        CGColor(gray: 1.0, alpha: 0.13),
        CGColor(gray: 1.0, alpha: 0.03),
        CGColor(gray: 1.0, alpha: 0.0)
    ] as CFArray
    let sheenLocs: [CGFloat] = [0.0, 0.45, 1.0]
    if let sheen = CGGradient(colorsSpace: colorSpace, colors: sheenColors, locations: sheenLocs) {
        ctx.drawRadialGradient(
            sheen,
            startCenter: CGPoint(x: s * 0.5, y: rect.maxY - rect.height * 0.08),
            startRadius: 0,
            endCenter: CGPoint(x: s * 0.5, y: rect.maxY - rect.height * 0.18),
            endRadius: rect.width * 0.65,
            options: []
        )
    }

    // Radial wheel annular segments (8 monochrome Liquid Glass slices)
    let outerR = rect.width * 0.355
    let innerR = rect.width * 0.205
    let sliceCount = 8
    let gapAngle = 0.068 // radians
    let step = (2.0 * CGFloat.pi) / CGFloat(sliceCount)

    for i in 0..<sliceCount {
        let startA = CGFloat(i) * step + gapAngle / 2.0 + CGFloat.pi / 2.0
        let endA = CGFloat(i + 1) * step - gapAngle / 2.0 + CGFloat.pi / 2.0

        let slice = CGMutablePath()
        slice.addArc(center: center, radius: outerR, startAngle: startA, endAngle: endA, clockwise: false)
        slice.addArc(center: center, radius: innerR, startAngle: endA, endAngle: startA, clockwise: true)
        slice.closeSubpath()

        // Slight tonal variation so slices read like frosted glass rotating in light
        let isHighlighted = (i == 0 || i == 7)
        let alpha: CGFloat = isHighlighted ? 0.24 : (i % 2 == 0 ? 0.12 : 0.085)

        ctx.saveGState()
        ctx.addPath(slice)
        ctx.setFillColor(CGColor(gray: 1.0, alpha: alpha))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(slice)
        ctx.setStrokeColor(CGColor(gray: 1.0, alpha: isHighlighted ? 0.52 : 0.20))
        ctx.setLineWidth(max(0.75, s * 0.0028))
        ctx.strokePath()
        ctx.restoreGState()
    }

    // Crisp outer aperture guide hairline
    ctx.saveGState()
    ctx.addEllipse(in: CGRect(x: center.x - outerR - s * 0.025, y: center.y - outerR - s * 0.025, width: (outerR + s * 0.025) * 2, height: (outerR + s * 0.025) * 2))
    ctx.setStrokeColor(CGColor(gray: 1.0, alpha: 0.08))
    ctx.setLineWidth(max(0.6, s * 0.002))
    ctx.strokePath()
    ctx.restoreGState()

    // Center orb body (frosted luminous core)
    let orbR = rect.width * 0.155
    let orbRect = CGRect(x: center.x - orbR, y: center.y - orbR, width: orbR * 2, height: orbR * 2)

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.008),
        blur: s * 0.025,
        color: CGColor(gray: 0.0, alpha: 0.55)
    )
    ctx.addEllipse(in: orbRect)
    ctx.setFillColor(CGColor(gray: 0.14, alpha: 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addEllipse(in: orbRect)
    ctx.clip()
    let orbColors = [
        CGColor(gray: 0.96, alpha: 0.96),
        CGColor(gray: 0.78, alpha: 0.94),
        CGColor(gray: 0.55, alpha: 0.92)
    ] as CFArray
    let orbLocs: [CGFloat] = [0.0, 0.45, 1.0]
    if let orbGrad = CGGradient(colorsSpace: colorSpace, colors: orbColors, locations: orbLocs) {
        ctx.drawRadialGradient(
            orbGrad,
            startCenter: CGPoint(x: center.x - orbR * 0.22, y: center.y + orbR * 0.30),
            startRadius: 0,
            endCenter: center,
            endRadius: orbR * 1.15,
            options: [.drawsAfterEndLocation]
        )
    }
    ctx.restoreGState()

    // Crisp monochrome inner ring inside the core orb (even-odd filled annulus — zero join artifacts)
    let coreRingOuterR = orbR * 0.54
    let coreRingThickness = max(1.0, s * 0.0115)
    let coreRingInnerR = max(0.5, coreRingOuterR - coreRingThickness)
    ctx.saveGState()
    ctx.addEllipse(in: CGRect(x: center.x - coreRingOuterR, y: center.y - coreRingOuterR, width: coreRingOuterR * 2, height: coreRingOuterR * 2))
    ctx.addEllipse(in: CGRect(x: center.x - coreRingInnerR, y: center.y - coreRingInnerR, width: coreRingInnerR * 2, height: coreRingInnerR * 2))
    ctx.setFillColor(CGColor(gray: 0.10, alpha: 0.88))
    ctx.fillPath(using: .evenOdd)
    ctx.restoreGState()

    // Specular rim on center orb
    ctx.saveGState()
    ctx.addEllipse(in: orbRect)
    ctx.setStrokeColor(CGColor(gray: 1.0, alpha: 0.75))
    ctx.setLineWidth(max(0.6, s * 0.0025))
    ctx.strokePath()
    ctx.restoreGState()

    // Outer squircle hairline border (Liquid Glass edge)
    let borderRect = rect.insetBy(dx: max(0.5, s * 0.002), dy: max(0.5, s * 0.002))
    ctx.addPath(roundedRectPath(borderRect, radius: radius - s * 0.002))
    ctx.setStrokeColor(CGColor(gray: 1.0, alpha: 0.22))
    ctx.setLineWidth(max(1.0, s * 0.0038))
    ctx.strokePath()

    ctx.restoreGState()

    return ctx.makeImage()
}

func savePNG(_ image: CGImage, to url: URL) throws {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        throw NSError(domain: "IconGen", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to create destination"])
    }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else {
        throw NSError(domain: "IconGen", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to finalize image"])
    }
}

let specs: [(filename: String, pixels: Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]

for spec in specs {
    guard let img = drawIcon(size: spec.pixels) else {
        fatalError("Failed to render \(spec.filename)")
    }
    try savePNG(img, to: outDir.appendingPathComponent(spec.filename))
}

if let heroIcon = drawIcon(size: 512) {
    try savePNG(heroIcon, to: webIconURL)
}

let contentsJSON = """
{
  "images" : [
    { "filename" : "icon_16x16.png", "idiom" : "mac", "scale" : "1x", "size" : "16x16" },
    { "filename" : "icon_16x16@2x.png", "idiom" : "mac", "scale" : "2x", "size" : "16x16" },
    { "filename" : "icon_32x32.png", "idiom" : "mac", "scale" : "1x", "size" : "32x32" },
    { "filename" : "icon_32x32@2x.png", "idiom" : "mac", "scale" : "2x", "size" : "32x32" },
    { "filename" : "icon_128x128.png", "idiom" : "mac", "scale" : "1x", "size" : "128x128" },
    { "filename" : "icon_128x128@2x.png", "idiom" : "mac", "scale" : "2x", "size" : "128x128" },
    { "filename" : "icon_256x256.png", "idiom" : "mac", "scale" : "1x", "size" : "256x256" },
    { "filename" : "icon_256x256@2x.png", "idiom" : "mac", "scale" : "2x", "size" : "256x256" },
    { "filename" : "icon_512x512.png", "idiom" : "mac", "scale" : "1x", "size" : "512x512" },
    { "filename" : "icon_512x512@2x.png", "idiom" : "mac", "scale" : "2x", "size" : "512x512" }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
"""
try contentsJSON.write(to: outDir.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
print("Generated AppIcon.appiconset and docs/assets/orbs-icon.png")
