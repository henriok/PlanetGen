import SwiftUI

/// The views of the main window, chosen in the sidebar or with ⌘1–⌘5.
enum AppMode: String, CaseIterable, Identifiable {
    case planet, map, system, star, blackHoles
    var id: String { rawValue }

    var title: String {
        switch self {
        case .planet: "Planet"
        case .map: "Map"
        case .system: "Star System"
        case .star: "Star Close-up"
        case .blackHoles: "Black Holes"
        }
    }

    var symbol: String {
        switch self {
        case .planet: "globe.europe.africa"
        case .map: "map"
        case .system: "circle.circle"
        case .star: "sun.max"
        case .blackHoles: "circle.dashed.inset.filled"
        }
    }

    var shortcut: KeyEquivalent {
        switch self {
        case .planet: "1"
        case .map: "2"
        case .system: "3"
        case .star: "4"
        case .blackHoles: "5"
        }
    }

    /// Sidebar groups: the edited planet, then what lies beyond it.
    static let groups: [(String, [AppMode])] = [("Planet", [.planet, .map]), ("Space", [.system, .star, .blackHoles])]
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

    init() {
        mode = UserDefaults.standard.string(forKey: "app.mode").flatMap(AppMode.init(rawValue:)) ?? .planet
        inspectorVisible = UserDefaults.standard.object(forKey: "inspector.visible") as? Bool ?? true
    }
}

/// View ▸ Planet … Black Holes, and View ▸ Show/Hide Inspector.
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
