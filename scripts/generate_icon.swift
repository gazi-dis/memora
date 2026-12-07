import AppKit
import Foundation

let outputIcnsPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "build/AppIcon.icns"

func renderIconData(size: Int) -> Data? {
    let s = CGFloat(size)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }

    NSGraphicsContext.saveGraphicsState()
    guard let nsCtx = NSGraphicsContext(bitmapImageRep: rep) else {
        NSGraphicsContext.restoreGraphicsState()
        return nil
    }
    NSGraphicsContext.current = nsCtx
    let ctx = nsCtx.cgContext

    let rect = CGRect(x: s * 0.08, y: s * 0.08, width: s * 0.84, height: s * 0.84)
    let radius = s * 0.20
    let bgPath = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    // Rich gradient background
    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.clip()

    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let colors = [
        NSColor(calibratedRed: 0.16, green: 0.42, blue: 0.96, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.45, green: 0.22, blue: 0.88, alpha: 1.0).cgColor
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            gradient,
            start: CGPoint(x: rect.minX, y: rect.maxY),
            end: CGPoint(x: rect.maxX, y: rect.minY),
            options: []
        )
    }
    ctx.restoreGState()

    // Subtle inner border
    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.25).cgColor)
    ctx.setLineWidth(max(1.0, s * 0.015))
    ctx.strokePath()
    ctx.restoreGState()

    // Clipboard card
    let cardW = s * 0.46
    let cardH = s * 0.54
    let cardX = (s - cardW) / 2
    let cardY = s * 0.20
    let cardRect = CGRect(x: cardX, y: cardY, width: cardW, height: cardH)
    let cardPath = CGPath(roundedRect: cardRect, cornerWidth: s * 0.06, cornerHeight: s * 0.06, transform: nil)

    ctx.saveGState()
    ctx.setFillColor(NSColor.white.withAlphaComponent(0.95).cgColor)
    ctx.addPath(cardPath)
    ctx.fillPath()
    ctx.restoreGState()

    // Clipboard top clip
    let clipW = s * 0.20
    let clipH = s * 0.08
    let clipRect = CGRect(x: (s - clipW) / 2, y: cardY + cardH - clipH * 0.45, width: clipW, height: clipH)
    let clipPath = CGPath(roundedRect: clipRect, cornerWidth: s * 0.03, cornerHeight: s * 0.03, transform: nil)
    ctx.saveGState()
    ctx.setFillColor(NSColor(calibratedRed: 0.14, green: 0.20, blue: 0.42, alpha: 1.0).cgColor)
    ctx.addPath(clipPath)
    ctx.fillPath()
    ctx.restoreGState()

    // Lines inside card
    ctx.saveGState()
    ctx.setFillColor(NSColor(calibratedRed: 0.22, green: 0.46, blue: 0.94, alpha: 0.85).cgColor)
    let lineX = cardX + cardW * 0.16
    let lineW = cardW * 0.68
    let lineH = max(1.5, s * 0.032)
    for idx in 0..<3 {
        let w = idx == 2 ? lineW * 0.62 : lineW
        let y = cardY + cardH * 0.56 - CGFloat(idx) * (s * 0.095)
        let lRect = CGRect(x: lineX, y: y, width: w, height: lineH)
        let lPath = CGPath(roundedRect: lRect, cornerWidth: lineH / 2, cornerHeight: lineH / 2, transform: nil)
        ctx.addPath(lPath)
    }
    ctx.fillPath()
    ctx.restoreGState()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

let specs: [(Int, String)] = [
    (32, "ic11"),
    (64, "ic12"),
    (128, "ic07"),
    (256, "ic08"),
    (256, "ic13"),
    (512, "ic09"),
    (512, "ic14"),
    (1024, "ic10")
]

var bodyData = Data()
for (px, chunkType) in specs {
    guard let png = renderIconData(size: px),
          let typeData = chunkType.data(using: .ascii),
          typeData.count == 4 else { continue }
    var chunkLength = UInt32(8 + png.count).bigEndian
    bodyData.append(typeData)
    bodyData.append(Data(bytes: &chunkLength, count: 4))
    bodyData.append(png)
}

var icnsData = Data("icns".utf8)
var totalLength = UInt32(8 + bodyData.count).bigEndian
icnsData.append(Data(bytes: &totalLength, count: 4))
icnsData.append(bodyData)

let outURL = URL(fileURLWithPath: outputIcnsPath)
try? FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)
try? icnsData.write(to: outURL, options: .atomic)
