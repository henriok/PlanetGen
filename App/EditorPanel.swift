import PlanetCore
import SwiftUI
import UpgradeKit

/// Inspector: compact rows grouped in collapsible sections.
struct EditorPanel: View {
    @ObservedObject var model: PlanetModel
    @EnvironmentObject private var updater: Updater

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ClassificationSection(model: model)
                if model.spec.fab.isGiant {
                    GiantSection(model: model)
                } else {
                    TerrainSection(model: model)
                    WaterIceSection(model: model)
                    CivilisationSection(model: model)
                }
                PointsOfInterestSection(model: model)
                AtmosphereSection(model: model)
                OrbitLightSection(model: model)
                ColourSection(model: model)
                CameraSection(model: model)
                updaterNote
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
        }
        .background(.background)
    }

    @ViewBuilder private var updaterNote: some View {
        Group {
            if case .disabled = updater.state {
                Text("Updates are not configured in this build.")
            } else if case .readOnlyLocation = updater.state {
                Text(updater.locationRestriction?.localizedMessage ?? "")
            }
        }
        .font(.system(size: 10)).foregroundStyle(.secondary).padding(.top, 8)
    }
}

/// FAB code, presets, catalogue, name, seed and file actions.
struct ClassificationSection: View {
    @ObservedObject var model: PlanetModel
    @State private var fabText = ""

    private static let quickCodes = ["FAC", "JDC", "EBA", "ACA", "CCA", "SFA", "TFA", "QFA", "NEA", "OFA"]

    var body: some View {
        InspectorSection("Planet", symbol: "globe") {
            HStack(spacing: 4) {
                TextField("FAB", text: $fabText)
                    .font(.system(size: 12, design: .monospaced))
                    .textFieldStyle(.roundedBorder).controlSize(.small)
                    .frame(width: 60)
                    .onSubmit { model.load(fab: fabText) }
                Button("Load") { model.load(fab: fabText) }.controlSize(.small)
                Spacer()
                Menu("Catalogue") {
                    ForEach(Catalogue.systems, id: \.self) { system in
                        Menu(system) {
                            ForEach(Catalogue.entries.filter { $0.system == system && $0.code.isGenerated }, id: \.self) { e in
                                Button("\(e.name) – \(e.code.description)\(e.uncertain ? "*" : "")") { model.load(entry: e) }
                                    .help(e.note)
                            }
                        }
                    }
                }
                .controlSize(.small).fixedSize()
                .help("Solar System bodies and example protoplanets. * = uncertain classification.")
            }
            explanation
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 5), spacing: 2) {
                ForEach(Self.quickCodes, id: \.self) { code in
                    Button(code) { model.load(fab: code) }
                        .buttonStyle(.borderless)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(model.spec.fab.description == code ? Color.accentColor : Color.primary)
                        .help(FABCode(code)?.explanation ?? code)
                }
            }
            HStack(spacing: 4) {
                Text("Name").font(.system(size: 11)).frame(width: 40, alignment: .leading)
                TextField("Name", text: $model.spec.name)
                    .textFieldStyle(.roundedBorder).controlSize(.small)
            }
            HStack(spacing: 4) {
                Text("Seed").font(.system(size: 11)).frame(width: 40, alignment: .leading)
                TextField("Seed", text: Binding(
                    get: { String(model.spec.seed, radix: 16) },
                    set: { if let v = UInt64($0, radix: 16) { model.spec.seed = v } }))
                    .font(.system(size: 11, design: .monospaced))
                    .textFieldStyle(.roundedBorder).controlSize(.small)
                    .help("Hexadecimal seed; the same code and seed always give the same planet")
                Button { model.newSeed() } label: { Image(systemName: "dice") }
                    .controlSize(.small).help("New random seed")
                    .accessibilityLabel("New random seed")
            }
            HStack(spacing: 4) {
                Button("Open…") { _ = model.openPlanet() }
                Button("Save…") { model.savePlanet() }
                Button("Report…") { model.showReport = true }
                    .help("Expedition report: what a survey team would write about this planet")
                Spacer()
                Button("Revert to preset") { model.revertToPreset() }
                    .help("All sliders back to the values for \(model.spec.fab.description), keeping name and seed")
            }
            .controlSize(.small)
            if let error = model.fileError {
                InspectorAlert(error)
            }
        }
        .onAppear { fabText = model.spec.fab.description }
        .onChange(of: model.spec.fab) { fabText = model.spec.fab.description }
    }

    @ViewBuilder private var explanation: some View {
        switch FABCode.parse(fabText) {
        case .success(let code):
            if !code.findings.hasErrors {
                Text(code.explanation.split(separator: "\n").dropFirst().joined(separator: "\n"))
                    .font(.system(size: 10)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            FindingsList(findings: code.findings)
        case .failure(let error):
            Text(fabText.isEmpty ? "Three letters, e.g. FAC, ACA, TFA, NEA." : error.description)
                .font(.system(size: 10))
                .foregroundStyle(fabText.isEmpty ? Color.secondary : Color.red)
        }
        let specNotes = model.spec.findings.filter { !model.spec.fab.findings.contains($0) }
        FindingsList(findings: specNotes)
    }
}

struct FindingsList: View {
    let findings: [FABFinding]

    var body: some View {
        ForEach(findings, id: \.self) { f in
            Label(f.message, systemImage: f.severity == .error ? "xmark.octagon" : f.severity == .unlikely ? "exclamationmark.triangle" : "info.circle")
                .font(.system(size: 10))
                .foregroundStyle(f.severity == .error ? Color.red : f.severity == .unlikely ? Color.orange : Color.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
