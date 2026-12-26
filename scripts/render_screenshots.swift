import Foundation
import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import SwiftUI

// Renders ultra-crisp, studio-lit monochrome macOS showcase images of the Orbs radial-wheel UI
// directly into docs/assets/ for the README and GitHub Pages site.

let outDir = URL(fileURLWithPath: "/Users/kaushal/Downloads/Orbs/docs/assets")

// MARK: - Helpers

func savePNG(_ image: CGImage, to name: String) throws {
    let url = outDir.appendingPathComponent(name)
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        throw NSError(domain: "Render", code: 1)
    }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else {
        throw NSError(domain: "Render", code: 2)
    }
    print("Saved \(name) (\(image.width)x\(image.height))")
}

func makeContext(width: Int, height: Int) -> CGContext {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: cs,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high
    return ctx
}

func drawText(
    _ text: String,
    in ctx: CGContext,
    center: CGPoint,
    font: NSFont,
    color: NSColor,
    tracking: CGFloat = 0
) {
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: color,
        .kern: tracking
    ]
    let attrStr = NSAttributedString(string: text, attributes: attrs)
    let size = attrStr.size()
    let rect = CGRect(
        x: center.x - size.width / 2.0,
        y: center.y - size.height / 2.0,
        width: size.width,
        height: size.height
    )
    let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = nsCtx
    attrStr.draw(in: rect)
    NSGraphicsContext.restoreGraphicsState()
}

func drawLeftText(
    _ text: String,
    in ctx: CGContext,
    origin: CGPoint,
    font: NSFont,
    color: NSColor,
    tracking: CGFloat = 0
) {
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: color,
        .kern: tracking
    ]
    let attrStr = NSAttributedString(string: text, attributes: attrs)
    let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = nsCtx
    attrStr.draw(at: origin)
    NSGraphicsContext.restoreGraphicsState()
}

func drawAmbientBackdrop(ctx: CGContext, width: CGFloat, height: CGFloat, dark: Bool) {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let colors: [CGColor] = dark
        ? [
            CGColor(colorSpace: cs, components: [0.095, 0.098, 0.108, 1])!,
            CGColor(colorSpace: cs, components: [0.055, 0.058, 0.064, 1])!,
            CGColor(colorSpace: cs, components: [0.032, 0.033, 0.038, 1])!
          ]
        : [
            CGColor(colorSpace: cs, components: [0.955, 0.958, 0.966, 1])!,
            CGColor(colorSpace: cs, components: [0.908, 0.912, 0.924, 1])!,
            CGColor(colorSpace: cs, components: [0.865, 0.870, 0.885, 1])!
          ]
    let grad = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: [0, 0.52, 1])!
    ctx.drawLinearGradient(
        grad,
        start: CGPoint(x: width * 0.15, y: height),
        end: CGPoint(x: width * 0.85, y: 0),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )

    // Soft monochrome studio orbs behind glass to reveal optical refraction feel
    let blobs: [(CGPoint, CGFloat, CGFloat)] = dark
        ? [
            (CGPoint(x: width * 0.28, y: height * 0.68), width * 0.34, 0.095),
            (CGPoint(x: width * 0.72, y: height * 0.34), width * 0.30, 0.075),
            (CGPoint(x: width * 0.50, y: height * 0.52), width * 0.26, 0.060)
          ]
        : [
            (CGPoint(x: width * 0.26, y: height * 0.68), width * 0.36, 0.55),
            (CGPoint(x: width * 0.74, y: height * 0.32), width * 0.32, 0.42),
            (CGPoint(x: width * 0.50, y: height * 0.50), width * 0.28, 0.25)
          ]

    for (pt, rad, alpha) in blobs {
        let g = CGGradient(
            colorsSpace: cs,
            colors: [
                CGColor(colorSpace: cs, components: dark ? [1, 1, 1, alpha] : [0.78, 0.80, 0.84, alpha])!,
                CGColor(colorSpace: cs, components: dark ? [1, 1, 1, 0] : [0.92, 0.92, 0.94, 0])!
            ] as CFArray,
            locations: [0, 1]
        )!
        ctx.drawRadialGradient(g, startCenter: pt, startRadius: 0, endCenter: pt, endRadius: rad, options: [])
    }

    // Subtle hairline dot grid texture
    ctx.saveGState()
    let step: CGFloat = 38
    ctx.setFillColor(CGColor(gray: dark ? 1.0 : 0.0, alpha: dark ? 0.04 : 0.045))
    var y: CGFloat = step / 2
    while y < height {
        var x: CGFloat = step / 2
        while x < width {
            ctx.fillEllipse(in: CGRect(x: x - 0.8, y: y - 0.8, width: 1.6, height: 1.6))
            x += step
        }
        y += step
    }
    ctx.restoreGState()
}

func makeSampleLandscapePhoto(size: CGSize) -> CGImage {
    let w = Int(size.width)
    let h = Int(size.height)
    let ctx = makeContext(width: w, height: h)
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!

    // Moody alpine monochrome dusk sky
    let sky = CGGradient(
        colorsSpace: cs,
        colors: [
            CGColor(colorSpace: cs, components: [0.22, 0.24, 0.28, 1])!,
            CGColor(colorSpace: cs, components: [0.56, 0.58, 0.62, 1])!,
            CGColor(colorSpace: cs, components: [0.88, 0.87, 0.86, 1])!
        ] as CFArray,
        locations: [0, 0.55, 1]
    )!
    ctx.drawLinearGradient(sky, start: CGPoint(x: 0, y: size.height), end: CGPoint(x: 0, y: size.height * 0.25), options: [])

    // Subtle low moon/sun disc
    ctx.setFillColor(CGColor(gray: 0.98, alpha: 0.92))
    ctx.fillEllipse(in: CGRect(x: size.width * 0.62, y: size.height * 0.60, width: size.width * 0.20, height: size.width * 0.20))

    // Distant ridge
    let r1 = CGMutablePath()
    r1.move(to: CGPoint(x: 0, y: 0))
    r1.addLine(to: CGPoint(x: 0, y: size.height * 0.44))
    r1.addLine(to: CGPoint(x: size.width * 0.28, y: size.height * 0.62))
    r1.addLine(to: CGPoint(x: size.width * 0.55, y: size.height * 0.46))
    r1.addLine(to: CGPoint(x: size.width * 0.84, y: size.height * 0.58))
    r1.addLine(to: CGPoint(x: size.width, y: size.height * 0.40))
    r1.addLine(to: CGPoint(x: size.width, y: 0))
    r1.closeSubpath()
    ctx.addPath(r1)
    ctx.setFillColor(CGColor(colorSpace: cs, components: [0.27, 0.28, 0.31, 1])!)
    ctx.fillPath()

    // Foreground ridge
    let r2 = CGMutablePath()
    r2.move(to: CGPoint(x: 0, y: 0))
    r2.addLine(to: CGPoint(x: 0, y: size.height * 0.30))
    r2.addLine(to: CGPoint(x: size.width * 0.36, y: size.height * 0.44))
    r2.addLine(to: CGPoint(x: size.width * 0.68, y: size.height * 0.28))
    r2.addLine(to: CGPoint(x: size.width, y: size.height * 0.38))
    r2.addLine(to: CGPoint(x: size.width, y: 0))
    r2.closeSubpath()
    ctx.addPath(r2)
    ctx.setFillColor(CGColor(colorSpace: cs, components: [0.11, 0.12, 0.14, 1])!)
    ctx.fillPath()

    return ctx.makeImage()!
}

// MARK: - Component Drawing

enum DemoMode {
    case idle
    case hovering
    case ready(hoveredIndex: Int?, batchCount: Int, showOptionsPill: Bool)
    case converting(fraction: Double, label: String, target: String)
    case completed(target: String)
}

func drawGlassCircle(
    ctx: CGContext,
    center: CGPoint,
    radius: CGFloat,
    dark: Bool,
    emphasis: CGFloat = 0
) {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -radius * 0.14),
        blur: radius * 0.42,
        color: CGColor(gray: 0, alpha: dark ? 0.50 : 0.16)
    )
    ctx.addEllipse(in: rect)
    ctx.setFillColor(CGColor(gray: dark ? 0.13 : 0.98, alpha: dark ? 0.72 + emphasis * 0.14 : 0.76 + emphasis * 0.14))
    ctx.fillPath()
    ctx.restoreGState()

    // Specular interior gradient
    ctx.saveGState()
    ctx.addEllipse(in: rect)
    ctx.clip()
    let grad = CGGradient(
        colorsSpace: cs,
        colors: (dark
            ? [
                CGColor(gray: 1, alpha: 0.16 + emphasis * 0.08),
                CGColor(gray: 1, alpha: 0.04),
                CGColor(gray: 0, alpha: 0.14)
              ]
            : [
                CGColor(gray: 1, alpha: 0.92),
                CGColor(gray: 0.96, alpha: 0.62),
                CGColor(gray: 0.88, alpha: 0.52)
              ]) as CFArray,
        locations: [0, 0.48, 1]
    )!
    ctx.drawLinearGradient(
        grad,
        start: CGPoint(x: center.x, y: rect.maxY),
        end: CGPoint(x: center.x, y: rect.minY),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )
    ctx.restoreGState()

    // Crisp hairline border
    ctx.saveGState()
    ctx.addEllipse(in: rect.insetBy(dx: 0.5, dy: 0.5))
    ctx.setStrokeColor(CGColor(gray: dark ? 1.0 : 0.0, alpha: dark ? (0.24 + emphasis * 0.25) : (0.10 + emphasis * 0.12)))
    ctx.setLineWidth(1.0)
    ctx.strokePath()
    ctx.restoreGState()
}

func drawGlassPill(
    ctx: CGContext,
    rect: CGRect,
    dark: Bool,
    emphasis: CGFloat = 0
) {
    let path = CGPath(roundedRect: rect, cornerWidth: rect.height / 2, cornerHeight: rect.height / 2, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -4), blur: 14, color: CGColor(gray: 0, alpha: dark ? 0.42 : 0.10))
    ctx.addPath(path)
    ctx.setFillColor(CGColor(gray: dark ? 0.16 : 0.98, alpha: dark ? 0.72 + emphasis * 0.14 : 0.78 + emphasis * 0.14))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(path)
    ctx.setStrokeColor(CGColor(gray: dark ? 1 : 0, alpha: dark ? (0.22 + emphasis * 0.2) : (0.10 + emphasis * 0.12)))
    ctx.setLineWidth(0.9)
    ctx.strokePath()
    ctx.restoreGState()
}

func drawOrbScene(ctx: CGContext, center: CGPoint, scale: CGFloat, dark: Bool, mode: DemoMode) {
    let orbR: CGFloat = 66 * scale
    let primaryColor = dark ? NSColor(white: 0.95, alpha: 1) : NSColor(white: 0.10, alpha: 1)
    let secondaryColor = dark ? NSColor(white: 0.62, alpha: 1) : NSColor(white: 0.42, alpha: 1)

    // Radial wheel when in ready state
    if case .ready(let hoveredIndex, _, let showOptionsPill) = mode {
        let formats: [(String, String, Bool)] = [
            ("JPG", "Compact photo", true),
            ("WEBP", "N/A", false),
            ("HEIC", "Apple HEIF", true),
            ("TIFF", "Archival", true),
            ("BMP", "Bitmap", true),
            ("GIF", "Indexed", true),
            ("PDF", "Document", true)
        ]
        let innerR = 82 * scale
        let outerR = 158 * scale
        let gapDeg: CGFloat = 3.2
        let span = 360.0 / CGFloat(formats.count)

        for (i, item) in formats.enumerated() {
            let isHovered = (hoveredIndex == i) && item.2
            let available = item.2
            // CoreGraphics coordinates have Y pointing up, so start at +90° (top) and go clockwise (decreasing angle).
            let startDeg = 90.0 - CGFloat(i) * span - gapDeg / 2.0
            let endDeg = 90.0 - CGFloat(i + 1) * span + gapDeg / 2.0
            let midRad = ((startDeg + endDeg) / 2.0) * .pi / 180.0
            let startRad = startDeg * .pi / 180.0
            let endRad = endDeg * .pi / 180.0

            let lift: CGFloat = isHovered ? 7.5 * scale : 0
            let offset = CGPoint(x: cos(midRad) * lift, y: sin(midRad) * lift)
            let c = CGPoint(x: center.x + offset.x, y: center.y + offset.y)

            let slice = CGMutablePath()
            slice.addArc(center: c, radius: outerR, startAngle: startRad, endAngle: endRad, clockwise: true)
            slice.addArc(center: c, radius: innerR, startAngle: endRad, endAngle: startRad, clockwise: false)
            slice.closeSubpath()

            ctx.saveGState()
            ctx.setShadow(
                offset: CGSize(width: 0, height: isHovered ? -8 * scale : -4 * scale),
                blur: isHovered ? 24 * scale : 14 * scale,
                color: CGColor(gray: 0, alpha: isHovered ? (dark ? 0.55 : 0.18) : (dark ? 0.30 : 0.08))
            )
            ctx.addPath(slice)
            let fillAlpha: CGFloat = available
                ? (isHovered ? (dark ? 0.22 : 0.96) : (dark ? 0.09 : 0.72))
                : (dark ? 0.045 : 0.38)
            ctx.setFillColor(CGColor(gray: dark ? 1.0 : 1.0, alpha: fillAlpha))
            ctx.fillPath()
            ctx.restoreGState()

            ctx.saveGState()
            ctx.addPath(slice)
            let strokeAlpha: CGFloat = available
                ? (isHovered ? (dark ? 0.55 : 0.22) : (dark ? 0.22 : 0.09))
                : (dark ? 0.10 : 0.05)
            ctx.setStrokeColor(CGColor(gray: dark ? 1.0 : 0.0, alpha: strokeAlpha))
            ctx.setLineWidth(isHovered ? 1.15 : 0.85)
            ctx.strokePath()
            ctx.restoreGState()

            let labelR = (innerR + outerR) / 2.0
            let labelPt = CGPoint(x: c.x + cos(midRad) * labelR, y: c.y + sin(midRad) * labelR + (isHovered ? 4 * scale : (available ? 0 : 4 * scale)))
            let lblFont = NSFont.systemFont(ofSize: 12.8 * scale, weight: isHovered ? .semibold : .medium)
            let lblColor = available
                ? primaryColor.withAlphaComponent(isHovered ? 1.0 : 0.84)
                : secondaryColor.withAlphaComponent(0.55)
            drawText(item.0, in: ctx, center: labelPt, font: lblFont, color: lblColor, tracking: 0.55 * scale)

            if !available {
                drawText(
                    "N/A",
                    in: ctx,
                    center: CGPoint(x: labelPt.x, y: labelPt.y - 12 * scale),
                    font: NSFont.systemFont(ofSize: 7.5 * scale, weight: .semibold),
                    color: secondaryColor.withAlphaComponent(0.55),
                    tracking: 0.5 * scale
                )
            } else if isHovered {
                drawText(
                    item.1,
                    in: ctx,
                    center: CGPoint(x: labelPt.x, y: labelPt.y - 12.5 * scale),
                    font: NSFont.systemFont(ofSize: 8.5 * scale, weight: .regular),
                    color: secondaryColor.withAlphaComponent(0.92),
                    tracking: 0.15 * scale
                )
            }
        }

        if showOptionsPill {
            let pw = 104 * scale
            let ph = 24 * scale
            let prect = CGRect(x: center.x - pw / 2, y: center.y - outerR - 38 * scale, width: pw, height: ph)
            drawGlassPill(ctx: ctx, rect: prect, dark: dark, emphasis: 0.15)
            drawText(
                "85% · Original",
                in: ctx,
                center: CGPoint(x: prect.midX, y: prect.midY),
                font: NSFont.monospacedDigitSystemFont(ofSize: 9.8 * scale, weight: .medium),
                color: primaryColor.withAlphaComponent(0.84),
                tracking: 0.2 * scale
            )
        }
    }

    // Hover pulsing halo
    if case .hovering = mode {
        ctx.saveGState()
        let ringR = orbR + 14 * scale
        ctx.addEllipse(in: CGRect(x: center.x - ringR, y: center.y - ringR, width: ringR * 2, height: ringR * 2))
        ctx.setStrokeColor(CGColor(gray: dark ? 1 : 0, alpha: dark ? 0.28 : 0.16))
        ctx.setLineWidth(1.5 * scale)
        ctx.strokePath()
        ctx.restoreGState()
    }

    // Center Orb
    let effectiveOrbR: CGFloat = {
        if case .hovering = mode { return orbR * 1.06 }
        return orbR
    }()
    let emphasis: CGFloat = {
        if case .hovering = mode { return 0.45 }
        return 0.08
    }()
    drawGlassCircle(ctx: ctx, center: center, radius: effectiveOrbR, dark: dark, emphasis: emphasis)

    // Orb inner content
    switch mode {
    case .idle:
        // Monochrome aperture ring
        let rr = 22 * scale
        ctx.saveGState()
        ctx.addEllipse(in: CGRect(x: center.x - rr, y: center.y - rr + 8 * scale, width: rr * 2, height: rr * 2))
        ctx.setStrokeColor(CGColor(gray: dark ? 1 : 0, alpha: dark ? 0.28 : 0.18))
        ctx.setLineWidth(1.1 * scale)
        ctx.strokePath()

        let innerRR = 10.5 * scale
        ctx.addEllipse(in: CGRect(x: center.x - innerRR, y: center.y - innerRR + 8 * scale, width: innerRR * 2, height: innerRR * 2))
        ctx.setStrokeColor(CGColor(gray: dark ? 1 : 0, alpha: dark ? 0.85 : 0.78))
        ctx.setLineWidth(1.8 * scale)
        ctx.strokePath()

        // Tiny aperture tick lines
        for i in 0..<6 {
            let a = CGFloat(i) * (.pi / 3.0) + 0.35
            let p1 = CGPoint(x: center.x + cos(a) * innerRR, y: center.y + 8 * scale + sin(a) * innerRR)
            let p2 = CGPoint(x: center.x + cos(a + 0.42) * rr, y: center.y + 8 * scale + sin(a + 0.42) * rr)
            ctx.move(to: p1)
            ctx.addLine(to: p2)
        }
        ctx.setStrokeColor(CGColor(gray: dark ? 1 : 0, alpha: dark ? 0.32 : 0.20))
        ctx.setLineWidth(0.9 * scale)
        ctx.strokePath()
        ctx.restoreGState()

        drawText(
            "Orbs",
            in: ctx,
            center: CGPoint(x: center.x, y: center.y - 29 * scale),
            font: NSFont.systemFont(ofSize: 11 * scale, weight: .medium),
            color: secondaryColor,
            tracking: 0.7 * scale
        )

    case .hovering:
        let rr = 14 * scale
        ctx.saveGState()
        ctx.addEllipse(in: CGRect(x: center.x - rr, y: center.y - rr + 10 * scale, width: rr * 2, height: rr * 2))
        ctx.setStrokeColor(CGColor(gray: dark ? 1 : 0, alpha: dark ? 0.88 : 0.80))
        ctx.setLineWidth(1.6 * scale)
        ctx.strokePath()
        // Down arrow
        ctx.move(to: CGPoint(x: center.x, y: center.y + 17 * scale))
        ctx.addLine(to: CGPoint(x: center.x, y: center.y + 3 * scale))
        ctx.move(to: CGPoint(x: center.x - 5.5 * scale, y: center.y + 8.5 * scale))
        ctx.addLine(to: CGPoint(x: center.x, y: center.y + 3 * scale))
        ctx.addLine(to: CGPoint(x: center.x + 5.5 * scale, y: center.y + 8.5 * scale))
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.strokePath()
        ctx.restoreGState()

        drawText(
            "Drop",
            in: ctx,
            center: CGPoint(x: center.x, y: center.y - 25 * scale),
            font: NSFont.systemFont(ofSize: 11.5 * scale, weight: .semibold),
            color: primaryColor,
            tracking: 0.5 * scale
        )

    case .ready(let hoveredIndex, let batchCount, _):
        let photo = makeSampleLandscapePhoto(size: CGSize(width: 240, height: 240))
        let thumbSize = 58 * scale
        let thumbCenter = CGPoint(x: center.x, y: center.y + 8 * scale)

        if batchCount > 1 {
            // Back stacked card
            ctx.saveGState()
            ctx.translateBy(x: thumbCenter.x - 5 * scale, y: thumbCenter.y + 1 * scale)
            ctx.rotate(by: 0.14)
            let bRect = CGRect(x: -thumbSize * 0.45, y: -thumbSize * 0.45, width: thumbSize * 0.90, height: thumbSize * 0.90)
            let bPath = CGPath(roundedRect: bRect, cornerWidth: 9 * scale, cornerHeight: 9 * scale, transform: nil)
            ctx.addPath(bPath)
            ctx.setFillColor(CGColor(gray: dark ? 0.30 : 0.78, alpha: 0.65))
            ctx.fillPath()
            ctx.addPath(bPath)
            ctx.setStrokeColor(CGColor(gray: dark ? 1 : 0, alpha: dark ? 0.22 : 0.12))
            ctx.setLineWidth(0.75)
            ctx.strokePath()
            ctx.restoreGState()
        }

        let tRect = CGRect(x: thumbCenter.x - thumbSize / 2, y: thumbCenter.y - thumbSize / 2, width: thumbSize, height: thumbSize)
        let tPath = CGPath(roundedRect: tRect, cornerWidth: 10 * scale, cornerHeight: 10 * scale, transform: nil)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -4 * scale), blur: 10 * scale, color: CGColor(gray: 0, alpha: 0.26))
        ctx.addPath(tPath)
        ctx.setFillColor(CGColor(gray: 0.2, alpha: 1))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(tPath)
        ctx.clip()
        ctx.draw(photo, in: tRect)
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(tPath)
        ctx.setStrokeColor(CGColor(gray: dark ? 1 : 0, alpha: dark ? 0.34 : 0.16))
        ctx.setLineWidth(0.85)
        ctx.strokePath()
        ctx.restoreGState()

        if batchCount > 1 {
            let badgeRect = CGRect(x: tRect.maxX - 9 * scale, y: tRect.maxY - 9 * scale, width: 19 * scale, height: 17 * scale)
            let bPath = CGPath(roundedRect: badgeRect, cornerWidth: 8.5 * scale, cornerHeight: 8.5 * scale, transform: nil)
            ctx.addPath(bPath)
            ctx.setFillColor(CGColor(gray: dark ? 0.95 : 0.08, alpha: 1))
            ctx.fillPath()
            drawText(
                "\(batchCount)",
                in: ctx,
                center: CGPoint(x: badgeRect.midX, y: badgeRect.midY),
                font: NSFont.monospacedDigitSystemFont(ofSize: 9.5 * scale, weight: .semibold),
                color: dark ? NSColor.black : NSColor.white
            )
        }

        let subLabels = ["→ JPG", "Unavailable", "→ HEIC", "→ TIFF", "→ BMP", "→ GIF", "→ PDF"]
        let caption = hoveredIndex.flatMap { $0 < subLabels.count ? subLabels[$0] : nil } ?? "PNG"
        drawText(
            caption,
            in: ctx,
            center: CGPoint(x: center.x, y: center.y - 34 * scale),
            font: NSFont.systemFont(ofSize: 10.2 * scale, weight: hoveredIndex != nil ? .semibold : .medium),
            color: hoveredIndex != nil ? primaryColor : secondaryColor,
            tracking: 0.4 * scale
        )

        // Small dismiss × badge
        let xCenter = CGPoint(x: center.x + orbR * 0.72, y: center.y + orbR * 0.72)
        drawGlassCircle(ctx: ctx, center: xCenter, radius: 10.5 * scale, dark: dark, emphasis: 0.2)
        ctx.saveGState()
        let xr = 3.2 * scale
        ctx.move(to: CGPoint(x: xCenter.x - xr, y: xCenter.y - xr))
        ctx.addLine(to: CGPoint(x: xCenter.x + xr, y: xCenter.y + xr))
        ctx.move(to: CGPoint(x: xCenter.x + xr, y: xCenter.y - xr))
        ctx.addLine(to: CGPoint(x: xCenter.x - xr, y: xCenter.y + xr))
        ctx.setStrokeColor(CGColor(gray: dark ? 1 : 0, alpha: dark ? 0.82 : 0.72))
        ctx.setLineWidth(1.2 * scale)
        ctx.setLineCap(.round)
        ctx.strokePath()
        ctx.restoreGState()

    case .converting(let fraction, let label, let target):
        let arcR = orbR - 2.5 * scale
        ctx.saveGState()
        ctx.addEllipse(in: CGRect(x: center.x - arcR, y: center.y - arcR, width: arcR * 2, height: arcR * 2))
        ctx.setStrokeColor(CGColor(gray: dark ? 1 : 0, alpha: 0.12))
        ctx.setLineWidth(2.8 * scale)
        ctx.strokePath()

        ctx.addArc(
            center: center,
            radius: arcR,
            startAngle: .pi / 2.0,
            endAngle: .pi / 2.0 - CGFloat(fraction) * .pi * 2.0,
            clockwise: true
        )
        ctx.setStrokeColor(CGColor(gray: dark ? 0.96 : 0.10, alpha: 0.94))
        ctx.setLineWidth(2.8 * scale)
        ctx.setLineCap(.round)
        ctx.strokePath()
        ctx.restoreGState()

        drawText(
            label,
            in: ctx,
            center: CGPoint(x: center.x, y: center.y + 7 * scale),
            font: NSFont.monospacedDigitSystemFont(ofSize: 21 * scale, weight: .light),
            color: primaryColor
        )
        drawText(
            target,
            in: ctx,
            center: CGPoint(x: center.x, y: center.y - 16 * scale),
            font: NSFont.systemFont(ofSize: 10 * scale, weight: .medium),
            color: secondaryColor,
            tracking: 0.65 * scale
        )

    case .completed(let target):
        ctx.saveGState()
        ctx.move(to: CGPoint(x: center.x - 14 * scale, y: center.y + 4 * scale))
        ctx.addLine(to: CGPoint(x: center.x - 4 * scale, y: center.y - 6 * scale))
        ctx.addLine(to: CGPoint(x: center.x + 15 * scale, y: center.y + 16 * scale))
        ctx.setStrokeColor(CGColor(gray: dark ? 0.96 : 0.10, alpha: 1))
        ctx.setLineWidth(3.0 * scale)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.strokePath()
        ctx.restoreGState()

        drawText(
            target,
            in: ctx,
            center: CGPoint(x: center.x, y: center.y - 25 * scale),
            font: NSFont.systemFont(ofSize: 10.5 * scale, weight: .medium),
            color: secondaryColor,
            tracking: 0.4 * scale
        )

        // Two subtle action pills beneath completed orb
        let pillY = center.y - orbR - 38 * scale
        let fRect = CGRect(x: center.x - 82 * scale, y: pillY, width: 106 * scale, height: 26 * scale)
        drawGlassPill(ctx: ctx, rect: fRect, dark: dark, emphasis: 0.24)
        drawText(
            "Reveal in Finder",
            in: ctx,
            center: CGPoint(x: fRect.midX, y: fRect.midY),
            font: NSFont.systemFont(ofSize: 9.8 * scale, weight: .medium),
            color: primaryColor
        )

        let dRect = CGRect(x: center.x + 30 * scale, y: pillY, width: 52 * scale, height: 26 * scale)
        drawGlassPill(ctx: ctx, rect: dRect, dark: dark, emphasis: 0.08)
        drawText(
            "Done",
            in: ctx,
            center: CGPoint(x: dRect.midX, y: dRect.midY),
            font: NSFont.systemFont(ofSize: 9.8 * scale, weight: .medium),
            color: secondaryColor
        )
    }
}

// MARK: - 1. Hero Dark & Light

func renderHero(dark: Bool, fileName: String) throws {
    let w = 1600, h = 900
    let ctx = makeContext(width: w, height: h)
    drawAmbientBackdrop(ctx: ctx, width: CGFloat(w), height: CGFloat(h), dark: dark)

    let primary = dark ? NSColor(white: 0.96, alpha: 1) : NSColor(white: 0.08, alpha: 1)
    let secondary = dark ? NSColor(white: 0.62, alpha: 1) : NSColor(white: 0.40, alpha: 1)

    // Left editorial copy
    drawLeftText(
        "Orbs",
        in: ctx,
        origin: CGPoint(x: 112, y: 505),
        font: NSFont.systemFont(ofSize: 82, weight: .semibold),
        color: primary,
        tracking: -2.5
    )
    drawLeftText(
        "Drop. Aim. Convert.",
        in: ctx,
        origin: CGPoint(x: 116, y: 454),
        font: NSFont.systemFont(ofSize: 28, weight: .regular),
        color: secondary,
        tracking: -0.4
    )
    drawLeftText(
        "100% offline macOS file & image converter",
        in: ctx,
        origin: CGPoint(x: 116, y: 404),
        font: NSFont.systemFont(ofSize: 18, weight: .regular),
        color: secondary.withAlphaComponent(0.82)
    )
    drawLeftText(
        "built with native Liquid Glass & Swift 6.",
        in: ctx,
        origin: CGPoint(x: 116, y: 378),
        font: NSFont.systemFont(ofSize: 18, weight: .regular),
        color: secondary.withAlphaComponent(0.82)
    )

    // Minimal spec pills
    var px: CGFloat = 116
    for badge in ["Zero Uploads", "Apple ImageIO", "macOS 26 Ready"] {
        let bw = CGFloat(badge.count) * 7.6 + 28
        let rect = CGRect(x: px, y: 314, width: bw, height: 32)
        drawGlassPill(ctx: ctx, rect: rect, dark: dark, emphasis: 0.08)
        drawText(badge, in: ctx, center: CGPoint(x: rect.midX, y: rect.midY), font: NSFont.systemFont(ofSize: 12, weight: .medium), color: primary.withAlphaComponent(0.82))
        px += bw + 12
    }

    // Expanded radial wheel hero on the right
    drawOrbScene(
        ctx: ctx,
        center: CGPoint(x: 1120, y: 468),
        scale: 1.82,
        dark: dark,
        mode: .ready(hoveredIndex: 2, batchCount: 4, showOptionsPill: true)
    )

    // Subtle footer signature
    drawLeftText(
        dark ? "DARK APPEARANCE" : "LIGHT APPEARANCE",
        in: ctx,
        origin: CGPoint(x: 116, y: 66),
        font: NSFont.systemFont(ofSize: 11, weight: .medium),
        color: secondary.withAlphaComponent(0.65),
        tracking: 1.6
    )

    try savePNG(ctx.makeImage()!, to: fileName)
}

// MARK: - 2. State Machine Strip

func renderStatesStrip(dark: Bool, fileName: String) throws {
    let w = 1800, h = 470
    let ctx = makeContext(width: w, height: h)
    drawAmbientBackdrop(ctx: ctx, width: CGFloat(w), height: CGFloat(h), dark: dark)

    let primary = dark ? NSColor(white: 0.94, alpha: 1) : NSColor(white: 0.10, alpha: 1)
    let secondary = dark ? NSColor(white: 0.60, alpha: 1) : NSColor(white: 0.42, alpha: 1)

    let stages: [(String, String, DemoMode, CGFloat)] = [
        ("IDLE", "Click or drop files", .idle, 1.05),
        ("HOVERING", "Ready to accept", .hovering, 1.05),
        ("READY", "Radial wheel fanned", .ready(hoveredIndex: 0, batchCount: 1, showOptionsPill: false), 0.72),
        ("CONVERTING", "Parallel TaskGroup", .converting(fraction: 0.62, label: "62%", target: "HEIC"), 1.05),
        ("COMPLETED", "Safe output naming", .completed(target: "HEIC"), 0.94)
    ]

    let slotW = CGFloat(w) / CGFloat(stages.count)
    for (i, stage) in stages.enumerated() {
        let cx = slotW * (CGFloat(i) + 0.5)
        drawOrbScene(ctx: ctx, center: CGPoint(x: cx, y: 266), scale: stage.3, dark: dark, mode: stage.2)

        drawText(
            stage.0,
            in: ctx,
            center: CGPoint(x: cx, y: 74),
            font: NSFont.systemFont(ofSize: 12, weight: .semibold),
            color: primary.withAlphaComponent(0.90),
            tracking: 1.5
        )
        drawText(
            stage.1,
            in: ctx,
            center: CGPoint(x: cx, y: 50),
            font: NSFont.systemFont(ofSize: 12, weight: .regular),
            color: secondary.withAlphaComponent(0.82)
        )

        // Subtle connecting arrow chevron between states
        if i < stages.count - 1 {
            let ax = slotW * CGFloat(i + 1)
            ctx.saveGState()
            ctx.move(to: CGPoint(x: ax - 5, y: 274))
            ctx.addLine(to: CGPoint(x: ax + 4, y: 266))
            ctx.addLine(to: CGPoint(x: ax - 5, y: 258))
            ctx.setStrokeColor(CGColor(gray: dark ? 1 : 0, alpha: dark ? 0.22 : 0.16))
            ctx.setLineWidth(1.5)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            ctx.strokePath()
            ctx.restoreGState()
        }
    }

    try savePNG(ctx.makeImage()!, to: fileName)
}

// MARK: - 3. Options Popover Closeup

func renderOptionsShowcase() throws {
    let w = 1280, h = 760
    let ctx = makeContext(width: w, height: h)
    drawAmbientBackdrop(ctx: ctx, width: CGFloat(w), height: CGFloat(h), dark: true)

    drawOrbScene(
        ctx: ctx,
        center: CGPoint(x: 470, y: 405),
        scale: 1.48,
        dark: true,
        mode: .ready(hoveredIndex: 2, batchCount: 4, showOptionsPill: true)
    )

    // Floating monochrome Options Popover card on the right
    let pop = CGRect(x: 785, y: 255, width: 368, height: 280)
    let pPath = CGPath(roundedRect: pop, cornerWidth: 22, cornerHeight: 22, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 48, color: CGColor(gray: 0, alpha: 0.56))
    ctx.addPath(pPath)
    ctx.setFillColor(CGColor(gray: 0.13, alpha: 0.86))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(pPath)
    ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.24))
    ctx.setLineWidth(1)
    ctx.strokePath()
    ctx.restoreGState()

    let white = NSColor(white: 0.95, alpha: 1)
    let muted = NSColor(white: 0.62, alpha: 1)

    // Quality section
    drawLeftText("Quality", in: ctx, origin: CGPoint(x: pop.minX + 28, y: pop.maxY - 52), font: NSFont.systemFont(ofSize: 16, weight: .medium), color: white)
    drawLeftText("85%", in: ctx, origin: CGPoint(x: pop.maxX - 64, y: pop.maxY - 52), font: NSFont.monospacedDigitSystemFont(ofSize: 15, weight: .regular), color: muted)

    // Slider track + active fill + thumb
    let track = CGRect(x: pop.minX + 28, y: pop.maxY - 78, width: pop.width - 56, height: 5)
    ctx.addPath(CGPath(roundedRect: track, cornerWidth: 2.5, cornerHeight: 2.5, transform: nil))
    ctx.setFillColor(CGColor(gray: 1, alpha: 0.16))
    ctx.fillPath()
    let fill = CGRect(x: track.minX, y: track.minY, width: track.width * 0.85, height: 5)
    ctx.addPath(CGPath(roundedRect: fill, cornerWidth: 2.5, cornerHeight: 2.5, transform: nil))
    ctx.setFillColor(CGColor(gray: 0.96, alpha: 1))
    ctx.fillPath()
    let thumb = CGRect(x: fill.maxX - 9, y: track.midY - 9, width: 18, height: 18)
    ctx.addEllipse(in: thumb)
    ctx.setFillColor(CGColor(gray: 1, alpha: 1))
    ctx.fillPath()

    drawLeftText("Applies to JPG, WEBP, and HEIC", in: ctx, origin: CGPoint(x: pop.minX + 28, y: pop.maxY - 108), font: NSFont.systemFont(ofSize: 12.5, weight: .regular), color: muted.withAlphaComponent(0.75))

    // Divider 1
    ctx.setFillColor(CGColor(gray: 1, alpha: 0.12))
    ctx.fill(CGRect(x: pop.minX + 28, y: pop.maxY - 126, width: pop.width - 56, height: 1))

    // Resize segmented control
    drawLeftText("Resize", in: ctx, origin: CGPoint(x: pop.minX + 28, y: pop.maxY - 158), font: NSFont.systemFont(ofSize: 16, weight: .medium), color: white)
    let segBg = CGRect(x: pop.minX + 28, y: pop.maxY - 202, width: pop.width - 56, height: 32)
    ctx.addPath(CGPath(roundedRect: segBg, cornerWidth: 9, cornerHeight: 9, transform: nil))
    ctx.setFillColor(CGColor(gray: 1, alpha: 0.09))
    ctx.fillPath()
    let presets = ["Original", "75%", "50%", "1080p"]
    let segW = segBg.width / 4.0
    for (idx, p) in presets.enumerated() {
        let sx = segBg.minX + CGFloat(idx) * segW
        if idx == 0 {
            let act = CGRect(x: sx + 3, y: segBg.minY + 3, width: segW - 6, height: segBg.height - 6)
            ctx.addPath(CGPath(roundedRect: act, cornerWidth: 7, cornerHeight: 7, transform: nil))
            ctx.setFillColor(CGColor(gray: 1, alpha: 0.24))
            ctx.fillPath()
        }
        drawText(p, in: ctx, center: CGPoint(x: sx + segW / 2, y: segBg.midY), font: NSFont.systemFont(ofSize: 12, weight: idx == 0 ? .semibold : .regular), color: idx == 0 ? white : muted)
    }

    // Divider 2
    ctx.setFillColor(CGColor(gray: 1, alpha: 0.12))
    ctx.fill(CGRect(x: pop.minX + 28, y: pop.maxY - 220, width: pop.width - 56, height: 1))

    // Metadata toggle
    drawLeftText("Metadata", in: ctx, origin: CGPoint(x: pop.minX + 28, y: pop.minY + 34), font: NSFont.systemFont(ofSize: 16, weight: .medium), color: white)
    drawLeftText("Keep EXIF", in: ctx, origin: CGPoint(x: pop.minX + 28, y: pop.minY + 14), font: NSFont.systemFont(ofSize: 12.5, weight: .regular), color: muted)

    let swRect = CGRect(x: pop.maxX - 72, y: pop.minY + 24, width: 44, height: 24)
    ctx.addPath(CGPath(roundedRect: swRect, cornerWidth: 12, cornerHeight: 12, transform: nil))
    ctx.setFillColor(CGColor(gray: 0.94, alpha: 1))
    ctx.fillPath()
    ctx.addEllipse(in: CGRect(x: swRect.maxX - 21, y: swRect.minY + 3, width: 18, height: 18))
    ctx.setFillColor(CGColor(gray: 0.08, alpha: 1))
    ctx.fillPath()

    try savePNG(ctx.makeImage()!, to: "orbs-options-popover.png")
}

try renderHero(dark: true, fileName: "orbs-hero-dark.png")
try renderHero(dark: false, fileName: "orbs-hero-light.png")
try renderStatesStrip(dark: true, fileName: "orbs-states-dark.png")
try renderStatesStrip(dark: false, fileName: "orbs-states-light.png")
try renderOptionsShowcase()
