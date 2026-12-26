import Foundation
import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

// Renders the pure Liquid Glass v1.1.0 onboarding setup card showcase image.
let outURL = URL(fileURLWithPath: "/Users/kaushal/Downloads/Orbs/docs/assets/orbs-onboarding-glass.png")

let W = 1400, H = 820
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.setAllowsAntialiasing(true)
ctx.setShouldAntialias(true)
ctx.interpolationQuality = .high

func drawText(_ text: String, center: CGPoint, font: NSFont, color: NSColor, tracking: CGFloat = 0) {
    let attr = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color, .kern: tracking])
    let sz = attr.size()
    let ns = NSGraphicsContext(cgContext: ctx, flipped: false)
    NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = ns
    attr.draw(in: CGRect(x: center.x - sz.width / 2, y: center.y - sz.height / 2, width: sz.width, height: sz.height))
    NSGraphicsContext.restoreGraphicsState()
}

func drawLeft(_ text: String, origin: CGPoint, font: NSFont, color: NSColor, tracking: CGFloat = 0) {
    let attr = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color, .kern: tracking])
    let ns = NSGraphicsContext(cgContext: ctx, flipped: false)
    NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = ns
    attr.draw(at: origin)
    NSGraphicsContext.restoreGraphicsState()
}

// Luminous air-light Liquid Glass architectural backdrop
let bg = CGGradient(
    colorsSpace: cs,
    colors: [
        CGColor(colorSpace: cs, components: [0.95, 0.96, 0.98, 1])!,
        CGColor(colorSpace: cs, components: [0.89, 0.91, 0.94, 1])!,
        CGColor(colorSpace: cs, components: [0.96, 0.96, 0.97, 1])!
    ] as CFArray,
    locations: [0, 0.55, 1]
)!
ctx.drawLinearGradient(bg, start: CGPoint(x: 0, y: CGFloat(H)), end: CGPoint(x: CGFloat(W), y: 0), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])

// Soft refractive depth orbs behind glass
for (pt, rad, col) in [
    (CGPoint(x: 340, y: 560), 340.0, CGColor(colorSpace: cs, components: [0.76, 0.80, 0.88, 0.45])!),
    (CGPoint(x: 1080, y: 260), 380.0, CGColor(colorSpace: cs, components: [0.78, 0.81, 0.87, 0.42])!),
    (CGPoint(x: 720, y: 420), 260.0, CGColor(colorSpace: cs, components: [1, 1, 1, 0.65])!)
] {
    let g = CGGradient(colorsSpace: cs, colors: [col, CGColor(colorSpace: cs, components: [1, 1, 1, 0])!] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(g, startCenter: pt, startRadius: 0, endCenter: pt, endRadius: rad, options: [])
}

// Subtle floating dot grid
ctx.setFillColor(CGColor(gray: 0, alpha: 0.045))
for y in stride(from: 24, to: H, by: 36) {
    for x in stride(from: 24, to: W, by: 36) {
        ctx.fillEllipse(in: CGRect(x: CGFloat(x) - 0.8, y: CGFloat(y) - 0.8, width: 1.6, height: 1.6))
    }
}

// Left editorial note
drawLeft("First-Run Setup", origin: CGPoint(x: 112, y: 500), font: .systemFont(ofSize: 54, weight: .semibold), color: NSColor(white: 0.08, alpha: 1), tracking: -1.6)
drawLeft("Allot a default save location once.", origin: CGPoint(x: 114, y: 454), font: .systemFont(ofSize: 22, weight: .regular), color: NSColor(white: 0.34, alpha: 1))
drawLeft("Summon the floating Liquid Glass Orbit", origin: CGPoint(x: 114, y: 406), font: .systemFont(ofSize: 17, weight: .regular), color: NSColor(white: 0.42, alpha: 1))
drawLeft("over any macOS app with ⌃⌘O.", origin: CGPoint(x: 114, y: 380), font: .systemFont(ofSize: 17, weight: .regular), color: NSColor(white: 0.42, alpha: 1))

// Shortcut glass badge
let kb = CGRect(x: 114, y: 310, width: 120, height: 42)
let kbPath = CGPath(roundedRect: kb, cornerWidth: 21, cornerHeight: 21, transform: nil)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 18, color: CGColor(gray: 0, alpha: 0.10))
ctx.addPath(kbPath); ctx.setFillColor(CGColor(gray: 1, alpha: 0.72)); ctx.fillPath()
ctx.restoreGState()
ctx.addPath(kbPath); ctx.setStrokeColor(CGColor(gray: 0, alpha: 0.10)); ctx.setLineWidth(1); ctx.strokePath()
drawText("⌃  ⌘  O", center: CGPoint(x: kb.midX, y: kb.midY), font: .monospacedSystemFont(ofSize: 15, weight: .semibold), color: NSColor(white: 0.10, alpha: 1))

// Right floating Liquid Glass onboarding card
let card = CGRect(x: 820, y: 126, width: 410, height: 568)
let cardPath = CGPath(roundedRect: card, cornerWidth: 38, cornerHeight: 38, transform: nil)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -26), blur: 64, color: CGColor(gray: 0.05, alpha: 0.16))
ctx.addPath(cardPath); ctx.setFillColor(CGColor(gray: 1, alpha: 0.64)); ctx.fillPath()
ctx.restoreGState()

ctx.saveGState()
ctx.addPath(cardPath); ctx.clip()
let sheen = CGGradient(colorsSpace: cs, colors: [CGColor(gray: 1, alpha: 0.90), CGColor(gray: 1, alpha: 0.35), CGColor(gray: 0.93, alpha: 0.45)] as CFArray, locations: [0, 0.5, 1])!
ctx.drawLinearGradient(sheen, start: CGPoint(x: card.midX, y: card.maxY), end: CGPoint(x: card.midX, y: card.minY), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
ctx.restoreGState()

ctx.addPath(cardPath); ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.92)); ctx.setLineWidth(1.5); ctx.strokePath()
ctx.addPath(CGPath(roundedRect: card.insetBy(dx: 0.8, dy: 0.8), cornerWidth: 37, cornerHeight: 37, transform: nil))
ctx.setStrokeColor(CGColor(gray: 0, alpha: 0.08)); ctx.setLineWidth(0.9); ctx.strokePath()

// Aperture glass orb header
let orbC = CGPoint(x: card.midX, y: card.maxY - 78)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 20, color: CGColor(gray: 0, alpha: 0.10))
ctx.addEllipse(in: CGRect(x: orbC.x - 36, y: orbC.y - 36, width: 72, height: 72))
ctx.setFillColor(CGColor(gray: 1, alpha: 0.88)); ctx.fillPath()
ctx.restoreGState()
ctx.addEllipse(in: CGRect(x: orbC.x - 36, y: orbC.y - 36, width: 72, height: 72))
ctx.setStrokeColor(CGColor(gray: 0, alpha: 0.10)); ctx.setLineWidth(0.9); ctx.strokePath()
ctx.addEllipse(in: CGRect(x: orbC.x - 16, y: orbC.y - 16, width: 32, height: 32))
ctx.setStrokeColor(CGColor(gray: 0.12, alpha: 0.85)); ctx.setLineWidth(1.8); ctx.strokePath()

drawText("Welcome to Orbs", center: CGPoint(x: card.midX, y: card.maxY - 144), font: .systemFont(ofSize: 22, weight: .semibold), color: NSColor(white: 0.09, alpha: 1), tracking: -0.3)
drawText("Choose where converted files are saved.", center: CGPoint(x: card.midX, y: card.maxY - 170), font: .systemFont(ofSize: 13.5, weight: .regular), color: NSColor(white: 0.40, alpha: 1))

let rows: [(String, String, Bool)] = [
    ("Downloads / Orbs", "Dedicated clean default folder", true),
    ("Same as Source", "Beside each dropped file", false),
    ("Choose Folder…", "Pick any location on your Mac", false)
]
for (i, r) in rows.enumerated() {
    let ry = card.maxY - 266 - CGFloat(i) * 76
    let rr = CGRect(x: card.minX + 28, y: ry, width: card.width - 56, height: 64)
    let rp = CGPath(roundedRect: rr, cornerWidth: 18, cornerHeight: 18, transform: nil)
    ctx.addPath(rp)
    ctx.setFillColor(CGColor(gray: 1, alpha: r.2 ? 0.92 : 0.46))
    ctx.fillPath()
    ctx.addPath(rp)
    ctx.setStrokeColor(CGColor(gray: 0, alpha: r.2 ? 0.18 : 0.07))
    ctx.setLineWidth(r.2 ? 1.2 : 0.9)
    ctx.strokePath()

    drawLeft(r.0, origin: CGPoint(x: rr.minX + 20, y: rr.midY + 2), font: .systemFont(ofSize: 15, weight: r.2 ? .semibold : .medium), color: NSColor(white: 0.10, alpha: 1))
    drawLeft(r.1, origin: CGPoint(x: rr.minX + 20, y: rr.midY - 16), font: .systemFont(ofSize: 11.5, weight: .regular), color: NSColor(white: 0.44, alpha: 1))

    let cc = CGPoint(x: rr.maxX - 24, y: rr.midY)
    ctx.addEllipse(in: CGRect(x: cc.x - 9, y: cc.y - 9, width: 18, height: 18))
    if r.2 {
        ctx.setFillColor(CGColor(gray: 0.10, alpha: 1)); ctx.fillPath()
        ctx.move(to: CGPoint(x: cc.x - 4, y: cc.y))
        ctx.addLine(to: CGPoint(x: cc.x - 1, y: cc.y - 3))
        ctx.addLine(to: CGPoint(x: cc.x + 4.5, y: cc.y + 3))
        ctx.setStrokeColor(CGColor(gray: 1, alpha: 1)); ctx.setLineWidth(1.6); ctx.setLineCap(.round); ctx.setLineJoin(.round); ctx.strokePath()
    } else {
        ctx.setStrokeColor(CGColor(gray: 0, alpha: 0.22)); ctx.setLineWidth(1.2); ctx.strokePath()
    }
}

drawText("Summon over any app with  ⌃⌘O", center: CGPoint(x: card.midX, y: card.minY + 98), font: .systemFont(ofSize: 12.5, weight: .medium), color: NSColor(white: 0.36, alpha: 1))

let btnRect = CGRect(x: card.minX + 28, y: card.minY + 30, width: card.width - 56, height: 48)
let bp = CGPath(roundedRect: btnRect, cornerWidth: 24, cornerHeight: 24, transform: nil)
ctx.addPath(bp); ctx.setFillColor(CGColor(gray: 0.10, alpha: 0.94)); ctx.fillPath()
drawText("Start with Orbs", center: CGPoint(x: btnRect.midX, y: btnRect.midY), font: .systemFont(ofSize: 15, weight: .semibold), color: .white)

guard let dest = CGImageDestinationCreateWithURL(outURL as CFURL, UTType.png.identifier as CFString, 1, nil) else { fatalError() }
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
guard CGImageDestinationFinalize(dest) else { fatalError() }
print("Rendered orbs-onboarding-glass.png")
