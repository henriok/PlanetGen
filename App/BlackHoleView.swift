import AppKit
import MetalKit
import PlanetCore
import PlanetRender
import SwiftUI

/// The bundled black hole examples, each a configuration of PlanetKit's `BlackHoleRenderer`.
enum BlackHoleExample: String, CaseIterable, Identifiable {
    case isolated = "Black hole"
    case companion = "With companion star"
    case accretionDisk = "With accretion disk"
    case cygnusX1 = "Cygnus X-1 (wind-fed disk)"
    case rocheOverflow = "Roche-lobe overflow (stream)"
    var id: String { rawValue }

    var summary: String {
        switch self {
        case .isolated:
            "An isolated 10 M☉ black hole without a disk. Only the shadow and the lensed star field behind it give it away."
        case .companion:
            "A dormant Gaia BH1–like pair: a 9.6 M☉ black hole and a Sun-like companion. With the star almost behind the hole, its light is bent into arcs around the shadow."
        case .accretionDisk:
            "An isolated 10 M☉ black hole with a thin accretion disk. The approaching side is brighter and bluer, and the far side of the disk is lensed above and below the shadow."
        case .cygnusX1:
            "Cygnus X-1: a 21 M☉ hole and a 41 M☉ blue supergiant 5.6 days apart. The supergiant's wind feeds a disk that heats the star's inner face."
        case .rocheOverflow:
            "A V404 Cyg–class X-ray binary: a 6 M☉ hole pulls gas off a K dwarf that fills its Roche lobe. The stream curves ahead of the hole and lights a hot spot on the disk rim."
        }
    }

    /// The complete system for this example (PlanetKit presets, disk state made explicit).
    var system: BlackHoleSystem {
        switch self {
        case .isolated:
            var s = BlackHoleSystem.isolated
            s.showAccretionDisk = false
            return s
        case .companion: return .gaiaBH1Like
        case .accretionDisk: return .isolated
        case .cygnusX1: return .cygnusX1Like
        case .rocheOverflow: return .rocheOverflowLike
        }
    }

    /// Orbiting pairs move by default; the lensing example holds its alignment.
    var orbitsByDefault: Bool { self == .cygnusX1 || self == .rocheOverflow }

    /// Applies the example to a renderer from a fresh state, including a framing camera.
    @MainActor
    func apply(to r: BlackHoleRenderer) {
        r.reset()
        r.system = system
        switch self {
        case .isolated, .accretionDisk:
            r.camera.distanceRs = 28; r.camera.pitch = 0.12
        case .companion:
            r.camera.distanceRs = 40; r.camera.pitch = 0.08
            // Just off the line of sight behind the hole, so the star is lensed into
            // arcs; the orbit is paused so the alignment stays in the live view.
            r.placeCompanionBehindHole(offsetRadians: 0.035)
            r.orbitTimeScale = 0
        case .cygnusX1:
            r.camera.distanceRs = 110; r.camera.pitch = 0.3
        case .rocheOverflow:
            r.camera.distanceRs = 70; r.camera.pitch = 0.45
        }
    }
}

/// Hosts the black hole renderer: drag orbits, scroll or pinch zooms.
final class BlackHoleMTKView: AdaptiveMTKView {
    var renderer: BlackHoleRenderer?

    override var acceptsFirstResponder: Bool { true }

    override func mouseDragged(with event: NSEvent) {
        renderer?.camera.drag(dx: Double(event.deltaX), dy: Double(event.deltaY))
    }

    override func scrollWheel(with event: NSEvent) {
        let f = exp(-Double(event.scrollingDeltaY) * (event.hasPreciseScrollingDeltas ? 0.01 : 0.1))
        renderer?.camera.zoom(f)
    }

    override func magnify(with event: NSEvent) { renderer?.camera.zoom(exp(-Double(event.magnification) * 2)) }

    override func keyboardDrag(dx: Double, dy: Double) -> Bool { renderer?.camera.drag(dx: dx, dy: dy); return renderer != nil }
    override func keyboardZoom(_ factor: Double) -> Bool { renderer?.camera.zoom(factor); return renderer != nil }
}

struct BlackHoleMetalView: NSViewRepresentable {
    let model: BlackHoleModel

    func makeNSView(context: Context) -> BlackHoleMTKView {
        let v = BlackHoleMTKView()
        v.describe = { [weak model] in model.map { "\($0.example.rawValue). \($0.example.summary)" } ?? "Black hole" }
        if let r = model.renderer { try? r.configure(view: v); v.renderer = r }
        return v
    }

    func updateNSView(_ v: BlackHoleMTKView, context: Context) {}
}

@MainActor
final class BlackHoleModel: ObservableObject {
    @Published var example: BlackHoleExample = .accretionDisk { didSet { load() } }
    /// Whether the companion moves along its orbit (paused by default so the lensing stays).
    @Published var orbitRunning = false { didSet { renderer?.orbitTimeScale = orbitRunning ? 1 : 0 } }
    /// Fast quality halves the ray-marching resolution (PlanetKit 0.10+); useful on smaller GPUs.
    @Published var fastQuality = UserDefaults.standard.bool(forKey: "blackHole.fastQuality") {
        didSet {
            renderer?.quality = fastQuality ? .battery : .high
            UserDefaults.standard.set(fastQuality, forKey: "blackHole.fastQuality")
        }
    }
    /// Frame rate and camera distance (`distanceRs`), observed only by the readouts.
    let stats = FrameStats()
    let renderer: BlackHoleRenderer?
    private var timer: Timer?

    init() {
        renderer = MTLCreateSystemDefaultDevice().flatMap { try? BlackHoleRenderer(device: $0) }
        load()
        ReduceMotion.observe { [weak self] in self?.orbitRunning = false }
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshStats() }
        }
    }

    private func refreshStats() {
        guard let r = renderer else { return }
        stats.update(fps: r.fps, ["distanceRs": r.camera.distanceRs])
    }

    func load() {
        guard let r = renderer else { return }
        example.apply(to: r)
        r.quality = fastQuality ? .battery : .high
        orbitRunning = example.orbitsByDefault
        r.orbitTimeScale = orbitRunning ? 1 : 0
        refreshStats()
    }

    /// Schwarzschild radius of the current hole in km.
    var horizonKm: Double { BlackHolePhysics.schwarzschildRadiusKm(massSolar: renderer?.massSolar ?? 10) }
}

struct BlackHoleView: View {
    @ObservedObject var model: BlackHoleModel

    var body: some View {
        BlackHoleMetalView(model: model)
            .frame(minWidth: 500, minHeight: 360)
            .background(.black)
            .overlay(alignment: .topLeading) {
                StatsLabel(stats: model.stats) { String(format: "camera %.0f Rs · %.0f fps", $0["distanceRs"], $0.fps) }
            }
    }
}

/// Black hole inspector: example, scale and rendering.
struct BlackHoleInspector: View {
    @ObservedObject var model: BlackHoleModel

    var body: some View {
        InspectorScroll {
            InspectorSection("Example", symbol: "circle.dashed.inset.filled") {
                Picker("Example", selection: $model.example) {
                    ForEach(BlackHoleExample.allCases) { Text($0.rawValue).tag($0) }
                }
                .labelsHidden().controlSize(.small)
                InspectorNote(model.example.summary)
                if model.example != .isolated && model.example != .accretionDisk {
                    CompactToggle("Orbit", $model.orbitRunning,
                                  help: "Let the companion move along its orbit; it soon leaves the line of sight behind the hole")
                }
                Button("Reset View") { model.load() }.controlSize(.small)
            }
            InspectorSection("Scale", symbol: "ruler") {
                InspectorValue("Horizon Rs", String(format: "%.0f km", model.horizonKm))
                StatsValue("Camera", stats: model.stats) { [km = model.horizonKm] in
                    String(format: "%.0f Rs (%.0f km)", $0["distanceRs"], $0["distanceRs"] * km)
                }
                InspectorNote("A stellar-mass hole is tiny, so the view is measured in Schwarzschild radii. The companion's size and distance are scaled for display.")
            }
            InspectorSection("Rendering", symbol: "speedometer") {
                CompactToggle("Fast", $model.fastQuality,
                              help: "Ray-march at half resolution: about five times faster, slightly softer")
                StatsValue("Frame rate", stats: model.stats) { String(format: "%.0f fps", $0.fps) }
            }
        }
    }
}
