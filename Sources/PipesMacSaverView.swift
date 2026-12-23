import AppKit
import SceneKit
import ScreenSaver

/// The class macOS loads. Its Objective-C name must match NSPrincipalClass in Info.plist.
@objc(PipesMacSaverView)
final class PipesMacSaverView: ScreenSaverView {
    private var sceneView: SCNView?
    private var pipes: PipeScene?
    private var engine: PipeEngine?
    private var lastFrame: TimeInterval = 0

    override init?(frame: NSRect, isPreview: Bool) {
        super.init(frame: frame, isPreview: isPreview)
        setUp()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setUp()
    }

    private func setUp() {
        animationTimeInterval = 1.0 / 60.0
        // Recent macOS versions don't always call stopAnimation, which would leave the
        // pipes running unseen. This notice is sent when the screensaver is dismissed.
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(willStop), name: Notification.Name("com.apple.screensaver.willstop"), object: nil)
        // Options may be changed from another copy of this view, even in another process.
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(optionsChanged), name: Preferences.changed, object: nil)
    }

    @objc private func optionsChanged() {
        if engine != nil { rebuild() }
    }

    deinit { DistributedNotificationCenter.default().removeObserver(self) }

    @objc private func willStop() {
        // The small preview in System Settings should keep running.
        guard bounds.width > 500 else { return }
        if isAnimating { stopAnimation() } else { tearDown() }
    }

    override func startAnimation() {
        super.startAnimation()
        rebuild()
    }

    override func stopAnimation() {
        super.stopAnimation()
        tearDown()
    }

    override func draw(_ rect: NSRect) {
        NSColor.black.setFill()
        rect.fill()
    }

    override func animateOneFrame() {
        guard let engine = engine else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let dt = min(now - lastFrame, 0.05)
        lastFrame = now
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0
        engine.step(dt)
        SCNTransaction.commit()
    }

    private func rebuild() {
        tearDown()
        guard bounds.width > 0, bounds.height > 0 else { return }
        let settings = Preferences.load()
        let pipes = PipeScene(thickness: settings.thickness, shininess: settings.shininess)
        let view = SCNView(frame: bounds)
        view.autoresizingMask = [.width, .height]
        view.backgroundColor = .black
        view.antialiasingMode = .multisampling4X
        view.scene = pipes.scene
        view.pointOfView = pipes.cameraNode
        addSubview(view)
        self.pipes = pipes
        sceneView = view
        engine = PipeEngine(settings: settings, colors: PipeScene.palette.count,
                            aspect: Double(bounds.width / bounds.height), canvas: pipes)
        lastFrame = ProcessInfo.processInfo.systemUptime
    }

    private func tearDown() {
        engine = nil
        sceneView?.scene = nil
        sceneView?.removeFromSuperview()
        sceneView = nil
        pipes = nil
    }

    override var hasConfigureSheet: Bool { true }
    override var configureSheet: NSWindow? { OptionsSheet.shared.prepare() }
}
