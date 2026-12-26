/// Short explanation of every inspector control, in inspector order.
enum ControlDocs {
    static let sections: [ControlSectionDoc] = [
        .init(title: "Planet", symbol: "globe", note: "Click a section title to fold it; the app remembers which sections are open.", controls: [
            .init(name: "FAB field and Load", text: "Type a three-letter code and press Return or Load. The line below explains each letter and flags forbidden (red) or unlikely (orange) combinations."),
            .init(name: "Catalogue", text: "Solar System bodies and example protoplanets. A body brings its own look (Io's sulphur, Mars's red dust) and canonical seed on top of its FAB preset; selecting it replaces the previous seed. * marks an uncertain classification."),
            .init(name: "Quick codes", text: "One-click presets for common classes. Hover for a description."),
            .init(name: "Name", text: "Free text, saved with the planet. Keep a catalogue name to revert to that body."),
            .init(name: "Seed", text: "Hexadecimal number behind all randomness. The same code and seed always give the same planet. The dice picks a new seed (⌘R)."),
            .init(name: "Open… / Save…", text: "Planets are small .planet documents (code, seed and all slider values). Finder shows them with Quick Look previews."),
            .init(name: "Report…", text: "Expedition report: a few paragraphs about the planet as a survey team would write them, with links to its places (⇧⌘R)."),
            .init(name: "Revert to preset", text: "All sliders back to the preset, keeping name and seed. Catalogue bodies return to their own look, other planets to the FAB class defaults.")
        ]),
        .init(title: "Terrain", symbol: "mountain.2", note: "Solid bodies and F:N.", controls: [
            .init(name: "Radius (km)", text: "Planet size. Earth 6 371, Mars 3 390, Moon 1 737. Changes the scale of features and the horizon distance."),
            .init(name: "Mountains km", text: "Height of the highest relief above the mean surface. Earth's ranges are about 9 km, Olympus Mons 21 km."),
            .init(name: "Plates", text: "Number of tectonic plates. They shape continents, mid-ocean ridges and mountain belts at plate edges. 0 gives a body without plate tectonics."),
            .init(name: "Craters", text: "Impact crater density, from fresh worlds to saturated, ancient surfaces. Higher values also add dark maria basins."),
            .init(name: "Volcanism", text: "Io-like activity: sulphur plains, dark calderas, plume rings and glowing lava on the night side."),
            .init(name: "Debris ring (F:N)", text: "Rock and dust left by a giant impact, the material that later forms a moon. Inner and outer edge in planet radii.")
        ]),
        .init(title: "Water & life", symbol: "drop", note: nil, controls: [
            .init(name: "Water", text: "Share of the surface below sea level. Sets the sea level against the terrain, so coastlines and lakes follow the relief."),
            .init(name: "Ice caps", text: "How far polar ice and snow reach towards the equator. Mountains also hold snow."),
            .init(name: "Vegetation", text: "How much land is covered by plant life. Climate, rivers and lakes decide where it grows: forest, grassland, tundra or desert.")
        ]),
        .init(title: "Civilisation", symbol: "building.2", note: "Folded by default.", controls: [
            .init(name: "Population", text: "Share of habitable land that is settled. Drives the number and size of cities, roads, farmland and night lights."),
            .init(name: "Tech level", text: "Night light character: 0 is fire and lamps (dim, orange), 1 electric (bright, white).")
        ]),
        .init(title: "Places", symbol: "mappin.and.ellipse", note: "Solid bodies; appears when the surface survey is done.", controls: [
            .init(name: "Markers on the planet", text: "Shows the places as markers on the visible side of the globe. Click a marker to fly there."),
            .init(name: "Place list", text: "Up to ten remarkable places: highest summit, deepest trench, great river mouth, largest lake, city, forest, desert and ice sheet, hottest and coldest land. Click one to fly there; the rotation stops so it stays in view.")
        ]),
        .init(title: "Giant", symbol: "circle.hexagongrid", note: "Replaces Terrain, Water & life and Civilisation for Q–W and F:O.", controls: [
            .init(name: "Radius (km)", text: "Jupiter 69 911, Saturn 58 232, Neptune 24 622."),
            .init(name: "Band A / Band B", text: "The two colours of the zones and belts; storms and swirls mix between them."),
            .init(name: "Rings", text: "Ring system in the equatorial plane, with inner and outer edge in planet radii. Rings cast a shadow on the planet and the planet on the rings.")
        ]),
        .init(title: "Atmosphere", symbol: "cloud", note: nil, controls: [
            .init(name: "Density", text: "Thickness relative to Earth (1). Controls the blue limb, the sky seen from the surface, twilight and how far you can see. 0 is vacuum."),
            .init(name: "Clouds", text: "Cloud coverage, with weather systems and cloud types that follow the climate. 1 is an overcast world like Venus."),
            .init(name: "Haze", text: "Coloured aerosol haze over the ground and at the limb, dense on Titan."),
            .init(name: "Sky colour", text: "Tint of the scattered light: the limb from space and the sky from the ground."),
            .init(name: "Cloud colour", text: "White water clouds, yellow-white sulphuric acid (Venus), orange organics (Titan)."),
            .init(name: "Aurora", text: "Polar light ovals on the night side. Needs a magnetic field, so presets give it to planets with plates and to giants.")
        ]),
        .init(title: "Star & axis", symbol: "sun.max", note: "Folded by default.", controls: [
            .init(name: "Star temp (K)", text: "Colour of the light: 3 000 K red dwarf, 5 778 K the Sun, 10 000 K blue-white."),
            .init(name: "Axial tilt (°)", text: "Earth 23.4°, Uranus 98°. Over 90° the planet spins retrograde. Affects the ice caps and climate bands.")
        ]),
        .init(title: "Surface colours", symbol: "paintpalette", note: "Solid bodies; folded by default.", controls: [
            .init(name: "Rock", text: "Base colour of bare ground. Biomes, soil and dust are mixed from it."),
            .init(name: "Vegetation", text: "Colour of dense forest; drier biomes shift towards yellow and brown."),
            .init(name: "Ocean", text: "Deep water colour; shallow water near coasts and in rivers is lighter.")
        ]),
        .init(title: "View", symbol: "camera", note: "Folded by default.", controls: [
            .init(name: "Orbit / Region / Low flight", text: "Jump to the whole disc, a 300 km view, or 8 km above the ground looking at the horizon."),
            .init(name: "Stand on the surface", text: "Land where the view is centred and look at the horizon (⌘L). Not for giants, which have no ground."),
            .init(name: "Back to orbit", text: "Rise to the orbit view above the point where you stand (⌘L or Esc)."),
            .init(name: "Eye height", text: "On the ground: 1 m to 20 km, logarithmic. Above 1 km the surface sky fades into the orbit view."),
            .init(name: "Field of view", text: "On the ground: 20° (telephoto) to 100° (wide)."),
            .init(name: "Sun altitude", text: "On the ground: puts the sun at noon height, at sunset or below the horizon for dusk and night. Stops the planet's rotation."),
            .init(name: "North up", text: "Reset the free rotation so north points up again."),
            .init(name: "Horizon tilt", text: "0 looks straight down, 1 looks along the horizon. Best close to the ground."),
            .init(name: "Rotate planet", text: "Lets the planet spin slowly about its axis."),
            .init(name: "Equator and axis", text: "Subtle equator ring and spin axis (red north, blue south)."),
            .init(name: "Save screenshot", text: "Saves a 2 560×1 600 PNG of the current view (⇧⌘3).")
        ])
    ]

    static let navigation: [(String, String)] = [
        ("Drag", "Rotate freely, also over the poles"),
        ("Scroll or pinch", "Zoom from orbit down to the ground"),
        ("Arrow keys, + and −", "Without a mouse: Tab to the picture (it gets a focus ring), then the arrow keys turn the camera (with ⇧ in bigger steps) and + and − zoom. Works in every view"),
        ("⌘L", "Stand on the surface where the view is centred, or back to orbit. On the ground: drag to look, scroll to change eye height, W A S D or arrows to walk, Esc to leave"),
        ("⌘R", "New seed"),
        ("⇧⌘R", "Expedition report for the current planet"),
        ("⌘O / ⌘S", "Open or save a planet"),
        ("⌘Z / ⇧⌘Z", "Undo and redo slider changes"),
        ("⌘1 – ⌘6", "Switch view: Planet, Map, Star System, Star Close-up, Black Holes, Stellar Objects (also in the sidebar and the View menu)"),
        ("⌥⌘I", "Show or hide the inspector on the right; it holds the controls for the current view"),
        ("⇧⌘E", "Export the flat map as a PNG"),
        ("⇧⌘3", "Save screenshot"),
        ("⌘?", "This help"),
        ("Moon button", "Dark mode for PlanetGen, also when the system is light; click again to follow the system")
    ]
}
