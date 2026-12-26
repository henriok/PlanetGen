import AppKit
import MetalKit
import QuartzCore

/// Base for every Metal view in the app (#43). Keeps a steady frame rate on
/// slower Macs by rendering below the screen's resolution when frames run
/// long, and going back to full resolution once there is headroom:
///
/// - The drawable is `bounds × backing scale × renderScale`; the window
///   compositor scales it up. Picking and hover use `bounds`, so they are
///   unaffected.
/// - Every half second the measured frame rate is checked: below
///   `lowFPS` (40, a margin over the 30 fps target) the scale drops a step
///   (to `minScale`); above `highFPS` for two checks in a row it rises a step.
/// - Frame rate is capped at 60 fps: the scenes gain little from 120 Hz and
///   it halves the GPU load on ProMotion displays.
///
/// - Nothing is drawn while the window is not visible (minimised, hidden
///   or fully covered).
///
/// `UserDefaults` key `render.adaptiveResolution` (default on) turns it off.
class AdaptiveMTKView: MTKView {
    static let defaultsKey = "render.adaptiveResolution"
    static let maxFPS = 60
    static let lowFPS = 40.0, highFPS = 56.0
    static let minScale = 0.5, step = 0.125

    private(set) var renderScale = 1.0
    private var frames = 0
    private var windowStart = CACurrentMediaTime()
    private var goodWindows = 0
    /// Last measured frame rate (for the stats overlay and tests).
    private(set) var measuredFPS = 0.0

    var adaptive: Bool { UserDefaults.standard.object(forKey: Self.defaultsKey) as? Bool ?? true }

    override init(frame: CGRect, device: MTLDevice?) {
        super.init(frame: frame, device: device)
        autoResizeDrawable = false
    }

    required init(coder: NSCoder) {
        super.init(coder: coder)
        autoResizeDrawable = false
    }

    override var preferredFramesPerSecond: Int {
        get { super.preferredFramesPerSecond }
        set { super.preferredFramesPerSecond = min(newValue, Self.maxFPS) }
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        applyDrawableSize()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        applyDrawableSize()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        applyDrawableSize()
        if let o = occlusionObserver { NotificationCenter.default.removeObserver(o); occlusionObserver = nil }
        guard let window else { return }
        occlusionObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didChangeOcclusionStateNotification, object: window, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.updatePaused() } }
        updatePaused()
    }

    /// No frames while the window is minimised, hidden or fully covered.
    private var occlusionObserver: NSObjectProtocol?
    private func updatePaused() {
        let visible = window?.occlusionState.contains(.visible) ?? false
        if isPaused == visible { isPaused = !visible }
    }

    /// What the view shows, read by VoiceOver (a picture of the planet, system, star or example).
    var describe: (() -> String)?
    override func isAccessibilityElement() -> Bool { true }
    // Tab reaches the view (keyboard camera); a focus ring shows it has the keys.
    override var canBecomeKeyView: Bool { true }
    override var focusRingMaskBounds: NSRect { bounds }
    override func drawFocusRingMask() { bounds.insetBy(dx: 2, dy: 2).fill() }
    override func accessibilityRole() -> NSAccessibility.Role? { .image }
    override func accessibilityLabel() -> String? { describe?() }

    /// Keyboard camera (#47): arrow keys orbit as a 20-point drag, + and − zoom.
    /// Subclasses route these to their camera; the default ignores them.
    func keyboardDrag(dx: Double, dy: Double) -> Bool { false }
    func keyboardZoom(_ factor: Double) -> Bool { false }

    override func keyDown(with event: NSEvent) {
        let step = event.modifierFlags.contains(.shift) ? 60.0 : 20.0
        let handled: Bool
        switch event.keyCode {
        case 123: handled = keyboardDrag(dx: -step, dy: 0)
        case 124: handled = keyboardDrag(dx: step, dy: 0)
        case 126: handled = keyboardDrag(dx: 0, dy: -step)
        case 125: handled = keyboardDrag(dx: 0, dy: step)
        default:
            switch event.charactersIgnoringModifiers {
            case "+", "=": handled = keyboardZoom(1 / 1.2)
            case "-", "_": handled = keyboardZoom(1.2)
            default: handled = false
            }
        }
        if !handled { super.keyDown(with: event) }
    }

    override func draw() {
        super.draw()
        noteFrame()
    }

    private func applyDrawableSize() {
        let backing = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        let s = backing * (adaptive ? renderScale : 1)
        let size = CGSize(width: max(1, (bounds.width * s).rounded()), height: max(1, (bounds.height * s).rounded()))
        if drawableSize != size { drawableSize = size }
    }

    private func noteFrame() {
        frames += 1
        let now = CACurrentMediaTime()
        let dt = now - windowStart
        guard dt >= 0.5 else { return }
        measuredFPS = Double(frames) / dt
        frames = 0
        windowStart = now
        // A long gap (view hidden, app in the background, a modal panel) is not a slow frame.
        guard dt < 2, adaptive else { goodWindows = 0; return }
        var next = renderScale
        if measuredFPS < Self.lowFPS, renderScale > Self.minScale {
            next = max(Self.minScale, renderScale - Self.step)
            goodWindows = 0
        } else if measuredFPS > Self.highFPS, renderScale < 1 {
            goodWindows += 1
            if goodWindows >= 2 { next = min(1, renderScale + Self.step); goodWindows = 0 }
        } else {
            goodWindows = 0
        }
        if next != renderScale {
            renderScale = next
            applyDrawableSize()
        }
    }
}
