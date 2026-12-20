import AppKit
import AppMoverKit
import SwiftUI
import UpgradeKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    // One updater for the whole app; views observe it through the environment.
    let updater = Updater()
    weak var systemModel: SystemModel?

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        systemModel?.confirmDiscardChanges() == false ? .terminateCancel : .terminateNow
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppAppearance.apply()
        // Headless self-test used by scripts/app-selftest.sh: renders through
        // the app's renderer, writes a PNG and frame timings, then quits.
        if let out = ProcessInfo.processInfo.environment["PLANETGEN_SELFTEST"] {
            SelfTest.run(outputDir: URL(fileURLWithPath: out))
            NSApp.terminate(nil)
            return
        }
        if let out = ProcessInfo.processInfo.environment["PLANETGEN_HELPPAGES"] {
            SelfTest.renderHelpPages(outputDir: URL(fileURLWithPath: out))
            NSApp.terminate(nil)
            return
        }
        if let out = ProcessInfo.processInfo.environment["PLANETGEN_HELPIMAGES"] {
            SelfTest.renderHelpImages(outputDir: URL(fileURLWithPath: out))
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
struct PlanetGenApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    // One planet per app; the main window and the map window share it.
    @StateObject private var model = PlanetModel()
    @StateObject private var systemModel = SystemModel()
    @StateObject private var blackHoleModel = BlackHoleModel()
    @StateObject private var starModel = StarCloseUpModel()
    @FocusedValue(\.systemDocument) private var focusedSystem

    var body: some Scene {
        Window("PlanetGen", id: "main") {
            ContentView(model: model)
                .environmentObject(delegate.updater)
                .frame(minWidth: 1000, minHeight: 640)
        }
        .defaultSize(width: 1600, height: 1000)
        .windowToolbarStyle(.unifiedCompact)
        .commands {
            CommandGroup(after: .appInfo) {
                CheckForUpdatesButton(updater: delegate.updater)
            }
            CommandGroup(replacing: .help) {
                HelpWindowButton()
                if delegate.updater.releaseNotesURL != nil {
                    Button("Release Notes") { delegate.updater.showReleaseNotes() }
                }
            }
            CommandGroup(replacing: .undoRedo) { UndoCommands(model: model) }
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .newItem) {
                Button(focusedSystem == nil ? "Open Planet…" : "Open System…") {
                    if let focusedSystem { focusedSystem.open() } else { _ = model.openPlanet() }
                }.keyboardShortcut("o")
                Button(focusedSystem == nil ? "Save Planet…" : "Save System") {
                    if let focusedSystem { focusedSystem.save() } else { model.savePlanet() }
                }.keyboardShortcut("s")
                if let focusedSystem {
                    Button("Save System As…") { focusedSystem.save(asNewFile: true) }
                        .keyboardShortcut("s", modifiers: [.command, .shift])
                }
                Divider()
                Button("Export Map PNG…") { model.exportMap() }.keyboardShortcut("e", modifiers: [.command, .shift])
                Button("Save Screenshot") { model.saveScreenshot() }.keyboardShortcut("3", modifiers: [.command, .shift])
            }
            CommandMenu("Planet") {
                Button("New Seed") { model.newSeed() }.keyboardShortcut("r")
                Button("Revert to Preset") { model.revertToPreset() }
                Divider()
                SurfaceMenuButton(model: model)
                Divider()
                MapWindowButton()
                SystemWindowButton()
                StarWindowButton()
                BlackHoleWindowButton()
            }
        }

        Window("Map", id: "map") {
            MapView(model: model)
        }
        .defaultSize(width: 1200, height: 660)
        .windowToolbarStyle(.unifiedCompact)

        Window("System", id: "system") {
            SystemView(planet: model, model: systemModel)
                .onAppear { delegate.systemModel = systemModel }
        }
        .defaultSize(width: 1280, height: 800)
        .windowToolbarStyle(.unifiedCompact)

        Window("Star Close-up", id: "star") {
            StarCloseUpView(systemModel: systemModel, model: starModel)
        }
        .defaultSize(width: 1100, height: 760)
        .windowToolbarStyle(.unifiedCompact)

        Window("Black Holes", id: "blackhole") {
            BlackHoleView(model: blackHoleModel)
        }
        .defaultSize(width: 1280, height: 800)
        .windowToolbarStyle(.unifiedCompact)

        Window("PlanetGen Help", id: "help") {
            HelpView()
        }
        .defaultSize(width: 980, height: 720)
        .windowToolbarStyle(.unifiedCompact)
    }
}

struct HelpWindowButton: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("PlanetGen Help") { openWindow(id: "help") }.keyboardShortcut("?", modifiers: .command)
    }
}

/// Edit ▸ Undo / Redo bound to the planet's undo stack, with action names.
struct UndoCommands: View {
    @ObservedObject var model: PlanetModel

    var body: some View {
        let _ = model.undoRevision
        Button(model.undoManager.canUndo ? model.undoManager.undoMenuItemTitle : "Undo") { model.undo() }
            .keyboardShortcut("z").disabled(!model.undoManager.canUndo)
        Button(model.undoManager.canRedo ? model.undoManager.redoMenuItemTitle : "Redo") { model.redo() }
            .keyboardShortcut("z", modifiers: [.command, .shift]).disabled(!model.undoManager.canRedo)
    }
}

struct MapWindowButton: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Show Map") { openWindow(id: "map") }.keyboardShortcut("m", modifiers: [.command, .option])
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
