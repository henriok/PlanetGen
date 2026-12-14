import AppKit
import PlanetCore
import QuickLookThumbnailing

/// Finder thumbnails for .planet files: the rendered planet on black.
final class ThumbnailProvider: QLThumbnailProvider {
    override func provideThumbnail(for request: QLFileThumbnailRequest, _ handler: @escaping (QLThumbnailReply?, Error?) -> Void) {
        // Quick Look calls this off the main thread and waits for the handler;
        // render synchronously here.
        let size = request.maximumSize
        let side = Int(max(size.width, size.height) * request.scale)
        do {
            let doc = try PlanetDocument.decode(try Data(contentsOf: request.fileURL))
            let spec = doc.spec, px = max(side, 64)
            let image = Thread.isMainThread
                ? MainActor.assumeIsolated { PlanetSnapshot.render(spec, width: px, height: px) }
                : DispatchQueue.main.sync { MainActor.assumeIsolated { PlanetSnapshot.render(spec, width: px, height: px) } }
            guard let image else {
                handler(nil, nil); return
            }
            handler(QLThumbnailReply(contextSize: size) { ctx in
                ctx.setFillColor(.black)
                ctx.fill(CGRect(origin: .zero, size: size))
                ctx.draw(image, in: CGRect(origin: .zero, size: size))
                return true
            }, nil)
        } catch {
            NSLog("PlanetGen QL thumbnail: %@", String(describing: error))
            handler(nil, error)
        }
    }
}
