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

        // Giants have no surface; airless worlds still get relief.
        model.apply(PlanetSpec.preset(FABCode("TFA")!))
        if !model.pointsOfInterest.isEmpty { report += "Places: a gas giant has places\n" }
        let giant = model.expeditionReport
        if giant.sections.contains(where: { $0.heading == "Surface" }) || !giant.markdown.contains("no surface") {
            report += "Report: gas giant report describes a surface\n"
        }
        try giant.markdown.write(to: outputDir.appendingPathComponent("report-TFA.md"), atomically: true, encoding: .utf8)
        model.apply(PlanetSpec.preset(FABCode("ACA")!))
        _ = try r.captureImage(width: 64, height: 64, maxFrames: 4)
        let moon = model.pointsOfInterest
        if moon.isEmpty || moon.contains(where: { $0.kind == .trench || $0.kind == .river }) {
            report += "Places: airless world places wrong (\(moon.map(\.title)))\n"
        }
        print("Places on ACA: " + moon.map(\.title).joined(separator: ", "))
    }
}
