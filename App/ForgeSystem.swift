import PlanetCore
import PlanetForge
import SwiftUI
import UniformTypeIdentifiers

/// Which document a file is, from its type (extension) or, for plain JSON, its `format` key.
enum DocumentKind {
    case planet, system

    init?(url: URL) {
        switch url.pathExtension.lowercased() {
        case PlanetSystemDocument.fileExtension: self = .system
        case PlanetDocument.fileExtension: self = .planet
        default:
            guard let data = try? Data(contentsOf: url) else { return nil }
            self.init(data: data)
        }
    }

    init?(data: Data) {
        guard let header = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        switch header["format"] as? String {
        case PlanetSystemDocument.formatIdentifier?: self = .system
        case let f? where f == PlanetDocument.formatIdentifier || PlanetDocument.legacyFormatIdentifiers.contains(f):
            self = .planet
        case nil where header["bodies"] != nil: self = .system // legacy raw system JSON
        case nil where Self.isGalaxySimulatorLegacy(header): self = .system
        default: return nil
        }
    }

    /// Galaxy Simulator's own system file (schema_version 1, before the shared format).
    static func isGalaxySimulatorLegacy(_ header: [String: Any]?) -> Bool {
        guard let header, header["format"] == nil else { return false }
        return header["schema_version"] != nil || (header["star"] != nil && header["planets"] != nil)
    }
}

/// Star parameters for File ▸ New System from Star…, forged by PlanetForge.
struct ForgeStarForm: Equatable {
    var name = "New Star"
    var starId = ""
    var temperatureK = 5772.0
    var luminositySolar = 1.0
    var massSolar = 1.0
    var spectralClass = ""

    /// The current system's star as a starting point.
    init(from system: PlanetSystem? = nil) {
        guard let system else { return }
        name = system.name
        starId = system.starId ?? system.name
        temperatureK = Double(system.starTemperatureK)
        luminositySolar = system.starLuminositySolar
        massSolar = system.starMassSolar
        spectralClass = system.spectralClass ?? ""
    }

    /// Seeds follow the star id: an empty id falls back to the name.
    var effectiveStarId: String {
        let id = starId.trimmingCharacters(in: .whitespaces)
        return id.isEmpty ? name.trimmingCharacters(in: .whitespaces) : id
    }

    var isValid: Bool {
        !effectiveStarId.isEmpty && !name.trimmingCharacters(in: .whitespaces).isEmpty &&
            [temperatureK, luminositySolar, massSolar].allSatisfy { $0.isFinite && $0 > 0 } &&
            StarLimits.range(for: .mainSequence).contains(temperatureK)
    }

    var input: StarInput {
        StarInput(id: effectiveStarId, teffK: temperatureK, luminositySolar: luminositySolar, massSolar: massSolar,
                  spectralClass: spectralClass.isEmpty ? nil : spectralClass)
    }

    var system: PlanetSystem {
        var s = PlanetSystem(forging: input, name: name.trimmingCharacters(in: .whitespaces))
        if !spectralClass.isEmpty { s.spectralClass = spectralClass }
        return s
    }
}

struct ForgeSystemSheet: View {
    @ObservedObject var model: SystemModel
    @Environment(\.dismiss) private var dismiss
    @State private var form: ForgeStarForm

    init(model: SystemModel) {
        self.model = model
        _form = State(initialValue: ForgeStarForm(from: model.system))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("New System from Star").font(.headline)
            Text("PlanetForge builds the planets from the star. The same star id and values give the same system in PlanetGen and Galaxy Simulator.")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Form {
                TextField("Name", text: $form.name)
                TextField("Star id", text: $form.starId, prompt: Text(form.name))
                    .help("Catalogue id of the star; planet seeds derive from it. Empty: the name.")
                TextField("Temperature (K)", value: $form.temperatureK, format: .number.precision(.fractionLength(0)))
                TextField("Luminosity (L☉)", value: $form.luminositySolar, format: .number)
                TextField("Mass (M☉)", value: $form.massSolar, format: .number)
                TextField("Spectral class", text: $form.spectralClass, prompt: Text("optional, e.g. K2V"))
            }
            .formStyle(.grouped)
            Text(preview).font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Create") {
                    dismiss()
                    model.loadSample(form.system)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!form.isValid)
            }
        }
        .padding(20)
        .frame(width: 440)
    }

    private var preview: String {
        guard form.isValid else { return "Enter a name and positive values (2000–60000 K)." }
        let planets = PlanetForge.forge(form.input).planets
        if planets.isEmpty { return "No planets form around this star." }
        return "\(planets.count) planet\(planets.count == 1 ? "" : "s"): " + planets.map(\.fab).joined(separator: " ")
    }
}
