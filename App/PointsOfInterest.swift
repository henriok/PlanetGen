import Foundation
import PlanetCore
import PlanetGen
import PlanetRender
import simd
import SwiftUI

/// One remarkable place on a planet (#32): an authored `PlanetFeature` stored
/// in the spec (shared with Galaxy Simulator), or a spot found in the global layer.
struct PointOfInterest: Identifiable, Equatable {
    enum Kind: String, CaseIterable {
        case summit, trench, river, lake, city, desert, forest, ice, hottest, coldest, crater, lava
        case storm, aurora, rings
        case landmass, range, region

        var symbol: String {
            switch self {
            case .summit: "mountain.2"
            case .trench: "arrow.down.to.line"
            case .river: "water.waves"
            case .lake: "drop"
            case .city: "building.2"
            case .desert: "sun.dust"
            case .forest: "tree"
            case .ice: "snowflake"
            case .hottest: "thermometer.sun"
            case .coldest: "thermometer.snowflake"
            case .crater: "circle.dashed"
            case .lava: "flame"
            case .storm: "hurricane"
            case .aurora: "sparkles"
            case .rings: "circle.circle"
            case .landmass: "map"
            case .range: "triangle"
            case .region: "square.dashed"
            }
        }
    }

    let kind: Kind
    let title: String
    let detail: String
    let coordinate: GeoCoordinate
    /// Set for authored places: the feature's stable id.
    var featureId: String?
    var id: String { featureId.map { "feature-\($0)" } ?? "\(kind.rawValue)-\(title)" }

    var direction: SIMD3<Double> { coordinate.direction }

    var coordinateText: String {
        let c = coordinate
        return String(format: "%.1f°%@ %.1f°%@", abs(c.latitudeDeg), c.latitudeDeg >= 0 ? "N" : "S",
                      abs(c.longitudeDeg), c.longitudeDeg >= 0 ? "E" : "W")
    }
}

/// Finds 5–10 remarkable places in the global layer: highest summit, deepest
/// trench, the largest river mouth, lake, city, desert, forest and ice sheet,
/// and the hottest and coldest land. Deterministic for a spec and its fields.
enum PlanetSurvey {
    static let maxPoints = 10
    /// Places closer than this (degrees of arc) count as the same spot.
    static let minSeparationDeg = 4.0

    /// Authored places (`spec.features`, except storms, which `GiantSurvey`
    /// lists where they are drawn), in file order.
    static func authored(spec: PlanetSpec) -> [PointOfInterest] {
        spec.features.compactMap { f in
            guard f.kind != .storm, let c = f.location else { return nil }
            let kind: PointOfInterest.Kind = switch f.kind {
            case .landmass: (f.elevation ?? 0) < 0 ? .lake : .landmass
            case .range: (f.height ?? 0) < 0 ? .trench : .range
            case .region: .region
            case .iceCap: .ice
            case .storm: .storm
            }
            let fallback: String = switch f.kind {
            case .landmass: (f.elevation ?? 0) < 0 ? "Basin" : "Landmass"
            case .range: (f.height ?? 0) < 0 ? "Trench or canyon" : "Mountain range"
            case .region: f.biome.map { $0.prefix(1).uppercased() + $0.dropFirst() } ?? "Region"
            case .iceCap: f.latitudeDeg.map { String(format: "Polar caps down to %.0f°", $0) } ?? "Polar ice caps"
            case .storm: "Storm"
            }
            return PointOfInterest(kind: kind, title: f.name, detail: f.note ?? fallback, coordinate: c, featureId: f.id)
        }
    }

    /// Authored places first, then surveyed spots that are not on top of them.
    static func merged(authored: [PointOfInterest], surveyed: [PointOfInterest]) -> [PointOfInterest] {
        let first = Array(authored.prefix(maxPoints))
        var out = first
        for p in surveyed where out.count < maxPoints {
            let tooClose = first.contains {
                acos(min(max(simd_dot($0.direction, p.direction), -1), 1)) * 180 / .pi < minSeparationDeg
            }
            if !tooClose { out.append(p) }
        }
        return out
    }

    static func points(spec: PlanetSpec, fields f: GlobalFields, molten: [Float]? = nil) -> [PointOfInterest] {
        guard !spec.fab.isGiant else { return [] }
        let grid = f.grid, n = grid.cellCount
        guard f.heights.count == n, f.biomes.count == n else { return [] }
        if spec.fab.physical == "N", let molten, molten.count == n {
            return magmaPoints(spec: spec, fields: f, molten: molten)
        }
        // Heights are in mountain-amplitude units: one unit is the peak height in km.
        let kmPerUnit = spec.mountainHeightKm
        let hasOcean = f.seaLevel > -1
        let datum = hasOcean ? f.seaLevel : f.heights.sorted()[n / 2]
        let land = (0..<n).filter { !hasOcean || f.heights[$0] > f.seaLevel }
        let ocean = hasOcean ? (0..<n).filter { f.heights[$0] <= f.seaLevel } : []
        let nb = grid.neighbours()
        var out: [PointOfInterest] = []

        func add(_ kind: PointOfInterest.Kind, _ title: String, _ detail: String, cell: Int) {
            let c = GeoCoordinate(direction: grid.direction(cell))
            let tooClose = out.contains {
                acos(min(max(simd_dot($0.direction, c.direction), -1), 1)) * 180 / .pi < minSeparationDeg
            }
            if !tooClose && out.count < maxPoints {
                out.append(PointOfInterest(kind: kind, title: title, detail: detail, coordinate: c))
            }
        }
        func km(_ c: Int) -> Float { (f.heights[c] - datum) * kmPerUnit }

        if let top = land.max(by: { f.heights[$0] < f.heights[$1] }) {
            add(.summit, "Highest summit",
                String(format: "About %.1f km above %@", km(top), hasOcean ? "sea level" : "the mean surface"), cell: top)
        }
        if let deep = ocean.min(by: { f.heights[$0] < f.heights[$1] }) {
            add(.trench, "Deepest trench", String(format: "About %.1f km below sea level", -km(deep)), cell: deep)
        }
        if let city = f.settlements.cities.max(by: { $0.size < $1.size }) {
            add(.city, "Largest city", city.coastal ? "A coastal city, the biggest settlement" : "An inland city, the biggest settlement",
                cell: city.cell)
        }
        // River mouth: the river cell that drains the largest area.
        if let mouth = (0..<n).filter({ f.river[$0] > 0 }).max(by: { f.hydrology.accumulation[$0] < f.hydrology.accumulation[$1] }) {
            let areaKm2 = Double(f.hydrology.accumulation[mouth]) * cellAreaKm2(spec: spec, grid: grid)
            add(.river, "Great river mouth", String(format: "Drains roughly %@ km²", rounded(areaKm2)), cell: mouth)
        }
        if let lake = largestRegion(n: n, neighbours: nb, where: { f.lake[$0] > -1e8 }) {
            let areaKm2 = Double(lake.count) * cellAreaKm2(spec: spec, grid: grid)
            add(.lake, "Largest lake", String(format: "Roughly %@ km² of standing water", rounded(areaKm2)),
                cell: centralCell(lake, grid: grid))
        }
        let regions: [(PointOfInterest.Kind, String, Set<Biome>)] = [
            (.forest, "Greatest forest", [.tropicalRainforest, .tropicalForest, .temperateRainforest, .temperateForest, .borealForest]),
            (.desert, "Widest desert", [.desert]),
            (.ice, "Largest ice sheet", [.iceSheet])
        ]
        for (kind, title, biomes) in regions {
            guard let region = largestRegion(n: n, neighbours: nb, where: { biomes.contains(f.biomes[$0]) }),
                  region.count > 20 else { continue }
            let areaKm2 = Double(region.count) * cellAreaKm2(spec: spec, grid: grid)
            let biome = f.biomes[centralCell(region, grid: grid)]
            add(kind, title, String(format: "%@, about %@ km²", englishName(biome), rounded(areaKm2)),
                cell: centralCell(region, grid: grid))
        }
        if f.climate.temperature.count == n, !land.isEmpty {
            let hot = land.max { f.climate.temperature[$0] < f.climate.temperature[$1] }!
            let cold = land.min { f.climate.temperature[$0] < f.climate.temperature[$1] }!
            add(.hottest, "Hottest land", String(format: "Mean %.0f °C", f.climate.temperature[hot]), cell: hot)
            add(.coldest, "Coldest land", String(format: "Mean %.0f °C", f.climate.temperature[cold]), cell: cold)
        }
        return out
    }

    /// Places on a solid protoplanet (F:N): the climate model knows nothing of
    /// formation heat, so temperatures and "deserts" come from the magma glow
    /// instead. `molten` is 0 (cooled crust) … 1 (open melt) per grid cell.
    static func magmaPoints(spec: PlanetSpec, fields f: GlobalFields, molten: [Float]) -> [PointOfInterest] {
        let grid = f.grid, n = grid.cellCount, nb = grid.neighbours()
        let datum = f.heights.sorted()[n / 2]
        var out: [PointOfInterest] = []
        func add(_ kind: PointOfInterest.Kind, _ title: String, _ detail: String, cell: Int) {
            let c = GeoCoordinate(direction: grid.direction(cell))
            let tooClose = out.contains {
                acos(min(max(simd_dot($0.direction, c.direction), -1), 1)) * 180 / .pi < minSeparationDeg
            }
            if !tooClose && out.count < maxPoints {
                out.append(PointOfInterest(kind: kind, title: title, detail: detail, coordinate: c))
            }
        }
        if let sea = largestRegion(n: n, neighbours: nb, where: { molten[$0] > 0.6 }), sea.count > 20 {
            let area = Double(sea.count) * cellAreaKm2(spec: spec, grid: grid)
            add(.lava, "Largest magma sea", String(format: "Open molten rock, roughly %@ km²", rounded(area)),
                cell: centralCell(sea, grid: grid))
        }
        if let raft = largestRegion(n: n, neighbours: nb, where: { molten[$0] < 0.15 }), raft.count > 20 {
            let area = Double(raft.count) * cellAreaKm2(spec: spec, grid: grid)
            add(.landmass, "Largest crust raft", String(format: "Dark, thin crust drifting on the melt, roughly %@ km²", rounded(area)),
                cell: centralCell(raft, grid: grid))
        }
        if let top = (0..<n).max(by: { f.heights[$0] < f.heights[$1] }) {
            add(.summit, "Highest crust", String(format: "About %.1f km above the mean surface",
                                                 (f.heights[top] - datum) * spec.mountainHeightKm), cell: top)
        }
        if let hot = (0..<n).max(by: { molten[$0] < molten[$1] }) {
            add(.hottest, "Hottest spot", String(format: "Molten silicate, about %.0f °C", magmaTemperatureC(molten[hot])), cell: hot)
        }
        if let cold = (0..<n).min(by: { molten[$0] < molten[$1] }) {
            add(.coldest, "Coolest crust", String(format: "Still about %.0f °C under the steam", magmaTemperatureC(molten[cold])), cell: cold)
        }
        return out
    }

    /// Rough surface temperature of a magma-ocean world from the melt share:
    /// cooled crust rafts a few hundred °C, open basaltic melt about 1 300 °C.
    static func magmaTemperatureC(_ molten: Float) -> Float {
        let t = 400 + 900 * min(max(molten, 0), 1)
        return (t / 50).rounded() * 50
    }

    /// Mean cell area; the cube grid is close enough to equal-area for estimates.
    static func cellAreaKm2(spec: PlanetSpec, grid: CubeGrid) -> Double {
        4 * .pi * spec.radiusKm * spec.radiusKm / Double(grid.cellCount)
    }

    /// Largest 8-connected set of cells that satisfy `predicate`.
    static func largestRegion(n: Int, neighbours nb: [Int32], where predicate: (Int) -> Bool) -> [Int]? {
        var seen = [Bool](repeating: false, count: n)
        var best: [Int] = []
        for start in 0..<n where !seen[start] && predicate(start) {
            var region: [Int] = [], stack = [start]
            seen[start] = true
            while let c = stack.popLast() {
                region.append(c)
                for k in 0..<8 {
                    let d = Int(nb[c * 8 + k])
                    if !seen[d] && predicate(d) { seen[d] = true; stack.append(d) }
                }
            }
            if region.count > best.count { best = region }
        }
        return best.isEmpty ? nil : best
    }

    /// The region's cell closest to its mean direction (inside the region, even for crescents).
    static func centralCell(_ cells: [Int], grid: CubeGrid) -> Int {
        let mean = cells.reduce(SIMD3<Double>.zero) { $0 + grid.direction($1) }
        let m = simd_length(mean) > 0 ? simd_normalize(mean) : grid.direction(cells[0])
        return cells.max { simd_dot(grid.direction($0), m) < simd_dot(grid.direction($1), m) }!
    }

    static func rounded(_ v: Double) -> String {
        guard v >= 100 else { return String(format: "%.0f", v) }
        let p = pow(10, floor(log10(v)) - 1)
        return ((v / p).rounded() * p).formatted(.number.precision(.fractionLength(0)))
    }

    /// PlanetKit's biome names are Swedish; the app's interface is English.
    static func englishName(_ b: Biome) -> String {
        switch b {
        case .ocean: "Ocean"
        case .seaIce: "Sea ice"
        case .iceSheet: "Ice sheet"
        case .tundra: "Tundra"
        case .borealForest: "Boreal forest"
        case .temperateForest: "Temperate forest"
        case .temperateRainforest: "Temperate rainforest"
        case .grassland: "Grassland"
        case .shrubland: "Shrubland"
        case .desert: "Desert"
        case .savanna: "Savanna"
        case .tropicalForest: "Tropical dry forest"
        case .tropicalRainforest: "Tropical rainforest"
        case .alpine: "Alpine"
        case .barren: "Barren ground"
        case .magma: "Magma sea"
        case .lavaCrust: "Lava crust"
        }
    }
}

@MainActor
extension PlanetModel {
    /// Remarkable places for the current spec; empty until the global layer is ready.
    var pointsOfInterest: [PointOfInterest] {
        if let cached = poiCache, cached.spec == spec { return cached.points }
        let authored = PlanetSurvey.authored(spec: spec)
        let giant = GiantSurvey.points(spec: spec)
        if !giant.isEmpty {
            let points = PlanetSurvey.merged(authored: authored, surveyed: giant)
            poiCache = (spec, points); return points
        }
        guard let r = renderer, let f = r.globalFields else { return authored }
        let molten = spec.fab.physical == "N" ? meltShare(on: f.grid, renderer: r) : nil
        let points = PlanetSurvey.merged(authored: authored, surveyed: PlanetSurvey.points(spec: spec, fields: f, molten: molten))
        poiCache = (spec, points)
        return points
    }

    /// Melt share 0…1 per grid cell of a magma-ocean world, read back from the
    /// renderer's emission map (the same glow the planet view draws).
    func meltShare(on grid: CubeGrid, renderer r: PlanetRenderer) -> [Float]? {
        let s = r.summary(mapWidth: 512)
        let w = s.mapWidth, h = s.mapHeight
        guard s.emission.count == w * h * 4 else { return nil }
        return (0..<grid.cellCount).map { c in
            // Summary maps: longitude −π…π left to right with d = (cos φ cos λ, sin φ, cos φ sin λ).
            let d = grid.direction(c)
            let lon = atan2(d.z, d.x), lat = asin(min(max(d.y, -1), 1))
            let x = min(w - 1, max(0, Int((lon + .pi) / (2 * .pi) * Double(w))))
            let y = min(h - 1, max(0, Int((.pi / 2 - lat) / .pi * Double(h))))
            let red = Float(s.emission[(y * w + x) * 4]) / 255
            return min(1, pow(red, 2.2) / 1.2)
        }
    }

    /// Flies the orbit camera over a place: it fills the middle of the view, north up.
    /// Stops the rotation so the place stays under the camera.
    func visit(_ point: PointOfInterest) {
        guard let r = renderer else { return }
        if standing != nil { returnToOrbit(animated: false) }
        spin = false
        let d = r.worldDirection(of: point.coordinate)
        r.camera.free = simd_quatd(ix: 0, iy: 0, iz: 0, r: 1)
        r.camera.pitch = asin(min(max(d.y, -1), 1))
        r.camera.yaw = atan2(d.z, d.x)
        r.camera.altitude = point.kind == .rings
            ? max(r.camera.altitude, Double(spec.ringOuterRadii) * 1.6)
            : min(r.camera.altitude, 0.6)
        selectedPOI = point.id
    }

    /// Marker positions in view points for the places on the visible hemisphere.
    func poiScreenPositions(viewSize: CGSize) -> [(PointOfInterest, CGPoint)] {
        guard let r = renderer, viewSize.width > 0, r.surface == nil else { return [] }
        let m = r.cameraMatrices(size: viewSize)
        return pointsOfInterest.compactMap { p in
            let w = r.worldDirection(of: p.coordinate)
            // Visible when the camera is above the tangent plane of the point.
            guard simd_dot(m.position, w) > 1.0, let s = m.project(w, viewSize: viewSize) else { return nil }
            return (p, s)
        }
    }
}

/// Markers over the planet view for the places on the visible side; click to visit.
struct POIOverlay: View {
    @ObservedObject var model: PlanetModel

    var body: some View {
        if model.showPOIMarkers && model.placesReady {
            GeometryReader { geo in
                // The camera moves without publishing; redraw at a modest rate.
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { _ in
                    ZStack(alignment: .topLeading) {
                        ForEach(model.poiScreenPositions(viewSize: geo.size), id: \.0.id) { point, at in
                            POIMarker(point: point, selected: model.selectedPOI == point.id) { model.visit(point) }
                                .position(at)
                        }
                    }
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
                }
            }
        }
    }
}

struct POIMarker: View {
    let point: PointOfInterest
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: point.kind.symbol)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(selected ? Color.accentColor : Color.black.opacity(0.55), in: Circle())
                .overlay(Circle().stroke(.white.opacity(0.8), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .help("\(point.title): \(point.detail)")
        .accessibilityLabel(point.title)
    }
}

/// Inspector section: the survey's places, each a button that flies there.
struct PointsOfInterestSection: View {
    @ObservedObject var model: PlanetModel
    var showsMarkerToggle = true

    var body: some View {
        InspectorSection("Places", symbol: "mappin.and.ellipse") {
            if showsMarkerToggle {
                CompactToggle("Markers on the planet", $model.showPOIMarkers,
                              help: "Show the places as markers on the visible side of the planet")
            }
            let points = model.pointsOfInterest
            if !model.placesReady {
                InspectorNote("Surveying the surface…")
            } else if points.isEmpty {
                InspectorNote("Nothing to survey on this world.")
            }
            ForEach(points) { p in
                Button { model.visit(p) } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: p.kind.symbol).frame(width: 16)
                            .foregroundStyle(model.selectedPOI == p.id ? Color.accentColor : .secondary)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(p.title).font(.system(size: 11, weight: .medium))
                            Text("\(p.detail) · \(p.coordinateText)").font(.system(size: 10)).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Fly to \(p.title.lowercased())")
            }
        }
    }
}
