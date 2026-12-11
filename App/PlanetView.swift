import MetalKit
import PlanetCore
import PlanetRender
import SwiftUI

/// Hosts the Metal view and translates mouse/trackpad input into orbit camera moves.
final class PlanetMTKView: MTKView {
    var renderer: PlanetRenderer?

    override var acceptsFirstResponder: Bool { true }

    override func mouseDragged(with event: NSEvent) {
        guard let r = renderer else { return }
        // Slower rotation when close to the surface.
        let k = 0.004 * min(1.0, r.camera.altitude * 2 + 0.002)
        // Drag moves the planet with the cursor (grab-and-rotate).
        r.camera.yaw += Double(event.deltaX) * k
        r.camera.pitch = max(-1.5, min(1.5, r.camera.pitch + Double(event.deltaY) * k))
    }

    override func scrollWheel(with event: NSEvent) {
        guard let r = renderer else { return }
        // Logarithmic zoom: same feel from orbit to treetop height.
        let factor = exp(Double(event.scrollingDeltaY) * (event.hasPreciseScrollingDeltas ? 0.01 : 0.1))
        r.camera.altitude = max(2e-5, min(8, r.camera.altitude * factor))
    }

    override func magnify(with event: NSEvent) {
        guard let r = renderer else { return }
        r.camera.altitude = max(2e-5, min(8, r.camera.altitude * exp(-Double(event.magnification) * 2)))
    }
}

struct PlanetView: NSViewRepresentable {
    let model: PlanetModel

    func makeNSView(context: Context) -> PlanetMTKView {
        let view = PlanetMTKView()
        if let r = model.renderer {
            try? r.configure(view: view)
            view.renderer = r
        }
        return view
    }

    func updateNSView(_ nsView: PlanetMTKView, context: Context) {}
}

/// Owns the renderer and publishes stats for the UI.
@MainActor
final class PlanetModel: ObservableObject {
    @Published var spec: PlanetSpec { didSet { renderer?.spec = spec } }
    @Published var fps: Double = 0
    @Published var patches = 0
    @Published var altitudeKm: Double = 0
    @Published var horizonTilt: Double = 0 { didSet { renderer?.camera.horizonTilt = horizonTilt } }
    @Published var spin = true { didSet { renderer?.spinSpeed = spin ? 0.01 : 0 } }
    let renderer: PlanetRenderer?
    private var timer: Timer?

    init(fab: String = "FAC") {
        let s = PlanetSpec.preset(FABCode(fab)!)
        spec = s
        renderer = MTLCreateSystemDefaultDevice().flatMap { try? PlanetRenderer(device: $0, spec: s) }
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshStats() }
        }
    }

    private func refreshStats() {
        guard let r = renderer else { return }
        fps = r.fps
        patches = r.patchCount
        altitudeKm = r.camera.altitude * spec.radiusKm
    }

    func load(fab: String) {
        guard let code = FABCode(fab) else { return }
        var s = PlanetSpec.preset(code, seed: spec.seed)
        s.name = spec.name == spec.fab.description ? code.description : spec.name
        spec = s
    }

    func setAltitudeKm(_ km: Double) { renderer?.camera.altitude = km / spec.radiusKm }

    func saveScreenshot() {
        guard let r = renderer else { return }
        let dir = FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask)[0].appendingPathComponent("PlanGen3")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let url = dir.appendingPathComponent("\(spec.fab)-\(String(spec.seed, radix: 16))-\(stamp).png")
        try? r.prepareOffscreen()
        try? r.capturePNG(to: url, width: 2560, height: 1600)
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}
