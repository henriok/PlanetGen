// Pixel statistics for demo shots: coverage by colour class and contrast.
// Usage: swift scripts/shot-stats.swift <png>...
import CoreGraphics
import Foundation
import ImageIO

for path in CommandLine.arguments.dropFirst() {
    guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
          let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { print("\(path): unreadable"); continue }
    let w = img.width, h = img.height
    var px = [UInt8](repeating: 0, count: w * h * 4)
    let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
    var counts = [String: Int]()
    var lumSum = 0.0, gradSum = 0.0
    var rgbSum = SIMD3<Double>(0, 0, 0), litCount = 0.0
    var lum = [Double](repeating: 0, count: w * h)
    for i in 0..<(w * h) {
        let r = Double(px[i * 4]), g = Double(px[i * 4 + 1]), b = Double(px[i * 4 + 2])
        let l = 0.2126 * r + 0.7152 * g + 0.0722 * b
        lum[i] = l; lumSum += l
        let mx = max(r, g, b), mn = min(r, g, b)
        if mx >= 12 { rgbSum += SIMD3(r, g, b); litCount += 1 }
        let cls: String
        if mx < 12 { cls = "black" }
        else if mn > 185 && mx - mn < 30 { cls = "white" }
        else if mx - mn < 18 { cls = "grey" }
        else if b >= r && b >= g { cls = "blue" }
        else if g >= r && g >= b { cls = "green" }
        else if r > b && g > b * 1.05 { cls = "brown/yellow" }
        else { cls = "red/other" }
        counts[cls, default: 0] += 1
    }
    for y in 1..<h { for x in 1..<w { gradSum += abs(lum[y * w + x] - lum[y * w + x - 1]) + abs(lum[y * w + x] - lum[(y - 1) * w + x]) } }
    let total = Double(w * h)
    let parts = counts.sorted { $0.value > $1.value }.map { String(format: "%@ %.0f%%", $0.key, Double($0.value) / total * 100) }
    let m = rgbSum / max(litCount, 1)
    print(String(format: "%@: lum %.0f, detail %.2f, litRGB %.0f/%.0f/%.0f | ", (path as NSString).lastPathComponent, lumSum / total, gradSum / total, m.x, m.y, m.z) + parts.joined(separator: ", "))
}
