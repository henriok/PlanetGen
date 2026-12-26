import CoreGraphics
import Foundation
@_spi(Diagnostics) import PlanetRender

/// Golden images (#48): every PNG the self-test renders is compared with its
/// reference in `Tests/Golden` using PlanetKit's perceptual `ImageDiff`.
/// References are stored at 320 px wide; small GPU and timing differences
/// pass, a changed colour, layout or framing fails.
///
/// `PLANETGEN_GOLDEN=<dir>` turns the check on (scripts/app-selftest.sh);
/// `PLANETGEN_GOLDEN_UPDATE=1` writes new references instead.
extension SelfTest {
    static let goldenWidth = 320

    /// Planet renders build their detail asynchronously, so frames differ more
    /// than the other views between runs; they get a looser tolerance.
    static func goldenTolerance(_ name: String) -> ImageDiff.Tolerance {
        let async = ["FAC-", "EBA-", "JDC-", "places-", "surface-", "map-"].contains { name.hasPrefix($0) }
        return async ? .init(meanDeltaE: 3, p99DeltaE: 30, changedFraction: 0.08)
                     : .init(meanDeltaE: 1.5, p99DeltaE: 15, changedFraction: 0.02)
    }

    static func goldenChecks(outputDir: URL, report: inout String) {
        let env = ProcessInfo.processInfo.environment
        guard let dirPath = env["PLANETGEN_GOLDEN"] else { return }
        let golden = URL(fileURLWithPath: dirPath)
        let update = env["PLANETGEN_GOLDEN_UPDATE"] == "1"
        let fm = FileManager.default
        try? fm.createDirectory(at: golden, withIntermediateDirectories: true)
        let diffs = outputDir.appendingPathComponent("golden-diff")
        let names = ((try? fm.contentsOfDirectory(atPath: outputDir.path)) ?? []).filter { $0.hasSuffix(".png") }.sorted()
        var summary = ""
        for name in names {
            guard let full = CGImage.read(from: outputDir.appendingPathComponent(name)),
                  let actual = downscaled(full, width: goldenWidth) else { continue }
            let ref = golden.appendingPathComponent(name)
            if update {
                try? actual.writePNG(to: ref)
                continue
            }
            guard let expected = CGImage.read(from: ref) else {
                report += "Golden image missing: \(name) (run with PLANETGEN_GOLDEN_UPDATE=1)\n"
                continue
            }
            let d = ImageDiff(expected: expected, actual: actual)
            summary += "\(name): \(d)\n"
            if !d.passes(goldenTolerance(name)) {
                report += "Golden image differs: \(name): \(d)\n"
                try? fm.createDirectory(at: diffs, withIntermediateDirectories: true)
                try? actual.writePNG(to: diffs.appendingPathComponent(name))
                try? d.heatMap()?.writePNG(to: diffs.appendingPathComponent(name.replacingOccurrences(of: ".png", with: "-heat.png")))
            }
        }
        // Golden references no render produced any more: a view was dropped from the test.
        if !update, let refs = try? fm.contentsOfDirectory(atPath: golden.path) {
            for r in refs where r.hasSuffix(".png") && !names.contains(r) { report += "Golden image not rendered: \(r)\n" }
        }
        try? summary.write(to: outputDir.appendingPathComponent("golden.txt"), atomically: true, encoding: .utf8)
    }

    private static func downscaled(_ image: CGImage, width: Int) -> CGImage? {
        let h = max(1, Int((Double(image.height) * Double(width) / Double(image.width)).rounded()))
        guard let ctx = CGContext(data: nil, width: width, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: h))
        return ctx.makeImage()
    }
}
