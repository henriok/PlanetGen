import Foundation
import PlanetCore

/// Brings back what was on screen at the last quit (#46): the planet being
/// edited and the star system with its file. Unsaved system changes are
/// asked about at quit, so they are not kept. The view
/// and inspector are restored by `AppNavigation`, the window frame by SwiftUI.
///
/// Stored as encoded documents in Application Support, so a format change is
/// handled by the same readers as files. Off for self-tests and benchmarks.
@MainActor
enum SessionRestore {
    static var enabled: Bool { !ProcessInfo.processInfo.environment.keys.contains { $0.hasPrefix("PLANETGEN_") } }

    private struct SystemState: Codable { var document: Data; var saved: Data; var url: URL? }

    static var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("PlanetGen/Session", isDirectory: true)
    }

    /// Called after the quit prompt: a system still dirty then was discarded with
    /// "Don't Save", so the saved version is what comes back.
    static func save(planet: PlanetModel, system: SystemModel) {
        guard enabled else { return }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try PlanetDocument(spec: planet.spec).encoded().write(to: folder.appendingPathComponent("planet.planet"), options: .atomic)
            let state = SystemState(document: try PlanetSystemDocument(system: system.savedSystem).encoded(),
                                    saved: try PlanetSystemDocument(system: system.savedSystem).encoded(),
                                    url: system.documentURL)
            try JSONEncoder().encode(state).write(to: folder.appendingPathComponent("system.json"), options: .atomic)
        } catch {
            NSLog("Session not saved: \(error)")
        }
    }

    /// Best effort: anything unreadable is skipped and the defaults stay.
    static func restore(planet: PlanetModel, system: SystemModel) {
        guard enabled else { return }
        if let data = try? Data(contentsOf: folder.appendingPathComponent("planet.planet")),
           let doc = try? PlanetDocument.decode(data), doc.spec.findings.errors.isEmpty {
            planet.restoreSession(doc.spec)
        }
        if let data = try? Data(contentsOf: folder.appendingPathComponent("system.json")),
           let state = try? JSONDecoder().decode(SystemState.self, from: data),
           let current = try? PlanetSystemDocument.decode(state.document).system,
           let saved = try? PlanetSystemDocument.decode(state.saved).system {
            system.restoreSession(current, saved: saved, url: state.url)
        }
    }
}
