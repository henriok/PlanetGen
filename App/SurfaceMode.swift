import Foundation
import PlanetCore
import PlanetRender
import simd

/// Surface view (PlanetKit #4): stand on the ground, look around and walk.
/// PlanetKit renders; the app owns all input and the landing animation.
@MainActor
extension PlanetModel {
    var isStanding: Bool { standing != nil && !surfaceTransitioning }

    /// Eye height range on the ground: a person to a high mountain flight.
    static let eyeHeightRange = 1.0...20_000.0

    /// Lands at the point under the centre of the orbit view, looking at the horizon.
    func land(animated: Bool = true) {
        guard let r = renderer, standing == nil, !surfaceTransitioning else { return }
        let start = r.surfaceCamera(below: r.camera)
        let end = SurfaceCamera(coordinate: start.coordinate, heightAboveGroundM: 2, headingDeg: 90, pitchDeg: 3)
        // Spinning moves the sun across the sky, which is welcome; the ground stays put.
        orbitSunDirection = r.sunDirection
        surfaceSunAltitudeDeg = nil
        guard animated, !ReduceMotion.isOn else { setStanding(end); return }
        animate(from: start, to: end, duration: 3.0) { [weak self] in self?.setStanding(end) }
    }

    /// Back up to the orbit camera above the current point.
    func returnToOrbit(animated: Bool = true) {
        guard let r = renderer, let s = standing, !surfaceTransitioning else { return }
        // Orbit camera straight above where the walk ended, north up.
        let d = r.worldDirection(of: s.coordinate)
        r.camera.free = simd_quatd(ix: 0, iy: 0, iz: 0, r: 1)
        r.camera.pitch = asin(min(max(d.y, -1), 1))
        r.camera.yaw = atan2(d.z, d.x)
        let end = r.surfaceCamera(below: r.camera)
        let finish: @MainActor () -> Void = { [weak self] in
            guard let self, let r = self.renderer else { return }
            r.surface = nil
            self.standing = nil
            if let sun = self.orbitSunDirection { r.sunDirection = sun }
            self.orbitSunDirection = nil
            self.surfaceSunAltitudeDeg = nil
        }
        guard animated else { finish(); return }
        // The transition curve is written for descents; play it backwards.
        animate(from: end, to: s, duration: 2.0, reverse: true, completion: finish)
    }

    func look(dHeading: Double, dPitch: Double) {
        guard var s = standing else { return }
        s.headingDeg = (s.headingDeg + dHeading).truncatingRemainder(dividingBy: 360)
        if s.headingDeg < 0 { s.headingDeg += 360 }
        s.pitchDeg = min(max(s.pitchDeg + dPitch, -89), 89)
        setStanding(s)
    }

    func scaleEyeHeight(by factor: Double) {
        guard var s = standing else { return }
        s.heightAboveGroundM = min(max(s.heightAboveGroundM * factor, Self.eyeHeightRange.lowerBound),
                                   Self.eyeHeightRange.upperBound)
        setStanding(s)
    }

    /// One step along the ground; step length grows with eye height so walking stays useful up high.
    func walk(forward: Double, right: Double) {
        guard var s = standing else { return }
        let stepM = max(5, s.heightAboveGroundM * 0.5)
        let angle = stepM / (spec.radiusKm * 1000)
        let up = s.coordinate.direction
        let (east, north) = s.coordinate.eastNorth
        let h = s.headingDeg * .pi / 180
        let ahead = north * cos(h) + east * sin(h)
        let side = simd_cross(ahead, up)
        let move = simd_normalize(ahead * forward + side * right)
        let newUp = simd_normalize(up * cos(angle) + move * sin(angle))
        s.coordinate = GeoCoordinate(direction: newUp)
        setStanding(s)
        // A fixed sun keeps its place in the sky as the local frame turns.
        if let alt = surfaceSunAltitudeDeg { setSurfaceSun(altitudeDeg: alt) }
    }

    /// Sets the sun's altitude in the sky above the observer (azimuth: east in the morning, west after noon).
    /// Stops the planet's rotation, which would otherwise move the sun again.
    func setSurfaceSun(altitudeDeg: Double) {
        guard let r = renderer, standing != nil else { return }
        if spin { spin = false }
        surfaceSunAltitudeDeg = altitudeDeg
        // Morning sun in the east climbing towards the south (north in the southern hemisphere).
        let towardsEquator = (standing?.coordinate.latitudeDeg ?? 0) >= 0 ? 180.0 : 0.0
        let azimuth = altitudeDeg >= 0 ? 90 + (towardsEquator - 90) * min(altitudeDeg / 60, 1) : 90
        if let d = r.sunDirection(altitudeDeg: altitudeDeg, azimuthDeg: azimuth) { r.sunDirection = d }
    }

    /// Sky readout for the stats overlay.
    var surfaceSkyText: String? {
        guard standing != nil, let sky = renderer?.skyState() else { return nil }
        return String(format: "sun %+.0f° az %.0f°", sky.sunAltitudeDeg, sky.sunAzimuthDeg)
    }

    var surfaceLocationText: String? {
        guard let s = standing else { return nil }
        let c = s.coordinate
        return String(format: "%.2f°%@ %.2f°%@ · heading %.0f°", abs(c.latitudeDeg), c.latitudeDeg >= 0 ? "N" : "S",
                      abs(c.longitudeDeg), c.longitudeDeg >= 0 ? "E" : "W", s.headingDeg)
    }

    func setStandingCamera(_ s: SurfaceCamera) { setStanding(s) }

    private func setStanding(_ s: SurfaceCamera) {
        standing = s
        renderer?.surface = s
    }

    private func animate(from start: SurfaceCamera, to end: SurfaceCamera, duration: Double,
                         reverse: Bool = false, completion: @escaping @MainActor () -> Void) {
        surfaceTransition?.cancel()
        surfaceTransitioning = true
        if standing == nil { standing = reverse ? end : start }
        let t0 = Date()
        surfaceTransition = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self, let r = self.renderer else { return }
                let u = min(Date().timeIntervalSince(t0) / duration, 1)
                r.surface = SurfaceCamera.transition(from: start, to: end, t: reverse ? 1 - u : u)
                if u >= 1 {
                    self.surfaceTransition = nil
                    self.surfaceTransitioning = false
                    completion()
                    return
                }
                try? await Task.sleep(for: .milliseconds(16))
            }
        }
    }
}
