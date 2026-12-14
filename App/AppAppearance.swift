import AppKit
import SwiftUI

/// App-wide appearance: forced dark, or follow the system setting.
enum AppAppearance {
    static let key = "appearance.forceDark"

    @MainActor
    static func apply(forceDark: Bool = UserDefaults.standard.bool(forKey: key)) {
        NSApp.appearance = forceDark ? NSAppearance(named: .darkAqua) : nil
    }
}

/// Title bar button that switches every window to dark mode, also when the system is light.
struct DarkModeButton: View {
    @AppStorage(AppAppearance.key) private var forceDark = false

    var body: some View {
        Button {
            forceDark.toggle()
            AppAppearance.apply(forceDark: forceDark)
        } label: {
            Label(forceDark ? "Follow System Appearance" : "Dark Mode",
                  systemImage: forceDark ? "moon.fill" : "moon")
        }
        .help(forceDark ? "Dark mode is on; click to follow the system appearance" : "Use dark mode in PlanetGen, also when the system is light")
    }
}
