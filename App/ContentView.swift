import PlanetCore
import SwiftUI
import UpgradeKit

struct ContentView: View {
    @StateObject private var model = PlanetModel()
    @State private var fabText = "FAC"

    var body: some View {
        HStack(spacing: 0) {
            ZStack(alignment: .topLeading) {
                if model.renderer != nil {
                    PlanetView(model: model)
                } else {
                    Text("Metal is not available on this Mac.").frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                StatsOverlay(model: model)
            }
            Divider()
            EditorPanel(model: model, fabText: $fabText)
                .frame(width: 300)
        }
    }
}

struct StatsOverlay: View {
    @ObservedObject var model: PlanetModel

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(String(format: "%.0f fps", model.fps))
                .foregroundStyle(model.fps < 30 ? .red : (model.fps < 60 ? .yellow : .green))
            Text("\(model.patches) patches")
            Text(altitudeText)
        }
        .font(.system(.caption, design: .monospaced))
        .padding(8)
        .background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
        .foregroundStyle(.white)
        .padding(10)
    }

    private var altitudeText: String {
        let km = model.altitudeKm
        return km < 10 ? String(format: "altitude %.0f m", km * 1000) : String(format: "altitude %.0f km", km)
    }
}

struct EditorPanel: View {
    @ObservedObject var model: PlanetModel
    @Binding var fabText: String
    @EnvironmentObject private var updater: Updater

    var body: some View {
        Form {
            Section("Classification") {
                HStack {
                    TextField("FAB", text: $fabText)
                        .font(.system(.body, design: .monospaced))
                        .onSubmit { model.load(fab: fabText) }
                    Button("Load") { model.load(fab: fabText) }
                }
                switch FABCode.parse(fabText) {
                case .success(let code):
                    if code.findings.hasErrors {
                        findingsList(code.findings)
                    } else {
                        Text(code.explanation.split(separator: "\n").dropFirst().joined(separator: "\n"))
                            .font(.caption).foregroundStyle(.secondary)
                        findingsList(code.findings)
                    }
                case .failure(let error):
                    Text(fabText.isEmpty ? "Three letters, e.g. FAC, ACA, TFA, NEA." : error.description)
                        .foregroundStyle(fabText.isEmpty ? Color.secondary : Color.red).font(.caption)
                }
                let specNotes = model.spec.findings.filter { !model.spec.fab.findings.contains($0) }
                if !specNotes.isEmpty { findingsList(specNotes) }
                HStack {
                    ForEach(["FAC", "JDC", "EBA", "ACA", "CCA", "SFA", "TFA", "QFA", "NEA", "OFA"], id: \.self) { code in
                        Button(code) { fabText = code; model.load(fab: code) }
                            .buttonStyle(.borderless).font(.system(.caption, design: .monospaced))
                            .help(FABCode(code)?.explanation ?? code)
                    }
                }
                Menu("Catalogue: \(model.spec.name)") {
                    ForEach(Catalogue.systems, id: \.self) { system in
                        Menu(system) {
                            ForEach(Catalogue.entries.filter { $0.system == system && $0.code.isGenerated }, id: \.self) { e in
                                Button("\(e.name) – \(e.code.description)\(e.uncertain ? "*" : "")") {
                                    fabText = e.code.description; model.load(entry: e)
                                }
                                .help(e.note)
                            }
                        }
                    }
                }
                .help("Named bodies from the FAB document. * = atmosphere and biology not locked by the lore.")
                HStack {
                    Text("Seed \(String(model.spec.seed, radix: 16))").font(.system(.caption, design: .monospaced))
                    Spacer()
                    Button("New seed") { model.spec.seed = UInt64.random(in: 0...UInt64.max) }
                }
                HStack {
                    Button("Open…") { if let code = model.openPlanet() { fabText = code } }
                    Button("Save…") { model.savePlanet() }
                }
                if let error = model.fileError {
                    Text(error).font(.caption).foregroundStyle(.red)
                }
            }
            if !model.spec.fab.isGiant {
                Section("Surface") {
                    slider("Water", value: $model.spec.waterCoverage, range: 0...1)
                    slider("Vegetation", value: $model.spec.vegetation, range: 0...1)
                    slider("Mountains (km)", value: $model.spec.mountainHeightKm, range: 0...20)
                    Stepper("Plates: \(model.spec.plateCount)", value: $model.spec.plateCount, in: 0...40)
                    slider("Craters", value: $model.spec.craterDensity, range: 0...1)
                    slider("Ice caps", value: $model.spec.iceCoverage, range: 0...1)
                    if model.spec.fab.physical == "N" {
                        Toggle("Debris ring", isOn: $model.spec.hasRings)
                            .help("Rock and dust from a giant impact, the material that later forms a moon")
                        if model.spec.hasRings {
                            slider("Ring inner (radii)", value: $model.spec.ringInnerRadii, range: 1.05...4)
                            slider("Ring outer (radii)", value: $model.spec.ringOuterRadii, range: 1.1...5)
                        }
                    }
                }
                Section("Civilisation") {
                    slider("Population", value: $model.spec.population, range: 0...1)
                        .help("Share of habitable land that is settled: cities, roads, farmland and night lights")
                    slider("Tech level", value: $model.spec.techLevel, range: 0...1)
                        .help("Night lights: 0 = fire and lamps (dim, orange), 1 = electric (bright)")
                }
            }
            Section("Atmosphere") {
                slider("Density", value: $model.spec.atmosphereDensity, range: 0...4)
                if !model.spec.fab.isGiant {
                    slider("Clouds", value: $model.spec.cloudCoverage, range: 0...1)
                }
                slider("Axial tilt (°)", value: $model.spec.axialTiltDeg, range: 0...90)
                slider("Star temp (K)", value: $model.spec.starTemperatureK, range: 2500...12000)
            }
            if model.spec.fab.isGiant {
                Section("Giant") {
                    Toggle("Rings", isOn: $model.spec.hasRings)
                    colorRow("Band A", $model.spec.bandColorA)
                    colorRow("Band B", $model.spec.bandColorB)
                }
            }
            Section("Colours") {
                if !model.spec.fab.isGiant {
                    colorRow("Rock", $model.spec.rockColor)
                    colorRow("Vegetation", $model.spec.vegetationColor)
                    colorRow("Ocean", $model.spec.oceanColor)
                }
                colorRow("Atmosphere", $model.spec.atmosphereColor)
            }
            Section("Camera") {
                HStack {
                    Button("Orbit") { model.setAltitudeKm(model.spec.radiusKm * 1.5); model.horizonTilt = 0 }
                    Button("Region") { model.setAltitudeKm(300); model.horizonTilt = 0 }
                    Button("Low flight") { model.setAltitudeKm(8); model.horizonTilt = 1 }
                }
                slider("Horizon tilt", value: $model.horizonTilt, range: 0...1)
                Toggle("Rotate planet", isOn: $model.spin)
                Toggle("Equator and axis", isOn: $model.showGuides)
                    .help("Subtle equator ring and spin axis (red north, blue south)")
                Button("North up") { model.resetOrientation() }
                    .help("Reset the free rotation so north points up again")
                Button("Save screenshot (2560×1600)") { model.saveScreenshot() }
                Text("Drag to rotate freely, also over the poles. Scroll or pinch to zoom.").font(.caption).foregroundStyle(.secondary)
            }
            if case .disabled = updater.state {
                Text("Updates are not configured in this build.").font(.caption).foregroundStyle(.secondary)
            } else if case .readOnlyLocation = updater.state {
                Text(updater.locationRestriction?.localizedMessage ?? "").font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    @ViewBuilder
    private func findingsList(_ findings: [FABFinding]) -> some View {
        ForEach(findings, id: \.self) { f in
            Label(f.message, systemImage: f.severity == .error ? "xmark.octagon" : f.severity == .unlikely ? "exclamationmark.triangle" : "info.circle")
                .font(.caption)
                .foregroundStyle(f.severity == .error ? Color.red : f.severity == .unlikely ? Color.orange : Color.secondary)
        }
    }

    private func slider<V: BinaryFloatingPoint>(_ title: String, value: Binding<V>, range: ClosedRange<V>) -> some View where V.Stride: BinaryFloatingPoint {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(title)
                Spacer()
                Text(String(format: range.upperBound > 100 ? "%.0f" : "%.2f", Double(value.wrappedValue)))
                    .font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary)
            }
            Slider(value: value, in: range)
        }
    }

    private func colorRow(_ title: String, _ value: Binding<SIMD3<Float>>) -> some View {
        ColorPicker(title, selection: Binding(
            get: { Color(red: Double(value.wrappedValue.x), green: Double(value.wrappedValue.y), blue: Double(value.wrappedValue.z)) },
            set: { c in
                let n = NSColor(c).usingColorSpace(.sRGB) ?? .gray
                value.wrappedValue = SIMD3(Float(n.redComponent), Float(n.greenComponent), Float(n.blueComponent))
            }), supportsOpacity: false)
    }
}
