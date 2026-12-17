import AppKit
import CoreGraphics

func render(scale: CGFloat, outPath: String) {
    let w: CGFloat = 640
    let h: CGFloat = 440
    let iconCenterY: CGFloat = h - 170 // matches icon_locations y=170 (top-left origin)
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!

    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(w * scale),
        pixelsHigh: Int(h * scale),
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .calibratedRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )?.retagging(with: .sRGB) else { fatalError("Failed to allocate bitmap") }

    rep.size = NSSize(width: w, height: h)
    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext
    cg.setShouldAntialias(true)
    cg.setAllowsAntialiasing(true)

    func color(_ hex: UInt32, _ a: CGFloat = 1) -> NSColor {
        NSColor(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: a
        )
    }

    // Cool mineral-blue gradient matching site/styles.css.
    let bgGrad = CGGradient(
        colorsSpace: cs,
        colors: [color(0xEDF4FA).cgColor, color(0xDFECF7).cgColor, color(0xCEE1F0).cgColor] as CFArray,
        locations: [0.0, 0.55, 1.0]
    )!
    cg.drawLinearGradient(bgGrad, start: CGPoint(x: w / 2, y: h), end: CGPoint(x: w / 2, y: 0), options: [])

    let sheen = CGGradient(
        colorsSpace: cs,
        colors: [color(0xFFFFFF, 0.55).cgColor, color(0xFFFFFF, 0.0).cgColor] as CFArray,
        locations: [0.0, 1.0]
    )!
    cg.drawRadialGradient(
        sheen,
        startCenter: CGPoint(x: 180, y: h - 30), startRadius: 0,
        endCenter: CGPoint(x: 180, y: h - 30), endRadius: 360,
        options: []
    )

    // Soft lemon-butter glow behind Soda icon and cool cobalt glow behind Applications.
    let lemon = CGGradient(
        colorsSpace: cs,
        colors: [color(0xF7E8A4, 0.36).cgColor, color(0xF7E8A4, 0.0).cgColor] as CFArray,
        locations: [0.0, 1.0]
    )!
    cg.drawRadialGradient(
        lemon,
        startCenter: CGPoint(x: 180, y: iconCenterY), startRadius: 0,
        endCenter: CGPoint(x: 180, y: iconCenterY), endRadius: 155,
        options: []
    )

    let cool = CGGradient(
        colorsSpace: cs,
        colors: [color(0x145EA8, 0.10).cgColor, color(0x145EA8, 0.0).cgColor] as CFArray,
        locations: [0.0, 1.0]
    )!
    cg.drawRadialGradient(
        cool,
        startCenter: CGPoint(x: 460, y: iconCenterY), startRadius: 0,
        endCenter: CGPoint(x: 460, y: iconCenterY), endRadius: 165,
        options: []
    )

    let bubbles: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
        (48, 70, 20, 0.22), (86, 120, 8.5, 0.20), (40, 152, 5, 0.18),
        (114, 48, 6, 0.19), (588, 304, 22, 0.20), (546, 266, 7.5, 0.18),
        (598, 236, 5, 0.16), (566, 66, 13, 0.19), (530, 44, 5, 0.17),
        (294, 336, 4.5, 0.16), (346, 326, 6, 0.17),
    ]
    for (bx, by, br, ba) in bubbles {
        let rect = CGRect(x: bx - br, y: by - br, width: br * 2, height: br * 2)
        cg.setFillColor(color(0xFFFFFF, ba * 0.55).cgColor)
        cg.fillEllipse(in: rect)
        cg.setStrokeColor(color(0xFFFFFF, ba * 2.0).cgColor)
        cg.setLineWidth(1.0)
        cg.strokeEllipse(in: rect)
    }

    // Center cobalt arrow aligned with icon centers.
    let ay: CGFloat = iconCenterY
    let ax1: CGFloat = 288
    let ax2: CGFloat = 352
    cg.setStrokeColor(color(0x145EA8, 0.85).cgColor)
    cg.setLineWidth(2.75)
    cg.setLineCap(.round)
    cg.setLineJoin(.round)
    cg.beginPath()
    cg.move(to: CGPoint(x: ax1, y: ay))
    cg.addLine(to: CGPoint(x: ax2, y: ay))
    cg.move(to: CGPoint(x: ax2 - 12, y: ay + 11))
    cg.addLine(to: CGPoint(x: ax2, y: ay))
    cg.addLine(to: CGPoint(x: ax2 - 12, y: ay - 11))
    cg.strokePath()

    cg.setStrokeColor(color(0x102030, 0.12).cgColor)
    cg.setLineWidth(1.0)
    cg.beginPath()
    cg.move(to: CGPoint(x: 190, y: 128))
    cg.addLine(to: CGPoint(x: 450, y: 128))
    cg.strokePath()

    let para = NSMutableParagraphStyle()
    para.alignment = .center
    let attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 12.5, weight: .medium),
        .foregroundColor: color(0x102030, 0.72),
        .paragraphStyle: para,
        .kern: 0.1,
    ]
    ("Drag Soda to Applications to install" as NSString)
        .draw(in: CGRect(x: 0, y: 96, width: w, height: 22), withAttributes: attrs)

    NSGraphicsContext.restoreGraphicsState()

    guard let data = rep.representation(using: .png, properties: [:]) else {
        fatalError("Failed to encode PNG")
    }
    try! data.write(to: URL(fileURLWithPath: outPath))
}

let outDir = CommandLine.arguments[1]
render(scale: 1, outPath: "\(outDir)/dmg-bg-1x.png")
render(scale: 2, outPath: "\(outDir)/dmg-bg-2x.png")
