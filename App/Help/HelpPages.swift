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
        HelpHeading(text: "Views")
        HelpParagraph(text: "PlanetGen has one window. The sidebar on the left switches between six views, also with ⌘1 – ⌘6: Planet and Map show the planet you are editing; Star System, Star Close-up, Black Holes and Stellar Objects show what lies beyond it. The inspector on the right (⌥⌘I) holds the controls for the current view, and the toolbar its most used commands. Each view has its own page in this Help. Help ▸ Welcome to PlanetGen shows the short introduction from the first launch again.")
        HelpHeading(text: "Accessibility")
        HelpParagraph(text: "With Full Keyboard Access on (System Settings ▸ Keyboard), Tab moves through the sidebar, the toolbar and every control in the inspector. VoiceOver reads each slider's name, value and unit, and describes what the picture shows: the planet's name and FAB code, the star system and what is focused, or the example. With Reduce Motion on (System Settings ▸ Accessibility ▸ Display), nothing turns or orbits until you start it: the planet's rotation, the system's time, the star's rotation and the stellar objects' spin all start paused, and standing on the surface is a cut, not a flight.")
        HelpParagraph(text: "The camera follows the ground as you zoom in: close to the surface it tilts towards the horizon and never goes below the terrain. Detail is generated on demand, so a new view may sharpen for a moment.")
    }
}
