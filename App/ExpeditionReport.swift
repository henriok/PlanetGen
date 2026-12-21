import AppKit
import Foundation
import PlanetCore
import SwiftUI
import UniformTypeIdentifiers

/// Expedition report (#35): a few paragraphs written as if a survey team had
/// visited the planet. Built from the spec and the surveyed places, so the same
/// planet always gives the same report. App-side until PlanetKit#94 stores prose.
struct ExpeditionReport: Equatable {
    struct Section: Equatable {
        let heading: String
        let text: String
    }

    let title: String
    let summary: String
    let sections: [Section]

    var plainText: String {
        ([title, "", summary] + sections.flatMap { ["", $0.heading, $0.text] }).joined(separator: "\n")
    }

    var markdown: String {
        (["# \(title)", "", summary] + sections.flatMap { ["", "## \($0.heading)", "", $0.text] })
            .joined(separator: "\n") + "\n"
    }
}

enum ExpeditionWriter {
    static func report(spec: PlanetSpec, places: [PointOfInterest]) -> ExpeditionReport {
        let fab = spec.fab
        let gravity = surfaceGravity(spec)
        var sections: [ExpeditionReport.Section] = []
        sections.append(.init(heading: "Approach", text: approach(spec, gravity: gravity)))
        if !fab.isGiant { sections.append(.init(heading: "Surface", text: surface(spec, places: places))) }
        else { sections.append(.init(heading: "Weather", text: weather(spec, places: places))) }
        sections.append(.init(heading: "Air and sky", text: air(spec)))
        if let life = life(spec, places: places) { sections.append(.init(heading: "Life", text: life)) }
        if !places.isEmpty { sections.append(.init(heading: "Places to visit", text: placeList(places))) }
        let who = spec.name == fab.description ? "class \(fab.description)" : "\(spec.name), class \(fab.description)"
        let summary = "Survey of \(who): " +
            (FABCode.physicalDescriptions[fab.physical] ?? "an unclassified world").lowercasedFirst + "."
        return ExpeditionReport(title: "Expedition report: \(spec.name)", summary: summary, sections: sections)
    }

    /// Surface gravity relative to Earth, assuming Earth's mean density for rocky
    /// worlds, ice-rock for small icy ones and Jupiter-like bulk for giants.
    static func surfaceGravity(_ spec: PlanetSpec) -> Double {
        let r = spec.radiusKm / 6371
        switch spec.fab.kind {
        case .iceGiant: return 1.1
        case .gasGiant, .brownDwarf: return spec.fab.physical == "W" ? 30 : 2.4
        default:
            let density = "BCD".contains(spec.fab.physical) ? 0.35 : (spec.fab.physical == "A" ? 0.6 : 1.0)
            return r * density
        }
    }
}

private extension String {
    var lowercasedFirst: String { prefix(1).lowercased() + dropFirst() }
}

extension ExpeditionWriter {
    static func approach(_ s: PlanetSpec, gravity g: Double) -> String {
        let size = String(format: "%.0f km", s.radiusKm)
        let earth = s.radiusKm / 6371
        let scale = earth > 1.15 ? String(format: "%.1f times wider than Earth", earth)
            : earth < 0.85 ? String(format: "%.0f%% of Earth's width", earth * 100) : "close to Earth's size"
        var text = "From orbit the team measured a radius of \(size), \(scale)."
        if s.fab.isGiant {
            let chem = GiantSurvey.chemistry(s)
            text += " There is no surface to land on: the probes fell through banded cloud decks into ever denser gas."
            text += String(format: " %@ world: the cloud tops measure about %.0f K (%.0f °C).", chem.regime,
                           GiantSurvey.cloudTopK(s), GiantSurvey.cloudTopK(s) - 273.15)
            if s.hasRings {
                text += String(format: " A ring system of ice and rock circles the equator from %.1f to %.1f planetary radii.",
                               s.ringInnerRadii, s.ringOuterRadii)
            }
            if s.fab.physical == "W" { text += " The body glows faintly by its own heat, a failed star rather than a planet." }
        } else {
            text += String(format: " Gravity at the surface is about %.2f g, ", g)
            text += g < 0.3 ? "so the crew bounded more than walked." : g > 1.4 ? "and every step was heavy work." : "comfortable for an unaided crew."
        }
        if s.fab.isProtoplanet { text += " The world is still young and unsettled; it glows with the heat of its formation." }
        let tilt = s.axialTiltDeg
        text += tilt < 5 ? " The axis stands almost upright, so seasons are faint."
            : tilt > 45 ? String(format: " The axis is tipped %.0f°, giving extreme seasons.", tilt)
            : String(format: " The axis is tilted %.0f°, enough for clear seasons.", tilt)
        return text
    }

    static func surface(_ s: PlanetSpec, places: [PointOfInterest]) -> String {
        var parts: [String] = []
        let water = s.waterCoverage
        if s.fab.physical == "N" {
            parts.append("Most of the surface is a glowing magma ocean with only thin, drifting crust.")
        } else if water > 0.9 {
            parts.append(String(format: "Ocean covers about %.0f%% of the surface; land is scattered islands.", water * 100))
        } else if water > 0.4 {
            parts.append(String(format: "Seas cover about %.0f%% of the surface, broken by continents.", water * 100))
        } else if water > 0.02 {
            parts.append(String(format: "Water is scarce: seas fill about %.0f%% of the surface, in the lowest basins.", water * 100))
        } else {
            parts.append("There is no open water; the ground is dry rock and dust from pole to pole.")
        }
        if s.craterDensity > 0.4 { parts.append("Impact craters overlap everywhere, the record of a surface that has barely changed in billions of years.") }
        if s.volcanism > 0.3 { parts.append("Active volcanoes stain the plains with sulphur and glow at night.") }
        if s.iceCoverage > 0.4 { parts.append("Ice sheets reach far from the poles.") }
        if let top = places.first(where: { $0.kind == .summit }) {
            parts.append("The highest summit, at \(top.coordinateText), rises \(top.detail.lowercasedFirst).")
        }
        if let trench = places.first(where: { $0.kind == .trench }) {
            parts.append("The deepest trench lies \(trench.detail.lowercasedFirst).")
        }
        return parts.joined(separator: " ")
    }

    static func weather(_ s: PlanetSpec, places: [PointOfInterest]) -> String {
        var parts: [String] = []
        let storms = places.filter { $0.kind == .storm }
        parts.append(s.fab.kind == .iceGiant
            ? "The bands are faint under the haze, but the winds are the fastest in any planetary atmosphere."
            : "Light zones of rising gas alternate with dark belts of sinking gas, sheared by jets that blow east and west in turn.")
        if let big = storms.first {
            parts.append("The largest storm, the \(big.title.lowercased()) at \(big.coordinateText), is \(big.detail.lowercasedFirst).")
        }
        if storms.count > 1 { parts.append("The team charted \(storms.count - 1) smaller storms drifting along the band edges.") }
        if s.fab.physical == "V" {
            parts.append("The tight orbit keeps one side facing the star; winds carry the heat round to the night side, which glows a dull red.")
        }
        if s.fab.physical == "W" { parts.append("Convection cells as large as continents churn up from the hot interior.") }
        return parts.joined(separator: " ")
    }

    static func air(_ s: PlanetSpec) -> String {
        let a = FABCode.atmosphereDescriptions[s.fab.atmosphere] ?? "unknown"
        var text = "Atmosphere class \(s.fab.atmosphere): \(a.lowercasedFirst)."
        let d = s.atmosphereDensity
        if s.fab.isGiant {
            let chem = GiantSurvey.chemistry(s)
            text += " The gas is \(chem.gas). The visible clouds are \(chem.clouds)."
            text += " Winds race along the bands; the deeper probes were crushed long before reaching anything solid."
            if s.aurora > 0.05 { text += " Auroras glow violet around both poles, the light of hydrogen struck by charged particles." }
            if s.haze > 0.4 { text += " A thick haze tints the light." }
            return text
        } else if d < 0.02 {
            text += " The sky is black even at noon and the stars stay visible in daylight."
        } else if d < 0.5 {
            text += " The air is too thin to breathe; suits stay sealed outside."
        } else if d > 2 {
            text += " The air is dense and heavy; the horizon fades into haze."
        }
        if s.cloudCoverage > 0.7 { text += " Clouds hide most of the ground from orbit." }
        else if s.cloudCoverage > 0.2, d > 0.05 { text += " Weather systems drift across the sky." }
        if s.aurora > 0.3 { text += " Auroras ring the poles on the night side." }
        if s.haze > 0.4 { text += " A thick haze tints the light." }
        return text
    }

    static func life(_ s: PlanetSpec, places: [PointOfInterest]) -> String? {
        let b = s.fab.biology
        guard b != "A" else { return s.fab.isGiant ? nil : "No trace of life was found." }
        var text = (FABCode.biologyDescriptions[b] ?? "Life of unknown kind").appending(".")
        if let forest = places.first(where: { $0.kind == .forest }) {
            text += " The largest continuous forest is \(forest.detail.lowercasedFirst)."
        }
        if s.population > 0.01 {
            text += s.techLevel > 0.5
                ? " The planet is inhabited: city lights trace coasts and rivers on the night side."
                : " The planet is inhabited: firelight and lamps mark scattered towns at night."
        }
        return text
    }

    static func placeList(_ places: [PointOfInterest]) -> String {
        places.map { "\($0.title) (\($0.coordinateText)): \($0.detail)." }.joined(separator: "\n")
    }
}


@MainActor
extension PlanetModel {
    var expeditionReport: ExpeditionReport {
        ExpeditionWriter.report(spec: spec, places: pointsOfInterest)
    }

    func exportReport() {
        let report = expeditionReport
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
        panel.nameFieldStringValue = "\(spec.name) expedition.md"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try report.markdown.write(to: url, atomically: true, encoding: .utf8); fileError = nil }
        catch { fileError = "Could not export report: \(error.localizedDescription)" }
    }
}

/// Sheet with the expedition report; places are buttons that fly there.
struct ExpeditionReportSheet: View {
    @ObservedObject var model: PlanetModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let report = model.expeditionReport
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(report.title).font(.system(size: 22, weight: .bold))
                    Text(report.summary).font(.system(size: 13, weight: .medium))
                    ForEach(report.sections, id: \.heading) { section in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(section.heading).font(.system(size: 15, weight: .semibold))
                            if section.heading == "Places to visit" {
                                ForEach(model.pointsOfInterest) { p in
                                    Button { model.visit(p); dismiss() } label: {
                                        Label("\(p.title) (\(p.coordinateText)): \(p.detail)", systemImage: p.kind.symbol)
                                            .font(.system(size: 12))
                                    }
                                    .buttonStyle(.link)
                                }
                            } else {
                                Text(section.text).font(.system(size: 13)).foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true).lineSpacing(2)
                                    .textSelection(.enabled)
                            }
                        }
                    }
                    if !model.placesReady {
                        Text("The surface survey is still running; places appear when it is done.")
                            .font(.system(size: 11)).foregroundStyle(.tertiary)
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Divider()
            HStack {
                Button("Copy") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(report.plainText, forType: .string)
                }
                Button("Export…") { model.exportReport() }
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
            .padding(12)
        }
        .frame(width: 560, height: 560)
    }
}
