import PlanetCore
import SwiftUI

struct TerrainSection: View {
    @ObservedObject var model: PlanetModel

    var body: some View {
        InspectorSection("Terrain", symbol: "mountain.2") {
            CompactSlider("Radius (km)", $model.spec.radiusKm, 300...20_000, format: "%.0f",
                          help: "Planet radius; Earth 6 371, Moon 1 737")
            CompactSlider("Mountains km", $model.spec.mountainHeightKm, 0...28, help: "Highest relief above the mean surface")
            HStack(spacing: 6) {
                Text("Plates").font(.system(size: 11)).frame(width: 92, alignment: .leading)
                Stepper(value: $model.spec.plateCount, in: 0...40) {
                    Text("\(model.spec.plateCount)").font(.system(size: 10, design: .monospaced))
                }
                .controlSize(.mini)
                Spacer()
            }
            .help("Tectonic plates: continents, ridges and mountain belts. 0 = none")
            CompactSlider("Craters", $model.spec.craterDensity, 0...1, help: "Impact craters and maria")
            CompactSlider("Volcanism", $model.spec.volcanism, 0...1,
                          help: "Io-like: sulphur plains, dark calderas, plume rings and glowing lava")
            if model.spec.fab.physical == "N" {
                RingControls(spec: $model.spec, title: "Debris ring", maxRadii: 5,
                             help: "Rock and dust from a giant impact, the material that later forms a moon")
            }
        }
    }
}

struct WaterIceSection: View {
    @ObservedObject var model: PlanetModel

    var body: some View {
        InspectorSection("Water & life", symbol: "drop") {
            CompactSlider("Water", $model.spec.waterCoverage, 0...1, help: "Share of the surface below sea level")
            CompactSlider("Ice caps", $model.spec.iceCoverage, 0...1)
            CompactSlider("Vegetation", $model.spec.vegetation, 0...1)
        }
    }
}

struct CivilisationSection: View {
    @ObservedObject var model: PlanetModel

    var body: some View {
        InspectorSection("Civilisation", symbol: "building.2", expandedByDefault: false) {
            CompactSlider("Population", $model.spec.population, 0...1,
                          help: "Share of habitable land that is settled: cities, roads, farmland and night lights")
            CompactSlider("Tech level", $model.spec.techLevel, 0...1,
                          help: "Night lights: 0 = fire and lamps (dim, orange), 1 = electric (bright)")
        }
    }
}

struct GiantSection: View {
    @ObservedObject var model: PlanetModel

    var body: some View {
        InspectorSection("Giant", symbol: "circle.hexagongrid") {
            CompactSlider("Radius (km)", $model.spec.radiusKm, 10_000...250_000, format: "%.0f",
                          help: "Jupiter 69 911, Saturn 58 232, Neptune 24 622")
            CompactColor("Band A", $model.spec.bandColorA)
            CompactColor("Band B", $model.spec.bandColorB)
            RingControls(spec: $model.spec, title: "Rings", maxRadii: 4, help: "Ring system in the equatorial plane")
        }
    }
}

/// Toggle plus inner/outer radius sliders, keeping inner < outer.
struct RingControls: View {
    @Binding var spec: PlanetSpec
    let title: String
    let maxRadii: Float
    let help: String

    var body: some View {
        CompactToggle(title, $spec.hasRings, help: help)
        if spec.hasRings {
            CompactSlider("Inner (radii)", Binding(
                get: { spec.ringInnerRadii },
                set: { spec.ringInnerRadii = min($0, spec.ringOuterRadii - 0.05) }), 1.05...(maxRadii - 0.1))
            CompactSlider("Outer (radii)", Binding(
                get: { spec.ringOuterRadii },
                set: { spec.ringOuterRadii = max($0, spec.ringInnerRadii + 0.05) }), 1.1...maxRadii)
        }
    }
}

struct AtmosphereSection: View {
    @ObservedObject var model: PlanetModel

    var body: some View {
        InspectorSection("Atmosphere", symbol: "cloud") {
            CompactSlider("Density", $model.spec.atmosphereDensity, 0...4, help: "Relative to Earth (1)")
            if !model.spec.fab.isGiant {
                CompactSlider("Clouds", $model.spec.cloudCoverage, 0...1)
            }
            CompactSlider("Haze", $model.spec.haze, 0...1, help: "Coloured aerosol haze over the ground and at the limb (Titan)")
            CompactColor("Sky colour", $model.spec.atmosphereColor)
            CompactColor("Cloud colour", $model.spec.cloudColor)
            CompactSlider("Aurora", $model.spec.aurora, 0...1, help: "Polar light ovals on the night side")
        }
    }
}

struct OrbitLightSection: View {
    @ObservedObject var model: PlanetModel

    var body: some View {
        InspectorSection("Star & axis", symbol: "sun.max", expandedByDefault: false) {
            CompactSlider("Star temp (K)", $model.spec.starTemperatureK, 2500...12_000, format: "%.0f",
                          help: "Colour of the light: 3 000 K red dwarf, 5 778 K the Sun, 10 000 K blue-white")
            CompactSlider("Axial tilt (°)", $model.spec.axialTiltDeg, 0...180, format: "%.0f",
                          help: "Earth 23.4°, Uranus 98°; over 90° spins retrograde")
        }
    }
}

struct ColourSection: View {
    @ObservedObject var model: PlanetModel

    var body: some View {
        if !model.spec.fab.isGiant {
            InspectorSection("Surface colours", symbol: "paintpalette", expandedByDefault: false) {
                CompactColor("Rock", $model.spec.rockColor)
                CompactColor("Vegetation", $model.spec.vegetationColor)
                CompactColor("Ocean", $model.spec.oceanColor)
            }
        }
    }
}

struct CameraSection: View {
    @ObservedObject var model: PlanetModel

    var body: some View {
        InspectorSection("View", symbol: "camera", expandedByDefault: false) {
            if model.standing != nil {
                SurfaceControls(model: model)
            } else {
                orbitControls
            }
            CompactToggle("Rotate planet", $model.spin)
            if model.spin {
                TimeRatePicker(title: "Time", rate: $model.spinRate,
                               choices: TimeRate.allCases.filter { $0 != .paused && $0.rawValue <= TimeRate.week.rawValue },
                               help: String(format: "Simulated time per second. A day here lasts %@; on the surface the sun crosses the sky at this pace.",
                                            model.dayLengthHours < 48 ? String(format: "%.1f h", model.dayLengthHours)
                                                                      : String(format: "%.1f Earth days", model.dayLengthHours / 24)))
            }
            CompactToggle("Bloom", $model.bloomEnabled, help: "Camera glow around bright pixels; presentation only, not saved in planet files")
            CompactToggle("Faster from afar", $model.lowFarDetail,
                          help: "Skip per-pixel roads and city lights on distant patches: about 10 % faster from orbit, close views unchanged")
            if model.standing == nil {
                CompactToggle("Equator and axis", $model.showGuides, help: "Subtle equator ring and spin axis (red north, blue south)")
            }
            Button("Save screenshot (2560×1600)") { model.saveScreenshot() }.controlSize(.small)
        }
    }

    @ViewBuilder private var orbitControls: some View {
        Button("Stand on the surface") { model.land() }
            .controlSize(.small)
            .disabled(model.spec.fab.isGiant || model.surfaceTransitioning)
            .help(model.spec.fab.isGiant ? "Giants have no solid surface" : "Land where the view is centred (⌘L)")
        HStack(spacing: 4) {
                Button("Orbit") { model.setAltitudeKm(model.spec.radiusKm * 1.5); model.horizonTilt = 0 }
                Button("Region") { model.setAltitudeKm(300); model.horizonTilt = 0 }
                Button("Low flight") { model.setAltitudeKm(8); model.horizonTilt = 1 }
                Button("North up") { model.resetOrientation() }
                    .help("Reset the free rotation so north points up again")
            }
            .controlSize(.small)
        CompactSlider("Horizon tilt", $model.horizonTilt, 0...1)
        Text("Drag to rotate freely, also over the poles. Scroll or pinch to zoom.")
            .font(.system(size: 10)).foregroundStyle(.secondary)
    }
}

/// Controls while standing on the ground (surface view).
struct SurfaceControls: View {
    @ObservedObject var model: PlanetModel

    var body: some View {
        Button("Back to orbit") { model.returnToOrbit() }
            .controlSize(.small)
            .disabled(model.surfaceTransitioning)
            .help("Rise to the orbit view above this point (⌘L or Esc)")
        if let s = model.standing {
            HStack(spacing: 6) {
                Text("Eye height").font(.system(size: 11)).frame(width: 92, alignment: .leading)
                Slider(value: Binding(
                    get: { log10(s.heightAboveGroundM) },
                    set: { model.scaleEyeHeight(by: pow(10, $0) / s.heightAboveGroundM) }),
                       in: log10(PlanetModel.eyeHeightRange.lowerBound)...log10(PlanetModel.eyeHeightRange.upperBound))
                    .controlSize(.mini)
                    .accessibilityLabel("Eye height")
                    .accessibilityValue(heightText(s.heightAboveGroundM))
                Text(heightText(s.heightAboveGroundM)).font(.system(size: 10, design: .monospaced))
                    .frame(width: 44, alignment: .trailing)
            }
            .help("From a person (2 m) to 20 km; above 1 km the sky fades into the orbit view")
            CompactSlider("Field of view (°)", Binding(
                get: { Float(s.fovYDeg) },
                set: { var c = s; c.fovYDeg = Double($0); model.setStandingCamera(c) }), 20...100, format: "%.0f")
            CompactSlider("Sun altitude (°)", Binding(
                get: { Float(model.surfaceSunAltitudeDeg ?? model.renderer?.skyState()?.sunAltitudeDeg ?? 30) },
                set: { model.setSurfaceSun(altitudeDeg: Double($0)) }), -30...90, format: "%.0f",
                help: "Move the sun in this sky: noon, sunset, dusk, night. Stops the planet's rotation")
        }
        Text("Drag to look around. Scroll or pinch to rise or sink. W A S D or the arrow keys walk; Esc returns to orbit.")
            .font(.system(size: 10)).foregroundStyle(.secondary)
    }

    private func heightText(_ m: Double) -> String {
        m < 1000 ? String(format: "%.0f m", m) : String(format: "%.1f km", m / 1000)
    }
}
