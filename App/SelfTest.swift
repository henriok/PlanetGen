import Foundation
import Metal
import PlanetCore
import PlanetRender

/// Renders a few reference views through the bundled renderer and shaders.
enum SelfTest {
    @MainActor
    static func run(outputDir: URL) {
        try? FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)
        var report = ""
        guard let device = MTLCreateSystemDefaultDevice() else { return }
        for (fab, altKm) in [("FAC", 9000.0), ("FAC", 12.0), ("JDC", 600.0), ("EBA", 4000.0)] {
            do {
                let r = try PlanetRenderer(device: device, spec: PlanetSpec.preset(FABCode(fab)!))
                try r.prepareOffscreen()
                r.spinSpeed = 0
                r.camera.altitude = altKm / r.spec.radiusKm
                r.camera.yaw = 1.3; r.camera.pitch = 0.3
                r.camera.horizonTilt = altKm < 50 ? 1 : 0
                let name = "\(fab)-\(Int(altKm))km"
                try r.capturePNG(to: outputDir.appendingPathComponent("\(name).png"), width: 1920, height: 1200)
                let ms = try r.benchmark(width: 2560, height: 1600, frames: 20)
                report += String(format: "%@ patches=%d gpu=%.1fms (%.0f fps at 2560x1600)\n", name, r.patchCount, ms, 1000 / ms)
            } catch {
                report += "\(fab): \(error)\n"
            }
        }
        try? report.write(to: outputDir.appendingPathComponent("report.txt"), atomically: true, encoding: .utf8)
    }
}
