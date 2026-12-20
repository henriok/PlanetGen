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
final class BlackHoleMTKView: MTKView {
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
}

struct BlackHoleMetalView: NSViewRepresentable {
    let model: BlackHoleModel

    func makeNSView(context: Context) -> BlackHoleMTKView {
        let v = BlackHoleMTKView()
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
            renderer?.quality = fastQuality ? .fast : .full
            UserDefaults.standard.set(fastQuality, forKey: "blackHole.fastQuality")
        }
    }
    @Published private(set) var distanceRs = 0.0
    @Published private(set) var fps = 0.0
    let renderer: BlackHoleRenderer?
    private var timer: Timer?

    init() {
        renderer = MTLCreateSystemDefaultDevice().flatMap { try? BlackHoleRenderer(device: $0) }
        load()
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let r = self.renderer else { return }
                self.distanceRs = r.camera.distanceRs
                self.fps = r.fps
            }
        }
    }

    func load() {
        guard let r = renderer else { return }
        example.apply(to: r)
        r.quality = fastQuality ? .fast : .full
        orbitRunning = example.orbitsByDefault
        r.orbitTimeScale = orbitRunning ? 1 : 0
        distanceRs = r.camera.distanceRs
    }

    /// Schwarzschild radius of the current hole in km.
    var horizonKm: Double { BlackHolePhysics.schwarzschildRadiusKm(massSolar: renderer?.massSolar ?? 10) }
}

struct BlackHoleView: View {
    @ObservedObject var model: BlackHoleModel

    var body: some View {
        VStack(spacing: 0) {
            if model.renderer != nil {
                BlackHoleMetalView(model: model)
            } else {
                Text("Metal is not available on this Mac.").frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            Divider()
            HStack(spacing: 12) {
                Picker("Example", selection: $model.example) {
                    ForEach(BlackHoleExample.allCases) { Text($0.rawValue).tag($0) }
                }
                .frame(maxWidth: 280)
                Button("Reset View") { model.load() }
                Toggle("Fast", isOn: $model.fastQuality).toggleStyle(.checkbox)
                    .help("Ray-march at half resolution: about five times faster, slightly softer")
                if model.example != .isolated && model.example != .accretionDisk {
                    Toggle("Orbit", isOn: $model.orbitRunning).toggleStyle(.checkbox)
                        .help("Let the companion move along its orbit; it soon leaves the line of sight behind the hole")
                }
                Text(model.example.summary)
                    .font(.caption).foregroundStyle(.secondary)
                    .lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
                Text(scaleText)
                    .font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary)
            }
            .controlSize(.small)
            .padding(8)
        }
        .frame(minWidth: 700, minHeight: 440)
        .background(.black)
    }

    /// Real scale: the horizon is only tens of kilometres across.
    private var scaleText: String {
        let rs = model.horizonKm
        return String(format: "Rs %.0f km · camera %.0f Rs (%.0f km) · %.0f fps",
                      rs, model.distanceRs, model.distanceRs * rs, model.fps)
    }
}

struct BlackHoleWindowButton: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Show Black Holes") { openWindow(id: "blackhole") }.keyboardShortcut("b", modifiers: [.command, .option])
    }
}
