import Foundation
import PlanetCore
import simd

/// Places on gas and ice giants: storms, auroral ovals and rings. Storms
/// come from PlanetKit's `GiantStorms`, the list the shader draws, so markers
/// sit on what is drawn; the auroral oval mirrors the atmosphere shell.
enum GiantSurvey {
    /// Shader class index, 0...6 = Q...W; protoplanets draw as U.
    static func shaderClass(_ spec: PlanetSpec) -> Int {
        if spec.fab.isProtoplanet { return 4 }
        return Array("QRSTUVW").firstIndex(of: spec.fab.physical) ?? 3
    }

    /// Magnetic north pole in the planet frame, as in the atmosphere shell.
    static var magneticAxis: SIMD3<Double> {
        let y = SIMD3<Double>(0, 1, 0)
        return simd_normalize(y + 0.17 * simd_normalize(simd_cross(y, SIMD3(0.3, 0.1, 0.9))))
    }

    /// Auroral ovals sit about 20° around the poles (the shader tilts the magnetic
    /// axis ~10°, fixed in space, so the marker shows the oval's mean centre).
    static let auroraLatitudeDeg = 78.0

    /// Cloud-top temperature in kelvin. Uses the star's flux when the planet sits
    /// in a system (insolation set) and class-typical values for standalone presets,
    /// with internal heat as a floor (giants radiate more than they receive).
    static func cloudTopK(_ spec: PlanetSpec) -> Double {
        let floor: Double = switch spec.fab.physical {
        case "Q": 60
        case "R": 700
        case "S": 95
        case "U": 160
        case "V": 1300
        case "W": 1500
        case "O": 2000
        default: 125
        }
        let ins = Double(spec.insolation)
        guard ins != 1 else { return floor }
        // Equilibrium temperature with a Bond albedo of ~0.35.
        let eq = 278.6 * pow(max(ins, 0), 0.25) * pow(0.65, 0.25)
        return max(eq, min(floor, 160))
    }

    /// Thermal regime and what forms the clouds (Sudarsky's classes for gas giants).
    static func chemistry(_ spec: PlanetSpec) -> (regime: String, clouds: String, gas: String) {
        let t = cloudTopK(spec)
        let ice = spec.fab.kind == .iceGiant
        let gas = ice
            ? "hydrogen and helium with a few per cent methane over a deep mantle of water, ammonia and methane ices"
            : spec.fab.physical == "W"
            ? "hydrogen and helium, still fusing its deuterium"
            : "about 75 % hydrogen and 24 % helium by mass, with traces of methane, ammonia and water"
        let regime: String
        let clouds: String
        switch t {
        case ..<90:
            regime = "Frigid"
            clouds = "methane ice clouds; methane gas absorbs red light and tints the planet blue"
        case ..<180:
            regime = "Cold"
            clouds = ice ? "methane and hydrogen sulphide ice clouds over deeper water clouds"
                : "ammonia ice clouds on top, ammonium hydrosulphide below and water clouds deep down"
        case ..<400:
            regime = "Temperate"
            clouds = "water vapour clouds, bright and reflective"
        case ..<850:
            regime = "Warm"
            clouds = "almost no clouds: a clear, dark-blue sky coloured by sodium and potassium absorption"
        case ..<1500:
            regime = "Hot"
            clouds = "deep clouds of silicate rock and iron droplets under a dark, alkali-metal haze"
        default:
            regime = "Very hot"
            clouds = "high clouds of silicate and iron, titanium and vanadium oxides heating the upper air into a thermal inversion"
        }
        return (regime, clouds, gas)
    }

    static func points(spec: PlanetSpec) -> [PointOfInterest] {
        guard spec.fab.isGiant || (spec.fab.isProtoplanet && spec.fab.kind == .gasGiant) else { return [] }
        var out: [PointOfInterest] = []
        let gc = shaderClass(spec)
        let radiusKm = spec.radiusKm
        // Authored storms (features) come first in the list, in feature order.
        var named = spec.features.filter { $0.kind == .storm && ($0.shape.center?.count ?? 0) >= 2 }.makeIterator()
        var ovals = 0, spots = 0
        for s in GiantStorms.storms(for: spec) {
            // Ellipse half-widths: the shader squashes storms 2:1 north–south.
            let eastKm = s.size * radiusKm * 1.2, northKm = eastKm / 2
            let size = String(format: "about %@ × %@ km", PlanetSurvey.rounded(eastKm * 2), PlanetSurvey.rounded(northKm * 2))
            let (title, detail): (String, String)
            if let f = named.next() {
                (title, detail) = (f.name, f.note ?? "A storm \(size)")
            } else if s.isGreat {
                (title, detail) = (Self.isReddish(s.color) ? "Great red storm" : "Great storm",
                                   Self.isReddish(s.color)
                                       ? "An anticyclone \(size), red from sunlight-cooked ammonia and phosphorus compounds"
                                       : "An anticyclone \(size), the largest on the planet")
            } else if s.style == .darkSpot {
                spots += 1
                (title, detail) = (spots == 1 ? "Great dark spot" : "Dark spot",
                                   "A dark vortex \(size), with bright methane clouds at its edge")
            } else if gc == 5 {
                (title, detail) = ("Hot-spot storm", "A vortex \(size) carried by winds that circle the planet from the day side")
            } else {
                ovals += 1
                (title, detail) = (ovals == 1 ? "Great white oval" : "White oval \(ovals)",
                                   "An anticyclone \(size) of fresh ammonia cloud")
            }
            out.append(.init(kind: .storm, title: title, detail: detail, coordinate: s.coordinate))
        }
        if spec.aurora > 0.05 {
            for north in [true, false] {
                let c = GeoCoordinate(latitudeDeg: north ? auroraLatitudeDeg : -auroraLatitudeDeg, longitudeDeg: 0)
                out.append(.init(kind: .aurora, title: north ? "Northern aurora" : "Southern aurora",
                                 detail: "Violet hydrogen ovals on the night side, fed by the magnetic field", coordinate: c))
            }
        }
        if spec.hasRings {
            let inner = Double(spec.ringInnerRadii), outer = Double(spec.ringOuterRadii)
            let gap = inner + 0.62 * (outer - inner)
            out.append(.init(kind: .rings, title: "Ring system",
                             detail: String(format: "%@–%@ km from the centre, with a dark gap at %@ km",
                                            PlanetSurvey.rounded(inner * radiusKm), PlanetSurvey.rounded(outer * radiusKm),
                                            PlanetSurvey.rounded(gap * radiusKm)),
                             coordinate: GeoCoordinate(latitudeDeg: 25, longitudeDeg: 0)))
        }
        return Array(out.prefix(PlanetSurvey.maxPoints))
    }

    /// Red more than blue by a clear margin (Jupiter's spot, not a white oval).
    static func isReddish(_ c: SIMD3<Float>) -> Bool { c.x > c.z * 1.4 }
}
