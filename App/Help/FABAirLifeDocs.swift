/// Atmosphere (A) and biology (B) axes plus combination rules, from the FAB document.
enum FABAirLifeDocs {
    static let atmosphereIntro = """
    A is species-agnostic: physics and chemistry, not "toxic to humans". The codes mix pressure, chemistry and \
    terraforming state, so the first match wins:
    1. no meaningful gas → C   2. deep H₂/He, no usable ground → F   3. extremely toxic or corrosive → E
    4. exotic chemistry → G   5. patchy / terraforming pockets → H   6. thick but manageable → D
    7. thin → B   8. air-like N₂/O₂ at moderate pressure → A
    Titan is G (exotic beats thick), Venus E, Mesa D, Mars B, the Moon C, Jupiter F.
    """

    static let atmosphere: [FABLetterDoc] = [
        .init(letter: "A", title: "Air-like standard", text: "Nitrogen/oxygen-like at moderate pressure.", image: "p-F"),
        .init(letter: "B", title: "Thin", text: "Gas exists at low density; needs pressurisation. Mars.", image: "p-E"),
        .init(letter: "C", title: "Practically vacuum", text: "No weather. The Moon, Mercury.", image: "p-A"),
        .init(letter: "D", title: "Thick but manageable", text: "High pressure, stable chemistry; the right materials are enough. Mesa.", image: "p-J"),
        .init(letter: "E", title: "Extremely toxic or corrosive", text: "Venus class.", image: "a-E"),
        .init(letter: "F", title: "Gas giant atmosphere", text: "H₂/He, enormously deep. Required for all giants and F:O.", image: "p-T"),
        .init(letter: "G", title: "Exotic but stable", text: "Methane, ammonia, sulphur and so on. Titan.", image: "p-B"),
        .init(letter: "H", title: "Patchy, terraforming in progress", text: "Local pockets of air between large vacuum areas.", image: "a-H")
    ]

    static let atmosphereNote = "Temperature lives in F for giants (Q–W) and protoplanets (N–O), and in extra data for rock and ice worlds. A says nothing about climate bands."

    static let biologyIntro = "Whether there is life, how complex and how alien: not species specific. Population and night lights in PlanetGen follow the biology letter."

    static let biology: [FABLetterDoc] = [
        .init(letter: "A", title: "Sterile", text: "Or nearly so: at most simple microbes.", image: "b-A"),
        .init(letter: "B", title: "Simple life", text: "Microbes, simple flora, few trophic levels.", image: "b-B"),
        .init(letter: "C", title: "Standard biosphere", text: "Several trophic levels, Earth-like diversity.", image: "p-F"),
        .init(letter: "D", title: "Overproductive", text: "Dense biomass, aggressive hyper-competition.", image: "b-D"),
        .init(letter: "E", title: "Exotic biosphere", text: "Chemistry other than the water/carbon standard.", image: "b-E"),
        .init(letter: "F", title: "Terraformed or managed", text: "Artificially steered. Often seen with A:H as …HF.", image: "b-F"),
        .init(letter: "G", title: "Collapsed", text: "Degenerated; traces of former complex life.", image: "b-G")
    ]

    static let forbidden: [(String, String)] = [
        ("F:A–M with A:F", "Rock, ice and micro bodies have no gas giant atmosphere."),
        ("F:Q–W with A:A, B, C, D, H", "Giants and brown dwarfs use A:F (A:G only when cloud chemistry is the point)."),
        ("F:F, J (surface seas) with A:C", "A free surface ocean needs some atmosphere. Subglacial ocean in vacuum is fine."),
        ("F:M with A:A or A:D", "Micro bodies cannot hold thick air."),
        ("F:N with A:A, F, H", "A magma ocean has no air-like atmosphere; an H/He envelope makes it O; terraforming is meaningless. Use A:E or A:G."),
        ("F:O with anything but A:F", "A gas protoplanet always has A:F."),
        ("F:N, O with anything but B:A", "Too hot and too young for life.")
    ]

    static let unlikely: [(String, String)] = [
        ("Mini A with A:A", "A small dry world with Earth air."),
        ("F:Q–W with B:C", "Complex life in giant or dwarf clouds."),
        ("F:N with A:C", "Magma ocean in near vacuum: only a mini body or planetesimal that loses its outgassing; give the size in the note.")
    ]

    static let rulesNote = "The inspector checks every code as you type: red is forbidden, orange is allowed but needs a sentence in the lore."

    static let examples: [(String, String)] = [
        ("Earth", "FAC"), ("Moon", "ACA"), ("Mars", "EBA"), ("Venus", "EEA"), ("Europa", "CCA"),
        ("Titan", "BGA"), ("Phobos", "MCA"), ("Jupiter", "TFA"), ("Saturn", "SFA"), ("Neptune", "QFA"),
        ("Earth after Theia", "NEA"), ("Accreting Jupiter", "OFA")
    ]
}
