import AppKit
import Foundation
import SwiftUI
import PlanetCore
import PlanetRender
import simd

/// Places of interest (#32) and expedition reports (#35).
extension SelfTest {
    @MainActor
    static func placesChecks(outputDir: URL, report: inout String) throws {
        let model = PlanetModel(fab: "FAC")
        guard let r = model.renderer else { return }
        r.globalLayerSynchronous = true
        model.apply(PlanetSpec.preset(FABCode("FAC")!, seed: 0xA71A5))
        try r.prepareOffscreen()
        _ = try r.captureImage(width: 64, height: 64, maxFrames: 4)
        guard let fields = r.globalFields else { report += "Places: global layer never became ready\n"; return }

        let points = model.pointsOfInterest
        if !(5...PlanetSurvey.maxPoints).contains(points.count) {
            report += "Places: \(points.count) places on Earth-like FAC, expected 5–10\n"
        }
        if PlanetSurvey.points(spec: model.spec, fields: fields) != points {
            report += "Places: survey is not deterministic\n"
        }
        for a in points { for b in points where a.id < b.id {
            let deg = acos(min(simd_dot(a.direction, b.direction), 1)) * 180 / .pi
            if deg < PlanetSurvey.minSeparationDeg { report += "Places: \(a.title) and \(b.title) overlap\n" }
        } }
        if let summit = points.first(where: { $0.kind == .summit }) {
            let cell = fields.grid.cell(of: summit.direction)
            if fields.heights[cell] < (fields.heights.max() ?? 0) - 1e-6 { report += "Places: summit is not the highest cell\n" }
            let fine = r.terrainHeights(at: [SIMD3<Float>(summit.direction)], octaves: 13).first ?? 0
            // The reported height is the one the renderer draws (global layer plus detail).
            if abs(fine - fields.heights[cell]) > 0.25 {
                report += String(format: "Places: summit height %.2f differs from the drawn terrain %.2f\n", fields.heights[cell], fine)
            }
        } else { report += "Places: no summit found\n" }
        if !points.contains(where: { $0.kind == .trench }) { report += "Places: ocean world without a trench\n" }

        // Authored features (shared format) are listed first, by name, and keep their note.
        var featured = model.spec
        featured.features = [
            PlanetFeature(id: "test-range", kind: .range, name: "Test Range", note: "A ridge from the file",
                          shape: .init(path: [[10, 20], [12, 30]]), height: 0.6, widthDeg: 2),
            PlanetFeature(id: "test-desert", kind: .region, name: "Test Desert", shape: .init(center: [-20, -60], extentDeg: 10),
                          biome: "desert")
        ]
        let authored = PlanetSurvey.merged(authored: PlanetSurvey.authored(spec: featured), surveyed: points)
        if authored.prefix(2).map(\.title) != ["Test Range", "Test Desert"] || authored[0].detail != "A ridge from the file"
            || authored[0].featureId != "test-range" || authored[1].detail != "Desert" || authored.count > PlanetSurvey.maxPoints {
            report += "Places: authored features not listed first (\(authored.map(\.title)))\n"
        }

        // Visiting a place puts it under the centre of the view.
        if let p = points.last {
            model.visit(p)
            let under = r.geoCoordinate(below: r.camera)
            let deg = acos(min(simd_dot(under.direction, p.direction), 1)) * 180 / .pi
            if deg > 0.01 { report += String(format: "Places: visit landed %.3f° away\n", deg) }
            if model.spin { report += "Places: visit left the planet spinning\n" }
            if model.selectedPOI != p.id { report += "Places: visited place not selected\n" }
            let size = CGSize(width: 1280, height: 800)
            if let marker = model.poiScreenPositions(viewSize: size).first(where: { $0.0.id == p.id })?.1 {
                if abs(marker.x - 640) > 4 || abs(marker.y - 400) > 4 {
                    report += "Places: visited marker at \(marker), not the view centre\n"
                }
            } else { report += "Places: visited place has no marker\n" }
            try r.capturePNG(to: outputDir.appendingPathComponent("places-visit.png"), width: 1280, height: 800, maxFrames: 120)
        }
        // Expedition report: deterministic, mentions the places, sections fit the world.
        let fac = model.expeditionReport
        if fac != ExpeditionWriter.report(spec: model.spec, places: points) { report += "Report: not deterministic\n" }
        for h in ["Approach", "Surface", "Air and sky", "Life", "Places to visit"]
            where !fac.sections.contains(where: { $0.heading == h }) { report += "Report: FAC lacks \(h)\n" }
        if points.contains(where: { !fac.markdown.contains($0.title) }) { report += "Report: a place is missing from the report\n" }
        try fac.markdown.write(to: outputDir.appendingPathComponent("report-FAC.md"), atomically: true, encoding: .utf8)
        let sheet = ImageRenderer(content: ExpeditionReportSheet(model: model).environment(\.colorScheme, .dark)
            .background(Color(white: 0.12)))
        if let img = sheet.nsImage?.tiffRepresentation, let rep = NSBitmapImageRep(data: img),
           let png = rep.representation(using: .png, properties: [:]) {
            try png.write(to: outputDir.appendingPathComponent("report-sheet.png"))
        }

        print("Places on FAC: " + points.map { "\($0.title) (\($0.detail))" }.joined(separator: "; "))

        // Giants: storms, aurora and rings instead of surface places.
        model.apply(PlanetSpec.preset(FABCode("TFA")!))
        let jovian = model.pointsOfInterest
        if !jovian.contains(where: { $0.title == "Great red storm" }) || !jovian.contains(where: { $0.kind == .aurora }) {
            report += "Places: Jupiter-like giant lacks red storm or aurora (\(jovian.map(\.title)))\n"
        }
        if let red = jovian.first(where: { $0.title == "Great red storm" }) {
            // The marker sits on the drawn storm: find the reddest spot in PlanetKit's colour map.
            let sum = r.summary(mapWidth: 1024)
            var best = (score: -1.0, dir: SIMD3<Double>(1, 0, 0))
            for y in 0..<sum.mapHeight { for x in 0..<sum.mapWidth {
                let i = (y * sum.mapWidth + x) * 4
                let score = Double(sum.map[i]) - Double(sum.map[i + 2])
                guard score > best.score else { continue }
                // Map pixel to the shader direction (z = cos·sin), then to the planet frame (z = −cos·sin).
                let lo = (Double(x) + 0.5) / Double(sum.mapWidth) * 2 * .pi - .pi
                let la = .pi / 2 - (Double(y) + 0.5) / Double(sum.mapHeight) * .pi
                best = (score, SIMD3(cos(la) * cos(lo), sin(la), cos(la) * sin(lo)))
            } }
            let off = acos(min(simd_dot(best.dir, red.direction), 1)) * 180 / .pi
            if off > 8 { report += String(format: "Places: red storm marker %.1f° from the drawn storm\n", off) }
            print(String(format: "Red storm marker is %.1f° from the reddest drawn spot", off))
            model.visit(red)
            r.camera.altitude = 1.2
            try r.capturePNG(to: outputDir.appendingPathComponent("places-giant-storm.png"), width: 800, height: 500, maxFrames: 60)
        }
        print("Places on TFA: " + jovian.map { "\($0.title) (\($0.coordinateText))" }.joined(separator: "; "))
        // PlanetKit 0.15.1 (#95): only Jupiter-like giants have a red spot; Q draws dark spots.
        model.apply(PlanetSpec.preset(FABCode("QFA")!))
        let icy = model.pointsOfInterest
        if icy.contains(where: { $0.title == "Great red storm" }) || !icy.contains(where: { $0.title == "Great dark spot" }) {
            report += "Places: Q giant storms do not match the drawn dark spots (\(icy.map(\.title)))\n"
        }
        // A stored storm (Galaxy Simulator's Great Red Spot) is listed by name where it is drawn.
        var stormy = PlanetSpec.preset(FABCode("TFA")!)
        stormy.features = [PlanetFeature(id: "grs", kind: .storm, name: "Great Red Spot", note: "Stored storm",
                                         shape: .init(center: [-22, 40], extentDeg: 14), color: [0.75, 0.35, 0.22])]
        model.apply(stormy)
        let named = model.pointsOfInterest
        if let grs = named.first(where: { $0.title == "Great Red Spot" }) {
            let c = grs.coordinate
            if abs(c.latitudeDeg + 22) > 0.01 || abs(c.longitudeDeg - 40) > 0.01 || grs.detail != "Stored storm" {
                report += "Places: stored storm not at its stored place (\(grs.coordinateText))\n"
            }
            if named.filter({ $0.kind == .storm }).count > GiantStorms.maxCount { report += "Places: stored storm listed twice\n" }
        } else { report += "Places: stored storm missing (\(named.map(\.title)))\n" }
        model.apply(PlanetSpec.preset(FABCode("TFA")!))
        let giant = model.expeditionReport
        if giant.sections.contains(where: { $0.heading == "Surface" }) || !giant.markdown.contains("no surface")
            || !giant.markdown.contains("helium") || !giant.markdown.contains(" K (") {
            report += "Report: gas giant report lacks composition or temperature\n"
        }
        try giant.markdown.write(to: outputDir.appendingPathComponent("report-TFA.md"), atomically: true, encoding: .utf8)
        // Hand edits move the class: ACA grown to 11 000 km with air, clouds and volcanoes.
        model.apply(PlanetSpec.preset(FABCode("ACA")!))
        model.spec.volcanism = 0.6
        model.spec.radiusKm = 11_000
        model.spec.atmosphereDensity = 1.0
        model.spec.cloudCoverage = 0.5
        model.spec.mountainHeightKm = 12
        let edited = model.expeditionReport.markdown
        if model.spec.fab.physical != "I" || model.spec.fab.atmosphere == "C" {
            report += "Report: edited ACA kept class \(model.spec.fab.description)\n"
        }
        if edited.contains("practically vacuum") || edited.contains("black even at noon") || edited.contains("mini, solid rock") {
            report += "Report: edited ACA still reads as an airless mini world\n"
        }
        model.apply(PlanetSpec.preset(FABCode("ACA")!))
        if model.spec.fab.description != "ACA" { report += "Report: preset ACA reclassified on load\n" }
        model.spec.craterDensity = 0.2
        if model.spec.fab.description != "ACA" { report += "Report: crater edit changed the class\n" }
        if let io = Catalogue.entry(named: "Io") {
            model.load(entry: io)
            if model.spec.fab != io.code { report += "Report: catalogue Io reclassified on load\n" }
        }
        if Catalogue.entry(named: "Ganymede") == nil || Catalogue.entry(named: "Triton") == nil {
            report += "Catalogue: Sol moons missing from the menu\n"
        }
        for code in ["SFA", "QFA", "VFA"] {
            model.apply(PlanetSpec.preset(FABCode(code)!))
            let places = model.pointsOfInterest
            if code == "SFA" && !places.contains(where: { $0.kind == .rings }) { report += "Places: Saturn-like giant without rings\n" }
            if code == "SFA", let ring = places.first(where: { $0.kind == .rings }) {
                model.visit(ring)
                try r.capturePNG(to: outputDir.appendingPathComponent("places-giant-rings.png"), width: 800, height: 500, maxFrames: 60)
            }
            try model.expeditionReport.markdown.write(to: outputDir.appendingPathComponent("report-\(code).md"),
                                                      atomically: true, encoding: .utf8)
        }
        model.apply(PlanetSpec.preset(FABCode("ACA")!))
        _ = try r.captureImage(width: 64, height: 64, maxFrames: 4)
        let moon = model.pointsOfInterest
        if moon.isEmpty || moon.contains(where: { $0.kind == .trench || $0.kind == .river }) {
            report += "Places: airless world places wrong (\(moon.map(\.title)))\n"
        }
        print("Places on ACA: " + moon.map(\.title).joined(separator: ", "))

        // Magma ocean (F:N): no deserts or Earth-like temperatures; hot spots sit on the glow.
        model.apply(PlanetSpec.preset(FABCode("NEA")!, seed: 0x3a074dbcac2212f7))
        _ = try r.captureImage(width: 64, height: 64, maxFrames: 4)
        let magma = model.pointsOfInterest
        print("Places on NEA: " + magma.map { "\($0.title) (\($0.detail))" }.joined(separator: "; "))
        if magma.contains(where: { [.desert, .forest, .ice, .lake, .river, .trench].contains($0.kind) }) {
            report += "Places: magma ocean lists Earth-like places (\(magma.map(\.title)))\n"
        }
        for kind in [PointOfInterest.Kind.hottest, .coldest] {
            guard let p = magma.first(where: { $0.kind == kind }),
                  let c = Int(p.detail.split(separator: " ").first { Int($0) != nil } ?? "") else {
                report += "Places: magma ocean lacks \(kind.rawValue) place (\(magma.map(\.detail)))\n"; continue
            }
            if c < 300 { report += "Places: magma ocean \(kind.rawValue) at only \(c) °C\n" }
        }
        if !magma.contains(where: { $0.kind == .lava }) { report += "Places: magma ocean without a magma sea\n" }

        // Map with place labels, for a look (FAC again).
        model.apply(PlanetSpec.preset(FABCode("FAC")!, seed: 0xA71A5))
        _ = try r.captureImage(width: 64, height: 64, maxFrames: 4)
        if let map = model.albedoMapImage(width: 1600) {
            let view = ZStack {
                Image(decorative: map, scale: 1).resizable()
                MapPlaces(model: model)
            }.frame(width: 1600, height: 800)
            if let img = ImageRenderer(content: view).nsImage?.tiffRepresentation, let rep = NSBitmapImageRep(data: img),
               let png = rep.representation(using: .png, properties: [:]) {
                try png.write(to: outputDir.appendingPathComponent("map-places.png"))
            }
        }

        // Map labels sit where the albedo map draws the place.
        let mapSize = CGSize(width: 2048, height: 1024)
        for p in points {
            let at = MapPlaces.position(of: p.coordinate, in: mapSize)
            let lo = at.x / mapSize.width * 2 * .pi - .pi, la = .pi / 2 - at.y / mapSize.height * .pi
            let d = SIMD3(cos(la) * cos(lo), sin(la), cos(la) * sin(lo))
            let off = acos(min(simd_dot(d, p.direction), 1)) * 180 / .pi
            if off > 0.5 { report += String(format: "Places: map label for %@ is %.1f° off\n", p.title, off) }
        }
    }
}
