/// The physical axis (F) of the FAB system, from the classification document.
enum FABPhysicalDocs {
    static let intro = """
    FAB describes round planets and moons with three letters: F for physical type, A for atmosphere, B for biology. \
    Earth is FAC, the Moon ACA, Jupiter TFA. The system is qualitative, not numeric: a quick picture, not exact values.

    Size, air and life are independent. Mini does not mean vacuum, and an atmosphere does not mean a biosphere.

    Name clash: FAB is the system, F is its first axis, and F is also the code for a mid-sized terran world. \
    Say the full code (FAC) or F:F when you mean the physical letter. Never write just "F class".
    """

    static let blocks: [FABBlockDoc] = [
        .init(title: "Mini bodies (A–D)",
              text: "Round small rock and ice worlds: large moons and dwarf planets, Moon to Mercury size. With both surface liquid and a subsurface ocean, the surface wins (Titan is B, not C).",
              letters: [
                .init(letter: "A", title: "Solid rock, dry", text: "Cratered, airless or nearly so. Mercury, the Moon; Io is A with extreme volcanism.", image: "p-A"),
                .init(letter: "B", title: "Rock and ice, surface liquids", text: "Lakes or seas on the surface, even if not water. Titan (hydrocarbon lakes), Ceres type.", image: "p-B"),
                .init(letter: "C", title: "Ice crust over subsurface ocean", text: "Frozen surface, liquid layer below. Europa, Enceladus, Ganymede, Callisto.", image: "p-C"),
                .init(letter: "D", title: "Ice dominated, frozen", text: "No established ocean. Pluto type, a dead frost ball.", image: "p-D")
              ]),
        .init(title: "Mid bodies (E–H)",
              text: "Mars to Earth size. Mars belongs here (round, can hold thin air), not among the minis.",
              letters: [
                .init(letter: "E", title: "Solid rock, dry", text: "Desert world with little surface water. Mars-like.", image: "p-E"),
                .init(letter: "F", title: "Solid rock, land and sea", text: "Terran, Earth class.", image: "p-F"),
                .init(letter: "G", title: "Ocean dominated", text: "Surface or subglacial ocean world.", image: "p-G"),
                .init(letter: "H", title: "Ice dominated rock", text: "Frozen terran with large ice sheets.", image: "p-H")
              ]),
        .init(title: "Super-Earths (I–L)",
              text: "Solid surface, about 1.3–2 Earth radii. Gravity is often high (Mesa about 1.8 g). Larger than that, a gas dwarf or mini-Neptune takes over.",
              letters: [
                .init(letter: "I", title: "Solid rock, dry", text: "Super-Earth desert, almost no seas.", image: "p-I"),
                .init(letter: "J", title: "Solid rock, land and sea", text: "Continents and oceans. Mesa.", image: "p-J"),
                .init(letter: "K", title: "Ocean dominated", text: "Super ocean world, surface or subglacial.", image: "p-K"),
                .init(letter: "L", title: "Ice dominated rock", text: "Super ice world with thick ice layers.", image: "p-L")
              ]),
        .init(title: "Protoplanets (N–O)",
              text: "Bodies not yet settled into their long-term form, glowing with accretion, collision or contraction heat. Proto beats size: while unstable they are N or O whatever they later become; the expected end class goes in the note (\"→ F in ~100 Myr\"). Permanent lava worlds (hot because of a tight orbit) are not N but A, E or I.",
              letters: [
                .init(letter: "N", title: "Solid protoplanet", text: "Magma ocean, thin or no crust, steam, rock vapour or CO₂ on top. Earth after the Theia impact. Becomes A–L. Optional debris ring.", image: "p-N"),
                .init(letter: "O", title: "Gas protoplanet", text: "Hot, swollen H/He envelope still accreting or contracting, about 1.5–3 Jupiter radii. Young Jupiter. Becomes Q–W.", image: "p-O")
              ]),
        .init(title: "Ice and gas giants (Q–T)",
              text: "No usable solid surface. Q and R are ice giants (a different composition, not a small Jupiter). S and T are H/He gas giants of about the same radius.",
              letters: [
                .init(letter: "Q", title: "Ice giant, cold", text: "Uranus, Neptune, Keldum. About 4 Earth radii.", image: "p-Q"),
                .init(letter: "R", title: "Ice giant, warm", text: "Warm Neptune on a tighter orbit.", image: "p-R"),
                .init(letter: "S", title: "Gas giant, cold", text: "Saturn-like, often ringed. About 0.8 Jupiter radii.", image: "p-S"),
                .init(letter: "T", title: "Gas giant, medium", text: "Jupiter type; the reference. About 1 Jupiter radius.", image: "p-T")
              ]),
        .init(title: "Super giants and brown dwarfs (U–W)",
              text: "Cold ones look the same size as T (about 1 Jupiter radius); hot ones can swell. The U/W boundary is deuterium fusion (about 13 Jupiter masses), not diameter.",
              letters: [
                .init(letter: "U", title: "Super-Jupiter, cold", text: "Heavier than Jupiter, not wider; under ~13 Jupiter masses. Grunn.", image: "p-U"),
                .init(letter: "V", title: "Hot or puffy Jupiter", text: "Tight orbit, 1.3–2 Jupiter radii. Not found in the Solar System. Elira.", image: "p-V"),
                .init(letter: "W", title: "Brown dwarf", text: "13–80 Jupiter masses with deuterium fusion, still about 1 Jupiter radius. Not a star.", image: "p-W")
              ]),
        .init(title: "Not generated",
              text: "PlanetGen does not draw these.",
              letters: [
                .init(letter: "M", title: "Micro body", text: "Not in hydrostatic equilibrium: potato-shaped moonlets and shards (Phobos, Deimos). Atmosphere is almost always C, biology almost always A.", image: nil),
                .init(letter: "P", title: "Reserved", text: "Belts and swarms as populations, possibly artificial small bodies.", image: nil),
                .init(letter: "X", title: "Reserved (X–Z)", text: "Megastructures and anchored objects.", image: nil)
              ])
    ]
}
