import SwiftUI

/// Help window (Help ▸ PlanetGen Help, ⌘?): FAB system, controls and navigation.
struct HelpView: View {
    enum Page: String, CaseIterable, Identifiable {
        case overview = "FAB overview"
        case physical = "F – Physical type"
        case atmosphere = "A – Atmosphere"
        case biology = "B – Biology"
        case rules = "Rules and examples"
        case controls = "Inspector controls"
        case navigation = "Navigation and shortcuts"
        var id: String { rawValue }

        var symbol: String {
            switch self {
            case .overview: "character.book.closed"
            case .physical: "globe.europe.africa"
            case .atmosphere: "cloud"
            case .biology: "leaf"
            case .rules: "checklist"
            case .controls: "slider.horizontal.3"
            case .navigation: "keyboard"
            }
        }
    }

    @State private var page: Page? = .overview

    var body: some View {
        NavigationSplitView {
            List(selection: $page) {
                Section("FAB system") {
                    ForEach([Page.overview, .physical, .atmosphere, .biology, .rules]) { p in
                        Label(p.rawValue, systemImage: p.symbol).tag(p)
                    }
                }
                Section("Using PlanetGen") {
                    ForEach([Page.controls, .navigation]) { p in
                        Label(p.rawValue, systemImage: p.symbol).tag(p)
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 220)
        } detail: {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Self.content(for: page ?? .overview)
                }
                .frame(maxWidth: 820, alignment: .leading)
                .padding(28)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .id(page)
        }
        .frame(minWidth: 760, minHeight: 520)
        .toolbar { ToolbarItem(placement: .primaryAction) { DarkModeButton() } }
    }

    @ViewBuilder static func content(for page: Page) -> some View {
        switch page {
        case .overview: HelpOverviewPage()
        case .physical: HelpPhysicalPage()
        case .atmosphere: HelpLetterPage(title: "A – Atmosphere", intro: FABAirLifeDocs.atmosphereIntro,
                                         letters: FABAirLifeDocs.atmosphere, footnote: FABAirLifeDocs.atmosphereNote)
        case .biology: HelpLetterPage(title: "B – Biology", intro: FABAirLifeDocs.biologyIntro,
                                      letters: FABAirLifeDocs.biology, footnote: nil)
        case .rules: HelpRulesPage()
        case .controls: HelpControlsPage()
        case .navigation: HelpNavigationPage()
        }
    }
}
