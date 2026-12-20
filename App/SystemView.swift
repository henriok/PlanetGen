import AppKit
import MetalKit
import PlanetCore
import PlanetRender
import SwiftUI
import UniformTypeIdentifiers

/// Hosts the system renderer: drag orbits, scroll zooms, click focuses a
/// planet, double-click opens it in the planet editor.
final class SystemMTKView: MTKView {
    var renderer: SystemRenderer?
    var onOpen: ((Int) -> Void)?
    var onFocus: ((Int?) -> Void)?
    var onHover: ((String?) -> Void)?

    override var acceptsFirstResponder: Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow],
                                       owner: self))
    }

    override func mouseMoved(with event: NSEvent) {
        guard let r = renderer else { return }
        let p = convert(event.locationInWindow, from: nil)
        onHover?(r.hoverLabel(at: CGPoint(x: p.x, y: bounds.height - p.y), viewSize: bounds.size))
    }

    override func mouseExited(with event: NSEvent) { onHover?(nil) }

    override func mouseDragged(with event: NSEvent) {
        renderer?.camera.drag(dx: Double(event.deltaX), dy: Double(event.deltaY))
        onHover?(nil)
    }

    override func scrollWheel(with event: NSEvent) {
        let f = exp(-Double(event.scrollingDeltaY) * (event.hasPreciseScrollingDeltas ? 0.01 : 0.1))
        renderer?.camera.zoom(f)
    }

    override func magnify(with event: NSEvent) { renderer?.camera.zoom(exp(-Double(event.magnification) * 2)) }

    override func mouseUp(with event: NSEvent) {
        guard let r = renderer, event.clickCount > 0 else { return }
        let p = convert(event.locationInWindow, from: nil)
        let pt = CGPoint(x: p.x, y: bounds.height - p.y)
        let hit = r.body(at: pt, viewSize: bounds.size)
        if event.clickCount == 2, let hit { onOpen?(hit); return }
        if event.clickCount == 1 && hit != nil || event.clickCount == 1 && hit == nil && r.focus != nil {
            // Ignore clicks that ended a drag.
            if event.deltaX == 0 && event.deltaY == 0 { r.focus(on: hit); onFocus?(hit) }
        }
    }
}

struct SystemMetalView: NSViewRepresentable {
    let model: SystemModel
    let onOpen: (Int) -> Void

    func makeNSView(context: Context) -> SystemMTKView {
        let v = SystemMTKView()
        if let r = model.renderer { try? r.configure(view: v); v.renderer = r }
        v.onOpen = onOpen
        v.onFocus = { i in model.focused = i }
        v.onHover = { text in if model.hoverText != text { model.hoverText = text } }
        return v
    }

    func updateNSView(_ v: SystemMTKView, context: Context) {
        v.onOpen = onOpen
    }
}

/// Installs the system document's close guard on the main window and marks
/// it edited while the system has unsaved changes, whichever view is showing.
struct SystemDocumentWindowGuard: NSViewRepresentable {
    @ObservedObject var model: SystemModel

    final class GuardView: NSView {
        var model: SystemModel?
        private var closeGuard: SystemWindowCloseGuard?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window, let model, closeGuard == nil else { return }
            let g = SystemWindowCloseGuard(model: model, original: window.delegate)
            closeGuard = g
            window.delegate = g
            window.isDocumentEdited = model.isDirty
        }
    }

    func makeNSView(context: Context) -> GuardView {
        let v = GuardView()
        v.model = model
        return v
    }

    func updateNSView(_ v: GuardView, context: Context) { v.window?.isDocumentEdited = model.isDirty }
}

/// Preserve SwiftUI's window delegate while intercepting destructive closes.
@MainActor
private final class SystemWindowCloseGuard: NSObject, NSWindowDelegate {
    let model: SystemModel
    nonisolated(unsafe) let original: NSWindowDelegate?

    init(model: SystemModel, original: NSWindowDelegate?) {
        self.model = model
        self.original = original
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard model.confirmDiscardChanges() else { return false }
        guard original?.windowShouldClose?(sender) ?? true else { return false }
        // A reopened window must not resurrect changes explicitly discarded here.
        return !model.isDirty || model.load(model.savedSystem)
    }

    override func responds(to selector: Selector!) -> Bool {
        super.responds(to: selector) || (original?.responds(to: selector) ?? false)
    }

    override func forwardingTarget(for selector: Selector!) -> Any? {
        original?.responds(to: selector) == true ? original : super.forwardingTarget(for: selector)
    }
}

@MainActor
final class SystemModel: ObservableObject {
    @Published private(set) var system: PlanetSystem = .sol
    @Published private(set) var documentURL: URL?
    @Published private(set) var savedSystem: PlanetSystem = .sol
    var isDirty: Bool { system != savedSystem }
    @Published var focused: Int?
    @Published var buildMs: Double = 0
    @Published var speed: Double = 0.05 { didSet { renderer?.yearsPerSecond = speed } }
    @Published var showOrbits = true { didSet { renderer?.showOrbits = showOrbits } }
    @Published var showBelts = true { didSet { renderer?.showBelts = showBelts } }
    @Published var showHabitableZone = false { didSet { renderer?.showHabitableZone = showHabitableZone } }
    /// Label for what is under the cursor (body, belt or habitable zone).
    @Published var hoverText: String?
    /// The star editor sheet, opened from the inspector.
    @Published var editingStar = false
    let renderer: SystemRenderer?

    init() {
        renderer = MTLCreateSystemDefaultDevice().flatMap { try? SystemRenderer(device: $0, system: .sol) }
        buildMs = renderer?.buildMs ?? 0
    }

    @discardableResult
    func load(_ s: PlanetSystem) -> Bool {
        do {
            guard let r = renderer else { throw StarEditError.rendererUnavailable }
            try r.setSystem(s)
            r.frameSystem()
            system = s
            focused = nil
            buildMs = r.buildMs
            return true
        } catch {
            NSAlert(error: error).runModal()
            return false
        }
    }

    func resetToSol() { loadSample(.sol) }

    func loadSample(_ sample: PlanetSystem) {
        guard confirmDiscardChanges(), load(sample) else { return }
        documentURL = nil
        savedSystem = system
    }

    func confirmDiscardChanges() -> Bool {
        guard isDirty else { return true }
        let alert = NSAlert()
        alert.messageText = "Save changes to \(documentURL?.lastPathComponent ?? system.name)?"
        alert.informativeText = "Your changes will be lost if you don’t save them."
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Don’t Save")
        switch alert.runModal() {
        case .alertFirstButtonReturn: return save()
        case .alertThirdButtonReturn: return true
        default: return false
        }
    }

    func focus(_ i: Int?) { renderer?.focus(on: i); focused = i }

    func updateStar(_ star: ResolvedStar, input: StellarInput?, spectralClass: String) throws {
        for value in [star.temperatureK, star.radiusSolar, star.massSolar, star.luminositySolar] {
            guard value.isFinite, value > 0, Float(value).isFinite, Float(value) > 0 else {
                throw StarEditError.invalidValue("Resolved star")
            }
        }
        guard let renderer else { throw StarEditError.rendererUnavailable }
        var updated = system.applying(star, input: input)
        updated.spectralClass = spectralClass.isEmpty ? nil : spectralClass
        try renderer.setSystem(updated)
        system = updated
        buildMs = renderer.buildMs
        renderer.focus(on: focused)
    }

    /// Updates only the host star, preserving body specs, seeds and orbital elements.
    func updateStar(temperature: Double, radius: Double, mass: Double, luminosity: Double,
                    spectralClass: String) throws {
        for (name, value) in [("Temperature", temperature), ("Radius", radius),
                              ("Mass", mass), ("Luminosity", luminosity)] {
            guard value.isFinite, value > 0, Float(value).isFinite, Float(value) > 0 else {
                throw StarEditError.invalidValue(name)
            }
        }
        guard let renderer else { throw StarEditError.rendererUnavailable }
        var updated = system
        updated.starTemperatureK = Float(temperature)
        updated.starRadiusSolar = radius
        updated.starMassSolar = mass
        updated.starLuminositySolar = luminosity
        updated.spectralClass = spectralClass.isEmpty ? nil : spectralClass
        updated.starProvenance = nil
        try renderer.setSystem(updated)
        system = updated
        buildMs = renderer.buildMs
        renderer.focus(on: focused)
    }

    /// Puts the planet currently being edited into the system (replacing the
    /// focused body, or appended outside the outermost orbit).
    func insert(_ spec: PlanetSpec) {
        var s = system
        if let i = focused, i < s.bodies.count {
            s.bodies[i].spec = spec
        } else {
            let outer = s.bodies.map(\.orbitAU).max() ?? 0.5
            s.bodies.append(SystemBody(spec: spec, orbitAU: outer * 1.6 + 0.4, phase: Double.random(in: 0..<(2 * .pi))))
        }
        let keep = focused
        load(s)
        if let keep { focus(keep) }
    }

    func open() {
        let p = NSOpenPanel()
        p.allowedContentTypes = [UTType(importedAs: PlanetSystemDocument.typeIdentifier), .json]
        guard p.runModal() == .OK, let url = p.url else { return }
        do {
            let data = try Data(contentsOf: url)
            // Legacy raw system JSON remains readable; versioned envelopes must validate.
            let header = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            let s = header?["format"] != nil
                ? try PlanetSystemDocument.decode(data).system
                : try JSONDecoder().decode(PlanetSystem.self, from: data)
            // Decode first so an unreadable file never triggers a discard prompt.
            guard confirmDiscardChanges(), load(s) else { return }
            documentURL = url
            savedSystem = system
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    @discardableResult
    func save(asNewFile: Bool = false) -> Bool {
        if !asNewFile, let documentURL { return save(to: documentURL) }
        let p = NSSavePanel()
        p.allowedContentTypes = [UTType(importedAs: PlanetSystemDocument.typeIdentifier)]
        p.nameFieldStringValue = documentURL?.lastPathComponent ?? "\(system.name).\(PlanetSystemDocument.fileExtension)"
        p.directoryURL = documentURL?.deletingLastPathComponent()
        guard p.runModal() == .OK, let url = p.url else { return false }
        do {
            try write(to: url)
            return true
        } catch {
            NSAlert(error: error).runModal()
            return false
        }
    }

    private func save(to url: URL) -> Bool {
        do {
            try write(to: url)
            return true
        } catch {
            NSAlert(error: error).runModal()
            return false
        }
    }

    /// Change the saved baseline only after a successful atomic write.
    func write(to url: URL) throws {
        try PlanetSystemDocument(system: system).encoded().write(to: url, options: .atomic)
        documentURL = url
        savedSystem = system
    }
}

/// The star system view: the renderer with a hover label and the light curve.
struct SystemView: View {
    @ObservedObject var planet: PlanetModel
    @ObservedObject var model: SystemModel
    /// Called after a double-clicked body was opened in the planet editor.
    var onOpenPlanet: () -> Void = {}

    var body: some View {
        SystemMetalView(model: model) { i in
            planet.apply(model.system.spec(of: model.system.bodies[i]))
            onOpenPlanet()
        }
        .frame(minWidth: 500, minHeight: 360)
        .background(.black)
        .overlay(alignment: .topLeading) {
            if let text = model.hoverText {
                Text(text)
                    .font(.system(.caption, design: .monospaced))
                    .padding(6)
                    .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 5))
                    .foregroundStyle(.white)
                    .padding(10)
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .bottomLeading) {
            if let v = model.system.variability, let r = model.renderer {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(v.kind.label) · \(LightCurveView.period(v.periodDays))")
                        .font(.system(size: 10, design: .monospaced)).foregroundStyle(.white.opacity(0.8))
                    LightCurveView(variability: v) { r.variabilityTime }
                }
                .padding(8)
                .background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
                .padding(10)
            }
        }
        .focusedSceneValue(\.systemDocument, model)
        .sheet(isPresented: $model.editingStar) { StarEditor(model: model) }
    }
}

struct SystemToolbarButtons: View {
    @ObservedObject var model: SystemModel

    var body: some View {
        Menu {
            ForEach(Array(SystemSample.groups.enumerated()), id: \.offset) { i, group in
                if i > 0 { Divider() }
                ForEach(group) { sample in Button(sample.rawValue) { model.loadSample(sample.system) } }
            }
        } label: { Label("Samples", systemImage: "sparkles") }
            .help("Load a sample system: Sol, debris disks, variable stars")
        Button { model.open() } label: { Label("Open System…", systemImage: "folder") }
            .help("Open a .planetsystem file (⌘O)")
        Button { model.save() } label: { Label("Save System", systemImage: "square.and.arrow.down") }
            .help("Save the system (⌘S)")
    }
}

/// System inspector: document, star, bodies and what the view shows.
struct SystemInspector: View {
    @ObservedObject var planet: PlanetModel
    @ObservedObject var model: SystemModel
    var onShowStar: () -> Void

    var body: some View {
        InspectorScroll {
            InspectorSection("System", symbol: "circle.circle") {
                InspectorValue("Name", model.system.name)
                InspectorValue("Contents", contents)
                if let url = model.documentURL { InspectorValue("File", url.lastPathComponent) }
                HStack(spacing: 4) {
                    Button("Open…") { model.open() }
                    Button("Save") { model.save() }
                    Button("Save As…") { model.save(asNewFile: true) }
                }
                .controlSize(.small)
                if model.isDirty { InspectorNote("Unsaved changes.") }
            }
            InspectorSection("Star", symbol: "sun.max") {
                InspectorValue("Class", model.system.spectralClass ?? "—")
                InspectorValue("Temperature", String(format: "%.0f K", Double(model.system.starTemperatureK)))
                InspectorValue("Radius", String(format: "%.3g R☉", model.system.starRadiusSolar))
                InspectorValue("Luminosity", String(format: "%.3g L☉", model.system.starLuminositySolar))
                InspectorValue("Mass", String(format: "%.3g M☉", model.system.starMassSolar))
                if let v = model.system.variability {
                    InspectorValue("Variability", "\(v.kind.label), \(LightCurveView.period(v.periodDays)), \(String(format: "%.1f", v.amplitudeMag)) mag")
                }
                HStack(spacing: 4) {
                    Button("Edit Star…") { model.editingStar = true }
                    Button("Close-up") { onShowStar() }
                        .help("The star's surface: granulation, spots, flares and corona (⌘4)")
                }
                .controlSize(.small)
            }
            InspectorSection("Bodies", symbol: "list.bullet") {
                BodyRow(title: "Whole system", detail: "", selected: model.focused == nil) { model.focus(nil) }
                ForEach(Array(model.system.bodies.enumerated()), id: \.offset) { i, b in
                    BodyRow(title: b.spec.name, detail: bodyDetail(b), selected: model.focused == i,
                            indent: b.parentId != nil, habitability: habitability(b)) { model.focus(i) }
                }
                HStack(spacing: 4) {
                    Button(model.focused == nil ? "Add Current Planet" : "Replace with Current Planet") {
                        model.insert(planet.spec)
                    }
                    .help(model.focused == nil ? "Add the planet you are editing to this system"
                          : "Replace the selected body with the planet you are editing")
                }
                .controlSize(.small).padding(.top, 4)
                InspectorNote("Click a body in the view to follow it, double-click to edit it.")
            }
            InspectorSection("Display", symbol: "eye") {
                CompactSlider("Speed", $model.speed, 0...0.5, help: "Simulated years per second")
                CompactToggle("Orbits", $model.showOrbits)
                if !model.system.belts.isEmpty {
                    CompactToggle("Belts", $model.showBelts, help: "Asteroid belts, Kuiper belts and debris disks")
                }
                if model.system.blackHole == nil {
                    CompactToggle("Habitable zone", $model.showHabitableZone,
                                  help: "Where liquid water is possible (Kopparapu et al. 2014); planets inside are marked with a leaf in the bodies list")
                }
                InspectorNote(String(format: "Built in %.0f ms.", model.buildMs))
            }
        }
    }

    private var contents: String {
        var parts = ["\(model.system.bodies.count) bodies"]
        if !model.system.belts.isEmpty { parts.append("\(model.system.belts.count) belt\(model.system.belts.count == 1 ? "" : "s")") }
        return parts.joined(separator: ", ")
    }

    /// 1 conservative, 0.5 optimistic, 0 outside; nothing around a black hole.
    private func habitability(_ b: SystemBody) -> Double {
        model.system.blackHole == nil ? model.system.habitability(of: b) : 0
    }

    private func bodyDetail(_ b: SystemBody) -> String {
        if b.component != nil { return "\(b.spec.fab.description) · pair" }
        if let km = b.orbitKm { return String(format: "%@ · %.0f km", b.spec.fab.description, km) }
        return String(format: "%@ · %.2f AU", b.spec.fab.description, b.orbitAU)
    }
}

/// Selectable row in the bodies list.
private struct BodyRow: View {
    let title: String
    let detail: String
    let selected: Bool
    var indent = false
    var habitability = 0.0
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(title).font(.system(size: 11, weight: selected ? .semibold : .regular))
                if habitability > 0 {
                    // Filled: conservative habitable zone; outlined: optimistic margin.
                    Image(systemName: habitability >= 1 ? "leaf.fill" : "leaf")
                        .font(.system(size: 9)).foregroundStyle(.green)
                        .help(habitability >= 1 ? "In the habitable zone" : "In the optimistic habitable zone")
                        .accessibilityLabel(habitability >= 1 ? "habitable zone" : "optimistic habitable zone")
                }
                Spacer()
                Text(detail).font(.system(size: 10, design: .monospaced)).foregroundStyle(.secondary)
            }
            .padding(.vertical, 2).padding(.horizontal, 4)
            .padding(.leading, indent ? 10 : 0)
            .background(selected ? Color.accentColor.opacity(0.25) : .clear, in: RoundedRectangle(cornerRadius: 4))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private enum StarEditError: LocalizedError {
    case invalidValue(String)
    case rendererUnavailable

    var errorDescription: String? {
        switch self {
        case .invalidValue(let name): "\(name) must be a positive, finite number within the rendering range."
        case .rendererUnavailable: "The system renderer is unavailable. Changes have not been applied."
        }
    }
}

/// A draft prevents partially typed values from rebuilding the system.
private struct StarEditor: View {
    @ObservedObject var model: SystemModel
    @Environment(\.dismiss) private var dismiss
    @State private var temperature = ""
    @State private var radius = ""
    @State private var mass = ""
    @State private var luminosity = ""
    @State private var spectralClass = ""
    @State private var error: String?
    @State private var modelled = false
    @State private var stage: StellarStage = .mainSequence
    @State private var driver = "temperatureRadius"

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

    private var resolved: ResolvedStar? { try? resolution.get() }

    private var validationMessage: String? {
        for (name, text) in [("Temperature", temperature), ("Radius", radius),
                             ("Mass", mass), ("Luminosity", luminosity)] {
            guard let value = Double(text), value.isFinite, value > 0,
                  Float(value).isFinite, Float(value) > 0 else {
                return "\(name): enter a positive number within the rendering range (for example 0.8)."
            }
        }
        return nil
    }

    private var values: (Double, Double, Double, Double)? {
        guard validationMessage == nil, let t = Double(temperature), let r = Double(radius),
              let m = Double(mass), let l = Double(luminosity) else { return nil }
        return (t, r, m, l)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Edit Star").font(.title2)
            Text("Catalogue ID: \(model.system.starId ?? "—")")
                .font(.caption).foregroundStyle(.secondary)
            Toggle("Modelled star (derive linked values)", isOn: $modelled)
            Form {
                Picker("Stellar stage", selection: $stage) {
                    Text("Main sequence").tag(StellarStage.mainSequence)
                    Text("Giant").tag(StellarStage.giant)
                    Text("White dwarf").tag(StellarStage.whiteDwarf)
                }
                if modelled {
                    Picker("Authoritative inputs", selection: $driver) {
                        Text("Temperature + radius").tag("temperatureRadius")
                        Text("Temperature + luminosity").tag("temperatureLuminosity")
                        Text("Radius + luminosity").tag("radiusLuminosity")
                        if stage == .mainSequence { Text("Mass (approximate)").tag("mass") }
                        if stage == .whiteDwarf { Text("Mass + temperature (approximate)").tag("whiteDwarf") }
                    }
                }
                if !modelled || ["temperatureRadius", "temperatureLuminosity", "whiteDwarf"].contains(driver) {
                    TextField("Temperature (K)", text: $temperature)
                }
                if !modelled || ["temperatureRadius", "radiusLuminosity"].contains(driver) {
                    TextField("Radius (solar radii)", text: $radius)
                }
                TextField("Mass (solar masses)", text: $mass)
                if !modelled || ["temperatureLuminosity", "radiusLuminosity"].contains(driver) {
                    TextField("Luminosity (solar units)", text: $luminosity)
                }
                TextField("Observed spectral label", text: $spectralClass)
            }
            if let star = resolved {
                Text(String(format: "T %.1f K · R %.5g R☉ · L %.5g L☉ · M %.5g M☉",
                            star.temperatureK, star.radiusSolar, star.luminositySolar, star.massSolar))
                    .font(.caption.monospaced())
                Text("Approximate temperature class: \(star.temperatureClass?.description ?? "—")")
                    .font(.caption).foregroundStyle(.secondary)
                ForEach(Array(star.warnings.enumerated()), id: \.offset) { _, warning in
                    Text(warning.message).font(.caption).foregroundStyle(.orange)
                }
            } else if case .failure(let failure) = resolution {
                Text((failure as? StellarModelError)?.code ?? failure.localizedDescription)
                    .font(.caption).foregroundStyle(.red)
            }
            Text("Catalogue values remain as entered. Modelled values use PlanetKit’s shared physics. The observed spectral label is never inferred or overwritten.")
                .font(.caption).foregroundStyle(.secondary)
            if let error { Text(error).font(.caption).foregroundStyle(.red) }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Apply") {
                    guard let resolved else { return }
                    do {
                        try model.updateStar(resolved, input: modelled ? stellarInput : nil,
                                             spectralClass: spectralClass.trimmingCharacters(in: .whitespacesAndNewlines))
                        dismiss()
                    } catch { self.error = error.localizedDescription }
                }
                .disabled(resolved == nil).keyboardShortcut(.defaultAction)
            }
        }
        .padding(24).frame(width: 540)
        .onChange(of: stage) { _, _ in
            if driver == "mass" && stage != .mainSequence || driver == "whiteDwarf" && stage != .whiteDwarf {
                driver = "temperatureRadius"
            }
        }
        .onAppear {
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
        }
    }
}

private struct SystemDocumentKey: FocusedValueKey {
    typealias Value = SystemModel
}

extension FocusedValues {
    var systemDocument: SystemModel? {
        get { self[SystemDocumentKey.self] }
        set { self[SystemDocumentKey.self] = newValue }
    }
}
