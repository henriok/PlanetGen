import AppKit
import CoreGraphics
import Foundation
import Metal
import PlanetCore
import PlanetForge
import PlanetRender
import simd
import SwiftUI
import UpgradeKit

/// PlanetKit 0.11–0.13 features: belts, habitable zone, variable stars,
/// star close-up and the coupled black hole examples.
extension SelfTest {
    @MainActor
    static func systemExtrasChecks(device: MTLDevice, outputDir: URL, report: inout String) throws {
        func meanLuminance(_ image: CGImage) -> Double {
            let w = image.width, h = image.height
            var px = [UInt8](repeating: 0, count: w * h * 4)
            let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            var sum = 0.0
            for i in 0..<(w * h) { sum += 0.2126 * Double(px[i * 4]) + 0.7152 * Double(px[i * 4 + 1]) + 0.0722 * Double(px[i * 4 + 2]) }
            return sum / Double(w * h)
        }

        // Belts and variability survive saving, through the app's own write path.
        let model = SystemModel()
        for sample in SystemSample.allCases {
            model.loadSample(sample.system)
            if model.system != sample.system { report += "System sample \(sample.rawValue) did not load\n"; continue }
            let url = outputDir.appendingPathComponent("sample.planetsystem")
            try model.write(to: url)
            let back = try PlanetSystemDocument.decode(Data(contentsOf: url)).system
            if back != sample.system || back.belts != sample.system.belts || back.variability != sample.system.variability {
                report += "System sample \(sample.rawValue) did not round-trip\n"
            }
        }
        if PlanetSystemDocument(system: .solWithBelts).version != 1 || PlanetSystemDocument(system: .algol).version != 1 {
            report += "Belts or variability changed the file version\n"
        }

        // Hover: belt under the cursor, habitable zone only when shown, bodies first.
        guard let r = model.renderer else { return }
        model.loadSample(.solWithBelts)
        let size = CGSize(width: 1280, height: 800)
        r.camera.pitch = 1.2
        var beltHit = false, zoneHit = false, zoneHidden = true
        for y in stride(from: 0.0, to: size.height, by: 20) {
            for x in stride(from: 0.0, to: size.width, by: 20) {
                let p = CGPoint(x: x, y: y)
                if r.body(at: p, viewSize: size) != nil { continue }
                if let label = r.hoverLabel(at: p, viewSize: size), label.hasPrefix("Main belt") { beltHit = true }
                if r.isInHabitableZone(at: p, viewSize: size) { zoneHidden = false }
            }
        }
        model.showHabitableZone = true
        for y in stride(from: 0.0, to: size.height, by: 10) {
            for x in stride(from: 0.0, to: size.width, by: 10) where r.body(at: CGPoint(x: x, y: y), viewSize: size) == nil {
                if r.hoverLabel(at: CGPoint(x: x, y: y), viewSize: size)?.contains("abitable zone") == true { zoneHit = true }
            }
        }
        if !beltHit { report += "Hover label never found the main belt\n" }
        if !zoneHidden { report += "Habitable zone picked while hidden\n" }
        if !zoneHit { report += "Hover label never found the habitable zone\n" }
        if let earth = model.system.bodies.first(where: { $0.id == "earth" }), model.system.habitability(of: earth) < 1 {
            report += "Earth not in the conservative habitable zone\n"
        }
        try r.capturePNG(to: outputDir.appendingPathComponent("system-belts-hz.png"), width: 1280, height: 800)
        model.showHabitableZone = false

        // Variable star: the light curve varies and the renderer's clock moves the state.
        model.loadSample(.deltaCephei)
        if let v = model.system.variability {
            let curve = v.lightCurve(samples: 64)
            if (curve.max() ?? 0) / max(curve.min() ?? 1, 1e-9) < 1.3 { report += "δ Cephei light curve too flat\n" }
            r.variabilityTime = 0
            let a = r.starState?.luminosity
            r.variabilityTime = v.displayCycleSeconds * 0.5
            if a == r.starState?.luminosity { report += "Variable star state does not follow its clock\n" }
        } else { report += "δ Cephei has no variability\n" }

        // PlanetKit 0.15: habitable rings off (the list marks planets), Algol's
        // eclipse depends on the viewing direction, barycentre focus.
        if r.showsHabitableMarkers { report += "Habitable-zone rings still drawn around planets\n" }
        if r.showsSmallBodyMarkers { report += "Small-body rings still drawn in the system view\n" }
        model.loadSample(.algol)
        if let v = model.system.variability {
            let t = Double(model.system.starTemperatureK)
            let edgeOn = v.lightCurve(samples: 96, viewDirection: StarVariability.observerDirection, primaryTemperatureK: t)
            let pole = v.lightCurve(samples: 96, viewDirection: SIMD3(0, 1, 0), primaryTemperatureK: t)
            if (edgeOn.min() ?? 1) > 0.6 { report += "Algol shows no eclipse edge-on\n" }
            if (pole.max() ?? 1) - (pole.min() ?? 0) > 0.05 { report += "Algol eclipses seen pole-on\n" }
        }
        model.loadSample(.plutoCharon)
        if let bc = model.system.barycentres.first {
            model.focus(.barycentre(bc.id))
            if r.focusTarget != .barycentre(bc.id) || model.focusedBarycentre != bc.id || model.focused != nil {
                report += "Barycentre focus not applied\n"
            }
            model.focus(body: 0)
            if model.focusedBarycentre != nil || r.focusTarget != .body(0) { report += "Body focus did not clear the barycentre\n" }
            model.focus(SystemFocus?.none)
        } else { report += "Pluto–Charon has no barycentre\n" }

        // Star close-up: the Sun is bright, a radiative A star has no spots, Algol shows its eclipse.
        let star = StarCloseUpModel()
        guard let sr = star.renderer else { return }
        star.show(.sol)
        for style in StarRenderStyle.allCases {
            star.style = style
            if sr.style != style { report += "Star style \(style.rawValue) not applied\n" }
            let shot = try sr.capture(width: 480, height: 300)
            if meanLuminance(shot) < 20 { report += String(format: "Star close-up (%@) too dark (%.0f)\n", style.rawValue, meanLuminance(shot)) }
            try sr.capturePNG(to: outputDir.appendingPathComponent("star-sol-\(style.rawValue).png"), width: 1280, height: 800)
        }
        star.style = .cinematic
        let sun = try sr.capture(width: 480, height: 300)
        try sr.capturePNG(to: outputDir.appendingPathComponent("star-sol.png"), width: 1280, height: 800)
        if meanLuminance(sun) < 20 { report += String(format: "Star close-up too dark (%.0f)\n", meanLuminance(sun)) }
        if !sr.surface.convective { report += "Sun close-up is not convective\n" }
        star.show(.vega)
        if sr.surface.convective { report += "Vega close-up has granulation\n" }
        star.show(.algol)
        if sr.camera.distanceRadii < (PlanetSystem.algol.variability?.separationRadii ?? 0) * 2.9 {
            report += "Algol close-up camera inside the companion's orbit\n"
        }
        try sr.capturePNG(to: outputDir.appendingPathComponent("star-algol.png"), width: 1280, height: 800)

        // Black holes: new examples load, orbit by default, and the fast mode is cheaper.
        let bh = BlackHoleModel()
        guard let br = bh.renderer else { return }
        for example in [BlackHoleExample.cygnusX1, .rocheOverflow] {
            bh.example = example
            if br.companion == nil || !bh.orbitRunning || br.orbitTimeScale != 1 {
                report += "Black hole example \(example.rawValue) not set up\n"
            }
            try br.capturePNG(to: outputDir.appendingPathComponent("bh-\(example).png"), width: 960, height: 600)
        }
        if br.system.streamPath().isEmpty { report += "Roche-lobe overflow example has no stream\n" }
        bh.fastQuality = true
        if br.quality != .fast { report += "Fast black hole quality not applied\n" }
        bh.example = .accretionDisk
        if br.quality != .fast { report += "Black hole quality lost on preset change\n" }
        bh.fastQuality = false

        try documentChecks(model: model, outputDir: outputDir, report: &report)

        // One window: every view and its inspector render, and the mode persists.
        let nav = AppNavigation()
        let saved = nav.mode
        let planet = PlanetModel()
        let stellar = StellarObjectModel()
        for mode in AppMode.allCases {
            nav.mode = mode
            if AppNavigation().mode != mode { report += "View \(mode.title) not remembered\n" }
            let view = ContentView(nav: nav, model: planet, systemModel: model, starModel: star, blackHoleModel: bh,
                                   stellarModel: stellar)
                .environmentObject(Updater())
                .frame(width: 1400, height: 900)
            let host = NSHostingView(rootView: view)
            host.frame = CGRect(x: 0, y: 0, width: 1400, height: 900)
            host.layoutSubtreeIfNeeded()
            if host.fittingSize.width <= 0 { report += "View \(mode.title) has no layout\n" }
        }
        if Set(AppMode.allCases.map(\.shortcut)).count != AppMode.allCases.count { report += "View shortcuts collide\n" }
        nav.mode = saved
    }

    /// Sol with Pluto, PlanetForge systems and opening files the way Finder does (#4).
    @MainActor
    static func documentChecks(model: SystemModel, outputDir: URL, report: inout String) throws {
        // Default Sol: eight planets plus Pluto–Charon and the large moons; PlanetKit's own Sol stays eight.
        let sol = SystemSample.sol.system
        try sol.validateHierarchy()
        let pluto = PlanetSystem.plutoCharon
        let planetsOnly = sol.bodies.filter { $0.parentId == nil }.map { var b = $0; b.massKg = nil; return b }
        if PlanetSystem.sol.bodies.count != 8 || planetsOnly != PlanetSystem.sol.bodies
            || !pluto.bodies.allSatisfy(sol.bodies.contains) || sol.barycentres != pluto.barycentres || sol.starId != "Sol" {
            report += "Sol sample does not hold the planets plus Pluto–Charon\n"
        }
        // A handful of large moons per planet, each drawn from its FAB class.
        let moonsOf = { (host: String) in sol.bodies.filter { $0.parentId == host }.map(\.spec.name) }
        let expected: [String: [String]] = [
            "earth": ["Moon"], "mars": ["Phobos", "Deimos"], "jupiter": ["Io", "Europa", "Ganymede", "Callisto"],
            "saturn": ["Titan"], "uranus": ["Miranda", "Ariel", "Umbriel", "Titania", "Oberon"], "neptune": ["Triton"]
        ]
        for (host, names) in expected where moonsOf(host) != names {
            report += "Sol: \(host) has moons \(moonsOf(host)), expected \(names)\n"
        }
        for m in sol.bodies where m.orbitKm != nil && m.parentId != "pluto-charon" {
            if let host = sol.bodies.first(where: { $0.id == m.parentId }), host.spec.radiusKm * 1.5 > m.orbitKm! {
                report += "Sol: \(m.spec.name) orbits inside its host\n"
            }
            if m.spec.population > 0 { report += "Sol: \(m.spec.name) is inhabited\n" }
        }
        if let titan = sol.bodies.first(where: { $0.id == "titan" }), titan.spec.fab.description != "BGA" || titan.spec.haze < 0.5 {
            report += "Sol: Titan is not drawn as its catalogue entry\n"
        }
        if let triton = sol.bodies.first(where: { $0.id == "triton" }), triton.inclinationDeg <= 90 {
            report += "Sol: Triton is not retrograde\n"
        }
        for host in expected.keys {
            if let p = try? sol.orbitPeriodYears(ofId: moonsOf(host).first.map(SystemBody.slug) ?? ""), !(p.years > 0) {
                report += "Sol: \(host)'s moons have no period\n"
            }
        }
        // The Moon: about 27.3 days.
        if let p = try? sol.orbitPeriodYears(ofId: "moon").years, abs(p * 365.25 - 27.3) > 0.5 {
            report += String(format: "Sol: the Moon's period is %.1f days\n", p * 365.25)
        }
        if let r = model.renderer {
            model.loadSample(sol)
            r.frameSystem()
            try r.capturePNG(to: outputDir.appendingPathComponent("system-sol.png"), width: 1280, height: 800)
            for host in ["jupiter", "uranus", "earth"] {
                if let i = model.system.bodies.firstIndex(where: { $0.id == host }) {
                    // Frame the host's outermost moon orbit.
                    let reach = model.system.bodies.filter { $0.parentId == host }
                        .map { simd_length(SystemLayout.localOffset(ofId: $0.id, in: model.system, years: 0)) }.max() ?? 1
                    r.focus(on: .body(i), distance: reach * 2.6)
                    r.camera.pitch = 0.55
                    r.advance(dt: 2)
                    try r.capturePNG(to: outputDir.appendingPathComponent("system-moons-\(host).png"), width: 1280, height: 800)
                }
            }
        }
        if SystemModel().system != sol { report += "Default system is not Sol with Pluto\n" }
        let belts = SystemSample.solWithBelts.system
        if belts.belts.isEmpty || !belts.bodies.contains(where: { $0.id == "pluto" }) {
            report += "Sol with belts lost Pluto or its belts\n"
        }
        if PlanetSystemDocument(system: sol).version != 2 { report += "Sol with Pluto not written as version 2\n" }
        // PlanetKit#98: Pluto is bright, Charon dark grey; both carry named features.
        let pc = PlanetSystem.plutoCharon.bodies
        if pc.count >= 2 {
            let luma = { (c: SIMD3<Float>) in 0.2126 * c.x + 0.7152 * c.y + 0.0722 * c.z }
            if pc[0].spec.features.isEmpty || pc[1].spec.features.isEmpty
                || !pc[0].spec.features.contains(where: { $0.name == "Sputnik Planitia" }) {
                report += "Pluto–Charon lost its named features\n"
            }
            if pc[1].spec.iceCoverage >= pc[0].spec.iceCoverage && luma(pc[1].spec.rockColor) >= luma(pc[0].spec.rockColor) {
                report += "Charon is not darker than Pluto\n"
            }
        }

        // PlanetForge: deterministic, contract seeds, keeps the star, survives saving.
        var form = ForgeStarForm()
        form.name = "Kepler Test"; form.starId = "HIP 12345"
        form.temperatureK = 5200; form.luminositySolar = 0.6; form.massSolar = 0.9; form.spectralClass = "K0V"
        let forged = form.system
        let forge = PlanetForge.forge(form.input)
        if forged != form.system { report += "Forged system is not deterministic\n" }
        if forged.starId != "HIP 12345" || forged.spectralClass != "K0V" || forged.starTemperatureK != 5200 {
            report += "Forged system lost the star\n"
        }
        if forged.bodies.map(\.spec.seed) != forge.planets.map(\.seed) || forged.bodies.map(\.id) != forge.planets.map(\.id) {
            report += "Forged system does not keep PlanetForge ids and seeds\n"
        }
        var empty = ForgeStarForm(); empty.name = " "; empty.starId = ""
        if empty.isValid { report += "Forge form accepts an empty name\n" }
        var cold = ForgeStarForm(); cold.temperatureK = 500
        if cold.isValid { report += "Forge form accepts 500 K\n" }
        if ForgeStarForm(from: forged).effectiveStarId != "HIP 12345" { report += "Forge form does not start from the system's star\n" }
        model.loadSample(forged)
        if model.system != forged || model.isDirty || model.documentURL != nil { report += "Forged system did not load as a new document\n" }

        // Undo and redo: add a body, edit the star, load a sample over the edit.
        model.clearUndo()
        model.focus(nil)
        let added = PlanetSpec.preset(FABCode("FAC")!, seed: 0xBEEF)
        model.insert(added)
        if model.system.bodies.count != forged.bodies.count + 1 || !model.isDirty { report += "Insert did not add a body\n" }
        try model.updateStar(temperature: 4800, radius: 0.8, mass: 0.85, luminosity: 0.3, spectralClass: "K2V")
        let edited = model.system
        if model.undoManager.undoActionName != "Edit Star" { report += "Star edit undo is named '\(model.undoManager.undoActionName)'\n" }
        model.undo()
        if model.system.starTemperatureK != forged.starTemperatureK || model.system.bodies.count != forged.bodies.count + 1 {
            report += "Undo star edit did not restore the star\n"
        }
        model.undo()
        if model.system != forged || model.isDirty { report += "Undo insert did not restore the system\n" }
        model.redo(); model.redo()
        if model.system != edited { report += "Redo did not reapply the edits\n" }
        // Saved first, so the sample load does not ask to discard the edit.
        let undoURL = outputDir.appendingPathComponent("undo.\(PlanetSystemDocument.fileExtension)")
        try model.write(to: undoURL)
        model.loadSample(sol)
        model.undo()
        if model.system != edited || model.documentURL != undoURL || model.isDirty {
            report += "Undo sample load did not bring back the edited file\n"
        }
        model.loadSample(forged)
        // Opening a file by URL (Finder, Dock) through the delegate's path.
        let url = outputDir.appendingPathComponent("forged.\(PlanetSystemDocument.fileExtension)")
        try PlanetSystemDocument(system: forged).write(to: url)
        let planetURL = outputDir.appendingPathComponent("earth.\(PlanetDocument.fileExtension)")
        try PlanetDocument(spec: PlanetSpec.preset(FABCode("FAC")!)).write(to: planetURL)
        let rawURL = outputDir.appendingPathComponent("raw-system.json")
        try JSONEncoder().encode(forged).write(to: rawURL)
        if DocumentKind(url: url) != .system || DocumentKind(url: planetURL) != .planet || DocumentKind(url: rawURL) != .system {
            report += "Document kind detection failed\n"
        }
        if DocumentKind(data: Data("{\"format\":\"other\"}".utf8)) != nil { report += "Unknown JSON detected as a document\n" }
        model.loadSample(sol)
        if !model.open(url) || model.system != forged || model.documentURL != url || model.isDirty {
            report += "Opening a system file by URL failed\n"
        }
        if try SystemModel.readSystem(Data(contentsOf: rawURL)) != forged { report += "Raw system JSON not readable\n" }

        // Shared format (PlanetKit#94): Galaxy Simulator's old files open, and
        // everything in them (features, descriptions, poles, extensions) survives a save.
        if let legacyPath = ProcessInfo.processInfo.environment["PLANETGEN_GS_LEGACY_FIXTURE"] {
            let legacyURL = URL(fileURLWithPath: legacyPath)
            if DocumentKind(url: legacyURL) != .system { report += "Galaxy Simulator file not detected as a system\n" }
            let gs = try SystemModel.readSystem(Data(contentsOf: legacyURL))
            let venus = gs.bodies.first { $0.id == "venus" }
            if gs.bodies.count < 8 || venus?.description == nil || venus?.spec.features.isEmpty != false || gs.starNorthPole == nil {
                report += "Galaxy Simulator file lost descriptions, features or poles\n"
            }
            let roundTrip = outputDir.appendingPathComponent("galaxysimulator-sol.\(PlanetSystemDocument.fileExtension)")
            model.loadSample(gs)
            try model.write(to: roundTrip)
            let back = try SystemModel.readSystem(Data(contentsOf: roundTrip))
            if back != gs { report += "Shared-format system changed on save\n" }
            // Editing one body changes only that body.
            model.loadSample(back)
            if let i = model.system.bodies.firstIndex(where: { $0.id == "venus" }) {
                var spec = model.system.bodies[i].spec
                spec.cloudCoverage = 0.5
                model.focus(body: i)
                model.insert(spec)
                let after = model.system.bodies
                let others = zip(after, back.bodies).enumerated().filter { $0.offset != i }.allSatisfy { $0.element.0 == $0.element.1 }
                if !others || after[i].description != back.bodies[i].description || after[i].spec.features != back.bodies[i].spec.features
                    || after[i].extensions != back.bodies[i].extensions || after[i].id != back.bodies[i].id {
                    report += "Editing Venus changed other bodies or lost its stored data\n"
                }
                // Saved, so the next sample load does not ask to discard the edit.
                try model.write(to: roundTrip)
            }
            print("Galaxy Simulator Sol: \(gs.bodies.count) bodies, \(gs.bodies.reduce(0) { $0 + $1.spec.features.count }) features")
        } else {
            print("PLANETGEN_GS_LEGACY_FIXTURE not set; skipping the Galaxy Simulator file check")
        }

        let delegate = AppDelegate()
        let planet = PlanetModel()
        let nav = AppNavigation()
        let savedMode = nav.mode
        nav.mode = .planet
        model.loadSample(sol)
        // Cold launch: files arrive before the window; they open once it attaches.
        delegate.application(NSApplication.shared, open: [url])
        if model.system != sol { report += "Finder file opened before the window was ready\n" }
        delegate.attach(planet: planet, system: model, nav: nav)
        if model.system != forged || nav.mode != .system { report += "Queued Finder file did not open in the system view\n" }
        delegate.application(NSApplication.shared, open: [planetURL])
        if planet.spec.fab.description != "FAC" || nav.mode != .planet { report += "Finder planet file did not open in the editor\n" }
        nav.mode = savedMode
        model.loadSample(sol)

        // Window sync writes only on change, however often SwiftUI updates (0.8 hang).
        let window = EditedCountingWindow(contentRect: .init(x: 0, y: 0, width: 300, height: 200), styleMask: [.titled],
                                          backing: .buffered, defer: true)
        for _ in 0..<50 { SystemDocumentWindowGuard.sync(window, edited: false) }
        let idle = window.editedWrites
        SystemDocumentWindowGuard.sync(window, edited: true)
        for _ in 0..<50 { SystemDocumentWindowGuard.sync(window, edited: true) }
        if idle != 0 || window.editedWrites != 1 || !window.isDocumentEdited {
            report += "Window edited flag rewritten on every update (\(idle), \(window.editedWrites))\n"
        }
    }
}

/// Counts writes to the edited flag; see `documentChecks`.
private final class EditedCountingWindow: NSWindow {
    var editedWrites = 0
    override var isDocumentEdited: Bool {
        get { super.isDocumentEdited }
        set { editedWrites += 1; super.isDocumentEdited = newValue }
    }
}
