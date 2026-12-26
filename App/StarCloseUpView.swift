import AppKit
import MetalKit
import PlanetCore
import PlanetRender
import SwiftUI

/// Star close-up (PlanetKit `StarSurfaceRenderer`): the Star System view's star
/// with granulation, spots, flares, prominences, chromosphere and corona.
final class StarMTKView: AdaptiveMTKView {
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

    override func keyboardDrag(dx: Double, dy: Double) -> Bool {
        guard let r = renderer else { return false }
        r.camera.yaw -= dx * 0.005
        r.camera.pitch = min(max(r.camera.pitch + dy * 0.005, -1.45), 1.45)
        return true
    }
    override func keyboardZoom(_ factor: Double) -> Bool { renderer?.camera.zoom(factor); return renderer != nil }
}

struct StarMetalView: NSViewRepresentable {
    let model: StarCloseUpModel
    func makeNSView(context: Context) -> StarMTKView {
        let v = StarMTKView()
        v.describe = { [weak model] in
            guard let s = model?.system else { return "Star close-up" }
            return "Close-up of the star of \(s.name), \(s.spectralClass ?? String(format: "%.0f K", s.starTemperatureK))"
        }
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
    /// Cinematic (PlanetKit's default, dramatic), realistic (physical reference) or as in the system view; remembered.
    @Published var style = StarRenderStyle(rawValue: UserDefaults.standard.string(forKey: "star.style") ?? "") ?? .cinematic {
        didSet {
            renderer?.style = style
            UserDefaults.standard.set(style.rawValue, forKey: "star.style")
        }
    }
    /// Frame rate and camera distance (`distanceRadii`), observed only by the overlay.
    let stats = FrameStats()
    private var timer: Timer?

    init() {
        renderer = MTLCreateSystemDefaultDevice().flatMap { try? StarSurfaceRenderer(device: $0) }
        renderer?.style = style
        ReduceMotion.observe { [weak self] in self?.rotating = false }
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let r = self.renderer else { return }
                self.stats.update(fps: r.fps, ["distanceRadii": r.camera.distanceRadii])
            }
        }
    }

    /// Shows a system's star with its typical surface for that spectral type.
    func show(_ s: PlanetSystem) {
        guard let r = renderer, s != system else { return }
        // Only the star matters here: skip rebuilds when planets change.
        if let old = system, old.starTemperatureK == s.starTemperatureK, old.starRadiusSolar == s.starRadiusSolar,
           old.variability == s.variability, old.starId == s.starId, old.starWind == s.starWind { system = s; return }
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
        StarMetalView(model: model)
            .frame(minWidth: 500, minHeight: 360)
            .background(.black)
            .overlay(alignment: .bottomLeading) {
                if let v = model.system?.variability, let r = model.renderer {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(v.kind.label) · \(LightCurveView.period(v.periodDays))")
                            .font(.system(size: 10, design: .monospaced)).foregroundStyle(.white.opacity(0.8))
                        LightCurveView(variability: v, primaryTemperatureK: Double(model.system?.starTemperatureK ?? 5772),
                                       time: { r.time }, viewDirection: { r.camera.position })
                    }
                    .padding(8)
                    .background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
                    .padding(10)
                }
            }
            .overlay(alignment: .topLeading) {
                StatsLabel(stats: model.stats) { String(format: "%.1f R★ · %.0f fps", $0["distanceRadii"], $0.fps) }
            }
            .onAppear { model.show(systemModel.system) }
            .onChange(of: systemModel.system) { _, s in model.show(s) }
    }
}

/// Star close-up inspector: which star, its editor, and how the surface is drawn.
struct StarInspector: View {
    @ObservedObject var model: StarCloseUpModel
    @ObservedObject var systemModel: SystemModel
    var onShowSystem: () -> Void

    var body: some View {
        InspectorScroll {
            InspectorSection("Star", symbol: "sun.max") {
                if let s = model.system {
                    InspectorValue("System", s.name)
                    InspectorValue("Class", s.spectralClass ?? "—")
                    InspectorValue("Temperature", String(format: "%.0f K", Double(s.starTemperatureK)))
                    InspectorValue("Radius", String(format: "%.3g R☉", s.starRadiusSolar))
                    if let v = s.variability {
                        InspectorValue("Variability", "\(v.kind.label), \(LightCurveView.period(v.periodDays))")
                    }
                }
                Button("Choose in Star System…") { onShowSystem() }.controlSize(.small)
                    .help("The close-up shows the star of the Star System view (⌘3)")
            }
            StarEditorSection(model: systemModel)
            InspectorSection("Surface", symbol: "circle.hexagongrid") {
                Picker("Style", selection: $model.style) {
                    Text("Cinematic").tag(StarRenderStyle.cinematic)
                    Text("Realistic").tag(StarRenderStyle.realistic)
                    Text("System").tag(StarRenderStyle.system)
                }
                .pickerStyle(.segmented).labelsHidden().controlSize(.small)
                .help("Cinematic: churning plasma, a burning limb and flame-like corona. Realistic: limb darkening, granulation and spots. System: the smooth glowing disc of the Star System view")
                if let r = model.renderer, r.surface.convective {
                    CompactSlider("Activity", $model.activity, 0...1,
                                  help: "Magnetic activity: sunspots, faculae and flares. M dwarfs are very active, the Sun moderate")
                } else {
                    InspectorNote("Radiative surface: stars of type A and hotter have no convection cells or spots.")
                }
                CompactToggle("Rotate", $model.rotating, help: "Differential rotation: the equator turns faster than the poles")
                InspectorNote("Drag to orbit, scroll or pinch to zoom. Granulation shows within about 40 star radii.")
            }
        }
    }
}
