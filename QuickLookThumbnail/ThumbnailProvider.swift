import AppKit
import PlanetCore
import PlanetRender
import QuickLookThumbnailing

/// Finder thumbnails for .planet and .planetsystem files, rendered by
/// PlanetKit's `DocumentSnapshot` on black.
final class ThumbnailProvider: QLThumbnailProvider {
    override func provideThumbnail(for request: QLFileThumbnailRequest, _ handler: @escaping (QLThumbnailReply?, Error?) -> Void) {
        let size = request.maximumSize
        let content: PlanetFileContent
        do { content = try PlanetFileContent.read(from: request.fileURL) } catch {
            NSLog("PlanetGen QL thumbnail: %@", String(describing: error))
            handler(nil, error); return
        }
        // Planets are square; a system is drawn in a 3:2 frame inside the icon.
        let isPlanet = if case .planet = content { true } else { false }
        let box = isPlanet ? size : CGSize(width: size.width, height: size.width * 2 / 3)
        let w = max(Int(box.width * request.scale), 64), h = max(Int(box.height * request.scale), 64)
        nonisolated(unsafe) let reply = handler
        Task {
            do {
                // Only the render needs the main actor; Quick Look calls the
                // drawing block on its own queue, so build the reply outside it.
                let image = try await MainActor.run {
                    try DocumentSnapshot.render(content, width: w, height: h, purpose: .thumbnail)
                }
                reply(Self.reply(drawing: image, in: box), nil)
            } catch {
                NSLog("PlanetGen QL thumbnail: %@", String(describing: error))
                reply(nil, error)
            }
        }
    }

    private nonisolated static func reply(drawing image: CGImage, in box: CGSize) -> QLThumbnailReply {
        QLThumbnailReply(contextSize: box) { ctx in
            ctx.setFillColor(.black)
            ctx.fill(CGRect(origin: .zero, size: box))
            ctx.draw(image, in: CGRect(origin: .zero, size: box))
            return true
        }
    }
}
