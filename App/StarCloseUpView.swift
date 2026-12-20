import AppKit
import MetalKit
import PlanetCore
import PlanetRender
import SwiftUI

/// Star close-up (PlanetKit `StarSurfaceRenderer`): the System window's star
/// with granulation, spots, flares, prominences, chromosphere and corona.
final class StarMTKView: MTKView {
    var renderer: StarSurfaceRenderer?
    override var acceptsFirstResponder: Bool { true }

    override func mouseDragged(with event: NSEvent) {
        guard let r = renderer else { return }
        r.camera.yaw -= Double(event.deltaX) * 0.005
        r.camera.pitch = min(max(r.camera.pitch + Double(event.deltaY) * 0.005, -1.45), 1.45)
    }

    override func scrollWheel(with event: NSEvent) {
        renderer?.camera.zoom(exp(-Double(event.scrollingDeltaY) * (event.hasPreciseScrollingDeltas ? 0.01 : 0.1)))
    }

    override func magnify(with event: NSEvent) { renderer?.camera.zoom(exp(-Double(event.magnification) * 2)) }
}

struct StarMetalView: NSViewRepresentable {
    let model: StarCloseUpModel
    func makeNSView(context: Context) -> StarMTKView {
        let v = StarMTKView()
        if let r = model.renderer { try? r.configure(view: v); v.renderer = r }
        return v
    }
    func updateNSView(_ v: StarMTKView, context: Context) {}
}

@MainActor
final class StarCloseUpModel: ObservableObject {
    let renderer: StarSurfaceRenderer?
    @Published private(set) var system: PlanetSystem?
    @Published var activity = 0.5 { didSet { if activity != renderer?.surface.activity { renderer?.surface.activity = activity } } }
    @Published var rotating = true { didSet { renderer?.rotationTimeScale = rotating ? 1 : 0 } }
    @Published private(set) var fps = 0.0
    @Published private(set) var distanceRadii = 0.0
    private var timer: Timer?

    init() {
        renderer = MTLCreateSystemDefaultDevice().flatMap { try? StarSurfaceRenderer(device: $0) }
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let r = self.renderer else { return }
                self.fps = r.fps
                self.distanceRadii = r.camera.distanceRadii
            }
        }
    }

    /// Shows a system's star with its typical surface for that spectral type.
    func show(_ s: PlanetSystem) {
        guard let r = renderer, s != system else { return }
        // Only the star matters here: skip rebuilds when planets change.
        if let old = system, old.starTemperatureK == s.starTemperatureK, old.starRadiusSolar == s.starRadiusSolar,
           old.variability == s.variability, old.starId == s.starId { system = s; return }
        r.camera = StarCamera()
        r.apply(s)
        system = s
        activity = r.surface.activity
    }

    func resetView() {
        guard let s = system else { return }
        system = nil
        show(s)
    }
}

struct StarCloseUpView: View {
    @ObservedObject var systemModel: SystemModel
    @ObservedObject var model: StarCloseUpModel

    var body: some View {
        VStack(spacing: 0) {
            if model.renderer != nil {
                StarMetalView(model: model)
            } else {
                Text("Metal is not available on this Mac.").frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            Divider()
            HStack(spacing: 12) {
                Text(starTitle).font(.system(size: 12, weight: .semibold))
                if let r = model.renderer, r.surface.convective {
                    HStack(spacing: 4) {
                        Text("Activity").foregroundStyle(.secondary)
                        Slider(value: $model.activity, in: 0...1).frame(width: 110)
                    }
                    .help("Magnetic activity: sunspots, faculae and flares. M dwarfs are very active, the Sun moderate")
                }
                Toggle("Rotate", isOn: $model.rotating).toggleStyle(.checkbox)
                    .help("Differential rotation: the equator turns faster than the poles")
                if let v = model.system?.variability, let r = model.renderer {
                    LightCurveView(variability: v) { r.time }
                }
                Button("Reset View") { model.resetView() }
                Spacer()
                Text(String(format: "%.1f R★ · %.0f fps", model.distanceRadii, model.fps))
                    .font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary)
            }
            .controlSize(.small)
            .padding(8)
        }
        .frame(minWidth: 640, minHeight: 440)
        .background(.black)
        .onAppear { model.show(systemModel.system) }
        .onChange(of: systemModel.system) { _, s in model.show(s) }
    }

    private var starTitle: String {
        guard let s = model.system else { return "" }
        let cls = s.spectralClass.map { " · \($0)" } ?? ""
        var text = String(format: "%@%@ · %.0f K · %.3g R☉", s.name, cls, Double(s.starTemperatureK), s.starRadiusSolar)
        if let r = model.renderer, !r.surface.convective { text += " · radiative, no spots" }
        return text
    }
}

struct StarWindowButton: View {
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        Button("Show Star Close-up") { openWindow(id: "star") }.keyboardShortcut("k", modifiers: [.command, .option])
    }
}
