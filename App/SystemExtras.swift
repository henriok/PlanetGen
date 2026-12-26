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
    case solWithComets = "Sol with comets"
    case betelgeuseSupergiant = "Betelgeuse (red supergiant)"
    case antares = "Antares (red supergiant)"
    case rigel = "Rigel (blue supergiant)"
    case wr124 = "WR 124 (Wolf-Rayet, M1-67)"
    case wr104 = "WR 104 (dust pinwheel)"
    case etaCarinae = "Eta Carinae (LBV)"
    case psrB1257 = "PSR B1257+12 (pulsar planets)"

    var id: String { rawValue }

    var system: PlanetSystem {
        switch self {
        case .sol: Self.withPluto(.sol)
        case .solWithBelts: Self.withPluto(.solWithBelts)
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
        case .solWithComets: Self.withComets(Self.withPluto(.sol))
        case .betelgeuseSupergiant: .betelgeuseSupergiant
        case .antares: .antares
        case .rigel: .rigel
        case .wr124: .wr124
        case .wr104: .wr104
        case .etaCarinae: .etaCarinae
        case .psrB1257: .psrB1257
        }
    }

    /// Sol as the app shows it: PlanetKit's eight planets plus the Pluto–Charon
    /// pair and its four moons, and the largest moons of the planets.
    /// Pluto is not a planet, but it is still there.
    /// PlanetKit's `.sol` stays eight planets (render-contract fixtures).
    static func withPluto(_ base: PlanetSystem) -> PlanetSystem {
        var system = base
        let pluto = PlanetSystem.plutoCharon
        system.bodies += pluto.bodies
        system.barycentres += pluto.barycentres
        return SolMoons.adding(to: system)
    }

    /// Sol with PlanetKit's comets (Halley, Hale–Bopp, a Kreutz sungrazer).
    static func withComets(_ base: PlanetSystem) -> PlanetSystem {
        var system = base
        system.comets = PlanetSystem.solWithComets.comets
        return system
    }

    /// Menu groups: planetary systems, disks, variable stars, massive stars.
    /// Neutron stars, close binaries, nebulae and young disks have their own
    /// close-ups in the Stellar Objects view.
    static let groups: [[SystemSample]] = [
        [.sol, .solWithBelts, .solWithComets, .plutoCharon, .psrB1257],
        [.fomalhaut, .vega, .betaPictoris, .epsilonEridani],
        [.deltaCephei, .rrLyrae, .mira, .betelgeuse, .algol],
        [.betelgeuseSupergiant, .antares, .rigel, .wr124, .wr104, .etaCarinae]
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
        TimelineView(.animation) { timeline in
            LightCurvePlot(frame: Self.frame(variability: variability, fixed: fixed,
                                             primaryTemperatureK: primaryTemperatureK, time: time(),
                                             viewDirection: variability.kind == .eclipsing ? viewDirection?() : nil),
                           tick: timeline.date)
        }
        .frame(width: 120, height: 26)
        .help(String(format: "Light curve: %@, period %@, amplitude %.1f mag. One cycle takes %.0f s on screen.",
                     variability.kind.label, Self.period(variability.periodDays),
                     variability.amplitudeMag, variability.displayCycleSeconds))
    }

    /// Curve, scale and marker for one frame.
    private static func frame(variability v: StarVariability, fixed: [Double], primaryTemperatureK t: Double,
                              time: Double, viewDirection dir: SIMD3<Double>?) -> LightCurvePlot.Frame {
        let curve = dir.map { v.lightCurve(samples: samples, viewDirection: $0, primaryTemperatureK: t) } ?? fixed
        // Scale to the edge-on curve's depth too, so a shallow view reads as shallow.
        let lo = min(curve.min() ?? 0, fixed.min() ?? 0), hi = max(curve.max() ?? 1, lo + 1e-6)
        let phase = v.displayPhase(seconds: time)
        let flux = dir.map { v.observedFlux(phase: phase, viewDirection: $0, primaryTemperatureK: t) }
            ?? v.state(phase: phase).luminosity
        return .init(curve: curve, lo: lo, hi: hi, phase: phase, flux: flux)
    }

    static func period(_ days: Double) -> String {
        days < 2 ? String(format: "%.1f h", days * 24) : String(format: "%.1f d", days)
    }
}

/// One frame of the light curve. The inputs change every tick, so SwiftUI
/// redraws it and the marker moves with the star (a Canvas inside the
/// TimelineView reading the clock through a closure was not redrawn).
private struct LightCurvePlot: View {
    struct Frame: Equatable {
        var curve: [Double]
        var lo: Double
        var hi: Double
        var phase: Double
        var flux: Double
    }
    let frame: Frame
    let tick: Date

    var body: some View {
        Canvas { ctx, size in
            func pt(_ x: Double, _ v: Double) -> CGPoint {
                CGPoint(x: x * size.width, y: size.height - 2 - (v - frame.lo) / (frame.hi - frame.lo) * (size.height - 4))
            }
            var path = Path()
            for (i, v) in frame.curve.enumerated() {
                let p = pt(Double(i) / Double(frame.curve.count), v)
                if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
            ctx.stroke(path, with: .color(.yellow.opacity(0.8)), lineWidth: 1.2)
            let m = pt(frame.phase, frame.flux)
            ctx.fill(Path(ellipseIn: CGRect(x: m.x - 3, y: m.y - 3, width: 6, height: 6)), with: .color(.white))
        }
    }
}
