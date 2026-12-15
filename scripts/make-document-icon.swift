#!/usr/bin/env swift
// Draws a scalable document icon and writes the PNG sizes consumed by iconutil.
// Usage: swift scripts/make-document-icon.swift <output.iconset> <preview.png>
import AppKit

let args = CommandLine.arguments
guard args.count == 3 else {
    fatalError("usage: make-document-icon.swift <output.iconset> <preview.png>")
}
let output = URL(fileURLWithPath: args[1], isDirectory: true)
let preview = URL(fileURLWithPath: args[2])
let files = FileManager.default
try files.createDirectory(at: output, withIntermediateDirectories: true)
try files.createDirectory(at: preview.deletingLastPathComponent(), withIntermediateDirectories: true)
let space = CGColorSpace(name: CGColorSpace.sRGB)!

func colour(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: space, components: [r, g, b, a])!
}

func render(_ side: Int) throws -> Data {
    let c = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8,
                      bytesPerRow: side * 4, space: space,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.scaleBy(x: CGFloat(side) / 1024, y: CGFloat(side) / 1024)
    // A folded sheet distinguishes the file from the app's square icon.
    let sheet = CGMutablePath()
    sheet.move(to: CGPoint(x: 222, y: 74))
    sheet.addLine(to: CGPoint(x: 802, y: 74))
    sheet.addQuadCurve(to: CGPoint(x: 846, y: 118), control: CGPoint(x: 846, y: 74))
    sheet.addLine(to: CGPoint(x: 846, y: 742))
    sheet.addLine(to: CGPoint(x: 650, y: 938))
    sheet.addLine(to: CGPoint(x: 222, y: 938))
    sheet.addQuadCurve(to: CGPoint(x: 178, y: 894), control: CGPoint(x: 178, y: 938))
    sheet.addLine(to: CGPoint(x: 178, y: 118))
    sheet.addQuadCurve(to: CGPoint(x: 222, y: 74), control: CGPoint(x: 178, y: 74))
    sheet.closeSubpath()
    c.saveGState()
    if side >= 64 {
        c.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: colour(0, 0, 0, 0.24))
    }
    c.addPath(sheet)
    c.setFillColor(colour(0.94, 0.96, 0.99))
    c.fillPath()
    c.restoreGState()
    c.addPath(sheet)
    c.setStrokeColor(colour(0.59, 0.65, 0.75, 0.65))
    c.setLineWidth(side <= 32 ? 16 : 3)
    c.strokePath()
    let fold = CGMutablePath()
    fold.move(to: CGPoint(x: 650, y: 938))
    fold.addLine(to: CGPoint(x: 650, y: 784))
    fold.addQuadCurve(to: CGPoint(x: 692, y: 742), control: CGPoint(x: 650, y: 742))
    fold.addLine(to: CGPoint(x: 846, y: 742))
    fold.closeSubpath()
    c.addPath(fold)
    c.setFillColor(colour(0.73, 0.80, 0.90))
    c.fillPath()

    // One tilted orbit and a shaded globe remain legible at Finder's small sizes.
    func orbit() {
        c.saveGState()
        c.translateBy(x: 512, y: 484)
        c.rotate(by: .pi / 7)
        c.setStrokeColor(colour(0.24, 0.62, 0.80))
        c.setLineWidth(side <= 32 ? 24 : 15)
        c.strokeEllipse(in: CGRect(x: -294, y: -104, width: 588, height: 208))
        c.restoreGState()
    }
    orbit()
    let globe = CGRect(x: 318, y: 290, width: 388, height: 388)
    c.saveGState()
    c.addEllipse(in: globe)
    c.clip()
    let gradient = CGGradient(colorsSpace: space,
                              colors: [colour(0.23, 0.77, 0.89), colour(0.08, 0.39, 0.66), colour(0.025, 0.10, 0.27)] as CFArray,
                              locations: [0, 0.5, 1])!
    c.drawLinearGradient(gradient, start: CGPoint(x: 350, y: 650), end: CGPoint(x: 700, y: 320),
                         options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    // Abstract land shapes are decorative, not a geographic map.
    c.setFillColor(colour(0.40, 0.86, 0.76, 0.85))
    let land = CGMutablePath()
    land.move(to: CGPoint(x: 356, y: 602))
    land.addCurve(to: CGPoint(x: 494, y: 640), control1: CGPoint(x: 407, y: 675), control2: CGPoint(x: 455, y: 601))
    land.addCurve(to: CGPoint(x: 534, y: 540), control1: CGPoint(x: 555, y: 681), control2: CGPoint(x: 568, y: 578))
    land.addCurve(to: CGPoint(x: 458, y: 434), control1: CGPoint(x: 493, y: 509), control2: CGPoint(x: 508, y: 449))
    land.addCurve(to: CGPoint(x: 418, y: 526), control1: CGPoint(x: 412, y: 413), control2: CGPoint(x: 436, y: 495))
    land.closeSubpath()
    c.addPath(land)
    c.fillPath()
    c.fillEllipse(in: CGRect(x: 576, y: 374, width: 88, height: 96))
    c.restoreGState()
    // Redraw only the near half of the orbit across the globe.
    c.saveGState()
    c.clip(to: CGRect(x: 180, y: 200, width: 680, height: 284))
    orbit()
    c.restoreGState()
    c.setFillColor(colour(0.98, 0.70, 0.25))
    c.fillEllipse(in: CGRect(x: 746, y: 573, width: 42, height: 42))
    guard let image = c.makeImage(),
          let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
        fatalError("Could not encode document icon")
    }
    return data
}

for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        try render(points * scale).write(to: output.appendingPathComponent(name))
    }
}
try render(512).write(to: preview)
print("Generated document icon sizes in \(output.path)")
