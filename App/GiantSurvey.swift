import Foundation
import PlanetCore
import simd

/// Places on gas and ice giants: storms, auroral ovals and rings. Mirrors the
/// storm placement in PlanetKit's `giantColor` and the auroral oval in the
/// atmosphere shell, so markers sit on what is drawn.
enum GiantSurvey {
    /// PlanetKit's `SplitMix`, used for `seedOffset`.
    struct SplitMix {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
        mutating func unit() -> Double { Double(next() >> 11) / Double(UInt64(1) << 53) }
    }

    /// Shader class index (`giantClass` as `giantColor` sees it).
    static func shaderClass(_ spec: PlanetSpec) -> Int {
        if spec.fab.isProtoplanet { return 4 }
        // 0...6 = Q...W; a giant without a class letter draws as T (Jupiter),
        // as in PlanetKit 0.15.1 (before that Q, R and S were clamped to T).
        return Array("QRSTUVW").firstIndex(of: spec.fab.physical) ?? 3
    }

    struct Storm { let direction: SIMD3<Double>; let size: Double; let red: Bool }

    /// Storm centres and sizes exactly as `giantColor` places them.
    static func storms(_ spec: PlanetSpec) -> [Storm] {
        var rng = SplitMix(state: spec.seed)
        let sx = Float(rng.unit() * 200)
        let sd = Int32(bitPattern: UInt32(sx * 10))
        let gc = shaderClass(spec)
        let n = gc <= 1 ? 2 : (gc == 5 ? 1 : 5)
        return (0..<n).map { i in
            let h = hash3(sd &+ Int32(i), 3, 9)
            var lat = (Float(h & 255) / 255 - 0.5) * 1.1
            if gc == 3 && i == 0 { lat = -0.36 }
            let lon = Float((h >> 8) & 1023) / 1023 * 6.2832
            let c = (1 - lat * lat).squareRoot()
            var size = i == 0 ? 0.11 : 0.035 + 0.03 * Float((h >> 20) & 15) / 15
            if gc == 3 && i == 0 { size *= 1.2 }
            return Storm(direction: SIMD3(Double(cos(lon) * c), Double(lat), Double(sin(lon) * c)),
                         size: Double(size), red: gc == 3 && i == 0)
        }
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
        for (i, s) in storms(spec).enumerated() {
            // Ellipse half-widths: the shader squashes storms 2:1 north–south.
            let eastKm = s.size * radiusKm * 1.2, northKm = eastKm / 2
            let size = String(format: "about %@ × %@ km", PlanetSurvey.rounded(eastKm * 2), PlanetSurvey.rounded(northKm * 2))
            let (title, detail): (String, String) = if s.red {
                ("Great red storm", "An anticyclone \(size), red from sunlight-cooked ammonia and phosphorus compounds")
            } else if gc <= 1 {
                (i == 0 ? "Great dark spot" : "Dark spot", "A dark vortex \(size), with bright methane clouds at its edge")
            } else if gc == 5 {
                ("Hot-spot storm", "A vortex \(size) carried by winds that circle the planet from the day side")
            } else {
                (i == 0 ? "Great white oval" : "White oval \(i)", "An anticyclone \(size) of fresh ammonia cloud")
            }
            out.append(.init(kind: .storm, title: title, detail: detail, coordinate: GeoCoordinate(direction: s.direction)))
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

    /// The shader's `hash3` for integer cells.
    static func hash3(_ x: Int32, _ y: Int32, _ z: Int32) -> UInt32 {
        var h = UInt32(bitPattern: x) &* 0x8DA6_B343 ^ UInt32(bitPattern: y) &* 0xD816_3841 ^ UInt32(bitPattern: z) &* 0xCB1A_B31F
        h ^= h >> 16; h = h &* 0x7FEB_352D; h ^= h >> 15; h = h &* 0x846C_A68B; h ^= h >> 16
        return h
    }
}
