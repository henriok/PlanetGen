import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// File ▸ Open Recent for planets and systems (#46), on the system's recent
/// list (also shown in the Dock menu). Opening goes through the same path as
/// Finder and the Dock.
@MainActor
final class RecentDocuments: ObservableObject {
    static let shared = RecentDocuments()
    @Published private(set) var urls: [URL] = NSDocumentController.shared.recentDocumentURLs

    /// Self-tests, benchmarks and image renders write files too; keep them off the user's list.
    private let enabled = !ProcessInfo.processInfo.environment.keys.contains { $0.hasPrefix("PLANETGEN_") }

    func note(_ url: URL) {
        guard enabled else { return }
        NSDocumentController.shared.noteNewRecentDocumentURL(url)
        urls = NSDocumentController.shared.recentDocumentURLs
    }

    func clear() {
        NSDocumentController.shared.clearRecentDocuments(nil)
        urls = []
    }
}

struct OpenRecentMenu: View {
    @ObservedObject var recents = RecentDocuments.shared
    let open: (URL) -> Void

    var body: some View {
        Menu("Open Recent") {
            ForEach(recents.urls, id: \.self) { url in
                Button(url.deletingPathExtension().lastPathComponent) { open(url) }
            }
            if !recents.urls.isEmpty { Divider() }
            Button("Clear Menu") { recents.clear() }.disabled(recents.urls.isEmpty)
        }
    }
}

/// Planet and system files dropped on the window open like from Finder.
struct DocumentDropModifier: ViewModifier {
    let open: (URL) -> Void
    @State private var targeted = false

    func body(content: Content) -> some View {
        content
            .overlay {
                if targeted {
                    RoundedRectangle(cornerRadius: 8).strokeBorder(Color.accentColor, lineWidth: 3)
                        .padding(4).allowsHitTesting(false)
                }
            }
            .dropDestination(for: URL.self) { urls, _ in
                let docs = urls.filter { DocumentKind(url: $0) != nil }
                guard let first = docs.first else { return false }
                // One document at a time: a second would replace the first anyway.
                open(first)
                return true
            } isTargeted: { targeted = $0 }
    }
}
