import PlanetCore

/// Keeps a solid planet's FAB code in step with hand edits: when the sliders
/// make the body something its class no longer describes (an "airless" world
/// with a thick atmosphere, a mini body grown to super-Earth size, a dry
/// world given seas), the letter that no longer fits is replaced.
///
/// A letter that still fits is kept, so small edits never flip the class and a
/// catalogue body keeps its own code. Giants, micro bodies and protoplanets
/// are left alone: their letters are not read off the sliders.
enum FABInference {
    /// Only the values the letters are read from.
    static func relevantChange(from a: PlanetSpec, to b: PlanetSpec) -> Bool {
        a.radiusKm != b.radiusKm || a.waterCoverage != b.waterCoverage || a.iceCoverage != b.iceCoverage
            || a.atmosphereDensity != b.atmosphereDensity || a.vegetation != b.vegetation || a.population != b.population
    }

    static func inferred(from s: PlanetSpec) -> FABCode {
        let f = s.fab
        guard "ABCDEFGHIJKL".contains(f.physical) else { return f }
        let p = physical(current: f.physical, radiusKm: s.radiusKm, water: s.waterCoverage, ice: s.iceCoverage)
        var a = atmosphere(current: f.atmosphere, density: s.atmosphereDensity, life: s.vegetation > 0.02)
        if "FJ".contains(p) && a == "C" { a = "B" }   // FAB rule: seas need some air
        let b = biology(current: f.biology, vegetation: s.vegetation, population: s.population)
        // Combinations FAB forbids: drop the atmosphere change, then the biology one.
        for c in [[p, a, b], [p, f.atmosphere, b], [p, a, f.biology], [p, f.atmosphere, f.biology]] {
            if let code = FABCode(String(c)), !code.findings.hasErrors { return code }
        }
        return f
    }

    /// Density ranges per letter overlap, so a letter is kept while it fits.
    static func atmosphere(current: Character, density d: Float, life: Bool) -> Character {
        let fits: Bool = switch current {
        case "C": d < 0.03
        case "B": d >= 0.02 && d < 0.6
        case "A": d >= 0.4 && d < 1.8
        case "D": d >= 1.2 && d < 3.5
        case "E": d >= 2.5
        case "G": d >= 0.3          // exotic chemistry: any real atmosphere
        case "H": d >= 0.1 && d < 1.5
        default: true
        }
        if fits { return current }
        if d < 0.03 { return "C" }
        if d < 0.5 { return "B" }
        if d < 1.5 { return life ? "A" : "D" }   // oxygen-rich air needs life
        return d < 3 ? "D" : "E"
    }

    static func biology(current: Character, vegetation v: Float, population pop: Float) -> Character {
        let alive = v > 0.02 || pop > 0.01
        if current == "A" { return !alive ? "A" : (v > 0.3 || pop > 0.01 ? "C" : "B") }
        if !alive && "BCDE".contains(current) { return "A" }
        return current
    }

    /// Size blocks: mini below 3000 km (Mercury, Ganymede; Mars is mid),
    /// mid up to 1.3 Earth radii, super-Earth above.
    static func sizeBlock(radiusKm r: Double) -> Int { r < 3000 ? 0 : r < 8282 ? 1 : 2 }

    static let blocks: [[Character]] = [["A", "B", "C", "D"], ["E", "F", "G", "H"], ["I", "J", "K", "L"]]

    /// Surface kind 0 dry, 1 mixed, 2 ocean, 3 frozen. For mini bodies B is
    /// "surface liquids" and C "ice crust over an ocean" (a frozen look).
    static func surface(of letter: Character) -> Int {
        blocks.compactMap { $0.firstIndex(of: letter) }.first ?? 0
    }

    static func physical(current: Character, radiusKm: Double, water: Float, ice: Float) -> Character {
        let block = sizeBlock(radiusKm: radiusKm)
        let now = surface(of: current)
        // Hysteresis: the current surface kind stays while the values allow it.
        let fits: Bool = switch now {
        case 0: water < 0.1 && ice < 0.6
        case 1: water >= 0.01 && water < 0.92
        case 2: block == 0 ? ice >= 0.3 : water >= 0.6
        default: ice >= 0.3 && water < 0.3
        }
        var kind = now
        if !fits {
            if ice >= 0.6 && water < 0.1 { kind = 3 }
            else if water >= 0.85 { kind = 2 }
            else if water >= 0.03 { kind = 1 }
            else { kind = 0 }
        }
        // Mini bodies: an open ocean is not a mini class; ice-crust C is.
        if block == 0 && kind == 2 && !fits { kind = ice >= 0.3 ? 2 : 1 }
        let blockNow = blocks.firstIndex { $0.contains(current) } ?? block
        if blockNow == block && kind == now { return current }
        return blocks[block][kind]
    }
}
