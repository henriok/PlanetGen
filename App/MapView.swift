import AppKit
import PlanetCore
import SwiftUI

/// Flat equirectangular map of the planet (GPU `albedoMap` kernel), updated as the spec changes.
struct MapView: View {
    @ObservedObject var model: PlanetModel
    @AppStorage("map.grid") private var showGrid = true
    @AppStorage("map.places") private var showPlaces = true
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
                if showPlaces && model.placesReady { MapPlaces(model: model) }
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
    @AppStorage("map.places") private var showPlaces = true

    var body: some View {
        InspectorScroll {
            InspectorSection("Map", symbol: "map") {
                InspectorValue("Planet", model.spec.name)
                InspectorValue("FAB code", model.spec.fab.description)
                InspectorValue("Seed", "0x" + String(model.spec.seed, radix: 16, uppercase: true))
                CompactToggle("30° grid", $showGrid, help: "Graticule every 30°, with the equator and prime meridian")
                CompactToggle("Places", $showPlaces, help: "Mark the surveyed places on the map, each with a small label")
                Text("Equirectangular projection of the whole surface. It follows the planet editor as you change it.")
                    .font(.system(size: 10)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Export PNG…") { model.exportMap() }.controlSize(.small)
            }
            PointsOfInterestSection(model: model, showsMarkerToggle: false)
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

/// The surveyed places on the flat map: a dot on the place and a small label
/// beside it, joined by a short leader line, so the label never covers what it
/// names. Clicking a label selects the place and turns the globe towards it.
struct MapPlaces: View {
    @ObservedObject var model: PlanetModel

    var body: some View {
        GeometryReader { geo in
            let placed = model.pointsOfInterest.map { p in
                let at = Self.position(of: p.coordinate, in: geo.size)
                return (p, at, Self.labelPosition(for: at, in: geo.size))
            }
            ZStack(alignment: .topLeading) {
                Canvas { ctx, _ in
                    for (_, at, label) in placed {
                        var line = Path()
                        line.move(to: at); line.addLine(to: label)
                        ctx.stroke(line, with: .color(.white.opacity(0.85)), lineWidth: 1)
                        let dot = CGRect(x: at.x - 2.5, y: at.y - 2.5, width: 5, height: 5)
                        ctx.fill(Path(ellipseIn: dot), with: .color(.white))
                        ctx.stroke(Path(ellipseIn: dot), with: .color(.black.opacity(0.6)), lineWidth: 0.75)
                    }
                }
                .allowsHitTesting(false)
                ForEach(placed, id: \.0.id) { p, at, label in
                    // The leader line ends at the label's near edge.
                    Color.clear.frame(width: 1, height: 1)
                        .overlay(alignment: label.x >= at.x ? .leading : .trailing) {
                            MapPlaceLabel(point: p, selected: model.selectedPOI == p.id) { model.visit(p) }
                        }
                        .position(label)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    /// Same projection as PlanetKit's `albedoMap`: x runs over the map's
    /// longitude atan2(z, x) from −180° to 180°, north at the top. In the
    /// planet frame east is −z, so geographic longitude grows to the left.
    static func position(of c: GeoCoordinate, in size: CGSize) -> CGPoint {
        let d = c.direction
        let lon = atan2(d.z, d.x)
        return CGPoint(x: (lon + .pi) / (2 * .pi) * size.width,
                       y: (90 - c.latitudeDeg) / 180 * size.height)
    }

    /// End of the leader line, where the label's near edge sits: up and to
    /// the right of the place, flipped near the map's edges so the label
    /// stays inside the map.
    static let labelOffset = CGSize(width: 16, height: 18)
    static func labelPosition(for at: CGPoint, in size: CGSize) -> CGPoint {
        let dx = at.x > size.width - 150 ? -labelOffset.width : labelOffset.width
        let dy = at.y < 40 ? labelOffset.height : -labelOffset.height
        return CGPoint(x: at.x + dx, y: at.y + dy)
    }
}

struct MapPlaceLabel: View {
    let point: PointOfInterest
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Image(systemName: point.kind.symbol).font(.system(size: 9, weight: .semibold))
                Text(point.title).font(.system(size: 10, weight: .medium)).lineLimit(1)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 5).padding(.vertical, 2)
            .background(selected ? Color.accentColor : Color.black.opacity(0.6), in: Capsule())
            .overlay(Capsule().stroke(.white.opacity(0.7), lineWidth: 0.5))
            .fixedSize()
        }
        .buttonStyle(.plain)
        .help("\(point.title): \(point.detail) · \(point.coordinateText)")
        .accessibilityLabel(point.title)
    }
}
