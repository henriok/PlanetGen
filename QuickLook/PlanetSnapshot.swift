import CoreGraphics
import Foundation
import Metal
import PlanetCore
import PlanetRender

/// Offscreen render of a planet for Quick Look (preview and thumbnail).
enum PlanetSnapshot {
    @MainActor
    static func render(_ spec: PlanetSpec, width: Int, height: Int) -> CGImage? {
        guard let device = MTLCreateSystemDefaultDevice() else { NSLog("PlanetGen QL: no Metal device"); return nil }
        let r: PlanetRenderer
        do { r = try PlanetRenderer(device: device, spec: spec) } catch {
            NSLog("PlanetGen QL: renderer failed: %@", String(describing: error)); return nil
        }
        // Fast path: skip the global layer (rivers, climate) for responsiveness.
        r.globalLayerSynchronous = true
        try? r.prepareOffscreen()
        r.spinSpeed = 0
        // Whole disc in view; rings need more room.
        r.camera.altitude = spec.hasRings ? Double(spec.ringOuterRadii) * 1.1 : 0.75
        r.camera.yaw = 0.75
        r.camera.pitch = spec.hasRings ? 0.4 : 0.2
        do { return try r.captureImage(width: width, height: height, maxFrames: 90) } catch {
            NSLog("PlanetGen QL: capture failed: %@", String(describing: error)); return nil
        }
    }
}

/// Human-readable key facts for a spec.
enum PlanetStats {
    static func rows(for s: PlanetSpec) -> [(String, String)] {
        var out: [(String, String)] = []
        let earthR = s.radiusKm / 6_371
        out.append(("Radius", "\(Int(s.radiusKm).formatted()) km (\(String(format: "%.2f", earthR)) R⊕)"))
        out.append(("Seed", "0x" + String(s.seed, radix: 16, uppercase: true)))
        out.append(("Star", "\(Int(s.starTemperatureK)) K"))
        out.append(("Axial tilt", String(format: "%.1f°", s.axialTiltDeg)))
        if s.fab.isGiant {
            if s.hasRings { out.append(("Rings", String(format: "%.2f–%.2f radii", s.ringInnerRadii, s.ringOuterRadii))) }
        } else {
            out.append(("Water", percent(s.waterCoverage)))
            out.append(("Vegetation", percent(s.vegetation)))
            out.append(("Ice caps", percent(s.iceCoverage)))
            out.append(("Mountains", String(format: "%.1f km", s.mountainHeightKm)))
            out.append(("Plates", "\(s.plateCount)"))
            out.append(("Craters", percent(s.craterDensity)))
            if s.volcanism > 0 { out.append(("Volcanism", percent(s.volcanism))) }
            if s.population > 0 {
                out.append(("Population", percent(s.population)))
                out.append(("Tech level", percent(s.techLevel)))
            }
            if s.hasRings { out.append(("Debris ring", String(format: "%.2f–%.2f radii", s.ringInnerRadii, s.ringOuterRadii))) }
        }
        out.append(("Atmosphere", String(format: "%.2f × Earth", s.atmosphereDensity)))
        if !s.fab.isGiant { out.append(("Clouds", percent(s.cloudCoverage))) }
        if s.haze > 0 { out.append(("Haze", percent(s.haze))) }
        if s.aurora > 0 { out.append(("Aurora", percent(s.aurora))) }
        return out
    }

    private static func percent(_ v: Float) -> String { "\(Int((v * 100).rounded())) %" }
}
