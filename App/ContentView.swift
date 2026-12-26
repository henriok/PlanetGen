import PlanetCore
import SwiftUI

/// The one main window: sidebar of views, the selected view, and its inspector.
struct ContentView: View {
    @ObservedObject var nav: AppNavigation
    @ObservedObject var model: PlanetModel
    @ObservedObject var systemModel: SystemModel
    @ObservedObject var starModel: StarCloseUpModel
    @ObservedObject var blackHoleModel: BlackHoleModel
    @ObservedObject var stellarModel: StellarObjectModel
    /// Opens a dropped file the way Finder and the Dock do.
    var open: (URL) -> Void = { _ in }

    var body: some View {
        NavigationSplitView {
            List(selection: Binding(get: { nav.mode }, set: { if let m = $0 { nav.mode = m } })) {
                ForEach(AppMode.groups, id: \.0) { title, modes in
                    Section(title) {
                        ForEach(modes) { m in
                            Label(m.title, systemImage: m.symbol).tag(m)
                                .help("\(m.title) (⌘\(String(m.shortcut.character)))")
                        }
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 150, ideal: 170, max: 220)
        } detail: {
            detail
                .inspector(isPresented: $nav.inspectorVisible) {
                    inspector.inspectorColumnWidth(min: 260, ideal: 290, max: 360)
                }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) { modeToolbar }
            ToolbarItemGroup(placement: .primaryAction) {
                DarkModeButton()
                Button { nav.inspectorVisible.toggle() } label: { Label("Inspector", systemImage: "sidebar.right") }
                    .help("Show or hide the inspector (⌥⌘I)")
            }
        }
        .modifier(DocumentDropModifier(open: open))
        .background(SystemDocumentWindowGuard(model: systemModel))
        .sheet(isPresented: $systemModel.showForgeSheet) { ForgeSystemSheet(model: systemModel) }
        .sheet(isPresented: $model.showReport) { ExpeditionReportSheet(model: model) }
        .sheet(isPresented: $nav.showWelcome) { WelcomeSheet(nav: nav) }
        .navigationTitle(nav.mode.title)
        .navigationSubtitle(subtitle)
    }

    @ViewBuilder private var detail: some View {
        switch nav.mode {
        case .planet where model.renderer == nil, .map where model.renderer == nil: ViewUnavailable.noMetal("The planet")
        case .system where systemModel.renderer == nil: ViewUnavailable.noMetal("The star system")
        case .star where starModel.renderer == nil: ViewUnavailable.noMetal("The star")
        case .blackHoles where blackHoleModel.renderer == nil: ViewUnavailable.noMetal("The black hole")
        case .stellarObjects where !stellarModel.available: ViewUnavailable.noMetal("The stellar object")
        default:
            switch nav.mode {
            case .planet:
                ZStack(alignment: .topLeading) {
                    PlanetView(model: model)
                    POIOverlay(model: model)
                    StatsOverlay(model: model)
                }
            case .map: MapView(model: model)
            case .system:
                SystemView(planet: model, model: systemModel) { nav.mode = .planet }
            case .star: StarCloseUpView(systemModel: systemModel, model: starModel)
            case .blackHoles: BlackHoleView(model: blackHoleModel)
            case .stellarObjects: StellarObjectsView(model: stellarModel)
            }
        }
    }

    @ViewBuilder private var inspector: some View {
        switch nav.mode {
        case .planet: EditorPanel(model: model)
        case .map: MapInspector(model: model)
        case .system: SystemInspector(planet: model, model: systemModel) { nav.mode = .star }
        case .star: StarInspector(model: starModel, systemModel: systemModel) { nav.mode = .system }
        case .blackHoles: BlackHoleInspector(model: blackHoleModel)
        case .stellarObjects:
            StellarObjectsInspector(model: stellarModel) { s in
                systemModel.loadSample(s)
                nav.mode = .system
            }
        }
    }

    @ViewBuilder private var modeToolbar: some View {
        switch nav.mode {
        case .planet: PlanetToolbarButtons(model: model)
        case .map:
            Button { model.exportMap() } label: { Label("Export PNG", systemImage: "square.and.arrow.up") }
                .help("Export the map as a PNG (⇧⌘E)")
        case .system: SystemToolbarButtons(model: systemModel)
        case .star:
            Button { starModel.resetView() } label: { Label("Reset View", systemImage: "scope") }
                .help("Back to the default distance and angle")
        case .blackHoles:
            Button { blackHoleModel.load() } label: { Label("Reset View", systemImage: "scope") }
                .help("Back to the example's camera")
        case .stellarObjects:
            Button { stellarModel.load() } label: { Label("Reset View", systemImage: "scope") }
                .help("Back to the example's camera")
        }
    }

    private var subtitle: String {
        switch nav.mode {
        case .planet, .map: "\(model.spec.name) · \(model.spec.fab.description)"
        case .system: systemModel.system.name + (systemModel.isDirty ? " · edited" : "")
        case .star: starModel.system?.name ?? systemModel.system.name
        case .blackHoles: blackHoleModel.example.rawValue
        case .stellarObjects: stellarModel.example.name
        }
    }
}

struct PlanetToolbarButtons: View {
    @ObservedObject var model: PlanetModel

    var body: some View {
        let _ = model.undoRevision
        Button { model.undo() } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
            .help(model.undoManager.canUndo ? "\(model.undoManager.undoMenuItemTitle) (⌘Z)" : "Nothing to undo")
            .disabled(!model.undoManager.canUndo)
        Button { model.redo() } label: { Label("Redo", systemImage: "arrow.uturn.forward") }
            .help(model.undoManager.canRedo ? "\(model.undoManager.redoMenuItemTitle) (⇧⌘Z)" : "Nothing to redo")
            .disabled(!model.undoManager.canRedo)
        Button {
            if model.standing == nil { model.land() } else { model.returnToOrbit() }
        } label: {
            Label(model.standing == nil ? "Stand on Surface" : "Back to Orbit",
                  systemImage: model.standing == nil ? "figure.stand" : "arrow.up.to.line")
        }
        .help(model.spec.fab.isGiant ? "Giants have no solid surface" : "Stand on the surface, or back to orbit (⌘L)")
        .disabled(model.surfaceTransitioning || (model.standing == nil && model.spec.fab.isGiant))
    }
}

struct StatsOverlay: View {
    @ObservedObject var model: PlanetModel
    @ObservedObject var stats: FrameStats

    init(model: PlanetModel) {
        self.model = model
        stats = model.stats
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(String(format: "%.0f fps", stats.fps))
                .foregroundStyle(stats.fps < 30 ? .red : (stats.fps < 60 ? .yellow : .green))
            Text("\(Int(stats["patches"])) patches")
            Text(altitudeText)
            if let place = model.surfaceLocationText { Text(place) }
            if model.standing != nil, stats.values["sunAltitudeDeg"] != nil {
                Text(String(format: "sun %+.0f° az %.0f°", stats["sunAltitudeDeg"], stats["sunAzimuthDeg"]))
            }
        }
        .font(.system(.caption, design: .monospaced))
        .padding(8)
        .background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
        .foregroundStyle(.white)
        .padding(10)
    }

    private var altitudeText: String {
        let km = stats["altitudeKm"]
        let label = model.standing != nil ? "eye height" : "altitude"
        return km < 10 ? String(format: "%@ %.0f m", label, km * 1000) : String(format: "%@ %.0f km", label, km)
    }
}

/// Planet ▸ Stand on Surface / Back to Orbit (⌘L); switches to the planet view first.
struct SurfaceMenuButton: View {
    @ObservedObject var model: PlanetModel
    @ObservedObject var nav: AppNavigation

    var body: some View {
        Button(model.standing == nil ? "Stand on Surface" : "Back to Orbit") {
            nav.mode = .planet
            if model.standing == nil { model.land() } else { model.returnToOrbit() }
        }
        .keyboardShortcut("l")
        .disabled(model.surfaceTransitioning || (model.standing == nil && model.spec.fab.isGiant))
    }
}
