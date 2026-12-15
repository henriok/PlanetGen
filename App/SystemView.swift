import AppKit
import MetalKit
import PlanetCore
import PlanetRender
import SwiftUI
import UniformTypeIdentifiers

/// Hosts the system renderer: drag orbits, scroll zooms, click focuses a
/// planet, double-click opens it in the planet window.
final class SystemMTKView: MTKView {
    var renderer: SystemRenderer?
    var onOpen: ((Int) -> Void)?
    var onFocus: ((Int?) -> Void)?

    override var acceptsFirstResponder: Bool { true }

    override func mouseDragged(with event: NSEvent) {
        renderer?.camera.drag(dx: Double(event.deltaX), dy: Double(event.deltaY))
    }

    override func scrollWheel(with event: NSEvent) {
        let f = exp(-Double(event.scrollingDeltaY) * (event.hasPreciseScrollingDeltas ? 0.01 : 0.1))
        renderer?.camera.zoom(f)
    }

    override func magnify(with event: NSEvent) { renderer?.camera.zoom(exp(-Double(event.magnification) * 2)) }

    override func mouseUp(with event: NSEvent) {
        guard let r = renderer, event.clickCount > 0 else { return }
        let p = convert(event.locationInWindow, from: nil)
        let pt = CGPoint(x: p.x, y: bounds.height - p.y)
        let hit = r.body(at: pt, viewSize: bounds.size)
        if event.clickCount == 2, let hit { onOpen?(hit); return }
        if event.clickCount == 1 && hit != nil || event.clickCount == 1 && hit == nil && r.focus != nil {
            // Ignore clicks that ended a drag.
            if event.deltaX == 0 && event.deltaY == 0 { r.focus(on: hit); onFocus?(hit) }
        }
    }
}

struct SystemMetalView: NSViewRepresentable {
    let model: SystemModel
    let onOpen: (Int) -> Void

    func makeNSView(context: Context) -> SystemMTKView {
        let v = SystemMTKView()
        if let r = model.renderer { try? r.configure(view: v); v.renderer = r }
        v.onOpen = onOpen
        v.onFocus = { i in model.focused = i }
        return v
    }

    func updateNSView(_ v: SystemMTKView, context: Context) { v.onOpen = onOpen }
}

@MainActor
final class SystemModel: ObservableObject {
    @Published var system: PlanetSystem = .sol
    @Published var focused: Int?
    @Published var buildMs: Double = 0
    @Published var speed: Double = 0.05 { didSet { renderer?.yearsPerSecond = speed } }
    @Published var showOrbits = true { didSet { renderer?.showOrbits = showOrbits } }
    let renderer: SystemRenderer?

    init() {
        renderer = MTLCreateSystemDefaultDevice().flatMap { try? SystemRenderer(device: $0, system: .sol) }
        buildMs = renderer?.buildMs ?? 0
    }

    func load(_ s: PlanetSystem) {
        guard let r = renderer else { return }
        try? r.setSystem(s)
        r.frameSystem()
        system = s
        focused = nil
        buildMs = r.buildMs
    }

    func focus(_ i: Int?) { renderer?.focus(on: i); focused = i }

    /// Puts the planet currently being edited into the system (replacing the
    /// focused body, or appended outside the outermost orbit).
    func insert(_ spec: PlanetSpec) {
        var s = system
        if let i = focused, i < s.bodies.count {
            s.bodies[i].spec = spec
        } else {
            let outer = s.bodies.map(\.orbitAU).max() ?? 0.5
            s.bodies.append(SystemBody(spec: spec, orbitAU: outer * 1.6 + 0.4, phase: Double.random(in: 0..<(2 * .pi))))
        }
        let keep = focused
        load(s)
        if let keep { focus(keep) }
    }

    func open() {
        let p = NSOpenPanel()
        p.allowedContentTypes = [UTType(importedAs: PlanetSystemDocument.typeIdentifier), .json]
        guard p.runModal() == .OK, let url = p.url else { return }
        do {
            let data = try Data(contentsOf: url)
            // Legacy raw system JSON remains readable; versioned envelopes must validate.
            let header = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            let s = header?["format"] != nil
                ? try PlanetSystemDocument.decode(data).system
                : try JSONDecoder().decode(PlanetSystem.self, from: data)
            load(s)
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    func save() {
        let p = NSSavePanel()
        p.allowedContentTypes = [UTType(importedAs: PlanetSystemDocument.typeIdentifier)]
        p.nameFieldStringValue = "\(system.name).\(PlanetSystemDocument.fileExtension)"
        guard p.runModal() == .OK, let url = p.url else { return }
        do {
            try PlanetSystemDocument(system: system).write(to: url)
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}

/// Sample integration of the view 1 API: one star system with its planets.
struct SystemView: View {
    @ObservedObject var planet: PlanetModel
    @StateObject private var model = SystemModel()
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(spacing: 0) {
            SystemMetalView(model: model) { i in
                planet.apply(model.system.spec(of: model.system.bodies[i]))
                openWindow(id: "main")
            }
            Divider()
            HStack(spacing: 12) {
                Picker("Focus", selection: Binding(get: { model.focused ?? -1 }, set: { model.focus($0 < 0 ? nil : $0) })) {
                    Text(model.system.name + " (whole system)").tag(-1)
                    ForEach(Array(model.system.bodies.enumerated()), id: \.offset) { i, b in
                        Text("\(b.spec.name) · \(b.spec.fab.description) · \(String(format: "%.2f", b.orbitAU)) AU").tag(i)
                    }
                }
                .frame(maxWidth: 320)
                Toggle("Orbits", isOn: $model.showOrbits).toggleStyle(.checkbox)
                HStack(spacing: 4) {
                    Text("Speed").foregroundStyle(.secondary)
                    Slider(value: $model.speed, in: 0...0.5).frame(width: 110)
                }
                Spacer()
                Text("\(model.system.bodies.count) bodies · built in \(Int(model.buildMs)) ms")
                    .font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary)
            }
            .controlSize(.small)
            .padding(8)
        }
        .frame(minWidth: 700, minHeight: 440)
        .background(.black)
        .toolbar {
            ToolbarItemGroup {
                Button { model.insert(planet.spec) } label: {
                    Label(model.focused == nil ? "Add Current Planet" : "Replace with Current Planet", systemImage: "plus.circle")
                }
                .help(model.focused == nil ? "Add the planet you are editing to this system" : "Replace the focused body with the planet you are editing")
                Button { model.load(.sol) } label: { Label("Sol", systemImage: "sun.max") }
                    .help("Load the Sol sample system")
                Button { model.open() } label: { Label("Open System…", systemImage: "folder") }
                Button { model.save() } label: { Label("Save System…", systemImage: "square.and.arrow.down") }
                DarkModeButton()
            }
        }
    }
}

struct SystemWindowButton: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Show System") { openWindow(id: "system") }.keyboardShortcut("y", modifiers: [.command, .option])
    }
}
