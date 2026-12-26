import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let iconRoot = URL(fileURLWithPath: "/Users/kaushal/Downloads/Orbs/Orbs/Resources/Orbs.icon")
let assetsDir = iconRoot.appendingPathComponent("Assets")
let fm = FileManager.default
try fm.createDirectory(at: assetsDir, withIntermediateDirectories: true)

let size = 1024
let s = CGFloat(size)
let center = CGPoint(x: s / 2, y: s / 2)
let colorSpace = CGColorSpaceCreateDeviceRGB()

func makeContext() -> CGContext {
    let ctx = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high
    return ctx
}

func savePNG(_ image: CGImage, to url: URL) throws {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        throw NSError(domain: "LayeredIconGen", code: 1)
    }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else {
        throw NSError(domain: "LayeredIconGen", code: 2)
    }
}

// Reference metrics matched to Icon Composer 1024x1024 full-bleed canvas
let outerR = s * 0.365
let innerR = s * 0.212
let orbR = s * 0.160

// Layer 1: Radial 8-slice glass wheel (back functional layer)
do {
    let ctx = makeContext()
    let sliceCount = 8
    let gapAngle = 0.072
    let step = (2.0 * CGFloat.pi) / CGFloat(sliceCount)

    for i in 0..<sliceCount {
        let startA = CGFloat(i) * step + gapAngle / 2.0 + CGFloat.pi / 2.0
        let endA = CGFloat(i + 1) * step - gapAngle / 2.0 + CGFloat.pi / 2.0
        let midA = (startA + endA) / 2.0
        let lightFactor = max(0.0, sin(midA))
        let isHighlighted = (i == 0 || i == 7)

        let slice = CGMutablePath()
        slice.addArc(center: center, radius: outerR, startAngle: startA, endAngle: endA, clockwise: false)
        slice.addArc(center: center, radius: innerR, startAngle: endA, endAngle: startA, clockwise: true)
        slice.closeSubpath()

        ctx.saveGState()
        ctx.addPath(slice)
        ctx.clip()
        let topAlpha = isHighlighted ? 0.56 : (0.24 + 0.18 * lightFactor)
        let botAlpha = isHighlighted ? 0.22 : (0.09 + 0.07 * lightFactor)
        if let grad = CGGradient(
            colorsSpace: colorSpace,
            colors: [CGColor(gray: 1.0, alpha: topAlpha), CGColor(gray: 1.0, alpha: botAlpha)] as CFArray,
            locations: [0.0, 1.0]
        ) {
            ctx.drawLinearGradient(
                grad,
                start: CGPoint(x: center.x, y: center.y + outerR),
                end: CGPoint(x: center.x, y: center.y - outerR),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(slice)
        ctx.setStrokeColor(CGColor(gray: 1.0, alpha: isHighlighted ? 0.85 : (0.36 + 0.22 * lightFactor)))
        ctx.setLineWidth(3.0)
        ctx.strokePath()
        ctx.restoreGState()
    }

    try savePNG(ctx.makeImage()!, to: assetsDir.appendingPathComponent("wheel.png"))
}

// Layer 2: Luminous center orb sphere (middle floating glass layer)
do {
    let ctx = makeContext()
    let orbRect = CGRect(x: center.x - orbR, y: center.y - orbR, width: orbR * 2, height: orbR * 2)

    ctx.saveGState()
    ctx.addEllipse(in: orbRect)
    ctx.clip()
    if let orbGrad = CGGradient(
        colorsSpace: colorSpace,
        colors: [
            CGColor(gray: 0.98, alpha: 0.96),
            CGColor(gray: 0.84, alpha: 0.92),
            CGColor(gray: 0.62, alpha: 0.88)
        ] as CFArray,
        locations: [0.0, 0.48, 1.0]
    ) {
        ctx.drawRadialGradient(
            orbGrad,
            startCenter: CGPoint(x: center.x - orbR * 0.20, y: center.y + orbR * 0.28),
            startRadius: 0,
            endCenter: center,
            endRadius: orbR * 1.15,
            options: [.drawsAfterEndLocation]
        )
    }
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addEllipse(in: orbRect)
    ctx.setStrokeColor(CGColor(gray: 1.0, alpha: 0.85))
    ctx.setLineWidth(3.2)
    ctx.strokePath()
    ctx.restoreGState()

    try savePNG(ctx.makeImage()!, to: assetsDir.appendingPathComponent("orb.png"))
}

// Layer 3: Inner aperture ring (crisp foreground layer for subtle parallax depth)
do {
    let ctx = makeContext()
    let coreRingOuterR = orbR * 0.56
    let coreRingThickness: CGFloat = 18.0
    let coreRingInnerR = coreRingOuterR - coreRingThickness
    ctx.addEllipse(in: CGRect(x: center.x - coreRingOuterR, y: center.y - coreRingOuterR, width: coreRingOuterR * 2, height: coreRingOuterR * 2))
    ctx.addEllipse(in: CGRect(x: center.x - coreRingInnerR, y: center.y - coreRingInnerR, width: coreRingInnerR * 2, height: coreRingInnerR * 2))
    ctx.setFillColor(CGColor(gray: 0.08, alpha: 0.90))
    ctx.fillPath(using: .evenOdd)

    try savePNG(ctx.makeImage()!, to: assetsDir.appendingPathComponent("ring.png"))
}

let iconJSON = """
{
  "fill" : {
    "automatic-gradient" : "srgb:0.14000,0.14000,0.15500,1.00000"
  },
  "fill-specializations" : [
    {
      "value" : {
        "automatic-gradient" : "srgb:0.93000,0.93000,0.94500,1.00000"
      }
    },
    {
      "appearance" : "dark",
      "value" : {
        "automatic-gradient" : "srgb:0.08500,0.08500,0.09500,1.00000"
      }
    }
  ],
  "groups" : [
    {
      "layers" : [
        {
          "glass" : true,
          "image-name" : "ring.png",
          "name" : "ring"
        },
        {
          "glass" : true,
          "image-name" : "orb.png",
          "name" : "orb"
        },
        {
          "glass" : true,
          "image-name" : "wheel.png",
          "name" : "wheel"
        }
      ],
      "shadow" : {
        "kind" : "neutral",
        "opacity" : 0.45
      },
      "translucency" : {
        "enabled" : true,
        "value" : 0.55
      }
    }
  ],
  "supported-platforms" : {
    "circles" : [
      "watchOS"
    ],
    "squares" : "shared"
  }
}
"""

try iconJSON.write(to: iconRoot.appendingPathComponent("icon.json"), atomically: true, encoding: .utf8)
print("Generated native layered Icon Composer bundle at \(iconRoot.path)")
