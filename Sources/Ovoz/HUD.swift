import AppKit

/// A small label near the bottom of the screen. Never takes the focus.
final class HUD {
    private let label = NSTextField(labelWithString: "")
    private let panel: NSPanel
    private var generation = 0

    init() {
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let box = NSVisualEffectView()
        box.material = .hudWindow
        box.state = .active
        box.wantsLayer = true
        box.layer?.cornerRadius = 12
        label.font = .systemFont(ofSize: 14, weight: .medium)
        box.addSubview(label)
        panel.contentView = box
    }

    func show(_ text: String, for seconds: Double? = nil) {
        generation += 1
        label.stringValue = text
        label.sizeToFit()
        let size = NSSize(width: label.frame.width + 32, height: label.frame.height + 20)
        label.setFrameOrigin(NSPoint(x: 16, y: 10))
        if let screen = NSScreen.main?.visibleFrame {
            panel.setFrame(NSRect(x: screen.midX - size.width / 2, y: screen.minY + 60, width: size.width, height: size.height), display: true)
        }
        panel.orderFrontRegardless()
        if let seconds {
            let shown = generation
            DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
                if self?.generation == shown { self?.hide() }
            }
        }
    }

    func hide() {
        generation += 1
        panel.orderOut(nil)
    }
}
