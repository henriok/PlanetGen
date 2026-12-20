import PlanetCore
import PlanetRender
import SwiftUI

/// Sample systems in the Star System view (PlanetKit presets).
enum SystemSample: String, CaseIterable, Identifiable {
    case sol = "Sol"
    case solWithBelts = "Sol with belts"
    case plutoCharon = "Pluto–Charon"
    case fomalhaut = "Fomalhaut (debris ring)"
    case vega = "Vega (debris disk)"
    case betaPictoris = "β Pictoris (young disk)"
    case epsilonEridani = "ε Eridani (two belts)"
    case deltaCephei = "δ Cephei (Cepheid)"
    case rrLyrae = "RR Lyrae"
    case mira = "Mira (long-period variable)"
    case betelgeuse = "Betelgeuse (semi-regular)"
    case algol = "Algol (eclipsing binary)"

    var id: String { rawValue }

    var system: PlanetSystem {
        switch self {
        case .sol: .sol
        case .solWithBelts: .solWithBelts
        case .plutoCharon: .plutoCharon
        case .fomalhaut: .fomalhaut
        case .vega: .vega
        case .betaPictoris: .betaPictoris
        case .epsilonEridani: .epsilonEridani
        case .deltaCephei: .deltaCephei
        case .rrLyrae: .rrLyrae
        case .mira: .mira
        case .betelgeuse: .betelgeuse
        case .algol: .algol
        }
    }

    /// Menu groups: planetary systems, disks, variable stars.
    static let groups: [[SystemSample]] = [
        [.sol, .solWithBelts, .plutoCharon],
        [.fomalhaut, .vega, .betaPictoris, .epsilonEridani],
        [.deltaCephei, .rrLyrae, .mira, .betelgeuse, .algol]
    ]
}

extension StarVariability.Kind {
    var label: String {
        switch self {
        case .cepheid: "Cepheid"
        case .rrLyrae: "RR Lyrae"
        case .mira: "Mira"
        case .semiRegular: "semi-regular"
        case .eclipsing: "eclipsing binary"
        }
    }
}

extension AsteroidBelt.Composition {
    var label: String {
        switch self {
        case .rocky: "rocky"
        case .icy: "icy"
        case .dusty: "dust"
        }
    }
}

extension SystemRenderer {
    /// Hover label for a view point: body, then belt, then habitable zone (PlanetKit's order).
    func hoverLabel(at point: CGPoint, viewSize: CGSize) -> String? {
        let au = eclipticAU(at: point, viewSize: viewSize)
        let where_ = au.map { String(format: " · %.2f AU", $0) } ?? ""
        if let i = body(at: point, viewSize: viewSize), i < system.bodies.count {
            let b = system.bodies[i]
            var text = "\(b.spec.name) · \(b.spec.fab.description)"
            if b.component == nil, b.orbitKm == nil { text += String(format: " · %.2f AU", b.orbitAU) }
            if showHabitableZone {
                switch system.habitability(of: b) {
                case 1...: text += " · habitable zone"
                case 0.5..<1: text += " · optimistic habitable zone"
                default: break
                }
            }
            return text
        }
        if let i = belt(at: point, viewSize: viewSize), i < system.belts.count {
            let b = system.belts[i]
            return String(format: "%@ · %@ · %.1f–%.1f AU", b.name, b.composition.label, b.innerAU, b.outerAU) + where_
        }
        if isInHabitableZone(at: point, viewSize: viewSize), let au {
            let conservative = system.habitableZone.habitability(au: au) >= 1
            return (conservative ? "Habitable zone" : "Optimistic habitable zone") + where_
        }
        return nil
    }
}

/// Light curve of a variable star with a marker at the current phase. For an
/// eclipsing pair the curve is the one seen from the camera (PlanetKit #54), so
/// the dips follow the companion as the view turns; edge-on it is the classic curve.
struct LightCurveView: View {
    let variability: StarVariability
    /// Primary's temperature, for the companion's share of the light.
    var primaryTemperatureK: Double = 5772
    /// Seconds on the renderer's variability clock.
    let time: () -> Double
    /// Direction from the star to the camera; nil uses Earth's line of sight.
    var viewDirection: (() -> SIMD3<Double>)?

    private static let samples = 96

    var body: some View {
        let fixed = variability.lightCurve(samples: Self.samples)
        TimelineView(.animation) { _ in
            Canvas { ctx, size in
                let dir = variability.kind == .eclipsing ? viewDirection?() : nil
                let curve = dir.map { variability.lightCurve(samples: Self.samples, viewDirection: $0,
                                                             primaryTemperatureK: primaryTemperatureK) } ?? fixed
                // Scale to the edge-on curve's depth too, so a shallow view reads as shallow.
                let lo = min(curve.min() ?? 0, fixed.min() ?? 0), hi = max(curve.max() ?? 1, lo + 1e-6)
                func pt(_ i: Double, _ v: Double) -> CGPoint {
                    CGPoint(x: i / Double(curve.count) * size.width,
                            y: size.height - 2 - (v - lo) / (hi - lo) * (size.height - 4))
                }
                var path = Path()
                for (i, v) in curve.enumerated() {
                    i == 0 ? path.move(to: pt(0, v)) : path.addLine(to: pt(Double(i), v))
                }
                ctx.stroke(path, with: .color(.yellow.opacity(0.8)), lineWidth: 1.2)
                let phase = variability.displayPhase(seconds: time())
                let v = dir.map { variability.observedFlux(phase: phase, viewDirection: $0,
                                                           primaryTemperatureK: primaryTemperatureK) }
                    ?? variability.state(phase: phase).luminosity
                let p = pt(phase * Double(curve.count), v)
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - 3, y: p.y - 3, width: 6, height: 6)), with: .color(.white))
            }
        }
        .frame(width: 120, height: 26)
        .help(String(format: "Light curve: %@, period %@, amplitude %.1f mag. One cycle takes %.0f s on screen.",
                     variability.kind.label, Self.period(variability.periodDays),
                     variability.amplitudeMag, variability.displayCycleSeconds))
    }

    static func period(_ days: Double) -> String {
        days < 2 ? String(format: "%.1f h", days * 24) : String(format: "%.1f d", days)
    }
}
