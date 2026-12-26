import AppKit
import MetalKit
import PlanetCore
import PlanetForge
import PlanetRender
import SwiftUI
import UniformTypeIdentifiers

/// Hosts the system renderer: drag orbits, scroll zooms, click focuses a
/// planet, double-click opens it in the planet editor.
final class SystemMTKView: AdaptiveMTKView {
    var renderer: SystemRenderer?
    var onOpen: ((Int) -> Void)?
    var onFocus: ((SystemFocus?) -> Void)?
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

    override func keyboardDrag(dx: Double, dy: Double) -> Bool { renderer?.camera.drag(dx: dx, dy: dy); return renderer != nil }
    override func keyboardZoom(_ factor: Double) -> Bool { renderer?.camera.zoom(factor); return renderer != nil }

    override func mouseUp(with event: NSEvent) {
        guard let r = renderer, event.clickCount > 0 else { return }
        let p = convert(event.locationInWindow, from: nil)
        let pt = CGPoint(x: p.x, y: bounds.height - p.y)
        let hit = r.body(at: pt, viewSize: bounds.size)
        if event.clickCount == 2, let hit { onOpen?(hit); return }
        // Ignore clicks that ended a drag.
        guard event.clickCount == 1, event.deltaX == 0, event.deltaY == 0 else { return }
        // A body wins; otherwise a pair's centre or orbit (Pluto–Charon); otherwise the whole system.
        let target: SystemFocus? = hit.map { .body($0) } ?? r.barycentre(at: pt, viewSize: bounds.size).map { .barycentre($0) }
        if target != nil || r.focusTarget != nil { onFocus?(target) }
    }
}

struct SystemMetalView: NSViewRepresentable {
    let model: SystemModel
    let onOpen: (Int) -> Void

    func makeNSView(context: Context) -> SystemMTKView {
        let v = SystemMTKView()
        if let r = model.renderer { try? r.configure(view: v); v.renderer = r }
        v.describe = { [weak model] in model?.accessibilityDescription ?? "Star system" }
        v.onOpen = onOpen
        v.onFocus = { target in model.focus(target) }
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

    func updateNSView(_ v: GuardView, context: Context) {
        if let window = v.window { Self.sync(window, edited: model.isDirty) }
    }

    /// Only on change: redundant window property writes fed AppKit title
    /// notifications back into SwiftUI and starved rendering (0.8 hang).
    static func sync(_ window: NSWindow, edited: Bool) {
        if window.isDocumentEdited != edited { window.isDocumentEdited = edited }
    }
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
        guard !model.isDirty else { return true }
        let restored = model.load(model.savedSystem)
        if restored { model.clearUndo() }
        return restored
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
    @Published private(set) var system: PlanetSystem = SystemSample.sol.system
    @Published private(set) var documentURL: URL?
    @Published private(set) var savedSystem: PlanetSystem = SystemSample.sol.system
    var isDirty: Bool { system != savedSystem }
    @Published var focused: Int?
    /// Barycentre the camera holds (e.g. "pluto-charon"); exclusive with `focused`.
    @Published var focusedBarycentre: String?
    @Published var buildMs: Double = 0
    /// Simulated time per second; default one week per second (Earth's year in about 52 s).
    @Published var rate: TimeRate = .week { didSet { renderer?.yearsPerSecond = rate.yearsPerSecond } }
    /// Old callers and saved values in years per second.
    var speed: Double {
        get { rate.yearsPerSecond }
        set { rate = TimeRate.nearest(yearsPerSecond: newValue) }
    }
    @Published var showOrbits = true { didSet { renderer?.showOrbits = showOrbits } }
    @Published var showBelts = true { didSet { renderer?.showBelts = showBelts } }
    @Published var showHabitableZone = false { didSet { renderer?.showHabitableZone = showHabitableZone } }
    /// Label for what is under the cursor (body, belt or habitable zone).
    @Published var hoverText: String?
    let renderer: SystemRenderer?

    init() {
        renderer = MTLCreateSystemDefaultDevice().flatMap { try? SystemRenderer(device: $0, system: SystemSample.sol.system) }
        // The zone itself shows which planets lie in it; the bodies list marks them.
        renderer?.showsHabitableMarkers = false
        // No rings around tiny bodies either: they read as unexplained circles (PlanetKit#107).
        renderer?.showsSmallBodyMarkers = false
        renderer?.yearsPerSecond = rate.yearsPerSecond
        buildMs = renderer?.buildMs ?? 0
        ReduceMotion.observe { [weak self] in self?.rate = .paused }
    }

    @discardableResult
    func load(_ s: PlanetSystem) -> Bool {
        do {
            guard let r = renderer else { throw StarEditError.rendererUnavailable }
            try r.setSystem(s)
            r.frameSystem()
            system = s
            focused = nil
            focusedBarycentre = nil
            buildMs = r.buildMs
            return true
        } catch {
            NSAlert(error: error).runModal()
            return false
        }
    }

    /// Last session's system (SessionRestore) and its file; no undo step.
    func restoreSession(_ s: PlanetSystem, saved: PlanetSystem, url: URL?) {
        guard let r = renderer, (try? r.setSystem(s)) != nil else { return }
        r.frameSystem()
        system = s
        savedSystem = saved
        // A file that was moved or deleted since: keep the system, as an unsaved copy.
        documentURL = url.flatMap { FileManager.default.fileExists(atPath: $0.path) ? $0 : nil }
        if documentURL == nil, url != nil { savedSystem = SystemSample.sol.system }
        buildMs = r.buildMs
    }

    func resetToSol() { loadSample(SystemSample.sol.system) }

    func loadSample(_ sample: PlanetSystem) {
        let before = snapshot
        guard confirmDiscardChanges(), load(sample) else { return }
        documentURL = nil
        savedSystem = system
        registerUndo(restoring: before, name: "Load \(sample.name)")
    }

    // MARK: Undo

    /// System, file and saved baseline, so undoing a sample load also gives back the file it replaced.
    private struct Snapshot { var system: PlanetSystem; var documentURL: URL?; var savedSystem: PlanetSystem }
    private var snapshot: Snapshot { Snapshot(system: system, documentURL: documentURL, savedSystem: savedSystem) }

    let undoManager: UndoManager = {
        let um = UndoManager()
        um.groupsByEvent = false
        um.levelsOfUndo = 100
        return um
    }()
    @Published private(set) var undoRevision = 0

    private func registerUndo(restoring old: Snapshot, name: String) {
        let um = undoManager
        um.beginUndoGrouping()
        um.registerUndo(withTarget: self) { model in
            MainActor.assumeIsolated { model.restore(old, name: name) }
        }
        um.setActionName(name)
        um.endUndoGrouping()
        undoRevision += 1
    }

    private func restore(_ s: Snapshot, name: String) {
        let current = snapshot
        guard let r = renderer, (try? r.setSystem(s.system)) != nil else { return }
        // Same bodies: keep the camera and focus. Different system: frame it afresh.
        if s.system.bodies.count == current.system.bodies.count { refocus() } else {
            r.frameSystem(); focused = nil; focusedBarycentre = nil
        }
        system = s.system
        documentURL = s.documentURL
        savedSystem = s.savedSystem
        buildMs = r.buildMs
        // Registered while undoing, so it becomes the redo step (and vice versa).
        registerUndo(restoring: current, name: name)
    }

    func undo() { if undoManager.canUndo { undoManager.undo() }; undoRevision += 1 }
    func redo() { if undoManager.canRedo { undoManager.redo() }; undoRevision += 1 }

    /// After discarding changes on close: the history refers to a state that is gone.
    func clearUndo() { undoManager.removeAllActions(); undoRevision += 1 }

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

    var accessibilityDescription: String {
        let planets = system.bodies.count
        var s = "Star system \(system.name), \(system.spectralClass ?? "star") with \(planets) \(planets == 1 ? "body" : "bodies")"
        if let i = focused, system.bodies.indices.contains(i) { s += ", focused on \(system.bodies[i].spec.name)" }
        else if let id = focusedBarycentre { s += ", focused on the \(id) pair" }
        return s
    }

    func focus(body i: Int) { focus(.body(i)) }

    func focus(_ target: SystemFocus?) {
        renderer?.focus(on: target)
        switch target {
        case .body(let i)?: focused = i; focusedBarycentre = nil
        case .barycentre(let id)?: focused = nil; focusedBarycentre = id
        case nil: focused = nil; focusedBarycentre = nil
        }
    }

    /// Re-applies the focus after the system was rebuilt.
    private func refocus() {
        if let id = focusedBarycentre { renderer?.focus(on: .barycentre(id)) } else { renderer?.focus(on: focused) }
    }

    func updateStar(_ star: ResolvedStar, input: StellarInput?, spectralClass: String) throws {
        for value in [star.temperatureK, star.radiusSolar, star.massSolar, star.luminositySolar] {
            guard value.isFinite, value > 0, Float(value).isFinite, Float(value) > 0 else {
                throw StarEditError.invalidValue("Resolved star")
            }
        }
        if let message = StarLimits.message(temperatureK: star.temperatureK, stage: star.stage) {
            throw StarEditError.outOfRange(message)
        }
        guard let renderer else { throw StarEditError.rendererUnavailable }
        var updated = system.applying(star, input: input)
        updated.spectralClass = spectralClass.isEmpty ? nil : spectralClass
        let before = snapshot
        try renderer.setSystem(updated)
        system = updated
        if before.system != updated { registerUndo(restoring: before, name: "Edit Star") }
        buildMs = renderer.buildMs
        refocus()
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
        if let message = StarLimits.message(temperatureK: temperature, stage: system.starProvenance?.stage ?? .mainSequence) {
            throw StarEditError.outOfRange(message)
        }
        guard let renderer else { throw StarEditError.rendererUnavailable }
        var updated = system
        updated.starTemperatureK = Float(temperature)
        updated.starRadiusSolar = radius
        updated.starMassSolar = mass
        updated.starLuminositySolar = luminosity
        updated.spectralClass = spectralClass.isEmpty ? nil : spectralClass
        updated.starProvenance = nil
        let before = snapshot
        try renderer.setSystem(updated)
        system = updated
        if before.system != updated { registerUndo(restoring: before, name: "Edit Star") }
        buildMs = renderer.buildMs
        refocus()
    }

    /// Puts the planet currently being edited into the system (replacing the
    /// focused body, or appended outside the outermost orbit).
    func insert(_ spec: PlanetSpec) {
        var s = system
        let before = snapshot
        let replacing = focused.map { $0 < s.bodies.count } ?? false
        if let i = focused, i < s.bodies.count {
            s.bodies[i].spec = spec
        } else {
            let outer = s.bodies.map(\.orbitAU).max() ?? 0.5
            s.bodies.append(SystemBody(spec: spec, orbitAU: outer * 1.6 + 0.4, phase: Double.random(in: 0..<(2 * .pi))))
        }
        let keep = focused
        guard load(s) else { return }
        if let keep { focus(body: keep) }
        registerUndo(restoring: before, name: replacing ? "Replace \(spec.name)" : "Add \(spec.name)")
    }

    func open() {
        let p = NSOpenPanel()
        p.allowedContentTypes = [UTType(importedAs: PlanetSystemDocument.typeIdentifier), .json]
        guard p.runModal() == .OK, let url = p.url else { return }
        open(url)
    }

    /// Reads a system file (Open panel, Finder, Dock). Returns false when
    /// the file could not be read or the user kept unsaved changes.
    @discardableResult
    func open(_ url: URL) -> Bool {
        do {
            let s = try Self.readSystem(Data(contentsOf: url))
            // Decode first so an unreadable file never triggers a discard prompt.
            guard confirmDiscardChanges(), load(s) else { return false }
            documentURL = url
            savedSystem = system
            RecentDocuments.shared.note(url)
            return true
        } catch {
            Self.openFailedAlert(url: url, error: error).runModal()
            return false
        }
    }

    /// "Can't open" with what is wrong in plain words; PlanetKit's load errors are not localised errors.
    static func openFailedAlert(url: URL, error: Error) -> NSAlert {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "“\(url.lastPathComponent)” can’t be opened."
        alert.informativeText = openFailureReason(error)
        return alert
    }

    nonisolated static func openFailureReason(_ error: Error) -> String {
        switch error {
        case PlanetDocument.LoadError.unsupportedVersion(let v):
            "It was saved by a newer version of PlanetGen (format version \(v)). Update PlanetGen to open it."
        case PlanetDocument.LoadError.notAPlanetFile:
            "It is not a PlanetGen star system file."
        case PlanetDocument.LoadError.invalid(let reason):
            "The file is damaged or incomplete (\(reason))."
        case is DecodingError:
            "The file is damaged or incomplete."
        case let e as CocoaError where e.code == .fileReadNoSuchFile:
            "The file no longer exists."
        case let e as CocoaError where e.code == .fileReadNoPermission:
            "PlanetGen is not allowed to read it."
        default:
            // Not JSON at all (JSONSerialization) or any other read failure.
            "The file is damaged or is not a PlanetGen file."
        }
    }

    /// Versioned `.planetsystem` envelopes must validate; legacy raw system JSON
    /// and Galaxy Simulator's old `data/systems/*.json` (schema_version 1) remain readable.
    nonisolated static func readSystem(_ data: Data) throws -> PlanetSystem {
        let header = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        if header?["format"] != nil { return try PlanetSystemDocument.decode(data).system }
        if DocumentKind.isGalaxySimulatorLegacy(header) { return try GalaxySimulatorLegacy.system(from: data) }
        return try JSONDecoder().decode(PlanetSystem.self, from: data)
    }

    /// Shows File ▸ New System from Star… (PlanetForge).
    @Published var showForgeSheet = false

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
        RecentDocuments.shared.note(url)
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
                    LightCurveView(variability: v, primaryTemperatureK: Double(model.system.starTemperatureK),
                                   time: { r.variabilityTime }, viewDirection: { r.camera.position })
                }
                .padding(8)
                .background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
                .padding(10)
            }
        }
        .focusedSceneValue(\.systemDocument, model)
    }
}

struct SystemToolbarButtons: View {
    @ObservedObject var model: SystemModel

    var body: some View {
        let _ = model.undoRevision
        Button { model.undo() } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
            .help(model.undoManager.canUndo ? "\(model.undoManager.undoMenuItemTitle) (⌘Z)" : "Nothing to undo")
            .disabled(!model.undoManager.canUndo)
        Button { model.redo() } label: { Label("Redo", systemImage: "arrow.uturn.forward") }
            .help(model.undoManager.canRedo ? "\(model.undoManager.redoMenuItemTitle) (⇧⌘Z)" : "Nothing to redo")
            .disabled(!model.undoManager.canRedo)
        Menu {
            ForEach(Array(SystemSample.groups.enumerated()), id: \.offset) { i, group in
                if i > 0 { Divider() }
                ForEach(group) { sample in Button(sample.rawValue) { model.loadSample(sample.system) } }
            }
            Divider()
            Button("New System from Star…") { model.showForgeSheet = true }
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
                if let w = model.system.starWind { InspectorValue("Wind", w.kind.label) }
                if let ns = model.system.neutronStar {
                    InspectorValue("Centre", ns.kind.label + String(format: ", %.3g s spin", ns.spinPeriodSeconds))
                }
                if model.system.nebula != nil || model.system.closeBinary != nil || model.system.protoplanetaryDisk != nil {
                    InspectorNote("This system's nebula, close pair or disk has its own close-up in Stellar Objects (⌘6).")
                }
                HStack(spacing: 4) {
                    Button("Edit in Close-up") { onShowStar() }
                        .help("Edit the star and see its surface: granulation, spots, flares and corona (⌘4)")
                }
                .controlSize(.small)
            }
            InspectorSection("Bodies", symbol: "list.bullet") {
                BodyRow(title: "Whole system", detail: "",
                        selected: model.focused == nil && model.focusedBarycentre == nil) { model.focus(SystemFocus?.none) }
                ForEach(model.system.barycentres, id: \.id) { bc in
                    BodyRow(title: bc.name, detail: "barycentre", selected: model.focusedBarycentre == bc.id) {
                        model.focus(.barycentre(bc.id))
                    }
                    .help("Hold the camera on the pair's common centre of mass")
                }
                ForEach(Array(model.system.bodies.enumerated()), id: \.offset) { i, b in
                    BodyRow(title: b.spec.name, detail: bodyDetail(b), selected: model.focused == i,
                            indent: b.parentId != nil, habitability: habitability(b)) { model.focus(body: i) }
                }
                HStack(spacing: 4) {
                    Button(model.focused == nil ? "Add Current Planet" : "Replace with Current Planet") {
                        model.insert(planet.spec)
                    }
                    .help(model.focused == nil ? "Add the planet you are editing to this system"
                          : "Replace the selected body with the planet you are editing")
                }
                .controlSize(.small).padding(.top, 4)
                InspectorNote("Click a body in the view to follow it, double-click to edit it. Click between a pair to follow its barycentre.")
            }
            InspectorSection("Display", symbol: "eye") {
                TimeRatePicker(title: "Time", rate: $model.rate,
                               help: "Simulated time per second. Moons need slow rates (the Moon circles Earth in 27 days); outer planets need fast ones.")
                if let r = model.renderer {
                    TimelineView(.periodic(from: .now, by: 0.5)) { _ in
                        InspectorValue("Elapsed", elapsedText(seconds: r.years * 31_557_600))
                    }
                }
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
        if !model.system.comets.isEmpty { parts.append("\(model.system.comets.count) comet\(model.system.comets.count == 1 ? "" : "s")") }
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

enum StarEditError: LocalizedError {
    case invalidValue(String)
    case rendererUnavailable
    case outOfRange(String)

    var errorDescription: String? {
        switch self {
        case .outOfRange(let message): message
        case .invalidValue(let name): "\(name) must be a positive, finite number within the rendering range."
        case .rendererUnavailable: "The system renderer is unavailable. Changes have not been applied."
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
