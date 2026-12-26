import AppKit

/// System Settings ▸ Accessibility ▸ Display ▸ Reduce motion (#47): nothing spins,
/// orbits or flies on its own; the user starts motion with the play controls.
@MainActor
enum ReduceMotion {
    static var isOn: Bool {
        if let forced = ProcessInfo.processInfo.environment["PLANETGEN_REDUCE_MOTION"] { return forced == "1" }
        return NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    /// Calls `stop` now and whenever the setting is turned on while the app runs.
    static func observe(_ stop: @escaping @MainActor () -> Void) {
        if isOn { stop() }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main
        ) { _ in MainActor.assumeIsolated { if isOn { stop() } } }
    }
}
