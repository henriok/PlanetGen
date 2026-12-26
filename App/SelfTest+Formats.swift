import Foundation
import PlanetCore

/// File format freeze (#42): saved files from every format version must keep
/// opening, and damaged or future files must fail with a message, not a crash.
///
/// `Tests/Fixtures` holds one file per version, written once by
/// `PLANETGEN_WRITE_FIXTURES=<dir>` and never regenerated: they are what users'
/// files look like. `scripts/app-selftest.sh` passes the folder in
/// `PLANETGEN_FIXTURES`.
extension SelfTest {
    /// File name, system and the version it must be written with.
    nonisolated static var systemFixtures: [(String, PlanetSystem, Int)] {
        [("v1-sol-belts", .solWithBelts, 1),
         ("v1-algol-variable", .algol, 1),
         ("v2-pluto-charon", .plutoCharon, 2),
         ("v3-gaia-bh1", .gaiaBH1, 3),
         ("v4-vela-pulsar", .velaPulsar, 4),
         ("v4-psr-b1257", .psrB1257, 4),
         ("v4-algol-roche", .algolRoche, 4),
         ("v4-ring-nebula", .ringNebula, 4),
         ("v4-hl-tauri", .hlTauri, 4),
         ("v4-sol-comets", .solWithComets, 4),
         ("v4-wr104", .wr104, 4)]
    }

    nonisolated static var planetFixtures: [(String, PlanetSpec)] {
        [("v1-earthlike", PlanetSpec.preset(FABCode("FAC")!, seed: 0x5EED)),
         ("v1-jupiter", PlanetSpec.preset(FABCode("JDC")!, seed: 7)),
         ("v1-io", PlanetSpec.preset(FABCode("BCA")!, seed: 42))]
    }

    /// Writes the fixture set. Run once per new format version; existing files stay.
    static func writeFixtures(to dir: URL) throws {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for (name, system, _) in systemFixtures {
            let url = dir.appendingPathComponent("\(name).\(PlanetSystemDocument.fileExtension)")
            if !FileManager.default.fileExists(atPath: url.path) { try PlanetSystemDocument(system: system).write(to: url) }
        }
        for (name, spec) in planetFixtures {
            let url = dir.appendingPathComponent("\(name).\(PlanetDocument.fileExtension)")
            if !FileManager.default.fileExists(atPath: url.path) { try PlanetDocument(spec: spec).write(to: url) }
        }
    }

    @MainActor
    static func formatChecks(outputDir: URL, report: inout String) throws {
        // Every frozen fixture opens through the app's read path, keeps its version and round-trips.
        if let path = ProcessInfo.processInfo.environment["PLANETGEN_FIXTURES"] {
            let dir = URL(fileURLWithPath: path)
            let files = try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
            let systems = files.filter { $0.pathExtension == PlanetSystemDocument.fileExtension }
            let planets = files.filter { $0.pathExtension == PlanetDocument.fileExtension }
            if systems.count < systemFixtures.count || planets.count < planetFixtures.count {
                report += "Format fixtures missing in \(path)\n"
            }
            for url in systems {
                let data = try Data(contentsOf: url)
                do {
                    let s = try SystemModel.readSystem(data)
                    let header = try JSONSerialization.jsonObject(with: data) as? [String: Any]
                    let version = header?["version"] as? Int ?? 0
                    let again = PlanetSystemDocument(system: s)
                    if again.version != version { report += "\(url.lastPathComponent) re-saves as version \(again.version)\n" }
                    if try PlanetSystemDocument.decode(again.encoded()).system != s {
                        report += "\(url.lastPathComponent) does not round-trip\n"
                    }
                    // Star-only systems (Algol, WR 104) are valid; a nameless or starless one is not.
                    if s.name.isEmpty || !(s.starTemperatureK > 0) {
                        report += "\(url.lastPathComponent) opened without its star\n"
                    }
                } catch {
                    report += "Fixture \(url.lastPathComponent) no longer opens: \(error)\n"
                }
            }
            // The editor's own open path, so a .planet fixture is checked as users open it.
            let planet = PlanetModel(fab: "FAC")
            for url in planets {
                if planet.openPlanet(url) == nil { report += "Fixture \(url.lastPathComponent) no longer opens: \(planet.fileError ?? "?")\n"; continue }
                if try PlanetDocument.decode(PlanetDocument(spec: planet.spec).encoded()).spec != planet.spec {
                    report += "\(url.lastPathComponent) does not round-trip\n"
                }
            }
            print("Format fixtures: \(systems.count) systems, \(planets.count) planets")
        } else {
            print("PLANETGEN_FIXTURES not set; skipping the frozen format fixtures")
        }
        // The fixtures in the table still produce the version they claim.
        for (name, system, version) in systemFixtures where PlanetSystemDocument(system: system).version != version {
            report += "\(name) now writes version \(PlanetSystemDocument(system: system).version)\n"
        }

        // Damaged, truncated, foreign and future files throw (no crash) with a readable message.
        let good = try PlanetSystemDocument(system: .plutoCharon).encoded()
        let goodPlanet = try PlanetDocument(spec: planetFixtures[0].1).encoded()
        func future(_ d: Data) -> Data {
            var o = (try? JSONSerialization.jsonObject(with: d) as? [String: Any]) ?? [:]
            o["version"] = 99
            return (try? JSONSerialization.data(withJSONObject: o)) ?? Data()
        }
        let badSystems: [(String, Data)] = [
            ("empty", Data()),
            ("truncated", good.prefix(good.count / 2)),
            ("binary", Data((0..<512).map { UInt8(truncatingIfNeeded: $0 &* 37) })),
            ("future version", future(good)),
            ("planet as system", goodPlanet),
            ("missing system", Data(#"{"format":"planetgen.system","version":1}"#.utf8)),
            ("wrong types", Data(#"{"format":"planetgen.system","version":1,"system":{"name":3,"bodies":"x"}}"#.utf8))]
        for (label, data) in badSystems {
            do {
                _ = try SystemModel.readSystem(data)
                report += "Damaged system file (\(label)) opened\n"
            } catch {
                let reason = SystemModel.openFailureReason(error)
                if reason.isEmpty || reason.contains("couldn’t be completed") || reason.contains("couldn't be completed") {
                    report += "Damaged system file (\(label)) gives no clear message: \(reason)\n"
                }
                if label == "future version" && !reason.contains("newer version") {
                    report += "Future system file does not say it needs a newer PlanetGen: \(reason)\n"
                }
            }
        }
        let badPlanets: [(String, Data)] = [
            ("empty", Data()),
            ("truncated", goodPlanet.prefix(goodPlanet.count / 2)),
            ("future version", future(goodPlanet)),
            ("system as planet", good)]
        for (label, data) in badPlanets {
            if (try? PlanetDocument.decode(data)) != nil { report += "Damaged planet file (\(label)) opened\n" }
        }
        // The same through the model the Dock and Finder use: no alert in a planet, a message instead.
        let planet = PlanetModel(fab: "FAC")
        let broken = outputDir.appendingPathComponent("broken.\(PlanetDocument.fileExtension)")
        try goodPlanet.prefix(20).write(to: broken)
        if planet.openPlanet(broken) != nil || planet.fileError == nil { report += "Broken .planet opened without a message\n" }
        let futureURL = outputDir.appendingPathComponent("future.\(PlanetDocument.fileExtension)")
        try future(goodPlanet).write(to: futureURL)
        if planet.openPlanet(futureURL) != nil || planet.fileError?.contains("newer") != true {
            report += "Future .planet does not say it is newer: \(planet.fileError ?? "-")\n"
        }
    }
}
