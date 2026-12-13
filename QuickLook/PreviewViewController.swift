import AppKit
import PlanetCore
import PlanetRender
import QuickLookUI
import SwiftUI

/// Quick Look preview for .planet files: a rendered view of the planet next to
/// its classification and key numbers. Rendering happens offscreen with Metal,
/// the same renderer the app uses.
final class PreviewViewController: NSViewController, QLPreviewingController {
    override func loadView() { view = NSView(frame: NSRect(x: 0, y: 0, width: 900, height: 520)) }

    func preparePreviewOfFile(at url: URL) async throws {
        let doc = try PlanetDocument.decode(try Data(contentsOf: url))
        let spec = doc.spec
        let image = await MainActor.run { PlanetSnapshot.render(spec, width: 1040, height: 1040) }
        let host = NSHostingView(rootView: PlanetPreview(spec: doc.spec, image: image, fileName: url.lastPathComponent))
        host.translatesAutoresizingMaskIntoConstraints = false
        view.subviews.forEach { $0.removeFromSuperview() }
        view.addSubview(host)
        NSLayoutConstraint.activate([
            host.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.topAnchor.constraint(equalTo: view.topAnchor),
            host.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        preferredContentSize = NSSize(width: 900, height: 520)
    }
}

struct PlanetPreview: View {
    let spec: PlanetSpec
    let image: CGImage?
    let fileName: String

    var body: some View {
        HStack(spacing: 0) {
            ZStack {
                Color.black
                if let image { Image(decorative: image, scale: 2).resizable().aspectRatio(1, contentMode: .fit) }
                else { Text("Metal is not available").foregroundStyle(.secondary) }
            }
            .frame(width: 520)
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text(spec.name).font(.title2.bold())
                    Text(spec.fab.description).font(.system(.title3, design: .monospaced)).foregroundStyle(.secondary)
                    Text(spec.fab.explanation.split(separator: "\n").dropFirst().joined(separator: "\n"))
                        .font(.callout).fixedSize(horizontal: false, vertical: true)
                    Divider()
                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
                        ForEach(PlanetStats.rows(for: spec), id: \.0) { row in
                            GridRow {
                                Text(row.0).foregroundStyle(.secondary)
                                Text(row.1).monospacedDigit()
                            }
                        }
                    }
                    .font(.callout)
                    Divider()
                    Text(fileName).font(.caption).foregroundStyle(.tertiary)
                }
                .padding(20)
            }
            .frame(maxWidth: .infinity)
            .background(Color(nsColor: .windowBackgroundColor))
        }
    }
}
