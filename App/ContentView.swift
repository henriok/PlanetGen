import PlanetCore
import SwiftUI

struct ContentView: View {
    @ObservedObject var model: PlanetModel
    @AppStorage("inspector.visible") private var inspectorVisible = true

    var body: some View {
        HStack(spacing: 0) {
            ZStack(alignment: .topLeading) {
                if model.renderer != nil {
                    PlanetView(model: model)
                } else {
                    Text("Metal is not available on this Mac.").frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                StatsOverlay(model: model)
            }
            if inspectorVisible {
                Divider()
                EditorPanel(model: model)
                    .frame(width: 290)
            }
        }
        .toolbar {
            ToolbarItemGroup {
                ToolbarButtons(model: model, inspectorVisible: $inspectorVisible)
            }
        }
        .navigationSubtitle("\(model.spec.name) · \(model.spec.fab.description)")
    }
}

struct ToolbarButtons: View {
    @ObservedObject var model: PlanetModel
    @Binding var inspectorVisible: Bool
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let _ = model.undoRevision
        Button { model.undo() } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
            .help(model.undoManager.canUndo ? "\(model.undoManager.undoMenuItemTitle) (⌘Z)" : "Nothing to undo")
            .disabled(!model.undoManager.canUndo)
        Button { model.redo() } label: { Label("Redo", systemImage: "arrow.uturn.forward") }
            .help(model.undoManager.canRedo ? "\(model.undoManager.redoMenuItemTitle) (⇧⌘Z)" : "Nothing to redo")
            .disabled(!model.undoManager.canRedo)
        Button { openWindow(id: "map") } label: { Label("Map", systemImage: "map") }
            .help("Flat map of the whole planet (⌥⌘M)")
        Button { inspectorVisible.toggle() } label: { Label("Inspector", systemImage: "sidebar.right") }
            .help("Show or hide the inspector (⌥⌘I)")
        DarkModeButton()
    }
}

struct StatsOverlay: View {
    @ObservedObject var model: PlanetModel

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(String(format: "%.0f fps", model.fps))
                .foregroundStyle(model.fps < 30 ? .red : (model.fps < 60 ? .yellow : .green))
            Text("\(model.patches) patches")
            Text(altitudeText)
            if let place = model.surfaceLocationText { Text(place) }
            if let sky = model.surfaceSkyText { Text(sky) }
        }
        .font(.system(.caption, design: .monospaced))
        .padding(8)
        .background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
        .foregroundStyle(.white)
        .padding(10)
    }

    private var altitudeText: String {
        let km = model.altitudeKm
        let label = model.standing != nil ? "eye height" : "altitude"
        return km < 10 ? String(format: "%@ %.0f m", label, km * 1000) : String(format: "%@ %.0f km", label, km)
    }
}

/// Planet ▸ Stand on Surface / Back to Orbit (⌘L).
struct SurfaceMenuButton: View {
    @ObservedObject var model: PlanetModel

    var body: some View {
        Button(model.standing == nil ? "Stand on Surface" : "Back to Orbit") {
            if model.standing == nil { model.land() } else { model.returnToOrbit() }
        }
        .keyboardShortcut("l")
        .disabled(model.surfaceTransitioning || (model.standing == nil && model.spec.fab.isGiant))
    }
}
