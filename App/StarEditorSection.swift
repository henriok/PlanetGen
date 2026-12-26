import PlanetCore
import PlanetRender
import SwiftUI

/// Star editor in the Star Close-up inspector. Edits a draft so that partially
/// typed values never rebuild the system; Apply commits, Revert reloads.
struct StarEditorSection: View {
    @ObservedObject var model: SystemModel
    @State private var temperature = ""
    @State private var radius = ""
    @State private var mass = ""
    @State private var luminosity = ""
    @State private var spectralClass = ""
    @State private var error: String?
    @State private var modelled = false
    @State private var stage: StellarStage = .mainSequence
    @State private var driver = "temperatureRadius"
    /// Draft as loaded, to tell whether there is anything to apply.
    @State private var loaded: [String] = []

    private var draft: [String] {
        [temperature, radius, mass, luminosity, spectralClass, String(modelled), "\(stage)", driver]
    }
    private var hasChanges: Bool { draft != loaded }

    private var stellarInput: StellarInput? {
        guard let t = Double(temperature), let r = Double(radius),
              let m = Double(mass), let l = Double(luminosity) else { return nil }
        switch driver {
        case "temperatureLuminosity": return .radiative(.temperatureLuminosity, first: t, second: l, massSolar: m)
        case "radiusLuminosity": return .radiative(.radiusLuminosity, first: r, second: l, massSolar: m)
        case "mass": return .mainSequenceMass(massSolar: m)
        case "whiteDwarf": return .whiteDwarfMass(massSolar: m, temperatureK: t)
        default: return .radiative(.temperatureRadius, first: t, second: r, massSolar: m)
        }
    }

    private var resolution: Result<ResolvedStar, Error> {
        Result {
            if modelled {
                guard let stellarInput else { throw StarEditError.invalidValue("Inputs") }
                return try StellarModel.resolve(stage: stage, input: stellarInput)
            }
            guard let (t, r, m, l) = values,
                  let star = StellarModel.check(stage: stage, temperatureK: t, radiusSolar: r,
                                                luminositySolar: l, massSolar: m) else {
                throw StarEditError.invalidValue("Catalogue values")
            }
            return star
        }
    }

    private var resolved: ResolvedStar? { validationMessage == nil ? try? resolution.get() : nil }

    private var validationMessage: String? {
        for (name, text) in [("Temperature", temperature), ("Radius", radius),
                             ("Mass", mass), ("Luminosity", luminosity)] {
            guard let value = Double(text), value.isFinite, value > 0,
                  Float(value).isFinite, Float(value) > 0 else {
                return "\(name): enter a positive number within the rendering range (for example 0.8)."
            }
        }
        // The temperature field is hidden when it is derived; check what will be applied.
        if let t = modelled ? resolvedTemperature : Double(temperature), let message = StarLimits.message(temperatureK: t, stage: stage) {
            return message
        }
        return nil
    }

    private var resolvedTemperature: Double? {
        guard let stellarInput else { return nil }
        return try? StellarModel.resolve(stage: stage, input: stellarInput).temperatureK
    }

    private var values: (Double, Double, Double, Double)? {
        guard validationMessage == nil, let t = Double(temperature), let r = Double(radius),
              let m = Double(mass), let l = Double(luminosity) else { return nil }
        return (t, r, m, l)
    }

    private func shows(_ drivers: [String]) -> Bool { !modelled || drivers.contains(driver) }

    var body: some View {
        InspectorSection("Edit Star", symbol: "slider.horizontal.3") {
            Text("Catalogue ID: \(model.system.starId ?? "—")")
                .font(.system(size: 10)).foregroundStyle(.secondary)
            CompactToggle("Modelled", $modelled, help: "Derive linked values with PlanetKit's stellar physics")
            row("Stage") {
                Picker("Stage", selection: $stage) {
                    Text("Main sequence").tag(StellarStage.mainSequence)
                    Text("Giant").tag(StellarStage.giant)
                    Text("Supergiant").tag(StellarStage.supergiant)
                    Text("White dwarf").tag(StellarStage.whiteDwarf)
                }
            }
            if modelled {
                row("Inputs") {
                    Picker("Inputs", selection: $driver) {
                        Text("Temperature + radius").tag("temperatureRadius")
                        Text("Temperature + luminosity").tag("temperatureLuminosity")
                        Text("Radius + luminosity").tag("radiusLuminosity")
                        if stage == .mainSequence { Text("Mass (approximate)").tag("mass") }
                        if stage == .whiteDwarf { Text("Mass + temperature (approximate)").tag("whiteDwarf") }
                    }
                }
                .help("Which values are authoritative; the rest are derived")
            }
            if shows(["temperatureRadius", "temperatureLuminosity", "whiteDwarf"]) {
                field("Temperature", "K", $temperature)
            }
            if shows(["temperatureRadius", "radiusLuminosity"]) { field("Radius", "R☉", $radius) }
            field("Mass", "M☉", $mass)
            if shows(["temperatureLuminosity", "radiusLuminosity"]) { field("Luminosity", "L☉", $luminosity) }
            row("Spectral label") {
                TextField("e.g. G2V", text: $spectralClass).textFieldStyle(.roundedBorder)
            }
            .help("Observed spectral label; never inferred or overwritten")
            if let star = resolved {
                Text(String(format: "T %.0f K · R %.4g R☉\nL %.4g L☉ · M %.4g M☉",
                            star.temperatureK, star.radiusSolar, star.luminositySolar, star.massSolar))
                    .font(.system(size: 10, design: .monospaced)).foregroundStyle(.secondary)
                    .padding(.top, 2)
                InspectorNote("Temperature class: \(star.temperatureClass?.description ?? "—")")
                ForEach(Array(star.warnings.enumerated()), id: \.offset) { _, warning in
                    InspectorAlert(warning.message, .warning)
                }
            } else if let message = validationMessage ?? resolution.failureText {
                InspectorAlert(message)
            }
            if let error {
                InspectorAlert(error)
            }
            HStack(spacing: 4) {
                Spacer()
                Button("Revert") { load() }.disabled(!hasChanges)
                Button("Apply") { apply() }
                    .disabled(resolved == nil || !hasChanges)
            }
            .controlSize(.small).padding(.top, 4)
            InspectorNote("Catalogue values stay as entered; modelled values use PlanetKit's shared physics.")
        }
        .onChange(of: stage) { _, _ in
            if driver == "mass" && stage != .mainSequence || driver == "whiteDwarf" && stage != .whiteDwarf {
                driver = "temperatureRadius"
            }
        }
        .onAppear(perform: load)
        // Another sample, an opened file or an applied edit: show the new star.
        .onChange(of: model.system) { _, _ in load() }
    }

    private func row<C: View>(_ title: String, @ViewBuilder _ control: () -> C) -> some View {
        HStack(spacing: 6) {
            Text(title).font(.system(size: 11)).lineLimit(1).frame(width: 92, alignment: .leading)
            control().labelsHidden().controlSize(.small).font(.system(size: 11))
                .accessibilityLabel(title)
        }
    }

    private func field(_ title: String, _ unit: String, _ text: Binding<String>) -> some View {
        row(title) {
            HStack(spacing: 4) {
                TextField(title, text: text)
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel("\(title) in \(spokenUnit(unit))")
                    .font(.system(size: 11, design: .monospaced))
                    .multilineTextAlignment(.trailing)
                    .onSubmit(apply)
                Text(unit).font(.system(size: 10)).foregroundStyle(.secondary).frame(width: 18, alignment: .leading)
            }
        }
    }

    private func spokenUnit(_ unit: String) -> String {
        switch unit {
        case "R☉": "solar radii"
        case "M☉": "solar masses"
        case "L☉": "solar luminosities"
        case "K": "kelvin"
        default: unit
        }
    }

    private func apply() {
        guard let resolved, hasChanges else { return }
        do {
            try model.updateStar(resolved, input: modelled ? stellarInput : nil,
                                 spectralClass: spectralClass.trimmingCharacters(in: .whitespacesAndNewlines))
            error = nil
            load()
        } catch { self.error = error.localizedDescription }
    }

    private func load() {
        error = nil
        modelled = false
        driver = "temperatureRadius"
        temperature = String(Double(model.system.starTemperatureK))
        radius = String(model.system.starRadiusSolar)
        mass = String(model.system.starMassSolar)
        luminosity = String(model.system.starLuminositySolar)
        spectralClass = model.system.spectralClass ?? ""
        stage = model.system.starProvenance?.stage ?? .mainSequence
        if let provenance = model.system.starProvenance, provenance.mode == .modelled {
            do {
                _ = try provenance.recompute()
                if let input = provenance.input {
                    switch input {
                    case let .radiative(pair, first, second, massSolar):
                        mass = String(massSolar)
                        switch pair {
                        case .temperatureRadius: driver = "temperatureRadius"; temperature = String(first); radius = String(second)
                        case .temperatureLuminosity: driver = "temperatureLuminosity"; temperature = String(first); luminosity = String(second)
                        case .radiusLuminosity: driver = "radiusLuminosity"; radius = String(first); luminosity = String(second)
                        }
                    case let .mainSequenceMass(massSolar): driver = "mass"; mass = String(massSolar)
                    case let .whiteDwarfMass(massSolar, temperatureK):
                        driver = "whiteDwarf"; mass = String(massSolar); temperature = String(temperatureK)
                    }
                    modelled = true
                }
            } catch { self.error = "Stored values retained: \((error as? StellarModelError)?.code ?? error.localizedDescription)" }
        }
        loaded = draft
    }
}

/// Temperatures PlanetGen draws as a star. Below about 2 000 K a body is a
/// brown dwarf (a FAB W planet here) and gives off almost no visible light; at
/// 20 K it would be dark. Main-sequence and giant stars top out near 50 000 K
/// (the hottest O stars). White dwarfs are born much hotter and stay visible
/// as blue-white points. Beyond that are neutron stars and stellar remnants,
/// which PlanetGen does not model.
enum StarLimits {
    static func range(for stage: StellarStage) -> ClosedRange<Double> {
        stage == .whiteDwarf ? 3_000...150_000 : 2_000...50_000
    }

    static func message(temperatureK t: Double, stage: StellarStage) -> String? {
        let r = range(for: stage)
        if t < r.lowerBound {
            return String(format: "Temperature: %.0f K is too cool for a star (minimum %.0f K). Cooler bodies are brown dwarfs, which barely glow in visible light.", t, r.lowerBound)
        }
        if t > r.upperBound {
            return stage == .whiteDwarf
                ? String(format: "Temperature: %.0f K is beyond the hottest white dwarfs (maximum %.0f K).", t, r.upperBound)
                : String(format: "Temperature: %.0f K is hotter than any %@ (maximum %.0f K). Only stellar remnants such as neutron stars get hotter.",
                         t, stage == .giant ? "giant" : stage == .supergiant ? "supergiant" : "main-sequence star", r.upperBound)
        }
        return nil
    }
}

private extension Result where Failure == Error {
    var failureText: String? {
        guard case .failure(let f) = self else { return nil }
        return (f as? StellarModelError)?.code ?? f.localizedDescription
    }
}
