import AppKit
import AppMoverKit
import SwiftUI
import UpgradeKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    // One updater for the whole app; views observe it through the environment.
    let updater = Updater()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Headless self-test used by scripts/app-selftest.sh: renders through
        // the app's renderer, writes a PNG and frame timings, then quits.
        if let out = ProcessInfo.processInfo.environment["PLANGEN3_SELFTEST"] {
            SelfTest.run(outputDir: URL(fileURLWithPath: out))
            NSApp.terminate(nil)
            return
        }
        Task { @MainActor in
            // 1. Relocate first. A moved copy relaunches; this process must not continue.
            let outcome = await AppMover.moveIfNecessary()
            guard outcome != .installed else { return }
            // 2. Only then start Sparkle; never in parallel with the move.
            updater.start()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct PlanGen3App: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        WindowGroup("PlanGen3") {
            ContentView()
                .environmentObject(delegate.updater)
                .frame(minWidth: 1100, minHeight: 700)
        }
        .defaultSize(width: 1600, height: 1000)
        .windowToolbarStyle(.unifiedCompact)
        .commands {
            CommandGroup(after: .appInfo) {
                CheckForUpdatesButton(updater: delegate.updater)
            }
        }
    }
}

struct CheckForUpdatesButton: View {
    @ObservedObject var updater: Updater

    var body: some View {
        if case .running = updater.state {
            Button("Check for Updates…") { updater.checkForUpdates() }
                .disabled(!updater.canCheckForUpdates)
        }
    }
}
