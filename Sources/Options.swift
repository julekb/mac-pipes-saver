import AppKit
import ScreenSaver

enum Preferences {
    private static let store = ScreenSaverDefaults(forModuleWithName: "local.pipes-mac-saver")

    static let changed = Notification.Name("local.pipes-mac-saver.optionsChanged")

    static func load() -> Settings {
        var s = Settings()
        guard let d = store else { return s }
        d.synchronize() // pick up changes saved by another process
        if d.object(forKey: "speed") != nil { s.speed = min(40, max(1, d.double(forKey: "speed"))) }
        if d.object(forKey: "count") != nil { s.count = min(8, max(1, d.integer(forKey: "count"))) }
        if d.object(forKey: "thickness") != nil { s.thickness = min(0.3, max(0.12, d.double(forKey: "thickness"))) }
        if d.object(forKey: "shininess") != nil { s.shininess = min(1, max(0, d.double(forKey: "shininess"))) }
        s.joints = JointStyle(rawValue: d.integer(forKey: "joints")) ?? .mixed
        return s
    }

    static func save(_ s: Settings) {
        guard let d = store else { return }
        d.set(s.speed, forKey: "speed")
        d.set(s.count, forKey: "count")
        d.set(s.thickness, forKey: "thickness")
        d.set(s.shininess, forKey: "shininess")
        d.set(s.joints.rawValue, forKey: "joints")
        d.synchronize()
        DistributedNotificationCenter.default().postNotificationName(
            changed, object: nil, userInfo: nil, deliverImmediately: true)
    }
}

/// The window behind the Options button in System Settings.
@MainActor
final class OptionsSheet: NSObject {
    /// Shared, so it outlives the view that opened it. macOS may discard that view while
    /// the window is still open, and buttons don't keep their target alive.
    static let shared = OptionsSheet()

    private let speed = NSSlider(value: 14, minValue: 1, maxValue: 40, target: nil, action: nil)
    private let count = NSSlider(value: 3, minValue: 1, maxValue: 8, target: nil, action: nil)
    private let thickness = NSSlider(value: 0.2, minValue: 0.12, maxValue: 0.3, target: nil, action: nil)
    private let shininess = NSSlider(value: 0.6, minValue: 0, maxValue: 1, target: nil, action: nil)
    private let joints = NSPopUpButton(frame: .zero, pullsDown: false)
    private lazy var window = makeWindow()

    func prepare() -> NSWindow {
        let window = self.window
        show(Preferences.load())
        return window
    }

    private func show(_ s: Settings) {
        speed.doubleValue = s.speed
        count.integerValue = s.count
        thickness.doubleValue = s.thickness
        shininess.doubleValue = s.shininess
        joints.selectItem(at: s.joints.rawValue)
    }

    private func makeWindow() -> NSWindow {
        count.numberOfTickMarks = 8
        count.allowsTickMarkValuesOnly = true
        joints.addItems(withTitles: ["Mixed", "Smooth bends", "Round"]) // same order as JointStyle
        for slider in [speed, count, thickness, shininess] {
            slider.widthAnchor.constraint(equalToConstant: 220).isActive = true
        }

        let grid = NSGridView(views: [
            [NSTextField(labelWithString: "Speed:"), speed],
            [NSTextField(labelWithString: "Pipes at once:"), count],
            [NSTextField(labelWithString: "Thickness:"), thickness],
            [NSTextField(labelWithString: "Shininess:"), shininess],
            [NSTextField(labelWithString: "Joints:"), joints]
        ])
        grid.column(at: 0).xPlacement = .trailing
        grid.rowSpacing = 12

        let reset = NSButton(title: "Defaults", target: self, action: #selector(resetToDefaults))
        let cancel = NSButton(title: "Cancel", target: self, action: #selector(cancel(_:)))
        cancel.keyEquivalent = "\u{1b}"
        let ok = NSButton(title: "OK", target: self, action: #selector(save(_:)))
        ok.keyEquivalent = "\r"
        let buttons = NSStackView(views: [reset, cancel, ok])

        let stack = NSStackView(views: [grid, buttons])
        stack.orientation = .vertical
        stack.alignment = .trailing
        stack.spacing = 20
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)

        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 380, height: 230),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = stack
        window.setContentSize(stack.fittingSize)
        return window
    }

    @objc private func resetToDefaults() { show(Settings()) }

    @objc private func save(_ sender: Any?) {
        var s = Settings()
        s.speed = speed.doubleValue
        s.count = count.integerValue
        s.thickness = thickness.doubleValue
        s.shininess = shininess.doubleValue
        s.joints = JointStyle(rawValue: joints.indexOfSelectedItem) ?? .mixed
        Preferences.save(s)
        close()
    }

    @objc private func cancel(_ sender: Any?) { close() }

    private func close() {
        if let parent = window.sheetParent { parent.endSheet(window) } else { NSApp.endSheet(window) }
        window.orderOut(nil)
    }
}
