import Foundation
import PlanetCore

/// Accessibility (#47): sliders speak their value with its unit, the views
/// describe what they show, and Reduce Motion stops automatic motion.
extension SelfTest {
    @MainActor static func accessibilityChecks(report: inout String) {
        let radius = 6371.0, tilt = 23.4, water = 0.71, mountains = 8.8
        let spoken: [(CompactSlider, String, String)] = [
            (CompactSlider("Radius (km)", .constant(radius), 300...20_000, format: "%.0f"), "Radius", "6371 km"),
            (CompactSlider("Axial tilt (°)", .constant(tilt), 0...180, format: "%.0f"), "Axial tilt", "23 degrees"),
            (CompactSlider("Water", .constant(water), 0...1), "Water", "0.71"),
            (CompactSlider("Mountains km", .constant(mountains), 0...28), "Mountains", "8.80 km")]
        for (slider, title, value) in spoken where slider.spokenTitle != title || slider.spokenValue != value {
            report += "Accessibility: \(slider.title) reads \"\(slider.spokenTitle), \(slider.spokenValue)\", expected \"\(title), \(value)\"\n"
        }

        // About panel: credits and copyright come from the bundle (#52).
        if Bundle.main.url(forResource: "Credits", withExtension: "html") == nil {
            report += "About: Credits.html is not in the app bundle\n"
        }
        if (Bundle.main.object(forInfoDictionaryKey: "NSHumanReadableCopyright") as? String)?.isEmpty ?? true {
            report += "About: NSHumanReadableCopyright missing\n"
        }

        let planet = PlanetModel(fab: "FAC")
        if !planet.accessibilityDescription.contains(planet.spec.fab.description) {
            report += "Accessibility: planet description lacks the FAB: \(planet.accessibilityDescription)\n"
        }
        let system = SystemModel()
        if !system.accessibilityDescription.contains(system.system.name) {
            report += "Accessibility: system description lacks the name: \(system.accessibilityDescription)\n"
        }
        // PLANETGEN_REDUCE_MOTION=1 runs this test with Reduce Motion on (app-selftest.sh does both).
        if ReduceMotion.isOn {
            if planet.spin { report += "Reduce Motion: the planet still spins\n" }
            if system.rate != .paused { report += "Reduce Motion: the system's time still runs\n" }
            if StarCloseUpModel().rotating { report += "Reduce Motion: the star still rotates\n" }
            if StellarObjectModel().running { report += "Reduce Motion: stellar objects still move\n" }
        } else if !planet.spin || system.rate == .paused {
            report += "Accessibility: motion is off without Reduce Motion\n"
        }
    }
}
