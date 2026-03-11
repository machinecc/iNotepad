import AppKit

let outputDir = URL(fileURLWithPath: "/Users/xin/Documents/notepad++/Design/AppIcon.iconset", isDirectory: true)
let fm = FileManager.default
try? fm.createDirectory(at: outputDir, withIntermediateDirectories: true)

struct IconSize {
    let px: Int
    let name: String
}

let sizes: [IconSize] = [
    .init(px: 16, name: "icon_16x16.png"),
    .init(px: 32, name: "icon_16x16@2x.png"),
    .init(px: 32, name: "icon_32x32.png"),
    .init(px: 64, name: "icon_32x32@2x.png"),
    .init(px: 128, name: "icon_128x128.png"),
    .init(px: 256, name: "icon_128x128@2x.png"),
    .init(px: 256, name: "icon_256x256.png"),
    .init(px: 512, name: "icon_256x256@2x.png"),
    .init(px: 512, name: "icon_512x512.png"),
    .init(px: 1024, name: "icon_512x512@2x.png")
]

func roundedRectPath(_ rect: CGRect, radius: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
}

func drawNotebookMark(size: CGFloat) {
    let blue = NSColor(calibratedRed: 0.16, green: 0.58, blue: 0.95, alpha: 1)
    let darkBlue = NSColor(calibratedRed: 0.08, green: 0.44, blue: 0.84, alpha: 1)
    let page = NSColor(calibratedWhite: 0.99, alpha: 1)

    let coverRect = CGRect(x: size * 0.31, y: size * 0.30, width: size * 0.38, height: size * 0.40)
    let cover = NSBezierPath(roundedRect: coverRect, xRadius: size * 0.06, yRadius: size * 0.06)
    blue.setFill()
    cover.fill()
    darkBlue.setStroke()
    cover.lineWidth = size * 0.008
    cover.stroke()

    let pageRect = coverRect.insetBy(dx: size * 0.042, dy: size * 0.042)
    let pagePath = NSBezierPath(roundedRect: pageRect, xRadius: size * 0.03, yRadius: size * 0.03)
    page.setFill()
    pagePath.fill()

    // Spiral side
    let spiralX = coverRect.minX + size * 0.018
    for i in 0..<5 {
        let y = coverRect.maxY - size * 0.082 - CGFloat(i) * size * 0.070
        let ring = NSBezierPath(ovalIn: CGRect(x: spiralX, y: y, width: size * 0.022, height: size * 0.022))
        NSColor.white.withAlphaComponent(0.95).setFill()
        ring.fill()
    }

    // Text lines on page
    for i in 0..<4 {
        let y = pageRect.maxY - size * (0.064 + CGFloat(i) * 0.070)
        let line = NSBezierPath()
        line.lineCapStyle = .round
        line.lineWidth = size * 0.009
        line.move(to: CGPoint(x: pageRect.minX + size * 0.026, y: y))
        line.line(to: CGPoint(x: pageRect.maxX - size * 0.030, y: y))
        NSColor(calibratedRed: 0.22, green: 0.60, blue: 0.90, alpha: 0.7).setStroke()
        line.stroke()
    }
}

func drawIcon(size: CGFloat) -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()

    guard let ctx = NSGraphicsContext.current?.cgContext else {
        image.unlockFocus()
        return image
    }

    let canvas = CGRect(x: 0, y: 0, width: size, height: size)

    // Soft shadowed rounded tile
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.02), blur: size * 0.06, color: NSColor.black.withAlphaComponent(0.23).cgColor)
    let tileRect = canvas.insetBy(dx: size * 0.115, dy: size * 0.115)
    let tilePath = roundedRectPath(tileRect, radius: size * 0.16)
    let tileGradient = NSGradient(colors: [
        NSColor(calibratedWhite: 0.99, alpha: 1),
        NSColor(calibratedWhite: 0.93, alpha: 1)
    ])
    tileGradient?.draw(in: tilePath, angle: 90)
    ctx.restoreGState()

    let border = roundedRectPath(canvas.insetBy(dx: size * 0.115, dy: size * 0.115), radius: size * 0.16)
    NSColor.black.withAlphaComponent(0.08).setStroke()
    border.lineWidth = max(1, size * 0.004)
    border.stroke()

    drawNotebookMark(size: size)

    image.unlockFocus()
    return image
}

func writePNG(_ image: NSImage, to url: URL) throws {
    guard let tiff = image.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "IconGen", code: 1)
    }
    try png.write(to: url)
}

for item in sizes {
    let img = drawIcon(size: CGFloat(item.px))
    try writePNG(img, to: outputDir.appendingPathComponent(item.name))
}

print("Generated iconset at \(outputDir.path)")
