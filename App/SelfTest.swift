import Foundation
import ImageIO
import Metal
import SwiftUI
import PlanetCore
import PlanetRender

/// Renders a few reference views through the bundled renderer and shaders.
enum SelfTest {
    @MainActor
    static func run(outputDir: URL) {
        try? FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)
        var report = ""
        var profile = ""
        guard let device = MTLCreateSystemDefaultDevice() else { return }
        // Public builds must contain only the bundled calibration and example bodies.
        if Set(Catalogue.systems) != Set(["Sol", "Protoplanets"]) ||
            ["Earth", "Moon", "Proto-Earth", "Proto-Jupiter"].contains(where: { Catalogue.entry(named: $0) == nil }) {
            report += "Public catalogue validation failed\n"
        }
        do {
            let failures = RenderContractFixtures.check(try .bundled)
            for failure in failures { report += "Render contract: \(failure)\n" }
            let sol = PlanetSystem.sol
            let names = Set(sol.bodies.map { $0.spec.name })
            if names != Set(["Mercury", "Venus", "Earth", "Mars", "Jupiter", "Saturn", "Uranus", "Neptune"]) {
                report += "Sol catalogue validation failed\n"
            }
            if let earth = Catalogue.entry(named: "Earth") {
                let editor = PlanetModel()
                editor.load(entry: earth)
                let expectedSeed = PlanetSeed.derive(starId: PlanetSystem.solStarId, bodyId: "earth")
                if editor.spec.seed != expectedSeed {
                    report += "Catalogue selection seed validation failed\n"
                }
                var custom = editor.spec
                custom.seed = 42
                editor.apply(custom)
                editor.revertToPreset()
                if editor.spec.seed != 42 {
                    report += "Revert seed preservation failed\n"
                }
            }
            let systemEditor = SystemModel()
            let originalBodies = systemEditor.system.bodies
            try systemEditor.updateStar(temperature: 4200, radius: 0.7, mass: 0.8,
                                        luminosity: 0.4, spectralClass: "K5V")
            if systemEditor.system.bodies != originalBodies ||
                systemEditor.system.starTemperatureK != 4200 ||
                systemEditor.system.starLuminositySolar != 0.4 {
                report += "Star editor preservation validation failed\n"
            }
            let validSystem = systemEditor.system
            for invalid in [Double.nan, Double.infinity, -1, 0, 1e100, 1e-100] {
                do {
                    try systemEditor.updateStar(temperature: invalid, radius: 1, mass: 1,
                                                luminosity: 1, spectralClass: "")
                    report += "Invalid star value accepted\n"
                } catch {
                    if systemEditor.system != validSystem {
                        report += "Invalid star edit changed system\n"
                    }
                }
            }
            let editedDocument = PlanetSystemDocument(system: systemEditor.system)
            if try PlanetSystemDocument.decode(editedDocument.encoded()).system != systemEditor.system {
                report += "Star editor document round-trip failed\n"
            }
            let document = PlanetSystemDocument(system: sol)
            if try PlanetSystemDocument.decode(document.encoded()).system != sol {
                report += "System document round-trip failed\n"
            }
        } catch {
            report += "Render contract validation failed: \(error)\n"
        }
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
                // PLANETGEN_PROFILE=1: cost of each pass = full frame minus frame without it.
                if ProcessInfo.processInfo.environment["PLANETGEN_PROFILE"] == "1" {
                    // Minimum over rounds filters out other GPU users (an open app window).
                    func best() throws -> Double {
                        try (0..<5).map { _ in try r.benchmark(width: 2560, height: 1600, frames: 10) }.min()!
                    }
                    let full = try best()
                    var parts: [String] = [String(format: "full %.1f", full)]
                    for pass in RenderPass.allCases {
                        r.skippedPasses = [pass]
                        parts.append(String(format: "%@ %.1f", pass.rawValue, full - (try best())))
                    }
                    r.skippedPasses = []
                    // Same geometry at a quarter of the pixels: separates vertex from fragment cost.
                    let ppc = r.pixelsPerCell
                    r.pixelsPerCell = ppc / 2
                    let quarter = try (0..<5).map { _ in try r.benchmark(width: 1280, height: 800, frames: 10) }.min()!
                    r.pixelsPerCell = ppc
                    parts.append(String(format: "quarter-pixels %.1f (patches %d)", quarter, r.patchCount))
                    profile += "\(name): " + parts.joined(separator: ", ") + " ms\n"
                }
            } catch {
                report += "\(fab): \(error)\n"
            }
        }
        try? report.write(to: outputDir.appendingPathComponent("report.txt"), atomically: true, encoding: .utf8)
        if !profile.isEmpty {
            try? profile.write(to: outputDir.appendingPathComponent("profile.txt"), atomically: true, encoding: .utf8)
        }
    }

    /// Renders each Help page to a PNG (layout check without screen recording).
    @MainActor
    static func renderHelpPages(outputDir: URL) {
        try? FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)
        for page in HelpView.Page.allCases {
            let view = VStack(alignment: .leading, spacing: 18) { HelpView.content(for: page) }
                .frame(width: 760, alignment: .leading).padding(28)
                .background(Color(white: 0.12)).environment(\.colorScheme, .dark)
            let r = ImageRenderer(content: view)
            r.scale = 1
            guard let img = r.cgImage else { continue }
            let url = outputDir.appendingPathComponent("page-\(HelpView.Page.allCases.firstIndex(of: page)!).png")
            guard let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else { continue }
            CGImageDestinationAddImage(dest, img, nil)
            CGImageDestinationFinalize(dest)
        }
    }

    /// Renders the Help window illustrations (scripts/help-images.sh):
    /// one square JPEG per entry in `HelpIllustrations.all`.
    @MainActor
    static func renderHelpImages(outputDir: URL, size: Int = 360) {
        try? FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)
        guard let device = MTLCreateSystemDefaultDevice() else { return }
        for item in HelpIllustrations.all {
            let spec = item.spec
            do {
                let r = try PlanetRenderer(device: device, spec: spec)
                r.globalLayerSynchronous = true
                try r.prepareOffscreen()
                r.spinSpeed = 0
                // Whole disc with a margin (50° FOV): distance 2.8 radii; rings need more.
                r.camera.altitude = spec.hasRings ? Double(spec.ringOuterRadii) * 1.8 : 1.8
                r.camera.yaw = 0.75
                r.camera.pitch = spec.hasRings ? 0.35 : 0.2
                let image = try r.captureImage(width: size, height: size, maxFrames: 120)
                let url = outputDir.appendingPathComponent("help-\(item.id).jpg")
                guard let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.jpeg" as CFString, 1, nil) else { continue }
                CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: 0.82] as CFDictionary)
                CGImageDestinationFinalize(dest)
            } catch {
                NSLog("PlanetGen help image %@ failed: %@", item.id, String(describing: error))
            }
        }
    }
}
