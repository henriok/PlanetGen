import Foundation
import ImageIO
import Metal
import SwiftUI
import PlanetCore
@_spi(Diagnostics) import PlanetRender
import simd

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
            for failure in StellarFixtures.check(try .bundled) {
                report += "Stellar contract: \(failure)\n"
            }
            let sol = PlanetSystem.sol
            if sol.starId != "Sol" { report += "Canonical Sol star id validation failed\n" }
            let pluto = PlanetSystem.plutoCharon
            try pluto.validateHierarchy()
            let plutoDocument = PlanetSystemDocument(system: pluto)
            if try PlanetSystemDocument.decode(plutoDocument.encoded()).system != pluto {
                report += "Hierarchical system document round-trip failed\n"
            }
            let names = Set(sol.bodies.map { $0.spec.name })
            if names != Set(["Mercury", "Venus", "Earth", "Mars", "Jupiter", "Saturn", "Uranus", "Neptune"]) {
                report += "Sol catalogue validation failed\n"
            }
            // Check radial order in 3D, not projected screen distance: perspective
            // can make an outer planet appear closer to the star on screen.
            let expectedOrder = ["mercury", "venus", "earth", "mars", "jupiter", "saturn", "uranus", "neptune"]
            let orderedBodies = sol.bodies.sorted { $0.orbitAU < $1.orbitAU }
            if orderedBodies.map(\.id) != expectedOrder {
                report += "Sol semi-major-axis order validation failed\n"
            }
            var orbitReport = "Sol orbit diagnostics (physical AU and schematic 3D scene radius)\n"
            for years in [0.0, 0.01, 0.1, 1.0, 10.0, 100.0, 1000.0] {
                var previousPhysical = 0.0
                var previousDisplay = 0.0
                for body in orderedBodies {
                    let physical = Orbit.distanceAU(of: body, in: sol, years: years)
                    let display = simd_length(SystemLayout.position(of: body, in: sol, years: years))
                    let periapsis = body.orbitAU * (1 - body.eccentricity)
                    let apoapsis = body.orbitAU * (1 + body.eccentricity)
                    if !physical.isFinite || physical < periapsis - 1e-9 || physical > apoapsis + 1e-9 ||
                        physical <= previousPhysical || !display.isFinite || display <= previousDisplay ||
                        abs(display - SystemLayout.orbitRadius(au: physical)) > 1e-9 {
                        report += "Sol orbit validation failed: \(body.id) at \(years) years\n"
                    }
                    orbitReport += String(format: "t=%.2f id=%@ a=%.6f AU distance=%.6f AU sceneRadius=%.6f\n",
                                          years, body.id, body.orbitAU, physical, display)
                    previousPhysical = physical
                    previousDisplay = display
                }
            }
            try orbitReport.write(to: outputDir.appendingPathComponent("orbits.txt"), atomically: true, encoding: .utf8)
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
            if systemEditor.isDirty { report += "New system unexpectedly dirty\n" }
            systemEditor.focus(body: 0)
            systemEditor.speed = 0.1
            systemEditor.showOrbits = false
            if systemEditor.isDirty { report += "System presentation controls changed dirty state\n" }
            let originalBodies = systemEditor.system.bodies
            try systemEditor.updateStar(temperature: 4200, radius: 0.7, mass: 0.8,
                                        luminosity: 0.4, spectralClass: "K5V")
            if systemEditor.system.bodies != originalBodies ||
                systemEditor.system.starTemperatureK != 4200 ||
                systemEditor.system.starLuminositySolar != 0.4 {
                report += "Star editor preservation validation failed\n"
            }
            if !systemEditor.isDirty || systemEditor.documentURL != nil {
                report += "System edit dirty-state validation failed\n"
            }
            let saveURL = outputDir.appendingPathComponent("edited.planetsystem")
            try systemEditor.write(to: saveURL)
            let savedDocument = try PlanetSystemDocument.decode(Data(contentsOf: saveURL))
            if systemEditor.isDirty || systemEditor.documentURL != saveURL ||
                savedDocument.system != systemEditor.system {
                report += "System save baseline validation failed\n"
            }
            try systemEditor.updateStar(temperature: 4300, radius: 0.7, mass: 0.8,
                                        luminosity: 0.4, spectralClass: "K5V")
            let baseline = systemEditor.savedSystem
            do {
                try systemEditor.write(to: outputDir.appendingPathComponent("missing-directory/system.planetsystem"))
                report += "System write to missing directory unexpectedly succeeded\n"
            } catch {
                if !systemEditor.isDirty || systemEditor.savedSystem != baseline || systemEditor.documentURL != saveURL {
                    report += "Failed system save changed baseline\n"
                }
            }
            _ = systemEditor.load(baseline)
            if systemEditor.isDirty { report += "System baseline restoration failed\n" }
            let validSystem = systemEditor.system
            for invalid in [Double.nan, Double.infinity, -1, 0, 1e100, 1e-100, 20, 10_000_000] {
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
            let modelInput = StellarInput.mainSequenceMass(massSolar: 0.8)
            let modelStar = try StellarModel.resolve(stage: .mainSequence, input: modelInput)
            let bodiesBeforeModel = systemEditor.system.bodies
            try systemEditor.updateStar(modelStar, input: modelInput, spectralClass: "Observed label")
            if systemEditor.system.bodies != bodiesBeforeModel ||
                systemEditor.system.starProvenance?.input != modelInput ||
                systemEditor.system.spectralClass != "Observed label" {
                report += "Modelled star preservation validation failed\n"
            }
            if try systemEditor.system.starProvenance?.recompute() != modelStar {
                report += "Modelled star provenance validation failed\n"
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
        // Black hole examples: the shadow stays dark, the disk and the lensed companion add light.
        do {
            func luminance(_ image: CGImage) -> [Double] {
                let w = image.width, h = image.height
                var px = [UInt8](repeating: 0, count: w * h * 4)
                let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
                return (0..<(w * h)).map { i in
                    0.2126 * Double(px[i * 4]) + 0.7152 * Double(px[i * 4 + 1]) + 0.0722 * Double(px[i * 4 + 2])
                }
            }
            func centreAndMean(_ image: CGImage) -> (Double, Double) {
                let w = image.width, h = image.height, l = luminance(image)
                let half = min(w, h) / 40
                var centre = 0.0, n = 0
                for y in (h / 2 - half)..<(h / 2 + half) { for x in (w / 2 - half)..<(w / 2 + half) { centre += l[y * w + x]; n += 1 } }
                return (centre / Double(max(n, 1)), l.reduce(0, +) / Double(max(l.count, 1)))
            }
            let bh = try BlackHoleRenderer(device: device)
            var means: [BlackHoleExample: Double] = [:]
            for example in BlackHoleExample.allCases {
                example.apply(to: bh)
                bh.presentation = .off
                let image = try bh.capture(width: 640, height: 400)
                let (centre, mean) = centreAndMean(image)
                means[example] = mean
                if example == .isolated && centre > 3 { report += "Black hole shadow is not dark (\(centre))\n" }
                if let dest = CGImageDestinationCreateWithURL(
                    outputDir.appendingPathComponent("bh-\(example).png") as CFURL, "public.png" as CFString, 1, nil) {
                    CGImageDestinationAddImage(dest, image, nil)
                    CGImageDestinationFinalize(dest)
                }
            }
            if (means[.accretionDisk] ?? 0) < (means[.isolated] ?? 0) * 1.5 {
                report += "Black hole accretion disk adds too little light\n"
            }
            BlackHoleExample.companion.apply(to: bh)
            bh.presentation = .off
            let with = try bh.capture(width: 320, height: 200)
            bh.companion?.enabled = false
            let without = try bh.capture(width: 320, height: 200)
            // Same measure as PlanetKit's own test: pixels that only the companion lights up.
            let newlyBright = zip(luminance(with), luminance(without)).filter { $0 > 140 && $1 < 90 }.count
            if newlyBright <= 50 {
                report += "Black hole companion is not lensed into view (\(newlyBright) new bright pixels)\n"
            }
            // Switching examples leaves nothing over from the previous one.
            BlackHoleExample.companion.apply(to: bh)
            BlackHoleExample.isolated.apply(to: bh)
            if bh.system != BlackHoleExample.isolated.system || bh.companion != nil || bh.massSolar != 10 {
                report += "Black hole example switch kept state from the previous example\n"
            }
            // The companion example holds its lensing alignment in a live view.
            BlackHoleExample.companion.apply(to: bh)
            let before = bh.companionPosition
            bh.advance(dt: 30)
            if before == nil || bh.companionPosition != before {
                report += "Black hole companion moved while the orbit is paused\n"
            }
            bh.orbitTimeScale = 1
            bh.advance(dt: 5)
            if bh.companionPosition == before { report += "Black hole companion orbit does not run\n" }
            // Black hole systems survive a .planetsystem round trip as version 3.
            let gaia = PlanetSystem.gaiaBH1
            let gaiaDocument = PlanetSystemDocument(system: gaia)
            let gaiaDecoded = try PlanetSystemDocument.decode(gaiaDocument.encoded()).system
            if gaiaDocument.version != 3 || gaiaDecoded != gaia {
                report += "Black hole system document round-trip failed\n"
            }
            if PlanetSystemDocument(system: .sol).version != 1 {
                report += "System without a black hole no longer writes version 1\n"
            }
        } catch {
            report += "Black hole examples failed: \(error)\n"
        }
        do {
            try systemExtrasChecks(device: device, outputDir: outputDir, report: &report)
            try stellarObjectChecks(device: device, outputDir: outputDir, report: &report)
            try formatChecks(outputDir: outputDir, report: &report)
        } catch {
            report += "System extras failed: \(error)\n"
        }
        do {
            try placesChecks(outputDir: outputDir, report: &report)
            accessibilityChecks(report: &report)
        } catch {
            report += "Places failed: \(error)\n"
        }
        do {
            try surfaceViewChecks(outputDir: outputDir, report: &report)
        } catch {
            report += "Surface view failed: \(error)\n"
        }
        if ProcessInfo.processInfo.environment["PLANETGEN_GLOW_DIAGNOSTICS"] == "1" {
            do {
                var spec = PlanetSpec.preset(FABCode("TFA")!)
                spec.aurora = 0
                let renderer = try PlanetRenderer(device: device, spec: spec)
                try renderer.prepareOffscreen()
                renderer.spinSpeed = 0
                renderer.camera.altitude = 366298.0 / spec.radiusKm
                renderer.camera.horizonTilt = 1
                renderer.camera.yaw = atan2(0.35, 1.0) + .pi
                renderer.camera.pitch = -0.14 + 0.09
                for (name, presentation, skipped) in [
                    ("standard", PresentationSettings.standard, Set<RenderPass>()),
                    ("no-bloom", PresentationSettings.off, Set<RenderPass>()),
                    ("no-sun", PresentationSettings.standard, Set<RenderPass>([.sun])),
                    ("no-atmosphere", PresentationSettings.standard, Set<RenderPass>([.atmosphere]))
                ] {
                    renderer.presentation = presentation
                    renderer.skippedPasses = skipped
                    try renderer.capturePNG(to: outputDir.appendingPathComponent("glow-\(name).png"), width: 1280, height: 800)
                }
            } catch { report += "Glow diagnostic capture failed: \(error)\n" }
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
                // Full resolution is information; the floor applies at the adaptive
                // view's lowest scale (AdaptiveMTKView.minScale), the worst case a user sees (#43).
                report += String(format: "info %@ patches=%d full-res %.1fms (%.0f fps at 2560x1600)\n", name, r.patchCount, ms, 1000 / ms)
                let w = Int(2560 * AdaptiveMTKView.minScale), h = Int(1600 * AdaptiveMTKView.minScale)
                let floorMs = try r.benchmark(width: w, height: h, frames: 20)
                report += String(format: "%@ adaptive gpu=%.1fms (%.0f fps at %dx%d)\n", name, floorMs, 1000 / floorMs, w, h)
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
        goldenChecks(outputDir: outputDir, report: &report)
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
        // The first-run sheet and an empty state, light and dark (#51).
        for (name, scheme) in [("light", ColorScheme.light), ("dark", .dark)] {
            let views: [(String, AnyView)] = [
                ("welcome", AnyView(WelcomeSheet(nav: AppNavigation()))),
                ("no-metal", AnyView(ViewUnavailable.noMetal("The planet").frame(width: 600, height: 360)))]
            for (kind, v) in views {
                let r = ImageRenderer(content: v.background(scheme == .dark ? Color(white: 0.15) : .white)
                    .environment(\.colorScheme, scheme))
                r.scale = 1
                guard let img = r.cgImage,
                      let dest = CGImageDestinationCreateWithURL(outputDir.appendingPathComponent("\(kind)-\(name).png") as CFURL,
                                                                 "public.png" as CFString, 1, nil) else { continue }
                CGImageDestinationAddImage(dest, img, nil)
                CGImageDestinationFinalize(dest)
            }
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
                let image = try r.capture(width: size, height: size, maxFrames: 120)
                let url = outputDir.appendingPathComponent("help-\(item.id).jpg")
                guard let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.jpeg" as CFString, 1, nil) else { continue }
                CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: 0.82] as CFDictionary)
                CGImageDestinationFinalize(dest)
            } catch {
                NSLog("PlanetGen help image %@ failed: %@", item.id, String(describing: error))
            }
        }
        renderViewImages(device: device, outputDir: outputDir)
    }

    /// Wide 16:10 pictures of the other views for the Help pages: `help-v-<name>.jpg`.
    @MainActor
    static func renderViewImages(device: MTLDevice, outputDir: URL, width: Int = 720, height: Int = 450) {
        func write(_ image: CGImage, _ name: String) {
            let url = outputDir.appendingPathComponent("help-v-\(name).jpg")
            guard let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.jpeg" as CFString, 1, nil) else { return }
            CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: 0.8] as CFDictionary)
            CGImageDestinationFinalize(dest)
        }
        do {
            // Star system: Sol with belts and the habitable zone, from above at an angle.
            let system = SystemModel()
            system.loadSample(SystemSample.solWithBelts.system)
            system.showHabitableZone = true
            if let r = system.renderer {
                r.camera.pitch = 1.0
                write(try r.captureTimed(width: width, height: height, frames: 4).image, "system")
            }
            // Star close-up in all three styles.
            let star = StarCloseUpModel()
            star.show(.sol)
            if let sr = star.renderer {
                for style in StarRenderStyle.allCases {
                    star.style = style
                    write(try sr.capture(width: width, height: height), "star-\(style.rawValue)")
                }
            }
            // Black holes: disk and lensed companion.
            let bh = BlackHoleModel()
            if let br = bh.renderer {
                for example in [BlackHoleExample.accretionDisk, .companion, .rocheOverflow] {
                    bh.example = example
                    write(try br.capture(width: width, height: height), "bh-\(example)")
                }
            }
            // Stellar objects: one of each kind.
            let ns = try NeutronStarRenderer(device: device)
            ns.apply(.velaPulsar)
            write(try ns.capture(width: width, height: height), "so-pulsar")
            let cb = try CloseBinaryRenderer(device: device)
            cb.apply(.betaLyrae)
            write(try cb.capture(width: width, height: height), "so-binary")
            // PLANETGEN_BINARY_SHOTS=1: every close binary, close up and at two phases (issue reports).
            if ProcessInfo.processInfo.environment["PLANETGEN_BINARY_SHOTS"] == "1" {
                for e in StellarObjectExample.examples(of: .closeBinary) {
                    let safe = e.name.filter { $0.isLetter || $0.isNumber }
                    for (pitch, distance, tag) in [(0.35, 3.6, "app"), (0.0, 2.2, "edge")] {
                        cb.apply(e.system); cb.yaw = 0; cb.pitch = pitch; cb.distance = distance
                        write(try cb.capture(width: 1425, height: 845), "cb-\(safe)-\(tag)")
                    }
                }
            }
            let neb = try NebulaRenderer(device: device)
            neb.apply(.ringNebula)
            write(try neb.capture(width: width, height: height), "so-nebula")
            let disk = try ProtoplanetaryDiskRenderer(device: device)
            disk.apply(.hlTauri)
            write(try disk.capture(width: width, height: height), "so-disk")
            // Comets in the inner system.
            system.loadSample(SystemSample.solWithComets.system)
            system.showHabitableZone = false
            if let r = system.renderer {
                r.camera.pitch = 0.9
                r.years = 0
                write(try r.captureTimed(width: width, height: height, frames: 4).image, "comets")
            }
            // Planet: standing on the surface at sunset, the map and a visited place.
            let planet = PlanetModel(fab: "FAC")
            if let r = planet.renderer {
                r.globalLayerSynchronous = true
                planet.apply(PlanetSpec.preset(FABCode("FAC")!, seed: 0xA71A5))
                try r.prepareOffscreen()
                planet.spin = false
                r.camera.yaw = 1.3; r.camera.pitch = 0.3
                if let place = planet.pointsOfInterest.first(where: { $0.kind == .summit }) {
                    planet.visit(place)
                    r.camera.altitude = 0.35
                    write(try r.capture(width: width, height: height, maxFrames: 120), "places")
                }
                planet.land(animated: false)
                var c = planet.standing!; c.pitchDeg = 4; planet.setStandingCamera(c)
                planet.setSurfaceSun(altitudeDeg: 4)
                write(try r.capture(width: width, height: height, maxFrames: 120), "surface")
                planet.returnToOrbit(animated: false)
                if let map = planet.albedoMapImage(width: width) { write(map, "map") }
            }
        } catch {
            NSLog("PlanetGen help view images failed: %@", String(describing: error))
        }
    }
}
