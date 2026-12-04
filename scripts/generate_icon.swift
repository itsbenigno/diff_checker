import AppKit
import CoreGraphics
import Foundation
import ImageIO

func renderIconCGImage(pixelSize: Int) throws -> CGImage {
    let size = CGFloat(pixelSize)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: pixelSize,
        height: pixelSize,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        throw NSError(domain: "IconGen", code: 1)
    }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)

    // Pixel-snapped squircle inset for crisp small sizes
    let inset: CGFloat
    if pixelSize <= 16 {
        inset = 1.0
    } else if pixelSize <= 32 {
        inset = 2.0
    } else if pixelSize <= 64 {
        inset = 4.0
    } else {
        inset = round(size * 0.08)
    }

    let squircleRect = CGRect(
        x: inset,
        y: inset,
        width: size - inset * 2,
        height: size - inset * 2
    )
    let cornerRadius = round(squircleRect.width * 0.225 * 2) / 2

    let squirclePath = CGPath(
        roundedRect: squircleRect,
        cornerWidth: cornerRadius,
        cornerHeight: cornerRadius,
        transform: nil
    )

    // Outer drop shadow (skip at 16px to keep edges razor-sharp in list view)
    if pixelSize >= 32 {
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -max(1.0, round(size * 0.018))),
            blur: max(1.5, size * 0.035),
            color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.30)
        )
        ctx.setFillColor(CGColor(red: 0.10, green: 0.11, blue: 0.16, alpha: 1.0))
        ctx.addPath(squirclePath)
        ctx.fillPath()
        ctx.restoreGState()
    }

    // Clipped squircle gradient fill
    ctx.saveGState()
    ctx.addPath(squirclePath)
    ctx.clip()

    let bgColors = [
        CGColor(red: 0.15, green: 0.17, blue: 0.23, alpha: 1.0),
        CGColor(red: 0.08, green: 0.09, blue: 0.13, alpha: 1.0)
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            gradient,
            start: CGPoint(x: squircleRect.midX, y: squircleRect.maxY),
            end: CGPoint(x: squircleRect.midX, y: squircleRect.minY),
            options: []
        )
    }
    ctx.restoreGState()

    // Subtle inner rim
    if pixelSize >= 32 {
        ctx.saveGState()
        let strokeInset = max(0.5, size * 0.006)
        let rimRect = squircleRect.insetBy(dx: strokeInset, dy: strokeInset)
        let rimPath = CGPath(
            roundedRect: rimRect,
            cornerWidth: max(1, cornerRadius - strokeInset),
            cornerHeight: max(1, cornerRadius - strokeInset),
            transform: nil
        )
        ctx.addPath(rimPath)
        ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.15))
        ctx.setLineWidth(max(1.0, size * 0.012))
        ctx.strokePath()
        ctx.restoreGState()
    }

    if pixelSize <= 32 {
        // SMALL LOD (16x16 & 32x32 — Finder List View):
        // Pixel-aligned cards and bold diff bars with zero subpixel clutter.
        let scale = CGFloat(pixelSize) / 16.0 // 1.0 for 16px, 2.0 for 32px
        let cardY = 3.0 * scale
        let cardH = 10.0 * scale
        let cardW = 5.0 * scale
        let leftX = 2.0 * scale
        let rightX = 9.0 * scale
        let cardR = 1.0 * scale

        let leftCard = CGRect(x: leftX, y: cardY, width: cardW, height: cardH)
        let rightCard = CGRect(x: rightX, y: cardY, width: cardW, height: cardH)

        for card in [leftCard, rightCard] {
            let p = CGPath(roundedRect: card, cornerWidth: cardR, cornerHeight: cardR, transform: nil)
            ctx.setFillColor(CGColor(red: 0.22, green: 0.25, blue: 0.32, alpha: 1.0))
            ctx.addPath(p)
            ctx.fillPath()
        }

        if pixelSize == 16 {
            // Crisp 1px-separated bars for 16x16 @1x
            ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.48))
            ctx.fill(CGRect(x: 3, y: 11, width: 3, height: 1))
            ctx.fill(CGRect(x: 10, y: 11, width: 3, height: 1))

            ctx.setFillColor(CGColor(red: 0.98, green: 0.36, blue: 0.38, alpha: 1.0))
            ctx.fill(CGRect(x: 3, y: 7, width: 3, height: 2))

            ctx.setFillColor(CGColor(red: 0.24, green: 0.86, blue: 0.50, alpha: 1.0))
            ctx.fill(CGRect(x: 10, y: 7, width: 3, height: 2))

            ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.40))
            ctx.fill(CGRect(x: 3, y: 4, width: 2, height: 1))
            ctx.fill(CGRect(x: 10, y: 4, width: 2, height: 1))

            ctx.setFillColor(CGColor(red: 0.24, green: 0.54, blue: 1.0, alpha: 1.0))
            ctx.fill(CGRect(x: 7, y: 7, width: 2, height: 2))
        } else {
            // Crisp 32x32 (16pt @2x Retina & 32pt @1x)
            ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.46))
            ctx.fill(CGRect(x: 6, y: 21, width: 6, height: 2))
            ctx.fill(CGRect(x: 20, y: 21, width: 6, height: 2))

            ctx.setFillColor(CGColor(red: 0.98, green: 0.36, blue: 0.38, alpha: 1.0))
            ctx.fill(CGRect(x: 6, y: 14, width: 6, height: 4))

            ctx.setFillColor(CGColor(red: 0.24, green: 0.86, blue: 0.50, alpha: 1.0))
            ctx.fill(CGRect(x: 20, y: 14, width: 6, height: 4))

            ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.38))
            ctx.fill(CGRect(x: 6, y: 9, width: 4, height: 2))
            ctx.fill(CGRect(x: 20, y: 9, width: 4, height: 2))

            let dotRect = CGRect(x: 13.0, y: 13.0, width: 6.0, height: 6.0)
            ctx.setFillColor(CGColor(red: 0.24, green: 0.54, blue: 1.0, alpha: 1.0))
            ctx.fillEllipse(in: dotRect)
        }
    } else {
        // MEDIUM & LARGE LOD (64px to 1024px)
        let cardMarginX = round(squircleRect.width * 0.12)
        let cardTop = round(squircleRect.maxY - squircleRect.height * 0.18)
        let cardBottom = round(squircleRect.minY + squircleRect.height * 0.18)
        let cardHeight = cardTop - cardBottom
        let gap = max(4.0, round(squircleRect.width * 0.06))
        let cardWidth = floor((squircleRect.width - cardMarginX * 2 - gap) / 2)
        let cardRadius = max(2.5, round(size * 0.045))

        let leftCard = CGRect(
            x: squircleRect.minX + cardMarginX,
            y: cardBottom,
            width: cardWidth,
            height: cardHeight
        )
        let rightCard = CGRect(
            x: squircleRect.maxX - cardMarginX - cardWidth,
            y: cardBottom,
            width: cardWidth,
            height: cardHeight
        )

        for card in [leftCard, rightCard] {
            let path = CGPath(roundedRect: card, cornerWidth: cardRadius, cornerHeight: cardRadius, transform: nil)
            ctx.setFillColor(CGColor(red: 0.19, green: 0.21, blue: 0.27, alpha: 0.96))
            ctx.addPath(path)
            ctx.fillPath()

            ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.10))
            ctx.setLineWidth(max(1.0, size * 0.008))
            ctx.addPath(path)
            ctx.strokePath()
        }

        let lineInsetX = cardWidth * 0.16
        let lineHeight = max(2.0, cardHeight * 0.07)
        let lineSpacing = cardHeight * 0.165

        for idx in 0..<4 {
            let y = cardTop - cardHeight * 0.22 - CGFloat(idx) * lineSpacing

            let lWidth = cardWidth * (idx == 1 ? 0.58 : (idx == 2 ? 0.68 : 0.62))
            let lRect = CGRect(x: leftCard.minX + lineInsetX, y: y, width: lWidth, height: lineHeight)
            let lPath = CGPath(roundedRect: lRect, cornerWidth: lineHeight / 2, cornerHeight: lineHeight / 2, transform: nil)
            if idx == 1 || idx == 2 {
                ctx.setFillColor(CGColor(red: 0.96, green: 0.34, blue: 0.36, alpha: 0.94))
            } else {
                ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.34))
            }
            ctx.addPath(lPath)
            ctx.fillPath()

            let rWidth = cardWidth * (idx == 1 ? 0.66 : (idx == 2 ? 0.52 : 0.62))
            let rRect = CGRect(x: rightCard.minX + lineInsetX, y: y, width: rWidth, height: lineHeight)
            let rPath = CGPath(roundedRect: rRect, cornerWidth: lineHeight / 2, cornerHeight: lineHeight / 2, transform: nil)
            if idx == 1 || idx == 2 {
                ctx.setFillColor(CGColor(red: 0.22, green: 0.82, blue: 0.48, alpha: 0.96))
            } else {
                ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.34))
            }
            ctx.addPath(rPath)
            ctx.fillPath()
        }

        // Center merge badge
        let badgeSize = max(14.0, round(squircleRect.width * 0.21))
        let badgeRect = CGRect(
            x: squircleRect.midX - badgeSize / 2,
            y: squircleRect.midY - badgeSize / 2,
            width: badgeSize,
            height: badgeSize
        )
        let badgePath = CGPath(ellipseIn: badgeRect, transform: nil)
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -max(1.0, size * 0.01)),
            blur: max(1.5, size * 0.025),
            color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.45)
        )
        ctx.setFillColor(CGColor(red: 0.22, green: 0.52, blue: 0.98, alpha: 1.0))
        ctx.addPath(badgePath)
        ctx.fillPath()
        ctx.restoreGState()

        ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1.0))
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        if pixelSize <= 64 {
            // At 64px (32pt @2x), draw one crisp bold merge arrow for clarity
            ctx.setLineWidth(1.6)
            let span = badgeSize * 0.24
            let tip = badgeSize * 0.14
            let midY = badgeRect.midY
            ctx.move(to: CGPoint(x: badgeRect.midX - span, y: midY))
            ctx.addLine(to: CGPoint(x: badgeRect.midX + span, y: midY))
            ctx.move(to: CGPoint(x: badgeRect.midX + span - tip, y: midY + tip))
            ctx.addLine(to: CGPoint(x: badgeRect.midX + span, y: midY))
            ctx.addLine(to: CGPoint(x: badgeRect.midX + span - tip, y: midY - tip))
            ctx.strokePath()
        } else {
            ctx.setLineWidth(badgeSize * 0.105)
            let arrowOffset = badgeSize * 0.14
            let arrowSpan = badgeSize * 0.24
            let tip = badgeSize * 0.11

            let topY = badgeRect.midY + arrowOffset
            ctx.move(to: CGPoint(x: badgeRect.midX - arrowSpan, y: topY))
            ctx.addLine(to: CGPoint(x: badgeRect.midX + arrowSpan, y: topY))
            ctx.move(to: CGPoint(x: badgeRect.midX + arrowSpan - tip, y: topY + tip))
            ctx.addLine(to: CGPoint(x: badgeRect.midX + arrowSpan, y: topY))
            ctx.addLine(to: CGPoint(x: badgeRect.midX + arrowSpan - tip, y: topY - tip))

            let botY = badgeRect.midY - arrowOffset
            ctx.move(to: CGPoint(x: badgeRect.midX + arrowSpan, y: botY))
            ctx.addLine(to: CGPoint(x: badgeRect.midX - arrowSpan, y: botY))
            ctx.move(to: CGPoint(x: badgeRect.midX - arrowSpan + tip, y: botY + tip))
            ctx.addLine(to: CGPoint(x: badgeRect.midX - arrowSpan, y: botY))
            ctx.addLine(to: CGPoint(x: badgeRect.midX - arrowSpan + tip, y: botY - tip))
            ctx.strokePath()
        }
    }

    guard let cgImage = ctx.makeImage() else {
        throw NSError(domain: "IconGen", code: 2)
    }
    return cgImage
}

let outputICNS = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: outputICNS.deletingLastPathComponent(), withIntermediateDirectories: true)

// Standard 10-slot macOS iconset: (pixelSize, dpi)
// 72 DPI = @1x, 144 DPI = @2x Retina
let iconSlots: [(px: Int, dpi: Double)] = [
    (16, 72.0),    // 16x16 @1x (Finder list small)
    (32, 144.0),   // 16x16 @2x (Finder list small Retina)
    (32, 72.0),    // 32x32 @1x (Finder list medium)
    (64, 144.0),   // 32x32 @2x (Finder list medium Retina)
    (128, 72.0),   // 128x128 @1x
    (256, 144.0),  // 128x128 @2x
    (256, 72.0),   // 256x256 @1x
    (512, 144.0),  // 256x256 @2x
    (512, 72.0),   // 512x512 @1x
    (1024, 144.0)  // 512x512 @2x
]

guard let dest = CGImageDestinationCreateWithURL(
    outputICNS as CFURL,
    "com.apple.icns" as CFString,
    iconSlots.count,
    nil
) else {
    throw NSError(domain: "IconGen", code: 4)
}

var cache: [Int: CGImage] = [:]
for slot in iconSlots {
    let img: CGImage
    if let cached = cache[slot.px] {
        img = cached
    } else {
        let rendered = try renderIconCGImage(pixelSize: slot.px)
        cache[slot.px] = rendered
        img = rendered
    }
    let props: [CFString: Any] = [
        kCGImagePropertyDPIWidth: slot.dpi,
        kCGImagePropertyDPIHeight: slot.dpi
    ]
    CGImageDestinationAddImage(dest, img, props as CFDictionary)
}

guard CGImageDestinationFinalize(dest) else {
    throw NSError(domain: "IconGen", code: 5)
}

print("Generated multi-LOD AppIcon.icns at \(outputICNS.path)")
