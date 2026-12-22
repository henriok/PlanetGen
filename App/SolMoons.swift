import PlanetCore

/// The largest moons of Sol's planets, for the Sol samples: Earth's Moon,
/// Mars's two, Jupiter's four Galileans, Saturn's Titan, Uranus's five major
/// moons and Neptune's Triton. Small moons are left out on purpose.
///
/// Each moon is drawn from its FAB class (PlanetKit's catalogue look for the
/// ones it knows). Orbits are circular in the host's equatorial plane, taken
/// from the host's IAU pole converted to the ecliptic (the convention PlanetKit
/// uses for Pluto–Charon); the Moon follows its own orbit plane, about 5° to
/// the ecliptic, and Triton orbits retrograde. Sources: JPL SSD planetary satellite mean elements and
/// physical parameters; host masses from JPL planetary fact sheets.
enum SolMoons {
    struct Host {
        let id: String
        let massKg: Double
        /// Ecliptic inclination and ascending node of the moons' plane, degrees:
        /// the host's equator, except for Earth, where it is the Moon's own orbit.
        let inclinationDeg: Double
        let nodeDeg: Double
    }

    struct Moon {
        let name: String
        let host: String
        let fab: String
        let radiusKm: Double
        let orbitKm: Double
        let phaseDeg: Double
        /// Retrograde orbit (Triton).
        var retrograde = false
    }

    static let hosts: [Host] = [
        Host(id: "earth", massKg: 5.9722e24, inclinationDeg: 5.145, nodeDeg: 125.08),
        Host(id: "mars", massKg: 6.4171e23, inclinationDeg: 26.7, nodeDeg: 82.9),
        Host(id: "jupiter", massKg: 1.89813e27, inclinationDeg: 2.2, nodeDeg: 337.8),
        Host(id: "saturn", massKg: 5.6832e26, inclinationDeg: 28.1, nodeDeg: 169.5),
        Host(id: "uranus", massKg: 8.6811e25, inclinationDeg: 82.3, nodeDeg: 347.6),
        Host(id: "neptune", massKg: 1.02409e26, inclinationDeg: 28.0, nodeDeg: 49.2)
    ]

    static let moons: [Moon] = [
        Moon(name: "Moon", host: "earth", fab: "ACA", radiusKm: 1_737.4, orbitKm: 384_400, phaseDeg: 135),
        Moon(name: "Phobos", host: "mars", fab: "MCA", radiusKm: 11.3, orbitKm: 9_376, phaseDeg: 20),
        Moon(name: "Deimos", host: "mars", fab: "MCA", radiusKm: 6.2, orbitKm: 23_463, phaseDeg: 210),
        Moon(name: "Io", host: "jupiter", fab: "ACA", radiusKm: 1_821.6, orbitKm: 421_800, phaseDeg: 0),
        Moon(name: "Europa", host: "jupiter", fab: "CCA", radiusKm: 1_560.8, orbitKm: 671_100, phaseDeg: 100),
        Moon(name: "Ganymede", host: "jupiter", fab: "CCA", radiusKm: 2_631.2, orbitKm: 1_070_400, phaseDeg: 215),
        Moon(name: "Callisto", host: "jupiter", fab: "DCA", radiusKm: 2_410.3, orbitKm: 1_882_700, phaseDeg: 300),
        Moon(name: "Titan", host: "saturn", fab: "BGA", radiusKm: 2_574.7, orbitKm: 1_221_900, phaseDeg: 60),
        Moon(name: "Miranda", host: "uranus", fab: "DCA", radiusKm: 235.8, orbitKm: 129_900, phaseDeg: 0),
        Moon(name: "Ariel", host: "uranus", fab: "DCA", radiusKm: 578.9, orbitKm: 190_900, phaseDeg: 75),
        Moon(name: "Umbriel", host: "uranus", fab: "DCA", radiusKm: 584.7, orbitKm: 266_000, phaseDeg: 150),
        Moon(name: "Titania", host: "uranus", fab: "DCA", radiusKm: 788.9, orbitKm: 436_300, phaseDeg: 230),
        Moon(name: "Oberon", host: "uranus", fab: "DCA", radiusKm: 761.4, orbitKm: 583_500, phaseDeg: 310),
        Moon(name: "Triton", host: "neptune", fab: "DCA", radiusKm: 1_353.4, orbitKm: 354_800, phaseDeg: 40, retrograde: true)
    ]

    /// Puts the moons PlanetKit's catalogue lacks (Ganymede, Callisto, Deimos,
    /// the Uranian moons, Triton) into the Sol catalogue menu, so the planet
    /// view and the system view show the same Sol. Ones PlanetKit already has
    /// keep its entry and look. Safe to call more than once.
    static func registerCatalogue() { _ = registered }

    private static let registered: Void = {
        let known = Set(Catalogue.builtIn.map { $0.name.lowercased() })
        Catalogue.register(moons.filter { !known.contains($0.name.lowercased()) }.map {
            CatalogueEntry(name: $0.name, system: "Sol", code: FABCode($0.fab)!, uncertain: false,
                           note: notes[$0.name] ?? "", radiusKm: $0.radiusKm)
        })
    }()

    static let notes: [String: String] = [
        "Ganymede": "Largest moon in the Solar System; ice shell over a deep salt-water ocean.",
        "Callisto": "Ancient, dark, saturated with craters; maybe an ocean far below.",
        "Triton": "Captured Kuiper-belt body on a backwards orbit; nitrogen geysers.",
        "Miranda": "Patchwork of giant canyons and ridges, as if broken and reassembled."
    ]

    /// Adds the moons to a Sol system, and masses to their hosts (needed for
    /// the orbital periods). Hosts that are missing are skipped.
    static func adding(to base: PlanetSystem) -> PlanetSystem {
        registerCatalogue()
        var s = base
        for h in hosts {
            guard let i = s.bodies.firstIndex(where: { $0.id == h.id }) else { continue }
            if s.bodies[i].massKg == nil { s.bodies[i].massKg = h.massKg }
        }
        let have = Set(s.bodies.map(\.id))
        for m in moons {
            guard let h = hosts.first(where: { $0.id == m.host }), have.contains(h.id),
                  !have.contains(SystemBody.slug(m.name)) else { continue }
            s.bodies.append(body(m, host: h, starId: s.starId ?? "Sol"))
        }
        return s
    }

    static func body(_ m: Moon, host h: Host, starId: String) -> SystemBody {
        let seed = PlanetSeed.derive(starId: starId, bodyId: SystemBody.slug(m.name))
        var spec: PlanetSpec
        if let entry = Catalogue.entry(named: m.name), entry.code.description == m.fab {
            spec = entry.spec(seed: seed)
        } else {
            spec = PlanetSpec.preset(FABCode(m.fab)!, seed: seed)
            spec.name = m.name
        }
        spec.radiusKm = m.radiusKm
        // Moons are uninhabited and, apart from Titan, airless.
        spec.population = 0; spec.vegetation = 0
        if spec.fab.physical == "M" {
            // Small irregular rock: dark, heavily cratered, relief scaled to the body.
            spec.waterCoverage = 0; spec.cloudCoverage = 0; spec.atmosphereDensity = 0; spec.iceCoverage = 0
            spec.plateCount = 0; spec.aurora = 0; spec.haze = 0; spec.craterDensity = 0.9
            spec.mountainHeightKm = Float(m.radiusKm * 0.15); spec.rockColor = [0.20, 0.18, 0.16]
        }
        let inc = m.retrograde ? 180 - h.inclinationDeg : h.inclinationDeg
        var b = SystemBody(spec: spec, orbitAU: 0, phase: m.phaseDeg * .pi / 180,
                           inclinationDeg: inc, longitudeOfAscendingNodeDeg: h.nodeDeg)
        b.parentId = h.id
        b.orbitKm = m.orbitKm
        return b
    }
}
