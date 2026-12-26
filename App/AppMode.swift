import SwiftUI

/// The views of the main window, chosen in the sidebar or with ⌘1–⌘6.
enum AppMode: String, CaseIterable, Identifiable {
    case planet, map, system, star, blackHoles, stellarObjects
    var id: String { rawValue }

    var title: String {
        switch self {
        case .planet: "Planet"
        case .map: "Map"
        case .system: "Star System"
        case .star: "Star Close-up"
        case .blackHoles: "Black Holes"
        case .stellarObjects: "Stellar Objects"
        }
    }

    var symbol: String {
        switch self {
        case .planet: "globe.europe.africa"
        case .map: "map"
        case .system: "circle.circle"
        case .star: "sun.max"
        case .blackHoles: "circle.dashed.inset.filled"
        case .stellarObjects: "sparkle"
        }
    }

    var shortcut: KeyEquivalent {
        switch self {
        case .planet: "1"
        case .map: "2"
        case .system: "3"
        case .star: "4"
        case .blackHoles: "5"
        case .stellarObjects: "6"
        }
    }

    /// Whose history Edit ▸ Undo follows: the planet (Planet, Map), the star system
    /// (Star System, Star Close-up, where the star is edited) or none (examples only).
    enum UndoScope { case planet, system, none }
    var undoScope: UndoScope {
        switch self {
        case .planet, .map: .planet
        case .system, .star: .system
        case .blackHoles, .stellarObjects: .none
        }
    }

    /// Sidebar groups: the edited planet, then what lies beyond it.
    static let groups: [(String, [AppMode])] = [("Planet", [.planet, .map]), ("Space", [.system, .star, .blackHoles, .stellarObjects])]
}

/// Which view the main window shows and whether its inspector is open; shared with the menus.
@MainActor
final class AppNavigation: ObservableObject {
    @Published var mode: AppMode {
        didSet { UserDefaults.standard.set(mode.rawValue, forKey: "app.mode") }
    }
    @Published var inspectorVisible: Bool {
        didSet { UserDefaults.standard.set(inspectorVisible, forKey: "inspector.visible") }
    }
    @Published var showWelcome = WelcomeSheet.shouldShowOnLaunch

    init() {
        mode = UserDefaults.standard.string(forKey: "app.mode").flatMap(AppMode.init(rawValue:)) ?? .planet
        inspectorVisible = UserDefaults.standard.object(forKey: "inspector.visible") as? Bool ?? true
    }
}

/// View ▸ Planet … Stellar Objects, and View ▸ Show/Hide Inspector.
struct ModeCommands: View {
    @ObservedObject var nav: AppNavigation

    var body: some View {
        ForEach(AppMode.allCases) { m in
            Button(m.title) { nav.mode = m }.keyboardShortcut(m.shortcut)
        }
        Divider()
        Button(nav.inspectorVisible ? "Hide Inspector" : "Show Inspector") { nav.inspectorVisible.toggle() }
            .keyboardShortcut("i", modifiers: [.command, .option])
        Divider()
    }
}
