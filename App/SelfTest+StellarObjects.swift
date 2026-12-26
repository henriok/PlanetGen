import CoreGraphics
import Foundation
import ImageIO
import Metal
import PlanetCore
import PlanetRender

/// PlanetKit 0.23–0.28: neutron stars, close binaries, nebulae, young disks,
/// massive stars and comets.
extension SelfTest {
    @MainActor
    static func stellarObjectChecks(device: MTLDevice, outputDir: URL, report: inout String) throws {
        func mean(_ image: CGImage) -> Double {
            let w = image.width, h = image.height
            var px = [UInt8](repeating: 0, count: w * h * 4)
            let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            var sum = 0.0
            for i in 0..<(w * h) { sum += 0.2126 * Double(px[i * 4]) + 0.7152 * Double(px[i * 4 + 1]) + 0.0722 * Double(px[i * 4 + 2]) }
            return sum / Double(w * h)
        }
        func save(_ image: CGImage, _ name: String) {
            let safe = name.filter { $0.isLetter || $0.isNumber }
            guard let d = CGImageDestinationCreateWithURL(outputDir.appendingPathComponent("stellar-\(safe).png") as CFURL,
                                                          "public.png" as CFString, 1, nil) else { return }
            CGImageDestinationAddImage(d, image, nil)
            CGImageDestinationFinalize(d)
        }

        let ns = try NeutronStarRenderer(device: device)
        let cb = try CloseBinaryRenderer(device: device)
        let neb = try NebulaRenderer(device: device)
        let ppd = try ProtoplanetaryDiskRenderer(device: device)
        for e in StellarObjectExample.all {
            let s = e.system
            let image: CGImage
            switch e.kind {
            case .neutronStar:
                if s.neutronStar == nil { report += "\(e.name) has no neutron star\n"; continue }
                ns.apply(s); image = try ns.capture(width: 320, height: 200)
            case .closeBinary:
                if s.closeBinary == nil { report += "\(e.name) has no close binary\n"; continue }
                cb.apply(s); image = try cb.capture(width: 320, height: 200)
            case .nebula:
                if s.nebula == nil { report += "\(e.name) has no nebula\n"; continue }
                neb.apply(s); image = try neb.capture(width: 320, height: 200)
            case .youngStar:
                if s.protoplanetaryDisk == nil { report += "\(e.name) has no disk\n"; continue }
                ppd.apply(s); image = try ppd.capture(width: 320, height: 200)
            }
            save(image, e.name)
            if mean(image) < 0.5 { report += "\(e.name) renders black\n" }
            if PlanetSystemDocument(system: s).version != 4 { report += "\(e.name) is not a version 4 file\n" }
        }

        // "Fast" puts every ray-marched close-up on battery quality (#43, PlanetKit 0.31).
        let model = StellarObjectModel()
        if !StellarObjectExample.all.filter({ $0.kind != .closeBinary }).allSatisfy({ e in
            model.example = e; return model.hasFastOption
        }) { report += "Fast option missing on a ray-marched close-up\n" }

        // Comets and winds are drawn by the system view itself.
        let comets = SystemSample.solWithComets.system
        if comets.comets.count != 3 { report += "Sol with comets has \(comets.comets.count) comets\n" }
        if PlanetSystemDocument(system: SystemSample.sol.system).version == 4 { report += "Plain Sol became version 4\n" }
        for sample in [SystemSample.betelgeuseSupergiant, .wr104, .etaCarinae] where sample.system.starWind == nil {
            report += "\(sample.rawValue) has no star wind\n"
        }
    }
}
