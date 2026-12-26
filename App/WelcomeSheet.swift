import SwiftUI

/// First-run introduction (#51): the six views in one sheet. Shown once;
/// Help ▸ Welcome to PlanetGen opens it again.
struct WelcomeSheet: View {
    @ObservedObject var nav: AppNavigation
    @Environment(\.dismiss) private var dismiss

    static let shownKey = "welcome.shown"
    /// Not in self-tests, benchmarks and help renders.
    static var shouldShowOnLaunch: Bool {
        !UserDefaults.standard.bool(forKey: shownKey) &&
            !ProcessInfo.processInfo.environment.keys.contains { $0.hasPrefix("PLANETGEN_") }
    }

    static func blurb(_ m: AppMode) -> String {
        switch m {
        case .planet: "Make a world. Pick a FAB code or move the sliders: terrain, water, air, life, cities. Drag to turn it, scroll down to treetop height, or stand on the surface (⌘L)."
        case .map: "The same planet as a flat map, with its interesting places marked. Export it as a 4096 × 2048 PNG."
        case .system: "A star with its planets, moons, belts and comets in motion. Load Sol or another sample, open a file, or forge a system from a star. Double-click a planet to edit it."
        case .star: "The system's star up close: granulation, spots, flares and corona. Edit the star here."
        case .blackHoles: "Ray-traced black holes bending the light of the sky, alone, with a disk or with a companion star."
        case .stellarObjects: "Pulsars, close binaries, nebulae and young stars in their dusty disks."
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Welcome to PlanetGen").font(.title.bold())
                Text("Six views, in the sidebar on the left or with ⌘1 – ⌘6. The inspector on the right (⌥⌘I) holds the controls for the view you are in.")
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: 4) {
                ForEach(AppMode.allCases) { m in
                    Button {
                        nav.mode = m
                        close()
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: m.symbol).font(.title2).foregroundStyle(Color.accentColor)
                                .frame(width: 32)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    Text(m.title).font(.headline)
                                    Text("⌘\(String(m.shortcut.character))").font(.callout.monospaced()).foregroundStyle(.secondary)
                                }
                                Text(Self.blurb(m)).font(.callout).foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(8)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(m.title). \(Self.blurb(m))")
                    .accessibilityHint("Opens the \(m.title) view")
                }
            }
            HStack {
                Text("Help (⌘?) explains every control and the FAB code.").font(.callout).foregroundStyle(.secondary)
                Spacer()
                Button("Start") { close() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 560)
    }

    private func close() {
        UserDefaults.standard.set(true, forKey: Self.shownKey)
        dismiss()
    }
}

/// A view that cannot draw: says why, in the view itself (#51).
struct ViewUnavailable: View {
    let title: String
    let reason: String
    var symbol = "exclamationmark.triangle"

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: symbol)
        } description: {
            Text(reason)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.background)
    }

    static func noMetal(_ what: String) -> ViewUnavailable {
        ViewUnavailable(title: "\(what) can't be shown",
                        reason: "PlanetGen draws with Metal, and no Metal graphics device is available. This happens in some virtual machines and remote sessions.",
                        symbol: "display.trianglebadge.exclamationmark")
    }
}
