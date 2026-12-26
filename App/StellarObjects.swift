import PlanetCore

/// The kinds of object PlanetKit draws in its own close-up renderers (0.23–0.27).
enum StellarObjectKind: String, CaseIterable, Identifiable {
    case neutronStar = "Neutron Stars"
    case closeBinary = "Close Binaries"
    case nebula = "Nebulae"
    case youngStar = "Young Stars"
    var id: String { rawValue }
}

/// One bundled example in the Stellar Objects view: a PlanetKit preset system.
struct StellarObjectExample: Identifiable, Hashable {
    let name: String
    let kind: StellarObjectKind
    let summary: String
    let make: @Sendable () -> PlanetSystem
    var id: String { name }
    var system: PlanetSystem { make() }

    static func == (a: Self, b: Self) -> Bool { a.name == b.name }
    func hash(into h: inout Hasher) { h.combine(name) }

    static let all: [StellarObjectExample] = [
        .init(name: "Vela Pulsar", kind: .neutronStar,
              summary: "A young radio pulsar turning 11 times a second. Light bending shows most of its hot surface; two beams sweep past like a lighthouse.",
              make: { .velaPulsar }),
        .init(name: "SGR 1806−20 (magnetar)", kind: .neutronStar,
              summary: "A magnetar: slow spin, the strongest magnetic field known, a glowing magnetosphere and occasional giant flares.",
              make: { .magnetarSGR1806 }),
        .init(name: "PSR J0437−4715 (millisecond)", kind: .neutronStar,
              summary: "A millisecond pulsar spun up by a white-dwarf companion, turning 174 times a second.",
              make: { .millisecondBinary }),
        .init(name: "PSR B1257+12 (pulsar planets)", kind: .neutronStar,
              summary: "The first exoplanets found: Draugr, Poltergeist and Phobetor circle a millisecond pulsar. Open it in the Star System view to see them.",
              make: { .psrB1257 }),
        .init(name: "W Ursae Majoris (contact)", kind: .closeBinary,
              summary: "Two Sun-like stars sharing one peanut-shaped envelope, orbiting in eight hours. The light dips twice per orbit.",
              make: { .wUrsaeMajoris }),
        .init(name: "AW UMa (extreme contact)", kind: .closeBinary,
              summary: "An extreme-mass-ratio contact pair: a small star almost swallowed by its partner's envelope.",
              make: {
                  PlanetSystem.closeBinary(.awUMa, name: "AW Ursae Majoris", temperatureK: 7200, radiusSolar: 1.9,
                                           luminositySolar: 8, massSolar: 1.8, spectralClass: "F2IV/V")
              }),
        .init(name: "Algol (semi-detached)", kind: .closeBinary,
              summary: "The cooler star fills its drop-shaped Roche lobe and feeds a gas stream towards the hot primary.",
              make: { .algolRoche }),
        .init(name: "β Lyrae (stream and disk)", kind: .closeBinary,
              summary: "A semi-detached pair where the stream feeds a thick disk that hides the gainer star.",
              make: { .betaLyrae }),
        .init(name: "Spica (ellipsoidal)", kind: .closeBinary,
              summary: "Two hot B stars stretched into eggs by each other's gravity; the brightness swings as they turn.",
              make: { .spica }),
        .init(name: "Ring Nebula", kind: .nebula,
              summary: "A planetary nebula seen near pole-on: [O III] teal inside, Hα and [N II] red at the rim, a white dwarf at the centre.",
              make: { .ringNebula }),
        .init(name: "Helix Nebula", kind: .nebula, summary: "A wide planetary nebula ring around a hot white dwarf.",
              make: { .helixNebula }),
        .init(name: "Cat's Eye Nebula", kind: .nebula, summary: "A compact planetary nebula with nested shells.",
              make: { .catsEyeNebula }),
        .init(name: "Butterfly Nebula", kind: .nebula, summary: "Bipolar lobes with a pinched waist around a dying star.",
              make: { .butterflyNebula }),
        .init(name: "Cassiopeia A", kind: .nebula, summary: "A young supernova remnant: a thin expanding shell with a neutron star at its centre.",
              make: { .cassiopeiaA }),
        .init(name: "Veil Nebula", kind: .nebula, summary: "An old supernova remnant torn into thin filaments.",
              make: { .veilNebula }),
        .init(name: "Crab Nebula", kind: .nebula, summary: "A pulsar wind nebula: a filament cage around the blue-white synchrotron glow of the Crab pulsar.",
              make: { .crabNebula }),
        .init(name: "M1-67 around WR 124", kind: .nebula, summary: "The clumpy shell blown off by the Wolf-Rayet star WR 124.",
              make: { .wr124 }),
        .init(name: "Homunculus around Eta Carinae", kind: .nebula,
              summary: "The bipolar cloud thrown off by Eta Carinae's great eruption in the 1840s.",
              make: { .etaCarinae }),
        .init(name: "HL Tauri", kind: .youngStar,
              summary: "A T Tauri star in a flared, dusty disk with five gaps cut by forming planets, and bipolar jets.",
              make: { .hlTauri }),
        .init(name: "TW Hydrae (face-on)", kind: .youngStar, summary: "The nearest young disk, seen almost face-on with fine rings.",
              make: { .twHydrae }),
        .init(name: "Transition disk", kind: .youngStar,
              summary: "A disk with one wide gap: planets have cleared the inner part.",
              make: { .transitionDisk })
    ]

    static func examples(of kind: StellarObjectKind) -> [StellarObjectExample] { all.filter { $0.kind == kind } }
}
