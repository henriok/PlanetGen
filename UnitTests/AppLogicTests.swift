import Foundation
import PlanetCore
import Testing
@testable import PlanetGenApp

/// App logic that does not need the GPU (#48). Rendering is covered by the
/// in-app self-test and its golden images (scripts/app-selftest.sh).

@Suite("FAB inference")
struct FABInferenceTests {
    @Test func smallEditsKeepTheClass() {
        var s = PlanetSpec.preset(FABCode("FAC")!, seed: 1)
        s.waterCoverage += 0.02
        s.atmosphereDensity *= 1.05
        #expect(FABInference.inferred(from: s).description == "FAC")
    }

    @Test func airlessWorldGivenAirGetsAnAtmosphereLetter() {
        var s = PlanetSpec.preset(FABCode("ACA")!, seed: 1)
        s.atmosphereDensity = 1.0
        #expect(FABInference.inferred(from: s).atmosphere != "C")
    }

    @Test func growingAMiniBodyChangesItsSizeBlock() {
        var s = PlanetSpec.preset(FABCode("ACA")!, seed: 1)
        s.radiusKm = 11_000
        #expect(FABInference.sizeBlock(radiusKm: s.radiusKm) == 2)
        #expect("IJKL".contains(FABInference.inferred(from: s).physical))
    }

    @Test func oxygenAirNeedsLife() {
        #expect(FABInference.atmosphere(current: "C", density: 1.0, life: false) == "D")
        #expect(FABInference.atmosphere(current: "C", density: 1.0, life: true) == "A")
    }

    @Test func giantsAreLeftAlone() {
        var s = PlanetSpec.preset(FABCode("JDC")!, seed: 1)
        s.radiusKm = 30_000
        #expect(FABInference.inferred(from: s).description == "JDC")
    }

    @Test func inferredCodesAreValid() {
        for code in ["ACA", "BCA", "FAC", "FBA", "EBA", "CCA"] {
            #expect(!FABCode(code)!.findings.hasErrors, "\(code) is not a valid start")
            var s = PlanetSpec.preset(FABCode(code)!, seed: 3)
            s.waterCoverage = 0.95; s.atmosphereDensity = 0.01; s.vegetation = 0.5
            #expect(!FABInference.inferred(from: s).findings.hasErrors, "\(code)")
        }
    }
}

@Suite("Time rates")
struct TimeRateTests {
    @Test func stepsAreOrdered() {
        let r = TimeRate.allCases.map(\.rawValue)
        #expect(r == r.sorted())
        #expect(TimeRate.year.yearsPerSecond == 1)
    }

    @Test func nearestRoundsOldValues() {
        #expect(TimeRate.nearest(yearsPerSecond: 0) == .paused)
        #expect(TimeRate.nearest(yearsPerSecond: 1.0 / 52) == .week)
        #expect(TimeRate.nearest(yearsPerSecond: 0.9) == .year)
    }

    @Test func labelsAreDistinct() {
        #expect(Set(TimeRate.allCases.map(\.label)).count == TimeRate.allCases.count)
    }
}

@Suite("Sol moons")
struct SolMoonsTests {
    @Test func addsMoonsToTheirHosts() {
        let s = SolMoons.adding(to: .sol)
        let ids = Set(s.bodies.map(\.id))
        for m in SolMoons.moons { #expect(ids.contains(SystemBody.slug(m.name)), "\(m.name)") }
        for b in s.bodies where b.parentId != nil {
            #expect(ids.contains(b.parentId!), "\(b.id) orbits a missing host")
            #expect((b.orbitKm ?? 0) > 0)
        }
        #expect(s.bodies.first { $0.id == "jupiter" }?.massKg != nil)
    }

    @Test func isIdempotent() {
        let once = SolMoons.adding(to: .sol)
        #expect(SolMoons.adding(to: once).bodies.count == once.bodies.count)
    }

    @Test func tritonIsRetrograde() {
        let t = SolMoons.adding(to: .sol).bodies.first { $0.id == "triton" }
        #expect((t?.inclinationDeg ?? 0) > 90)
    }

    @Test func ioIsVolcanicNotTheMoon() {
        let s = SolMoons.adding(to: .sol)
        let io = s.bodies.first { $0.id == "io" }?.spec
        #expect(io != nil)
        #expect(io?.population == 0 && io?.vegetation == 0)
    }

    @Test func hierarchyValidates() throws {
        try SolMoons.adding(to: .sol).validateHierarchy()
    }
}

@Suite("Documents")
struct DocumentTests {
    static let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().appendingPathComponent("Tests/Fixtures")

    @Test(arguments: try! FileManager.default.contentsOfDirectory(atPath: fixtures.path).filter { $0.hasSuffix(".planetsystem") })
    func frozenSystemFilesOpen(_ name: String) throws {
        let s = try SystemModel.readSystem(Data(contentsOf: Self.fixtures.appendingPathComponent(name)))
        #expect(!s.name.isEmpty)
        #expect(s.starTemperatureK > 0)
    }

    @Test(arguments: try! FileManager.default.contentsOfDirectory(atPath: fixtures.path).filter { $0.hasSuffix(".planet") })
    func frozenPlanetFilesOpen(_ name: String) throws {
        let d = try PlanetDocument.decode(Data(contentsOf: Self.fixtures.appendingPathComponent(name)))
        #expect(d.spec.findings.errors.isEmpty)
    }

    @Test func systemRoundTrip() throws {
        let s = SolMoons.adding(to: .sol)
        let data = try PlanetSystemDocument(system: s).encoded()
        #expect(try SystemModel.readSystem(data) == s)
    }

    @Test func planetRoundTrip() throws {
        let spec = PlanetSpec.preset(FABCode("FAC")!, seed: 0xBEEF)
        #expect(try PlanetDocument.decode(PlanetDocument(spec: spec).encoded()).spec == spec)
    }

    @Test func failuresReadAsPlainEnglish() {
        #expect(SystemModel.openFailureReason(PlanetDocument.LoadError.unsupportedVersion(99)).contains("newer version"))
        #expect(SystemModel.openFailureReason(CocoaError(.fileReadNoSuchFile)).contains("no longer exists"))
        #expect(throws: (any Error).self) { try SystemModel.readSystem(Data("not json".utf8)) }
        #expect(throws: (any Error).self) { try SystemModel.readSystem(Data(#"{"format":"x"#.utf8)) }
    }
}

@Suite("Accessibility")
@MainActor
struct AccessibilityTests {
    @Test func slidersSpeakTheirUnit() {
        #expect(CompactSlider("Radius (km)", .constant(6371.0), 300...20_000, format: "%.0f").spokenValue == "6371 km")
        #expect(CompactSlider("Axial tilt (°)", .constant(23.4), 0...180, format: "%.0f").spokenValue == "23 degrees")
        #expect(CompactSlider("Water", .constant(0.5), 0...1).spokenTitle == "Water")
    }
}
