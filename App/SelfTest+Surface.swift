import CoreGraphics
import Foundation
import PlanetCore
import PlanetRender
import simd

/// Surface view: landing, walking, looking, the sun control and take-off.
extension SelfTest {
    @MainActor
    static func surfaceViewChecks(outputDir: URL, report: inout String) throws {
        let model = PlanetModel(fab: "FAC")
        guard let r = model.renderer else { return }
        try r.prepareOffscreen()
        model.spin = false
        r.camera.yaw = 1.3; r.camera.pitch = 0.3

        let below = r.geoCoordinate(below: r.camera)
        model.land(animated: false)
        guard let s = model.standing, r.surface == s else {
            report += "Surface view: landing did not set the surface camera\n"; return
        }
        if abs(s.coordinate.latitudeDeg - below.latitudeDeg) > 1e-6 || abs(s.coordinate.longitudeDeg - below.longitudeDeg) > 1e-6 {
            report += "Surface view: landed away from the point under the view\n"
        }

        model.look(dHeading: -100, dPitch: 200)
        if let c = model.standing, c.pitchDeg > 89 || c.headingDeg < 0 || c.headingDeg >= 360 {
            report += "Surface view: look angles not clamped or wrapped\n"
        }
        model.look(dHeading: 100, dPitch: -200 + 3)

        // One step east at 2 m is 5 m along the ground.
        let before = model.standing!.coordinate.direction
        model.walk(forward: 1, right: 0)
        let walkedM = acos(min(simd_dot(before, model.standing!.coordinate.direction), 1)) * model.spec.radiusKm * 1000
        if abs(walkedM - 5) > 0.5 { report += String(format: "Surface view: step was %.2f m, not 5 m\n", walkedM) }
        for _ in 0..<200 { model.walk(forward: 1, right: 0) }

        model.scaleEyeHeight(by: 1e9)
        if model.standing!.heightAboveGroundM != PlanetModel.eyeHeightRange.upperBound {
            report += "Surface view: eye height not clamped\n"
        }
        model.scaleEyeHeight(by: 1e-9)

        // Noon sky is brighter than the night sky above the horizon.
        var c = model.standing!; c.pitchDeg = 25; model.setStandingCamera(c)
        func upperMean(_ image: CGImage) -> Double {
            let w = image.width, h = image.height
            var px = [UInt8](repeating: 0, count: w * h * 4)
            let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            var sum = 0.0
            for i in 0..<(w * h / 4) { sum += 0.2126 * Double(px[i * 4]) + 0.7152 * Double(px[i * 4 + 1]) + 0.0722 * Double(px[i * 4 + 2]) }
            return sum / Double(w * h / 4)
        }
        var lum: [String: Double] = [:]
        for (name, alt) in [("noon", 60.0), ("sunset", 1.5), ("night", -40.0)] {
            model.setSurfaceSun(altitudeDeg: alt)
            if let sky = r.skyState(), abs(sky.sunAltitudeDeg - alt) > 0.5 {
                report += String(format: "Surface view: sun at %.1f° instead of %.1f°\n", sky.sunAltitudeDeg, alt)
            }
            let image = try r.captureImage(width: 640, height: 400, maxFrames: 120)
            lum[name] = upperMean(image)
            try r.capturePNG(to: outputDir.appendingPathComponent("surface-\(name).png"), width: 1280, height: 800, maxFrames: 120)
        }
        if model.spin { report += "Surface view: setting the sun did not stop the rotation\n" }
        if (lum["noon"] ?? 0) < (lum["night"] ?? 0) + 40 {
            report += String(format: "Surface view: noon sky (%.0f) not brighter than night (%.0f)\n", lum["noon"] ?? 0, lum["night"] ?? 0)
        }
        print(String(format: "Surface sky luminance noon %.0f sunset %.0f night %.0f\n",
                         lum["noon"] ?? 0, lum["sunset"] ?? 0, lum["night"] ?? 0))

        // Take-off: orbit camera above where the walk ended, surface off, orbit sun back.
        let end = model.standing!.coordinate
        model.returnToOrbit(animated: false)
        let above = r.geoCoordinate(below: r.camera)
        if r.surface != nil || model.standing != nil { report += "Surface view: take-off left the surface camera on\n" }
        if abs(above.latitudeDeg - end.latitudeDeg) > 1e-3 || abs(above.longitudeDeg - end.longitudeDeg) > 1e-3 {
            report += String(format: "Surface view: orbit camera above %.3f %.3f, not %.3f %.3f\n",
                             above.latitudeDeg, above.longitudeDeg, end.latitudeDeg, end.longitudeDeg)
        }

        // Loading a giant while standing returns to orbit.
        model.land(animated: false)
        model.load(fab: "TFA")
        if model.standing != nil || r.surface != nil {
            report += "Surface view: still on the ground of \(model.spec.fab) (giant \(model.spec.fab.isGiant))\n"
        }
    }
}
