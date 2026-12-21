import PlanetCore
import SwiftUI

struct HelpOverviewPage: View {
    private let blocks: [(String, String, String)] = [
        ("A–D", "Mini", "Large moons, dwarf planets"),
        ("E–H", "Mid", "Mars to Earth class"),
        ("I–L", "Super", "Super-Earths with a solid surface"),
        ("N–O", "Proto", "Unsettled, glowing young planets"),
        ("Q–T", "Ice and gas giants", "Neptune to Jupiter class"),
        ("U–W", "Super giants, dwarfs", "Super-Jupiter, hot Jupiter, brown dwarf"),
        ("M, P, X–Z", "Not generated", "Micro bodies and reserved letters")
    ]

    var body: some View {
        HelpHeading(text: "The FAB system")
        HStack(alignment: .center, spacing: 20) {
            HelpPlanetImage(id: "p-F", size: 160)
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 4) {
                    ForEach(Array("FAC"), id: \.self) { c in
                        Text(String(c)).font(.system(size: 40, weight: .heavy, design: .monospaced))
                            .frame(width: 44)
                    }
                    Text("Earth").font(.system(size: 15)).foregroundStyle(.secondary).padding(.leading, 8)
                }
                axisRow("F", "Physical type", "size, structure, surface: F = mid-sized, land and sea")
                axisRow("A", "Atmosphere", "pressure and chemistry: A = air-like N₂/O₂")
                axisRow("B", "Biology", "how complex and how alien: C = standard biosphere")
            }
        }
        HelpParagraph(text: FABPhysicalDocs.intro)
        Text("Physical blocks").font(.system(size: 15, weight: .semibold))
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
            ForEach(blocks, id: \.0) { b in
                GridRow {
                    Text(b.0).font(.system(size: 12, weight: .bold, design: .monospaced))
                    Text(b.1).font(.system(size: 12, weight: .medium))
                    Text(b.2).font(.system(size: 12)).foregroundStyle(.secondary)
                }
            }
        }
        HStack(spacing: 10) {
            ForEach(["p-A", "p-E", "p-F", "p-J", "p-N", "p-Q", "p-S", "p-T"], id: \.self) { HelpPlanetImage(id: $0, size: 82) }
        }
        Text("Moon, Mars, Earth, JDC preset, Proto-Earth, Neptune, Saturn, Jupiter")
            .font(.system(size: 10)).foregroundStyle(.tertiary)
    }

    private func axisRow(_ letter: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(letter).font(.system(size: 12, weight: .bold, design: .monospaced)).frame(width: 16)
            Text(title).font(.system(size: 12, weight: .semibold))
            Text(text).font(.system(size: 12)).foregroundStyle(.secondary)
        }
    }
}

struct HelpPhysicalPage: View {
    var body: some View {
        HelpHeading(text: "F – Physical type")
        HelpParagraph(text: "Size level (mini, mid, super), solid surface or giant, surface dominance (dry, mixed, ocean, frozen) and crust over a hidden ocean. Approximate radii: mini Moon to Mercury, mid Mars to Earth, super 1.3–2 Earth radii, giants and brown dwarfs 0.8–1.2 Jupiter radii whatever their mass, ice giants about 4 Earth radii.")
        ForEach(FABPhysicalDocs.blocks) { block in
            VStack(alignment: .leading, spacing: 8) {
                Text(block.title).font(.system(size: 17, weight: .semibold))
                HelpParagraph(text: block.text)
                HelpLetterGrid(letters: block.letters, axis: "F")
            }
            .padding(.top, 6)
        }
        HStack(spacing: 14) {
            HelpPlanetImage(id: "p-A-io")
            HelpParagraph(text: "The same letter can look very different. Io is F:A like the Moon, but the catalogue gives it volcanism, sulphur colours and no craters. FAB says what kind of world it is; the sliders say what it looks like.")
        }
    }
}

struct HelpLetterPage: View {
    let title: String
    let intro: String
    let letters: [FABLetterDoc]
    let footnote: String?

    var body: some View {
        HelpHeading(text: title)
        HelpParagraph(text: intro)
        HelpLetterGrid(letters: letters, axis: String(title.prefix(1)))
        if let footnote { HelpParagraph(text: footnote) }
    }
}

struct HelpRulesPage: View {
    var body: some View {
        HelpHeading(text: "Rules and examples")
        HelpParagraph(text: FABAirLifeDocs.rulesNote)
        ruleList("Forbidden", symbol: "xmark.octagon", tint: .red, rows: FABAirLifeDocs.forbidden)
        ruleList("Unlikely but allowed (needs a sentence in the lore)", symbol: "exclamationmark.triangle",
                 tint: .orange, rows: FABAirLifeDocs.unlikely)
        Text("Calibration: the Solar System").font(.system(size: 15, weight: .semibold))
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .leading), count: 4),
                  alignment: .leading, spacing: 8) {
            ForEach(FABAirLifeDocs.examples, id: \.0) { e in
                HStack(spacing: 8) {
                    Text(e.1).font(.system(size: 12, weight: .bold, design: .monospaced))
                    Text(e.0).font(.system(size: 12)).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func ruleList(_ title: String, symbol: String, tint: Color, rows: [(String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol).font(.system(size: 15, weight: .semibold)).foregroundStyle(tint)
            Grid(alignment: .topLeading, horizontalSpacing: 14, verticalSpacing: 6) {
                ForEach(rows, id: \.0) { r in
                    GridRow {
                        Text(r.0).font(.system(size: 12, weight: .semibold, design: .monospaced))
                        Text(r.1).font(.system(size: 12)).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }
}

struct HelpControlsPage: View {
    var body: some View {
        HelpHeading(text: "Inspector controls")
        HelpParagraph(text: "The inspector on the right shows only the sections that apply: giants get a Giant section instead of terrain, water and civilisation. Every change can be undone (⌘Z). Hover over a control in the app for a short reminder.")
        ForEach(ControlDocs.sections) { section in
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: section.symbol).foregroundStyle(.secondary).frame(width: 20)
                    Text(section.title).font(.system(size: 16, weight: .semibold))
                    if let note = section.note {
                        Text(note).font(.system(size: 11)).foregroundStyle(.tertiary)
                    }
                }
                Grid(alignment: .topLeading, horizontalSpacing: 16, verticalSpacing: 7) {
                    ForEach(section.controls) { c in
                        GridRow {
                            Text(c.name).font(.system(size: 12, weight: .medium))
                                .frame(width: 170, alignment: .leading)
                            Text(c.text).font(.system(size: 12)).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.background.secondary, in: RoundedRectangle(cornerRadius: 10))
            }
        }
    }
}

struct HelpNavigationPage: View {
    var body: some View {
        HelpHeading(text: "Navigation and shortcuts")
        Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 8) {
            ForEach(ControlDocs.navigation, id: \.0) { n in
                GridRow {
                    Text(n.0).font(.system(size: 12, weight: .semibold, design: .monospaced))
                    Text(n.1).font(.system(size: 12)).foregroundStyle(.secondary)
                }
            }
        }
        HelpHeading(text: "Star systems")
        HelpParagraph(text: "PlanetGen has one window. The sidebar on the left switches between five views, also with ⌘1 – ⌘5: Planet and Map show the planet you are editing; Star System, Star Close-up and Black Holes show what lies beyond it. The inspector on the right (⌥⌘I) holds the controls for the current view, and the toolbar its most used commands.")
        HelpParagraph(text: "Star System (⌘3) displays Sol's eight planets together with the dwarf planet Pluto, its large moon Charon and their four small moons. Click a planet in the view or in the inspector's Bodies list to follow it; double-click it in the view to open it in the planet editor with its host star's lighting. Samples in the toolbar loads other systems after asking you to save or discard any unsaved changes.")
        HelpParagraph(text: "The star is edited in the Star Close-up inspector's Edit Star section (Edit in Close-up in the Star System inspector takes you there), so you see the surface change as you apply. Temperature controls colour, radius controls stellar size, luminosity controls planetary insolation, and mass controls orbital periods. The observed spectral label stays separate from the approximate temperature class. Catalogue mode preserves entered values and reports inconsistencies. Modelled mode links values using PlanetKit: choose a stellar stage and authoritative inputs; derived values and approximation warnings appear below. Main-sequence and white-dwarf mass models have limited validity ranges; giants use a radiative pair and independent mass. Apply (or Return in a field) updates only the star; Revert discards the draft. Planet seeds and stored body parameters are preserved.")
        HelpParagraph(text: "Open System… accepts versioned .planetsystem files and legacy system JSON. Save System (⌘S) writes back to the current file, or asks for a location the first time. Save System As… (⇧⌘S) writes to a new location. Documents include the star, body ids, seeds and orbital elements. The window marks unsaved changes and asks before opening another system, loading a sample, closing or quitting. Open System… (⌘O) and Save System (⌘S) apply while the Star System view is showing. Double-clicking a .planetsystem file in Finder, or dropping it on PlanetGen in the Dock, opens it in the Star System view; a .planet file opens in the planet editor.")
        HelpParagraph(text: "New System from Star… (⇧⌘N, also in the Samples menu) builds a whole planetary system from a star with PlanetKit's PlanetForge: enter a name, a star id, temperature, luminosity and mass. Planet seeds follow the star id, so the same star gives the same planets in PlanetGen and in Galaxy Simulator. The new system opens unsaved; save it as a .planetsystem file to keep it.")
        HelpParagraph(text: "The camera follows the ground as you zoom in: close to the surface it tilts towards the horizon and never goes below the terrain. Detail is generated on demand, so a new view may sharpen for a moment.")
        HelpHeading(text: "Standing on the surface")
        HelpParagraph(text: "Stand on the surface (⌘L) lands where the view is centred: the camera flies down to two metres above the ground and turns to the horizon. Drag to look around, scroll or pinch to change the eye height from 1 m to 20 km, and walk with W A S D or the arrow keys; steps grow with the eye height. Between 1 and 20 km the sky seen from the ground fades into the orbit view's atmosphere. Sun altitude in the inspector's View section puts the sun at noon, sunset or below the horizon and stops the planet's rotation so it stays there. Esc or ⌘L rises back to orbit above the point you reached. Giants have no solid ground, so the view stays in orbit for them.")
        HelpHeading(text: "Belts, habitable zone and variable stars")
        HelpParagraph(text: "The Samples menu in the Star System view loads Sol with its asteroid and Kuiper belts, stars with debris disks (Fomalhaut, Vega, β Pictoris, ε Eridani) and variable stars (δ Cephei, RR Lyrae, Mira, Betelgeuse, Algol). Belts are drawn as orbiting particles with a faint dust band; the main belt has Kirkwood gaps where its orbits resonate with Jupiter. Habitable zone shows where a planet could keep liquid water (Kopparapu et al. 2014): the fuller band is the conservative zone, the soft margins the optimistic one. In the bodies list a filled leaf marks a planet in the conservative zone and an outlined leaf one in the optimistic margin. Hover over the view to name planets, belts and the zone. A pair such as Pluto–Charon has its own row in the bodies list; selecting it, or clicking between the two in the view, holds the camera on their common centre of mass. A variable star pulses or is eclipsed in the view and its light curve appears in the lower left corner of the view. Brightness follows the light curve. An eclipsing binary such as Algol is eclipsed only when the companion passes in front as seen from the camera, and the light curve shows what the camera sees: deep dips edge-on, none from above; real periods range from hours to years, so one cycle is shown in a few seconds. Belts and variability are saved in .planetsystem files.")
        HelpHeading(text: "Star close-up")
        HelpParagraph(text: "Star Close-up (⌘4) shows the star of the Star System view from a few radii away: convection cells (larger in giants), sunspot groups in belts that drift towards the equator over the cycle, faculae near the limb, flares, prominences, a red chromosphere and the corona. Style in the inspector switches between Cinematic, the default, with churning plasma, a burning limb, flame tongues and bright erupting loops; Realistic, with limb darkening, granulation and spots as a physical reference; and System, the smooth glowing disc of the Star System view. The star has the same colour in all three. Prominences are loops anchored on the turning surface: above the limb they glow, in front of the disc they show as dark filaments. Activity sets how spotted and flaring the star is. Stars of type A and hotter have no convective surface, so they show no granulation or spots. Algol's companion is drawn as a second star passing in front of the primary.")
        HelpHeading(text: "Black holes")
        HelpParagraph(text: "Black Holes (⌘5) shows five examples, chosen in the inspector: an isolated black hole, a Gaia BH1–like pair with a Sun-like companion, a hole with a thin accretion disk, Cygnus X-1 and a binary feeding its disk through a gas stream. Light is traced along curved paths around the hole, so the dark shadow, the photon ring, the lensed star field and the lensed companion follow from general relativity rather than being painted on. A stellar-mass hole is tiny: a 10 M☉ hole has a horizon radius of about 30 km. The view is therefore measured in Schwarzschild radii (Rs) and starts a few dozen Rs away; at the scale of a star system the hole would be far smaller than a pixel. The companion's size and distance are scaled for display. In the companion example the orbit is paused so the lensed arcs stay; tick Orbit to let the star move along its orbit and out of alignment.")
    }
}
