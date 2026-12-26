import AppKit
import MetalKit
import PlanetCore
import PlanetRender
import SwiftUI

/// Hosts whichever close-up renderer the Stellar Objects view shows.
/// Drag orbits the camera, scroll or pinch zooms.
final class StellarObjectMTKView: AdaptiveMTKView {
    weak var model: StellarObjectModel?
    override var acceptsFirstResponder: Bool { true }

    override func mouseDragged(with event: NSEvent) {
        MainActor.assumeIsolated { model?.drag(dx: Double(event.deltaX), dy: Double(event.deltaY)) }
    }

    override func scrollWheel(with event: NSEvent) {
        let f = exp(-Double(event.scrollingDeltaY) * (event.hasPreciseScrollingDeltas ? 0.01 : 0.1))
        MainActor.assumeIsolated { model?.zoom(f) }
    }

    override func magnify(with event: NSEvent) {
        MainActor.assumeIsolated { model?.zoom(exp(-Double(event.magnification) * 2)) }
    }

    override func keyboardDrag(dx: Double, dy: Double) -> Bool {
        MainActor.assumeIsolated { model?.drag(dx: dx, dy: dy) }
        return model != nil
    }
    override func keyboardZoom(_ factor: Double) -> Bool {
        MainActor.assumeIsolated { model?.zoom(factor) }
        return model != nil
    }
}

struct StellarObjectMetalView: NSViewRepresentable {
    let model: StellarObjectModel

    func makeNSView(context: Context) -> StellarObjectMTKView {
        let v = StellarObjectMTKView()
        v.model = model
        v.describe = { [weak model] in model.map { "\($0.example.name). \($0.example.summary)" } ?? "Stellar object" }
        model.attach(v)
        return v
    }

    func updateNSView(_ v: StellarObjectMTKView, context: Context) {}
}

struct StellarObjectsView: View {
    @ObservedObject var model: StellarObjectModel

    var body: some View {
        StellarObjectMetalView(model: model)
            .frame(minWidth: 500, minHeight: 360)
            .background(.black)
            .overlay {
                if let e = model.renderError {
                    ViewUnavailable(title: "\(model.example.name) can't be drawn", reason: e)
                }
            }
            .overlay(alignment: .topLeading) {
                StatsLabel(stats: model.stats) { String(format: "%.0f fps", $0.fps) }
            }
            .overlay(alignment: .bottomLeading) {
                if let b = model.system.closeBinary {
                    StellarReadout(title: "Light curve · \(LightCurveView.period(b.periodDays))") {
                        if let curve = model.binaryCurve {
                            BinaryLightCurve(curve: curve) { model.binaryPhase ?? 0 }
                        } else {
                            ProgressView().controlSize(.small).frame(width: 120, height: 26)
                        }
                    }
                } else if model.system.neutronStar != nil {
                    StellarReadout(title: "Received pulse") { PulseMeter { model.pulse ?? 0 } }
                }
            }
    }
}

private struct StellarReadout<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 10, design: .monospaced)).foregroundStyle(.white.opacity(0.8))
            content()
        }
        .padding(8)
        .background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
        .padding(10)
    }
}

/// Close binary light curve from PlanetKit's Roche shapes, with the current phase.
private struct BinaryLightCurve: View {
    let curve: [Double]
    let phase: () -> Double

    var body: some View {
        TimelineView(.animation) { _ in
            let p = phase()
            Canvas { ctx, size in
                let lo = curve.min() ?? 0, hi = max(curve.max() ?? 1, lo + 1e-6)
                func pt(_ x: Double, _ v: Double) -> CGPoint {
                    CGPoint(x: x * size.width, y: size.height - 2 - (v - lo) / (hi - lo) * (size.height - 4))
                }
                var path = Path()
                for (i, v) in curve.enumerated() {
                    let q = pt(Double(i) / Double(curve.count), v)
                    if i == 0 { path.move(to: q) } else { path.addLine(to: q) }
                }
                ctx.stroke(path, with: .color(.yellow.opacity(0.8)), lineWidth: 1.2)
                let i = min(Int(p * Double(curve.count)), curve.count - 1)
                let m = pt(p, curve[max(i, 0)])
                ctx.fill(Path(ellipseIn: CGRect(x: m.x - 3, y: m.y - 3, width: 6, height: 6)), with: .color(.white))
            }
            .id(p)
        }
        .frame(width: 120, height: 26)
        .help("Brightness over one orbit, computed from the stars' shapes: ellipsoidal swing and eclipses")
    }
}

/// How much of the pulsar beam reaches the camera right now.
private struct PulseMeter: View {
    let value: () -> Double

    var body: some View {
        TimelineView(.animation) { _ in
            let v = value()
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.15))
                Capsule().fill(.cyan).frame(width: max(2, 120 * v))
            }
            .id(v)
        }
        .frame(width: 120, height: 6)
        .help("Beam intensity at the camera. Turn the view: from some angles the beams miss and there is no pulse")
    }
}

/// Stellar Objects inspector: example and its facts.
struct StellarObjectsInspector: View {
    @ObservedObject var model: StellarObjectModel
    var onOpenInSystem: (PlanetSystem) -> Void

    var body: some View {
        InspectorScroll {
            InspectorSection("Example", symbol: "sparkle") {
                Picker("Example", selection: $model.example) {
                    ForEach(StellarObjectKind.allCases) { kind in
                        Section(kind.rawValue) {
                            ForEach(StellarObjectExample.examples(of: kind)) { Text($0.name).tag($0) }
                        }
                    }
                }
                .labelsHidden().controlSize(.small)
                InspectorNote(model.example.summary)
                if model.example.kind == .neutronStar || model.example.kind == .closeBinary {
                    CompactToggle(model.example.kind == .neutronStar ? "Spin" : "Orbit", $model.running)
                }
                HStack(spacing: 4) {
                    Button("Reset View") { model.load() }
                    Button("Open in Star System") { onOpenInSystem(model.system) }
                        .help("Load this system in the Star System view (⌘3)")
                }
                .controlSize(.small)
            }
            InspectorSection("Facts", symbol: "list.bullet") { facts }
            InspectorSection("View", symbol: "hand.draw") {
                if model.example.kind == .nebula {
                    CompactToggle("Fast", $model.fastNebula,
                                  help: "Ray-march the gas at half resolution: about four times the frame rate, barely softer")
                }
                InspectorNote("Drag to orbit, scroll or pinch to zoom.")
                StatsValue("Frame rate", stats: model.stats) { String(format: "%.0f fps", $0.fps) }
            }
        }
    }

    @ViewBuilder private var facts: some View {
        let s = model.system
        if let ns = s.neutronStar {
            InspectorValue("Kind", ns.kind.label)
            InspectorValue("Mass", String(format: "%.2f M☉", ns.massSolar))
            InspectorValue("Radius", String(format: "%.0f km", ns.radiusKm))
            InspectorValue("Spin period", ns.spinPeriodSeconds < 1 ? String(format: "%.1f ms", ns.spinPeriodSeconds * 1000)
                           : String(format: "%.2f s", ns.spinPeriodSeconds))
            InspectorValue("Surface", String(format: "%.2g K", ns.surfaceTemperatureK))
            InspectorValue("Magnetic tilt", String(format: "%.0f°", ns.magneticTiltDeg))
            InspectorValue("Visible surface", String(format: "%.0f %%", ns.visibleSurfaceFraction * 100))
            if !s.bodies.isEmpty { InspectorValue("Planets", "\(s.bodies.count)") }
        }
        if let b = s.closeBinary {
            InspectorValue("Kind", b.kind.label)
            InspectorValue("Mass ratio", String(format: "%.2f", b.massRatio))
            InspectorValue("Period", LightCurveView.period(b.periodDays))
            InspectorValue("Temperatures", String(format: "%.0f K / %.0f K", b.primaryTemperatureK, b.secondaryTemperatureK))
            InspectorValue("Inclination", String(format: "%.0f°", b.inclinationDeg))
            if b.showsStream { InspectorValue("Mass transfer", b.showsDisk ? "stream and disk" : "stream") }
        }
        if let n = s.nebula {
            InspectorValue("Shape", n.shape.label)
            InspectorValue("Radius", String(format: "%.2g ly", n.radiusLy))
            InspectorValue("Centre", n.centre.label)
        }
        if let d = s.protoplanetaryDisk {
            InspectorValue("Disk", String(format: "%.2g–%.0f AU", d.innerAU, d.outerAU))
            InspectorValue("Gaps", d.gaps.isEmpty ? "none" : d.gaps.map { String(format: "%.0f", $0.radiusAU) }.joined(separator: ", ") + " AU")
            InspectorValue("Inclination", String(format: "%.0f°", d.inclinationDeg))
            InspectorValue("Jets", d.jets ? "yes" : "no")
        }
        if s.neutronStar == nil {
            InspectorValue("Star", "\(s.spectralClass ?? "—") · \(String(format: "%.0f K", Double(s.starTemperatureK)))")
        }
        if let w = s.starWind { InspectorValue("Wind", w.kind.label) }
    }
}

extension NeutronStarKind {
    var label: String {
        switch self {
        case .pulsar: "pulsar"
        case .magnetar: "magnetar"
        case .millisecond: "millisecond pulsar"
        }
    }
}

extension CloseBinary.Kind {
    var label: String {
        switch self {
        case .detached: "detached"
        case .semiDetached: "semi-detached"
        case .contact: "contact"
        }
    }
}

extension Nebula.Shape {
    var label: String {
        switch self {
        case .shell: "shell"
        case .ring: "ring"
        case .bipolar: "bipolar lobes"
        case .filaments: "filaments"
        case .windNebula: "pulsar wind nebula"
        }
    }
}

extension Nebula.Centre {
    var label: String {
        switch self {
        case .none: "none"
        case .whiteDwarf: "white dwarf"
        case .neutronStar: "neutron star"
        case .star: "star"
        }
    }
}

extension StarWind.Kind {
    var label: String {
        switch self {
        case .redSupergiant: "red supergiant dust"
        case .blueSupergiant: "blue supergiant wind"
        case .wolfRayet: "Wolf-Rayet wind"
        case .luminousBlueVariable: "LBV outbursts"
        }
    }
}
