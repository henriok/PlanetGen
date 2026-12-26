import AppKit
import MetalKit

/// `PLANETGEN_LIVEBENCH=<file>`: shows every view in the real window for a few
/// seconds and writes the frame rate, render scale and process CPU per view,
/// then quits (#43). Unlike the offscreen benchmark it includes the display
/// link, SwiftUI and the main thread. Used by `scripts/live-bench.sh`.
@MainActor
enum LiveBenchmark {
    static func run(nav: AppNavigation, stellar: StellarObjectModel?, output: URL, seconds: Double = 6) {
        Task { @MainActor in
            var lines: [String] = []
            try? await Task.sleep(for: .seconds(3)) // window, first frames, shaders
            // Every view, then one example of each stellar-object kind.
            var steps: [(String, () -> Void)] = AppMode.allCases.map { m in (m.rawValue, { nav.mode = m }) }
            for kind in StellarObjectKind.allCases where ProcessInfo.processInfo.environment["PLANETGEN_LIVEBENCH_KIND"].map({ $0 == "\(kind)" }) ?? true {
                guard let stellar else { continue }
                // PLANETGEN_LIVEBENCH_ALL=1: every example, with Fast off and on.
                let all = ProcessInfo.processInfo.environment["PLANETGEN_LIVEBENCH_ALL"] == "1"
                let examples = StellarObjectExample.examples(of: kind)
                for e in all ? examples : Array(examples.prefix(1)) {
                    for fast in all ? [false, true] : [stellar.fast] {
                        let label = all ? (fast ? " [fast]" : " [slow]") : ""
                        steps.append(("stellar: \(e.name)\(label)", {
                            nav.mode = .stellarObjects; stellar.fast = fast; stellar.example = e
                        }))
                    }
                }
            }
            for (name, show) in steps {
                show()
                try? await Task.sleep(for: .seconds(2)) // settle, adaptive scale finds its level
                let cpu0 = cpuSeconds(), t0 = CACurrentMediaTime()
                var fps: [Double] = []
                for _ in 0..<Int(seconds * 2) {
                    try? await Task.sleep(for: .milliseconds(500))
                    if let v = metalView() { fps.append(v.measuredFPS) }
                }
                let cpu = (cpuSeconds() - cpu0) / (CACurrentMediaTime() - t0) * 100
                let v = metalView()
                let size = v.map { "\(Int($0.drawableSize.width))x\(Int($0.drawableSize.height))" } ?? "-"
                lines.append(String(format: "%@ fps=%.0f min=%.0f scale=%.2f drawable=%@ cpu=%.0f%%",
                                    name, fps.isEmpty ? 0 : fps.reduce(0, +) / Double(fps.count),
                                    fps.min() ?? 0, v?.renderScale ?? 0, size, cpu))
            }
            // Hidden app: nothing should be drawn (AdaptiveMTKView pauses on occlusion).
            NSApp.hide(nil)
            try? await Task.sleep(for: .seconds(2))
            let cpu0 = cpuSeconds(), t0 = CACurrentMediaTime()
            try? await Task.sleep(for: .seconds(4))
            let paused = NSApp.windows.compactMap { $0.contentView.flatMap(firstMetalView) }.allSatisfy(\.isPaused)
            lines.append(String(format: "hidden paused=%@ cpu=%.0f%%", paused ? "yes" : "no",
                                (cpuSeconds() - cpu0) / (CACurrentMediaTime() - t0) * 100))
            try? lines.joined(separator: "\n").appending("\n").write(to: output, atomically: true, encoding: .utf8)
            NSApp.terminate(nil)
        }
    }

    private static func firstMetalView(_ v: NSView) -> AdaptiveMTKView? {
        if let m = v as? AdaptiveMTKView { return m }
        for s in v.subviews { if let m = firstMetalView(s) { return m } }
        return nil
    }

    private static func metalView() -> AdaptiveMTKView? {
        func find(_ v: NSView) -> AdaptiveMTKView? {
            if let m = v as? AdaptiveMTKView, !m.isHiddenOrHasHiddenAncestor { return m }
            for s in v.subviews { if let m = find(s) { return m } }
            return nil
        }
        return NSApp.windows.lazy.compactMap { $0.contentView.flatMap(find) }.first
    }

    /// User + system CPU time of this process, in seconds.
    private static func cpuSeconds() -> Double {
        var u = rusage()
        getrusage(RUSAGE_SELF, &u)
        return Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6
    }
}
