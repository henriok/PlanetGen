import AppKit
import PlanetCore
import PlanetRender
import QuickLookUI
import SwiftUI

/// Quick Look preview for .planet and .planetsystem files: PlanetKit's
/// rendered snapshot next to the document's key facts (and, for a system,
/// one row per body with moons indented).
final class PreviewViewController: NSViewController, QLPreviewingController {
    override func loadView() { view = NSView(frame: NSRect(x: 0, y: 0, width: 900, height: 520)) }

    func preparePreviewOfFile(at url: URL) async throws {
        let content = try PlanetFileContent.read(from: url)
        // Planets are square; systems are seen at an angle and fill a wider frame.
        let (w, h) = if case .planet = content { (1040, 1040) } else { (1200, 800) }
        let image: CGImage?
        do {
            image = try await MainActor.run { try DocumentSnapshot.render(content, width: w, height: h, purpose: .preview) }
        } catch {
            NSLog("PlanetGen QL preview: %@", String(describing: error))
            image = nil
        }
        let host = NSHostingView(rootView: DocumentPreview(content: content, image: image, fileName: url.lastPathComponent))
        host.translatesAutoresizingMaskIntoConstraints = false
        view.subviews.forEach { $0.removeFromSuperview() }
        view.addSubview(host)
        NSLayoutConstraint.activate([
            host.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.topAnchor.constraint(equalTo: view.topAnchor),
            host.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        preferredContentSize = if case .planet = content { NSSize(width: 900, height: 520) } else { NSSize(width: 1000, height: 560) }
    }
}

struct DocumentPreview: View {
    let content: PlanetFileContent
    let image: CGImage?
    let fileName: String

    private var isPlanet: Bool { if case .planet = content { true } else { false } }

    var body: some View {
        HStack(spacing: 0) {
            ZStack {
                Color.black
                if let image {
                    Image(decorative: image, scale: 2).resizable()
                        .aspectRatio(CGFloat(image.width) / CGFloat(image.height), contentMode: .fit)
                } else {
                    Text("Metal is not available").foregroundStyle(.secondary)
                }
            }
            .frame(width: isPlanet ? 520 : 600)
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    header
                    Divider()
                    FactGrid(rows: content.facts)
                    if case .system(let s) = content, !s.bodies.isEmpty {
                        Divider()
                        Text("Bodies").font(.headline)
                        FactGrid(rows: DocumentFact.bodyList(for: s), monospacedLabels: true)
                    }
                    Divider()
                    Text(fileName).font(.caption).foregroundStyle(.tertiary)
                }
                .padding(20)
            }
            .frame(maxWidth: .infinity)
            .background(Color(nsColor: .windowBackgroundColor))
        }
    }

    static func kind(of s: PlanetSystem) -> String {
        if s.blackHole != nil { return "Black hole system" }
        if s.nebula != nil { return s.neutronStar != nil ? "Supernova remnant" : "Nebula" }
        if let ns = s.neutronStar { return ns.kind == .magnetar ? "Magnetar" : "Pulsar" + (s.bodies.isEmpty ? "" : " with planets") }
        if s.closeBinary != nil { return "Close binary" }
        if s.protoplanetaryDisk != nil { return "Young star with a protoplanetary disk" }
        if s.starWind != nil { return "Massive star" }
        if !s.comets.isEmpty { return "Star system with comets" }
        return "Star system"
    }

    @ViewBuilder private var header: some View {
        Text(content.name).font(.title2.bold())
        switch content {
        case .planet(let spec):
            Text(spec.fab.description).font(.system(.title3, design: .monospaced)).foregroundStyle(.secondary)
            Text(spec.fab.explanation.split(separator: "\n").dropFirst().joined(separator: "\n"))
                .font(.callout).fixedSize(horizontal: false, vertical: true)
        case .system(let s):
            Text(Self.kind(of: s)).font(.title3).foregroundStyle(.secondary)
        }
    }
}

struct FactGrid: View {
    let rows: [DocumentFact]
    var monospacedLabels = false

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                GridRow {
                    Text(row.label)
                        .font(monospacedLabels ? .system(.callout, design: .monospaced) : .callout)
                        .foregroundStyle(.secondary)
                    Text(row.value).monospacedDigit().fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .font(.callout)
    }
}
