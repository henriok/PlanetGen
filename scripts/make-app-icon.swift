#!/usr/bin/env swift
// Generates a macOS AppIcon.appiconset from square, opaque, full-bleed artwork.
// Usage: swift make-app-icon.swift <source.png> <path/to/AppIcon.appiconset> [preview.png]
// Run from the target project; outputs stay where the arguments point.
import AppKit

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("error: \(message)\n".utf8))
    exit(1)
}

let args = CommandLine.arguments
guard args.count == 3 || args.count == 4 else {
    fail("usage: swift make-app-icon.swift <source.png> <AppIcon.appiconset> [preview.png]")
}
let sourceURL = URL(fileURLWithPath: args[1])
let iconSet = URL(fileURLWithPath: args[2])
let previewURL = args.count == 4 ? URL(fileURLWithPath: args[3]) : nil
guard iconSet.pathExtension == "appiconset" else { fail("the output folder must end in .appiconset") }

guard let image = NSImage(contentsOf: sourceURL),
      let source = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fail("cannot read \(sourceURL.path)")
}
guard source.width == source.height else { fail("source must be square, got \(source.width)×\(source.height)") }
guard source.width >= 1024 else { fail("source must be at least 1024 px, got \(source.width)") }

let space = CGColorSpace(name: CGColorSpace.sRGB)!
func context(_ side: Int) -> CGContext {
    CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
              space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}

// Full-bleed means the background reaches every edge: reject transparent pixels.
let probe = context(source.width)
probe.draw(source, in: CGRect(x: 0, y: 0, width: source.width, height: source.height))
let pixels = probe.data!.assumingMemoryBound(to: UInt8.self)
for index in stride(from: 3, to: source.width * source.height * 4, by: 4) where pixels[index] < 250 {
    fail("source has transparent pixels; supply opaque full-bleed artwork without a pre-rounded tile")
}

/// Superellipse (n = 5) approximating Apple's continuous-corner icon tile.
func tile(in rect: CGRect) -> CGPath {
    let path = CGMutablePath()
    let exponent = 2.0 / 5.0
    for step in 0...720 {
        let angle = Double(step) / 720 * 2 * .pi
        let c = cos(angle), s = sin(angle)
        let point = CGPoint(x: rect.midX + rect.width / 2 * copysign(pow(abs(c), exponent), c),
                            y: rect.midY + rect.height / 2 * copysign(pow(abs(s), exponent), s))
        step == 0 ? path.move(to: point) : path.addLine(to: point)
    }
    path.closeSubpath()
    return path
}

func render(_ side: Int) -> Data {
    let cg = context(side)
    cg.interpolationQuality = .high
    let scale = CGFloat(side) / 1024
    // 824 pt tile centred on a 1024 pt canvas leaves room for the shadow.
    let rect = CGRect(x: 100 * scale, y: 100 * scale, width: 824 * scale, height: 824 * scale)
    let shape = tile(in: rect)
    if side >= 64 {
        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: -12 * scale), blur: 28 * scale,
                     color: CGColor(gray: 0, alpha: 0.3))
        cg.addPath(shape)
        cg.setFillColor(CGColor(gray: 0, alpha: 1))
        cg.fillPath()
        cg.restoreGState()
    }
    cg.addPath(shape)
    cg.clip()
    cg.draw(source, in: rect)
    guard let png = NSBitmapImageRep(cgImage: cg.makeImage()!).representation(using: .png, properties: [:]) else {
        fail("could not encode a \(side) px icon")
    }
    return png
}

let files = FileManager.default
do {
    try files.createDirectory(at: iconSet, withIntermediateDirectories: true)
    // Remove only icons this script generates, so stale sizes never linger.
    for name in try files.contentsOfDirectory(atPath: iconSet.path)
    where name.hasPrefix("icon_") && name.hasSuffix(".png") {
        try files.removeItem(at: iconSet.appendingPathComponent(name))
    }
    var images: [[String: String]] = []
    for points in [16, 32, 128, 256, 512] {
        for factor in [1, 2] {
            let name = "icon_\(points)x\(points)@\(factor)x.png"
            try render(points * factor).write(to: iconSet.appendingPathComponent(name))
            images.append(["idiom": "mac", "size": "\(points)x\(points)", "scale": "\(factor)x", "filename": name])
        }
    }
    let manifest: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
    try JSONSerialization.data(withJSONObject: manifest, options: [.prettyPrinted, .sortedKeys])
        .write(to: iconSet.appendingPathComponent("Contents.json"))
    if let previewURL {
        try files.createDirectory(at: previewURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try render(1024).write(to: previewURL)
    }
} catch {
    fail(error.localizedDescription)
}
print("Generated \(iconSet.path)")
