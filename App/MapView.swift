import AppKit
import PlanetCore
import SwiftUI

/// Flat equirectangular map of the planet (GPU `albedoMap` kernel), updated as the spec changes.
struct MapView: View {
    @ObservedObject var model: PlanetModel
    @AppStorage("map.grid") private var showGrid = true
    @State private var image: CGImage?
    @State private var pending: Task<Void, Never>?

    var body: some View {
        GeometryReader { geo in
            let w = min(geo.size.width, geo.size.height * 2)
            ZStack {
                if let image {
                    Image(decorative: image, scale: 1).resizable().interpolation(.medium)
                } else {
                    Color.black
                    ProgressView().controlSize(.small)
                }
                if showGrid { MapGrid().stroke(.white.opacity(0.25), lineWidth: 0.5) }
            }
            .frame(width: w, height: w / 2)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(.black)
        .onAppear { refresh(delay: 0) }
        .onChange(of: model.spec) { refresh(delay: 0.3) }
        .onChange(of: model.globalLayerReady) { refresh(delay: 0) }
    }

    /// Debounced: slider drags do not recompute the map every frame.
    private func refresh(delay: Double) {
        pending?.cancel()
        pending = Task { @MainActor in
            if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
            guard !Task.isCancelled else { return }
            image = model.albedoMapImage(width: 2048)
        }
    }
}

/// Map inspector: what the map shows and how to export it.
struct MapInspector: View {
    @ObservedObject var model: PlanetModel
    @AppStorage("map.grid") private var showGrid = true

    var body: some View {
        InspectorScroll {
            InspectorSection("Map", symbol: "map") {
                InspectorValue("Planet", model.spec.name)
                InspectorValue("FAB code", model.spec.fab.description)
                InspectorValue("Seed", "0x" + String(model.spec.seed, radix: 16, uppercase: true))
                CompactToggle("30° grid", $showGrid, help: "Graticule every 30°, with the equator and prime meridian")
                Text("Equirectangular projection of the whole surface. It follows the planet editor as you change it.")
                    .font(.system(size: 10)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Export PNG…") { model.exportMap() }.controlSize(.small)
            }
        }
    }
}

/// 30° graticule with a stronger equator and prime meridian.
struct MapGrid: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        for i in 1..<12 {
            let x = rect.minX + rect.width * CGFloat(i) / 12
            p.move(to: CGPoint(x: x, y: rect.minY)); p.addLine(to: CGPoint(x: x, y: rect.maxY))
        }
        for i in 1..<6 {
            let y = rect.minY + rect.height * CGFloat(i) / 6
            p.move(to: CGPoint(x: rect.minX, y: y)); p.addLine(to: CGPoint(x: rect.maxX, y: y))
        }
        return p
    }
}
