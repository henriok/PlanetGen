// Compares rendered shots against baseline images.
// Usage: swift scripts/compare-shots.swift <baseline-dir> <render-dir>
// Both images are reduced to 160x100 luminance+colour grids so small GPU and
// LOD timing differences pass, while changed terrain, colour or framing fails.
import CoreGraphics
import Foundation
import ImageIO

let maxMeanDiff = 6.0       // mean absolute difference per channel (0-255)
let maxChangedShare = 0.03  // share of cells differing by more than 40

func grid(_ path: String) -> [Double]? {
    guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
          let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
    let w = 160, h = 100
    var px = [UInt8](repeating: 0, count: w * h * 4)
    let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.interpolationQuality = .high
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
    return (0..<(w * h)).flatMap { i in (0..<3).map { Double(px[i * 4 + $0]) } }
}

let args = CommandLine.arguments
guard args.count == 3 else { print("usage: compare-shots.swift <baseline-dir> <render-dir>"); exit(2) }
let baselines = (try? FileManager.default.contentsOfDirectory(atPath: args[1]))?.filter { $0.hasSuffix(".png") }.sorted() ?? []
guard !baselines.isEmpty else { print("No baselines in \(args[1])"); exit(2) }
var failed = false
for name in baselines {
    guard let a = grid("\(args[1])/\(name)") else { print("\(name): unreadable baseline"); failed = true; continue }
    guard let b = grid("\(args[2])/\(name)") else { print("\(name): missing render"); failed = true; continue }
    var sum = 0.0, changed = 0
    for i in stride(from: 0, to: a.count, by: 3) {
        let d = (0..<3).map { abs(a[i + $0] - b[i + $0]) }
        sum += d.reduce(0, +)
        if d.max()! > 40 { changed += 1 }
    }
    let mean = sum / Double(a.count)
    let share = Double(changed) / Double(a.count / 3)
    let ok = mean <= maxMeanDiff && share <= maxChangedShare
    if !ok { failed = true }
    print(String(format: "%@ %@  mean %.2f  changed %.1f%%", ok ? "ok  " : "FAIL", name, mean, share * 100))
}
exit(failed ? 1 : 0)
