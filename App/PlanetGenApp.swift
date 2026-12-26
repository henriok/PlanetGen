import AppKit
import AppMoverKit
import SwiftUI
import UpgradeKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    // One updater for the whole app; views observe it through the environment.
    let updater = Updater()
    weak var systemModel: SystemModel?
    weak var planetModel: PlanetModel?
    weak var nav: AppNavigation?
    /// Files from Finder that arrived before the window's models were attached (cold launch).
    private var pendingURLs: [URL] = []

    /// Called once the main window exists; opens files Finder sent before that.
    func attach(planet: PlanetModel, system: SystemModel, nav: AppNavigation, stellar: StellarObjectModel? = nil) {
        let first = planetModel == nil
        planetModel = planet; systemModel = system; self.nav = nav
        if first { SessionRestore.restore(planet: planet, system: system) }
        if let out = ProcessInfo.processInfo.environment["PLANETGEN_LIVEBENCH"] {
            LiveBenchmark.run(nav: nav, stellar: stellar, output: URL(fileURLWithPath: out))
        }
        let urls = pendingURLs
        pendingURLs = []
        urls.forEach(openDocument)
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        receive(urls)
    }

    private func receive(_ urls: [URL]) {
        guard planetModel != nil else {
            pendingURLs += urls
            // A launch by a file can come up without the main window; open it
            // so the file has somewhere to go (#46).
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.showMainWindowIfNeeded() }
            return
        }
        urls.forEach(openDocument)
    }

    /// Files dropped on the Dock icon or opened from Finder arrive as an
    /// "open documents" Apple event. Left to SwiftUI, it routes them to the
    /// single `Window("main")` scene, which closes the existing main window;
    /// with no window left the app quits. Handling the event here keeps the
    /// window and opens the file in it (warm and cold launch alike).
    func applicationWillFinishLaunching(_ notification: Notification) {
        SolMoons.registerCatalogue()
        installOpenDocumentsHandler()
    }

    /// SwiftUI installs its own handler while launching; ours is set both
    /// before (cold launch: the event arrives during launch) and after (so it wins).
    private func installOpenDocumentsHandler() {
        NSAppleEventManager.shared().setEventHandler(
            self, andSelector: #selector(handleOpenDocuments(_:withReplyEvent:)),
            forEventClass: AEEventClass(kCoreEventClass), andEventID: AEEventID(kAEOpenDocuments))
    }

    @objc private func handleOpenDocuments(_ event: NSAppleEventDescriptor, withReplyEvent reply: NSAppleEventDescriptor) {
        guard let list = event.paramDescriptor(forKeyword: keyDirectObject) else { return }
        let items = list.numberOfItems > 0 ? (1...list.numberOfItems).compactMap { list.atIndex($0) } : [list]
        let urls = items.compactMap(\.fileURLValue)
        // Let the Apple event return before any alert or discard prompt runs.
        DispatchQueue.main.async { self.receive(urls) }
    }

    /// `.planetsystem` opens in the Star System view, `.planet` in the planet editor.
    func openDocument(_ url: URL) {
        guard let planetModel, let systemModel, let nav else { return }
        switch DocumentKind(url: url) {
        case .system:
            if systemModel.open(url) { nav.mode = .system }
        case .planet:
            if planetModel.openPlanet(url) != nil { nav.mode = .planet }
            else if let error = planetModel.fileError {
                // The editor shows it too, but the planet view may not be on screen.
                let alert = NSAlert()
                alert.alertStyle = .warning
                alert.messageText = "“\(url.lastPathComponent)” can’t be opened."
                alert.informativeText = error
                alert.runModal()
            }
        case nil:
            if FileManager.default.fileExists(atPath: url.path) { NSSound.beep() } else {
                SystemModel.openFailedAlert(url: url, error: CocoaError(.fileReadNoSuchFile)).runModal()
            }
        }
        NSApp.activate()
    }

    /// Window ▸ PlanetGen, which SwiftUI adds for the `Window` scene, opens it.
    private func showMainWindowIfNeeded() {
        guard planetModel == nil, NSApp.windows.allSatisfy({ !$0.isVisible || $0.frame.height < 100 }) else { return }
        if let item = NSApp.windowsMenu?.items.first(where: { $0.title == "PlanetGen" }), let action = item.action {
            NSApp.sendAction(action, to: item.target, from: item)
        }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard systemModel?.confirmDiscardChanges() != false else { return .terminateCancel }
        if let planetModel, let systemModel { SessionRestore.save(planet: planetModel, system: systemModel) }
        return .terminateNow
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        installOpenDocumentsHandler()
        AppAppearance.apply()
        // Headless self-test used by scripts/app-selftest.sh: renders through
        // the app's renderer, writes a PNG and frame timings, then quits.
        // Accessibility checks only, with PLANETGEN_REDUCE_MOTION=1 (scripts/app-selftest.sh).
        if let out = ProcessInfo.processInfo.environment["PLANETGEN_A11YTEST"] {
            var report = ""
            SelfTest.accessibilityChecks(report: &report)
            try? report.write(to: URL(fileURLWithPath: out), atomically: true, encoding: .utf8)
            NSApp.terminate(nil)
            return
        }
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
        if let out = ProcessInfo.processInfo.environment["PLANETGEN_WRITE_FIXTURES"] {
            do { try SelfTest.writeFixtures(to: URL(fileURLWithPath: out)) } catch { NSLog("Fixtures: \(error)") }
            NSApp.terminate(nil)
            return
        }
        if let out = ProcessInfo.processInfo.environment["PLANETGEN_HELPIMAGES"] {
            SelfTest.renderHelpImages(outputDir: URL(fileURLWithPath: out))
            NSApp.terminate(nil)
            return
        }
        // Benchmarks and unit tests run from the build folder; no move prompt, no update check.
        let env = ProcessInfo.processInfo.environment
        guard env["PLANETGEN_LIVEBENCH"] == nil, env["PLANETGEN_UNITTEST"] == nil else { return }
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
    // One planet per app; the planet, map and system views share it.
    @StateObject private var model = PlanetModel()
    @StateObject private var systemModel = SystemModel()
    @StateObject private var blackHoleModel = BlackHoleModel()
    @StateObject private var starModel = StarCloseUpModel()
    @StateObject private var stellarModel = StellarObjectModel()
    @StateObject private var nav = AppNavigation()

    /// The system document when the star system view is showing.
    private var focusedSystem: SystemModel? { nav.mode == .system ? systemModel : nil }

    var body: some Scene {
        Window("PlanetGen", id: "main") {
            ContentView(nav: nav, model: model, systemModel: systemModel,
                        starModel: starModel, blackHoleModel: blackHoleModel, stellarModel: stellarModel,
                        open: { [delegate] url in delegate.openDocument(url) })
                .environmentObject(delegate.updater)
                .frame(minWidth: 1000, minHeight: 640)
                .onAppear { delegate.attach(planet: model, system: systemModel, nav: nav, stellar: stellarModel) }
        }
        .defaultSize(width: 1600, height: 1000)
        // Also when Finder or the Dock launches the app with a file: SwiftUI
        // otherwise opens no window for an open-documents launch, and the file
        // waits for a window that never comes (#46).
        .defaultLaunchBehavior(.presented)
        .windowToolbarStyle(.unifiedCompact)
        .commands {
            CommandGroup(after: .appInfo) {
                CheckForUpdatesButton(updater: delegate.updater)
            }
            CommandGroup(replacing: .help) {
                HelpWindowButton()
                Button("Welcome to PlanetGen") { nav.showWelcome = true }
                if delegate.updater.releaseNotesURL != nil {
                    Button("Release Notes") { delegate.updater.showReleaseNotes() }
                }
            }
            CommandGroup(replacing: .undoRedo) { UndoCommands(model: model, systemModel: systemModel, nav: nav) }
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .newItem) {
                Button("New System from Star…") {
                    nav.mode = .system
                    systemModel.showForgeSheet = true
                }.keyboardShortcut("n", modifiers: [.command, .shift])
                Divider()
                Button(focusedSystem == nil ? "Open Planet…" : "Open System…") {
                    if let focusedSystem { focusedSystem.open() } else { _ = model.openPlanet() }
                }.keyboardShortcut("o")
                OpenRecentMenu { delegate.openDocument($0) }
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
            CommandGroup(before: .toolbar) { ModeCommands(nav: nav) }
            CommandMenu("Planet") {
                Button("New Seed") { nav.mode = .planet; model.newSeed() }.keyboardShortcut("r")
                Button("Revert to Preset") { nav.mode = .planet; model.revertToPreset() }
                Divider()
                SurfaceMenuButton(model: model, nav: nav)
                Divider()
                Button("Expedition Report…") { nav.mode = .planet; model.showReport = true }
                    .keyboardShortcut("r", modifiers: [.command, .shift])
            }
        }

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

/// Edit ▸ Undo / Redo bound to the active view's undo stack, with action names:
/// the star system (Star System and Star Close-up, where the star is edited) or the planet.
struct UndoCommands: View {
    @ObservedObject var model: PlanetModel
    @ObservedObject var systemModel: SystemModel
    @ObservedObject var nav: AppNavigation

    var body: some View {
        let _ = (model.undoRevision, systemModel.undoRevision)
        let scope = nav.mode.undoScope
        let um: UndoManager? = switch scope {
        case .planet: model.undoManager
        case .system: systemModel.undoManager
        case .none: nil
        }
        Button(um?.canUndo == true ? um!.undoMenuItemTitle : "Undo") {
            scope == .system ? systemModel.undo() : model.undo()
        }
        .keyboardShortcut("z").disabled(um?.canUndo != true)
        Button(um?.canRedo == true ? um!.redoMenuItemTitle : "Redo") {
            scope == .system ? systemModel.redo() : model.redo()
        }
        .keyboardShortcut("z", modifiers: [.command, .shift]).disabled(um?.canRedo != true)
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

