import MetalKit
import PlanetCore
import PlanetRender
import SwiftUI

/// The Stellar Objects view: one close-up renderer per kind, built on first use.
@MainActor
final class StellarObjectModel: ObservableObject {
    @Published var example: StellarObjectExample = StellarObjectExample.all[0] { didSet { load() } }
    /// Spin or orbit runs (pulsars, close binaries).
    @Published var running = true { didSet { applyRunning() } }
    @Published private(set) var system: PlanetSystem = StellarObjectExample.all[0].system
    /// Close binary light curve, computed once per example off the main thread
    /// (PlanetKit integrates the Roche surfaces: up to seconds per curve).
    @Published private(set) var binaryCurve: [Double]?
    /// Why the current example could not be drawn; shown in the view (#51).
    @Published private(set) var renderError: String?
    /// PlanetKit's battery quality for the ray-marched objects (nebulae, young-star
    /// disks, neutron stars): half resolution, about four times the frame rate (#43).
    @Published var fast = UserDefaults.standard.object(forKey: "stellar.fast") as? Bool
        ?? UserDefaults.standard.object(forKey: "nebula.fast") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(fast, forKey: "stellar.fast")
            applyQuality()
        }
    }
    /// Every close-up has PlanetKit's quality levels (close binaries march their gas stream).
    var hasFastOption: Bool { true }
    private var curveTask: Task<Void, Never>?
    static let curveSamples = 64, curveGrid = 24
    let stats = FrameStats()

    private let device = MTLCreateSystemDefaultDevice()
    private var neutron: NeutronStarRenderer?
    private var binary: CloseBinaryRenderer?
    private var nebula: NebulaRenderer?
    private var disk: ProtoplanetaryDiskRenderer?
    private weak var view: MTKView?
    private var timer: Timer?
    /// The renderer drawing the current example.
    private var current: (any PlanetKitRenderer)?

    var available: Bool { device != nil }

    init() {
        ReduceMotion.observe { [weak self] in self?.running = false }
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.sampleFPS() }
        }
    }

    func attach(_ v: MTKView) {
        view = v
        load()
    }

    /// Frames actually presented, counted by the view (the same measure the
    /// adaptive resolution uses). PlanetKit's NeutronStarRenderer.fps averages
    /// 1/dt and reads high when frame times jitter.
    private func sampleFPS() { stats.update(fps: (view as? AdaptiveMTKView)?.measuredFPS ?? current?.fps ?? 0, [:]) }

    private func applyQuality() {
        let q: RenderQuality = fast ? .battery : .high
        for r in [neutron, binary, nebula, disk] as [(any PlanetKitRenderer)?] { r?.quality = q }
    }

    func load() {
        system = example.system
        loadCurve()
        guard let device, let v = view else { return }
        renderError = nil
        do {
            switch example.kind {
            case .neutronStar:
                let r = try neutron ?? NeutronStarRenderer(device: device)
                neutron = r
                r.apply(system)
                r.camera = NeutronStarCamera()
                try r.configure(view: v); current = r
            case .closeBinary:
                let r = try binary ?? CloseBinaryRenderer(device: device)
                binary = r
                r.apply(system)
                r.yaw = 0; r.pitch = 0.35; r.distance = 3.6
                try r.configure(view: v); current = r
            case .nebula:
                let r = try nebula ?? NebulaRenderer(device: device)
                nebula = r
                r.apply(system)
                r.yaw = 0; r.pitch = 0; r.distance = 3.2; r.time = 0
                try r.configure(view: v); current = r
            case .youngStar:
                let r = try disk ?? ProtoplanetaryDiskRenderer(device: device)
                disk = r
                r.apply(system)
                r.yaw = 0; r.pitch = 0; r.distance = 2.6
                try r.configure(view: v); current = r
            }
        } catch {
            NSLog("Stellar object renderer failed: \(error)")
            renderError = error.localizedDescription
        }
        applyQuality()
        applyRunning()
    }

    private func loadCurve() {
        curveTask?.cancel()
        guard let b = system.closeBinary else { binaryCurve = nil; return }
        let key = example.name, n = Self.curveSamples, g = Self.curveGrid
        // PlanetKit caches the curve per binary (0.29); compute it off the main thread once.
        if b.hasCachedLightCurve(samples: n, grid: g) { binaryCurve = b.lightCurve(samples: n, grid: g); return }
        binaryCurve = nil
        curveTask = Task {
            let c = await Task.detached(priority: .userInitiated) { b.lightCurve(samples: n, grid: g) }.value
            guard !Task.isCancelled, example.name == key else { return }
            binaryCurve = c
        }
    }

    private func applyRunning() {
        neutron?.spinTimeScale = running ? 1 : 0
        binary?.orbitTimeScale = running ? 1 : 0
    }

    func drag(dx: Double, dy: Double) {
        switch example.kind {
        case .neutronStar: neutron?.camera.drag(dx: dx, dy: dy)
        case .closeBinary:
            binary.map { $0.yaw -= dx * 0.006; $0.pitch = min(max($0.pitch + dy * 0.006, -1.45), 1.45) }
        case .nebula:
            nebula.map { $0.yaw -= dx * 0.006; $0.pitch = min(max($0.pitch + dy * 0.006, -1.45), 1.45) }
        case .youngStar:
            disk.map { $0.yaw -= dx * 0.006; $0.pitch = min(max($0.pitch + dy * 0.006, -1.4), 1.4) }
        }
    }

    func zoom(_ f: Double) {
        switch example.kind {
        case .neutronStar: neutron?.camera.zoom(f)
        case .closeBinary: binary.map { $0.distance = min(max($0.distance * f, 1.4), 20) }
        case .nebula: nebula.map { $0.distance = min(max($0.distance * f, 0.4), 12) }
        case .youngStar: disk.map { $0.distance = min(max($0.distance * f, 0.3), 10) }
        }
    }

    /// Live pulse (neutron stars) or orbital phase (close binaries) for the overlay.
    var pulse: Double? { example.kind == .neutronStar ? neutron?.receivedPulse : nil }
    var binaryPhase: Double? { example.kind == .closeBinary ? binary?.phase : nil }
}
