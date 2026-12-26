import SwiftUI

/// Simulated time per real second, as Galaxy Simulator shows it
/// ("1 h/s" = one simulated hour per second). Shared by the system view
/// (orbits) and the planet view (rotation on its day length).
enum TimeRate: Double, CaseIterable, Identifiable {
    case paused = 0
    case minute = 60
    case tenMinutes = 600
    case hour = 3_600
    case sixHours = 21_600
    case day = 86_400
    case week = 604_800
    case month = 2_629_800
    case year = 31_557_600

    var id: Double { rawValue }
    var secondsPerSecond: Double { rawValue }
    var yearsPerSecond: Double { rawValue / Self.year.rawValue }

    var label: String {
        switch self {
        case .paused: "Paused"
        case .minute: "1 min/s"
        case .tenMinutes: "10 min/s"
        case .hour: "1 h/s"
        case .sixHours: "6 h/s"
        case .day: "1 day/s"
        case .week: "1 week/s"
        case .month: "1 month/s"
        case .year: "1 year/s"
        }
    }

    /// The step closest to a rate in years per second (old saved values).
    static func nearest(yearsPerSecond y: Double) -> TimeRate {
        allCases.min { abs($0.yearsPerSecond - y) < abs($1.yearsPerSecond - y) } ?? .week
    }
}

/// Inspector row: a title and a menu of time rates.
struct TimeRatePicker: View {
    let title: String
    @Binding var rate: TimeRate
    var choices: [TimeRate] = TimeRate.allCases
    var help: String?

    var body: some View {
        HStack {
            Text(title).font(.system(size: 11)).foregroundStyle(.secondary)
            Spacer()
            Picker(title, selection: $rate) {
                ForEach(choices) { Text($0.label).tag($0) }
            }
            .labelsHidden().controlSize(.small).fixedSize()
        }
        .help(help ?? "Simulated time per second")
    }
}

/// Elapsed simulated time, compact ("3 d 4 h", "2.4 years").
func elapsedText(seconds s: Double) -> String {
    let a = abs(s)
    if a < 3_600 { return String(format: "%.0f min", a / 60) }
    if a < 86_400 { return String(format: "%.1f h", a / 3_600) }
    if a < 31_557_600 { return String(format: "%.0f d %.0f h", (a / 86_400).rounded(.down), (a.truncatingRemainder(dividingBy: 86_400)) / 3_600) }
    return String(format: "%.2f years", a / 31_557_600)
}

/// Sidereal day lengths in hours (negative: retrograde), for the catalogue's
/// Sol bodies; tidally locked moons rotate once per orbit.
enum SolarDays {
    static let hours: [String: Double] = [
        "mercury": 1_407.6, "venus": -5_832.5, "earth": 23.934, "mars": 24.623,
        "jupiter": 9.925, "saturn": 10.656, "uranus": -17.24, "neptune": 16.11,
        "moon": 655.7, "io": 42.46, "europa": 85.23, "ganymede": 171.7, "callisto": 400.5,
        "titan": 382.7, "triton": -141.0, "pluto": -153.3, "charon": 153.3, "phobos": 7.65
    ]
}
