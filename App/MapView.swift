import AppKit
import PlanetCore
import SwiftUI

/// Flat equirectangular map of the planet (GPU `albedoMap` kernel), updated as the spec changes.
struct MapView: View {
    @ObservedObject var model: PlanetModel
    @State private var image: CGImage?
    @State private var showGrid = true
    @State private var pending: Task<Void, Never>?

    var body: some View {
        VStack(spacing: 0) {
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
            Divider()
            HStack {
                Text("\(model.spec.name) · \(model.spec.fab.description) · seed 0x\(String(model.spec.seed, radix: 16, uppercase: true))")
                    .font(.system(size: 11, design: .monospaced)).foregroundStyle(.secondary)
                Spacer()
                Toggle("Grid", isOn: $showGrid).toggleStyle(.checkbox).controlSize(.small)
                Button("Refresh") { refresh(delay: 0) }.controlSize(.small)
                Button("Export PNG…") { model.exportMap() }.controlSize(.small)
            }
            .padding(8)
        }
        .frame(minWidth: 600, minHeight: 340)
        .toolbar { ToolbarItem(placement: .primaryAction) { DarkModeButton() } }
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
