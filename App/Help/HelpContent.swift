import PlanetCore

/// One rendered help picture: either a named catalogue body or a plain FAB preset.
struct HelpIllustration: Identifiable {
    let id: String
    let source: Source
    /// Different seeds so pictures of the same class do not show the same continents.
    var seed: UInt64 = PlanetSpec.defaultSeed

    enum Source {
        case catalogue(String)
        case preset(String)
    }

    var spec: PlanetSpec {
        switch source {
        case .catalogue(let name):
            if let e = Catalogue.entry(named: name) { return e.spec(seed: seed) }
            preconditionFailure("No catalogue entry \(name)")
        case .preset(let code):
            return PlanetSpec.preset(FABCode(code)!, seed: seed)
        }
    }

    var label: String {
        switch source {
        case .catalogue(let name): "\(name) · \(spec.fab.description)"
        case .preset(let code): code
        }
    }
}

/// One letter on one FAB axis, with an optional picture.
struct FABLetterDoc: Identifiable {
    let letter: Character
    let title: String
    let text: String
    let image: String?
    var id: Character { letter }
}

struct FABBlockDoc: Identifiable {
    let title: String
    let text: String
    let letters: [FABLetterDoc]
    var id: String { title }
}

/// One inspector control and what it does.
struct ControlDoc: Identifiable {
    let name: String
    let text: String
    var id: String { name }
}

struct ControlSectionDoc: Identifiable {
    let title: String
    let symbol: String
    let note: String?
    let controls: [ControlDoc]
    var id: String { title }
}

enum HelpIllustrations {
    /// Every picture used by the Help window. Rendered by scripts/help-images.sh
    /// into App/Help/Images/help-<id>.jpg.
    static let all: [HelpIllustration] = [
        .init(id: "p-A", source: .catalogue("Moon")),
        .init(id: "p-A-io", source: .catalogue("Io")),
        .init(id: "p-B", source: .catalogue("Titan")),
        .init(id: "p-C", source: .catalogue("Europa")),
        .init(id: "p-D", source: .preset("DCA"), seed: 0x44),
        .init(id: "p-E", source: .catalogue("Mars")),
        .init(id: "p-F", source: .catalogue("Earth")),
        .init(id: "p-G", source: .preset("GAC"), seed: 0x61),
        .init(id: "p-H", source: .catalogue("Karnis")),
        .init(id: "p-I", source: .preset("IBA"), seed: 0x49),
        .init(id: "p-J", source: .catalogue("Mesa")),
        .init(id: "p-K", source: .catalogue("Serran")),
        .init(id: "p-L", source: .preset("LCA"), seed: 0x4C),
        .init(id: "p-N", source: .catalogue("Proto-Earth")),
        .init(id: "p-O", source: .catalogue("Proto-Jupiter")),
        .init(id: "p-Q", source: .catalogue("Neptune")),
        .init(id: "p-R", source: .preset("RFA"), seed: 0x52),
        .init(id: "p-S", source: .catalogue("Saturn")),
        .init(id: "p-T", source: .catalogue("Jupiter")),
        .init(id: "p-U", source: .catalogue("Grunn")),
        .init(id: "p-V", source: .catalogue("Elira")),
        .init(id: "p-W", source: .preset("WFA"), seed: 0x57),
        .init(id: "a-E", source: .catalogue("Venus")),
        .init(id: "a-H", source: .preset("FHF"), seed: 0xA8),
        .init(id: "b-A", source: .preset("FAA"), seed: 0xB1),
        .init(id: "b-B", source: .preset("FAB"), seed: 0xB2),
        .init(id: "b-D", source: .preset("FAD"), seed: 0xB4),
        .init(id: "b-E", source: .preset("FAE"), seed: 0xB5),
        .init(id: "b-F", source: .catalogue("Dormek"), seed: 0xB6),
        .init(id: "b-G", source: .catalogue("Sa-i"), seed: 0xB7)
    ]

    static func named(_ id: String) -> HelpIllustration? { all.first { $0.id == id } }
}
