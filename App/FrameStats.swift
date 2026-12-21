import Combine
import Foundation
import SwiftUI

/// Per-view render statistics (frame rate, camera distance, …), polled a few
/// times a second. Kept out of the big view models on purpose: publishing on
/// those invalidates the whole window (sidebar, inspector, toolbar), and a full
/// relayout every quarter second starved the main-thread Metal draw.
/// Only the small overlays that show these values observe this object.
@MainActor
final class FrameStats: ObservableObject {
    @Published private(set) var fps = 0.0
    /// View-specific numbers (patches, altitude, distance); keys are chosen by the owner.
    @Published private(set) var values: [String: Double] = [:]

    /// Publishes only when a value changes visibly, so an idle view costs nothing.
    func update(fps newFPS: Double, _ newValues: [String: Double] = [:]) {
        if abs(newFPS.rounded() - fps.rounded()) >= 1 { fps = newFPS }
        let changed = newValues.contains { k, v in
            guard let old = values[k] else { return true }
            return abs(v - old) > max(abs(old) * 1e-3, 1e-6)
        }
        if changed { values.merge(newValues) { $1 } }
    }

    subscript(_ key: String) -> Double { values[key] ?? 0 }
}

/// Small monospaced readout over a Metal view; only it redraws when the stats change.
struct StatsLabel: View {
    @ObservedObject var stats: FrameStats
    let text: (FrameStats) -> String

    var body: some View {
        Text(text(stats))
            .font(.system(.caption, design: .monospaced))
            .padding(6)
            .background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 5))
            .foregroundStyle(.white)
            .padding(10)
            .allowsHitTesting(false)
    }
}

/// Inspector row whose value comes from `FrameStats`; only the row redraws.
struct StatsValue: View {
    let title: String
    @ObservedObject var stats: FrameStats
    let value: (FrameStats) -> String

    init(_ title: String, stats: FrameStats, value: @escaping (FrameStats) -> String) {
        self.title = title
        self.stats = stats
        self.value = value
    }

    var body: some View { InspectorValue(title, value(stats)) }
}
