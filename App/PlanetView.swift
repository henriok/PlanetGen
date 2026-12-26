import MetalKit
import PlanetCore
import PlanetRender
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    /// Declared in Info.plist (UTExportedTypeDeclarations), conforms to JSON.
    static let planetDocument = UTType(exportedAs: "se.wannheden.planetgen.planet", conformingTo: .json)
}

/// Hosts the Metal view and translates mouse/trackpad input into orbit camera moves,
/// or into look, height and walking when standing on the surface.
final class PlanetMTKView: AdaptiveMTKView {
    var renderer: PlanetRenderer?
    weak var model: PlanetModel?

    override var acceptsFirstResponder: Bool { true }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        super.mouseDown(with: event)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let r = renderer else { return }
        if let model, model.isStanding {
            // Grab the view: dragging right turns left, like pulling the scene.
            model.look(dHeading: -Double(event.deltaX) * 0.15, dPitch: Double(event.deltaY) * 0.15)
            return
        }
        // Slower rotation when close to the surface.
        let k = 0.004 * min(1.0, r.camera.altitude * 2 + 0.002)
        // Drag moves the planet with the cursor (grab-and-rotate), freely over the poles.
        r.camera.drag(dx: Double(event.deltaX), dy: Double(event.deltaY), k: k)
    }

    override func scrollWheel(with event: NSEvent) {
        guard let r = renderer else { return }
        // Logarithmic zoom: same feel from orbit to treetop height.
        let factor = exp(Double(event.scrollingDeltaY) * (event.hasPreciseScrollingDeltas ? 0.01 : 0.1))
        if let model, model.isStanding { model.scaleEyeHeight(by: factor); return }
        r.camera.altitude = max(2e-5, min(8, r.camera.altitude * factor))
    }

    override func magnify(with event: NSEvent) {
        guard let r = renderer else { return }
        let factor = exp(-Double(event.magnification) * 2)
        if let model, model.isStanding { model.scaleEyeHeight(by: factor); return }
        r.camera.altitude = max(2e-5, min(8, r.camera.altitude * factor))
    }

    override func keyboardDrag(dx: Double, dy: Double) -> Bool {
        guard let r = renderer else { return false }
        r.camera.drag(dx: dx, dy: dy, k: 0.004 * min(1.0, r.camera.altitude * 2 + 0.002))
        return true
    }

    override func keyboardZoom(_ factor: Double) -> Bool {
        guard let r = renderer else { return false }
        if let model, model.isStanding { model.scaleEyeHeight(by: factor); return true }
        r.camera.altitude = max(2e-5, min(8, r.camera.altitude * factor))
        return true
    }

    override func keyDown(with event: NSEvent) {
        guard let model, model.isStanding else { super.keyDown(with: event); return }
        // WASD or arrow keys walk; Escape returns to orbit.
        switch event.keyCode {
        case 13, 126: model.walk(forward: 1, right: 0)   // W, up
        case 1, 125: model.walk(forward: -1, right: 0)   // S, down
        case 0, 123: model.walk(forward: 0, right: -1)   // A, left
        case 2, 124: model.walk(forward: 0, right: 1)    // D, right
        case 53: model.returnToOrbit()                   // Escape
        default: super.keyDown(with: event)
        }
    }
}

struct PlanetView: NSViewRepresentable {
    let model: PlanetModel

    func makeNSView(context: Context) -> PlanetMTKView {
        let view = PlanetMTKView()
        view.model = model
        view.describe = { [weak model] in model?.accessibilityDescription ?? "Planet" }
        if let r = model.renderer {
            try? r.configure(view: view)
            view.renderer = r
        }
        return view
    }

    func updateNSView(_ nsView: PlanetMTKView, context: Context) {}
}

extension PlanetModel {
    var accessibilityDescription: String {
        var s = "\(spec.name), a \(spec.fab.description) planet"
        if let text = surfaceLocationText { s += ", standing on the surface at \(text)" }
        else if spin { s += ", rotating" }
        return s
    }
}

/// Owns the renderer and publishes stats for the UI.
@MainActor
final class PlanetModel: ObservableObject {
    @Published var spec: PlanetSpec {
        didSet {
            renderer?.spec = spec
            if oldValue.name != spec.name { applySpin() }
            // Giants have no ground to stand on.
            if spec.fab.isGiant, standing != nil { returnToOrbit(animated: false) }
            if !restoring { noteEdit(from: oldValue) }
            // Hand edits that no longer fit the class change it (ACA grown to
            // 11 000 km with air is no longer "mini, airless"). Presets,
            // catalogue bodies and undo keep the code they bring.
            if !restoring, !applying, oldValue.fab == spec.fab, FABInference.relevantChange(from: oldValue, to: spec) {
                let code = FABInference.inferred(from: spec)
                if code != spec.fab { spec.fab = code }
            }
        }
    }
    private var applying = false

    @Published var bloomEnabled = true {
        didSet { renderer?.presentation.bloomEnabled = bloomEnabled }
    }

    // MARK: Undo
    //
    // The model owns the undo stack, shared by the planet and map views; the
    // Edit menu's Undo/Redo items are bound to it (see PlanetGenApp).
    // A slider drag produces many changes; the first one registers an undo step
    // that restores the value from before the drag, and further changes join it
    // until the controls have been still for a moment.

    let undoManager: UndoManager = {
        let um = UndoManager()
        um.groupsByEvent = false
        um.levelsOfUndo = 200
        return um
    }()
    @Published private(set) var undoRevision = 0
    private var inBurst = false
    private var burstEnd: DispatchWorkItem?
    private var restoring = false

    private func noteEdit(from old: PlanetSpec) {
        guard old != spec else { return }
        if !inBurst {
            inBurst = true
            registerUndo(restoring: old, name: Self.actionName(from: old, to: spec))
        }
        burstEnd?.cancel()
        let work = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { self?.commitEdit() } }
        burstEnd = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
    }

    /// Ends the current edit burst: the next change becomes a new undo step.
    func commitEdit() {
        burstEnd?.cancel(); burstEnd = nil
        inBurst = false
    }

    private func registerUndo(restoring old: PlanetSpec, name: String) {
        let um = undoManager
        um.beginUndoGrouping()
        um.registerUndo(withTarget: self) { model in
            MainActor.assumeIsolated { model.restore(old, name: name) }
        }
        um.setActionName(name)
        um.endUndoGrouping()
        undoRevision += 1
    }

    func undo() { commitEdit(); if undoManager.canUndo { undoManager.undo() }; undoRevision += 1 }
    func redo() { commitEdit(); if undoManager.canRedo { undoManager.redo() }; undoRevision += 1 }

    private func restore(_ s: PlanetSpec, name: String) {
        commitEdit()
        let current = spec
        restoring = true
        spec = s
        restoring = false
        // Registered while undoing, so it becomes the redo step (and vice versa).
        registerUndo(restoring: current, name: name)
    }

    /// Short Edit-menu label ("Undo Water", "Undo Load JDC") for a change.
    private static func actionName(from a: PlanetSpec, to b: PlanetSpec) -> String {
        if a.fab != b.fab || a.name != b.name { return "Load \(b.name)" }
        if a.seed != b.seed { return "Seed" }
        let fields: [(String, Bool)] = [
            ("Radius", a.radiusKm != b.radiusKm), ("Water", a.waterCoverage != b.waterCoverage),
            ("Vegetation", a.vegetation != b.vegetation), ("Mountains", a.mountainHeightKm != b.mountainHeightKm),
            ("Plates", a.plateCount != b.plateCount), ("Craters", a.craterDensity != b.craterDensity),
            ("Clouds", a.cloudCoverage != b.cloudCoverage), ("Axial Tilt", a.axialTiltDeg != b.axialTiltDeg),
            ("Ice Caps", a.iceCoverage != b.iceCoverage), ("Atmosphere", a.atmosphereDensity != b.atmosphereDensity),
            ("Star Temperature", a.starTemperatureK != b.starTemperatureK),
            ("Population", a.population != b.population), ("Tech Level", a.techLevel != b.techLevel),
            ("Haze", a.haze != b.haze), ("Volcanism", a.volcanism != b.volcanism), ("Aurora", a.aurora != b.aurora),
            ("Rings", a.hasRings != b.hasRings || a.ringInnerRadii != b.ringInnerRadii || a.ringOuterRadii != b.ringOuterRadii),
            ("Colour", a.rockColor != b.rockColor || a.vegetationColor != b.vegetationColor || a.oceanColor != b.oceanColor
                || a.atmosphereColor != b.atmosphereColor || a.cloudColor != b.cloudColor || a.bandColorA != b.bandColorA || a.bandColorB != b.bandColorB)
        ]
        let changed = fields.filter(\.1).map(\.0)
        return changed.count == 1 ? changed[0] : "Planet Edit"
    }
    /// fps, patch count and altitude for the stats overlay (not published here; see `FrameStats`).
    let stats = FrameStats()
    @Published var horizonTilt: Double = 0 { didSet { renderer?.camera.horizonTilt = horizonTilt } }
    /// Simulated time per second for the planet's rotation; one hour per
    /// second turns an Earth-like day in 24 s (the old fixed spin took ~10 min).
    @Published var spinRate: TimeRate = .hour { didSet { applySpin() } }
    /// Length of the day in hours; known Sol bodies use their own, else 24 h.
    var dayLengthHours: Double { abs(SolarDays.hours[spec.name.lowercased()] ?? 24) }   // retrograde comes from the axial tilt
    func applySpin() {
        // Radians per real second: 2π per day, scaled by the time rate.
        renderer?.spinSpeed = spin ? 2 * .pi * spinRate.secondsPerSecond / (dayLengthHours * 3_600) : 0
    }
    @Published var spin = true {
        didSet {
            applySpin()
            // Rotation moves the sun again, so a sun set on the ground no longer holds.
            if spin { surfaceSunAltitudeDeg = nil }
        }
    }
    /// PlanetKit's low surface detail for far patches: no per-pixel roads or city lights there, ~10 % faster from orbit.
    /// On by default since 1.0 (#43): far patches lose only the per-pixel roads and city lights.
    @Published var lowFarDetail = UserDefaults.standard.object(forKey: "planet.lowFarDetail") as? Bool ?? true {
        didSet { renderer?.surfaceDetail = lowFarDetail ? .low : .full; UserDefaults.standard.set(lowFarDetail, forKey: "planet.lowFarDetail") }
    }
    @Published var showGuides = UserDefaults.standard.bool(forKey: "showGuides") {
        didSet { renderer?.showGuides = showGuides; UserDefaults.standard.set(showGuides, forKey: "showGuides") }
    }
    // MARK: Surface view state (logic in SurfaceMode.swift)

    /// Observer on the ground, mirrored into `renderer.surface`; nil in orbit.
    @Published var standing: SurfaceCamera?
    /// Landing or take-off in progress (input is ignored meanwhile).
    @Published var surfaceTransitioning = false
    /// Sun altitude chosen on the ground, degrees; nil keeps the planet's own sun.
    @Published var surfaceSunAltitudeDeg: Double?
    var surfaceTransition: Task<Void, Never>?
    /// Sun direction from before landing, restored on take-off.
    var orbitSunDirection: SIMD3<Double>?

    let renderer: PlanetRenderer?
    private var timer: Timer?

    init(fab: String = "FAC") {
        let s = PlanetSpec.preset(FABCode(fab)!)
        spec = s
        renderer = MTLCreateSystemDefaultDevice().flatMap { try? PlanetRenderer(device: $0, spec: s, globalLayerSynchronous: false) }
        renderer?.showGuides = showGuides
        renderer?.surfaceDetail = lowFarDetail ? .low : .full
        applySpin()
        ReduceMotion.observe { [weak self] in self?.spin = false }
        // Global layer (rivers, climate, biomes) in the background: sliders stay responsive.
        renderer?.globalLayerSynchronous = false
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshStats() }
        }
    }

    private func refreshStats() {
        guard let r = renderer else { return }
        var values = ["patches": Double(r.patchCount),
                      "altitudeKm": r.surface.map { $0.heightAboveGroundM / 1000 } ?? r.camera.altitude * spec.radiusKm]
        // The sky readout moves with the spinning planet; keep it live while standing.
        if standing != nil, let sky = r.skyState() {
            values["sunAltitudeDeg"] = sky.sunAltitudeDeg.rounded()
            values["sunAzimuthDeg"] = sky.sunAzimuthDeg.rounded()
        }
        stats.update(fps: r.fps, values)
        let ready = r.globalFields != nil
        if ready != globalLayerReady { globalLayerReady = ready }
    }

    /// True once rivers, climate and biomes for the current spec are on the GPU.
    @Published var globalLayerReady = false
    /// Places can be listed: giants need no global layer (their places come from the spec).
    var placesReady: Bool { globalLayerReady || spec.fab.isGiant || spec.fab.isProtoplanet && spec.fab.kind == .gasGiant }
    /// Survey of remarkable places, keyed by the spec it was computed for.
    var poiCache: (spec: PlanetSpec, points: [PointOfInterest])?
    /// Last visited place, highlighted in the list and on the planet.
    @Published var selectedPOI: String?
    /// Expedition report sheet (#35).
    @Published var showReport = false
    @Published var showPOIMarkers = UserDefaults.standard.object(forKey: "poi.markers") as? Bool ?? true {
        didSet { UserDefaults.standard.set(showPOIMarkers, forKey: "poi.markers") }
    }

    /// Replaces the whole spec as one separate undo step (not merged with a slider drag).
    func apply(_ s: PlanetSpec) {
        commitEdit()
        applying = true
        spec = s
        applying = false
        commitEdit()
    }

    func load(fab: String) {
        guard let code = FABCode(fab), !code.findings.hasErrors else { return }
        var s = PlanetSpec.preset(code, seed: spec.seed)
        s.name = spec.name == spec.fab.description ? code.description : spec.name
        apply(s)
    }

    func load(entry: CatalogueEntry) {
        apply(entry.spec())
    }

    /// Back to the preset, keeping name and seed. A catalogue body (Io, Mars, ...)
    /// reverts to its own look, not just its FAB class defaults.
    func revertToPreset() {
        var s: PlanetSpec
        if let e = Catalogue.entry(named: spec.name), e.code == spec.fab {
            s = e.spec(seed: spec.seed)
        } else {
            s = PlanetSpec.preset(spec.fab, seed: spec.seed)
        }
        s.name = spec.name
        apply(s)
    }

    func newSeed() {
        var s = spec
        s.seed = UInt64.random(in: 0...UInt64.max)
        apply(s)
    }

    // MARK: Flat map

    /// Equirectangular colour map of the current planet, computed on the GPU.
    func albedoMapImage(width: Int = 2048) -> CGImage? {
        guard let r = renderer else { return nil }
        let height = width / 2
        var px = r.albedoMap(width: width, height: height)
        guard px.count == width * height * 4 else { return nil }
        return px.withUnsafeMutableBytes { raw in
            CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)?
                .makeImage()
        }
    }

    func exportMap() {
        guard let r = renderer else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "\(spec.name)-map.png"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try r.writeAlbedoMap(to: url, width: 4096, height: 2048); fileError = nil }
        catch { fileError = "Could not export map: \(error.localizedDescription)" }
    }

    func setAltitudeKm(_ km: Double) { renderer?.camera.altitude = km / spec.radiusKm }

    func resetOrientation() { renderer?.camera.resetOrientation() }

    /// Last open or save error, shown in the editor.
    @Published var fileError: String?

    func savePlanet() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.planetDocument]
        panel.nameFieldStringValue = "\(spec.name).\(PlanetDocument.fileExtension)"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try PlanetDocument(spec: spec).encoded().write(to: url, options: .atomic)
            fileError = nil
            RecentDocuments.shared.note(url)
        }
        catch { fileError = "Could not save: \(error.localizedDescription)" }
    }

    /// Last session's planet (SessionRestore): no undo step, no FAB re-inference.
    func restoreSession(_ s: PlanetSpec) {
        restoring = true
        spec = s
        restoring = false
        applySpin()
    }

    /// Returns the loaded FAB code so the editor can show it.
    func openPlanet() -> String? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.planetDocument, .json]
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        return openPlanet(url)
    }

    /// Reads a `.planet` file (Open panel, Finder, Dock); returns its FAB code when loaded.
    @discardableResult
    func openPlanet(_ url: URL) -> String? {
        do {
            let doc = try PlanetDocument.decode(try Data(contentsOf: url))
            if let error = doc.spec.findings.errors.first {
                fileError = "Not loaded: \(error.message)"
                return nil
            }
            apply(doc.spec)
            fileError = nil
            RecentDocuments.shared.note(url)
            return doc.spec.fab.description
        } catch {
            fileError = "\(url.lastPathComponent): \(error)"
            return nil
        }
    }

    func saveScreenshot() {
        guard let r = renderer else { return }
        let dir = FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask)[0].appendingPathComponent("PlanetGen")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let url = dir.appendingPathComponent("\(spec.fab)-\(String(spec.seed, radix: 16))-\(stamp).png")
        try? r.prepareOffscreen()
        try? r.capturePNG(to: url, width: 2560, height: 1600)
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}
