import AppKit

/// The menu bar icon: a speech bubble with a sound wave in it.
enum StatusIcon {
    case idle, recording, working

    var image: NSImage {
        let image = NSImage(size: NSSize(width: 20, height: 18), flipped: false) { _ in
            draw()
            return true
        }
        // A template follows the menu bar's color; recording keeps its red.
        image.isTemplate = self != .recording
        image.accessibilityDescription = "Ovoz"
        return image
    }

    private func draw() {
        let bubble = NSBezierPath(roundedRect: NSRect(x: 1.75, y: 4.25, width: 16.5, height: 12), xRadius: 4.5, yRadius: 4.5)
        let tail = NSBezierPath()
        tail.move(to: NSPoint(x: 5, y: 5))
        tail.line(to: NSPoint(x: 5, y: 0.75))
        tail.line(to: NSPoint(x: 10, y: 5))
        tail.close()

        (self == .recording ? NSColor.systemRed : .black).set()
        tail.fill()
        if self == .idle {
            bubble.lineWidth = 1.5
            bubble.stroke()
        } else {
            bubble.fill()
            // Filled bubble: the wave is cut out of it.
            NSGraphicsContext.current?.compositingOperation = .destinationOut
        }

        let heights: [CGFloat] = self == .working ? [2, 2, 2, 2] : [3, 7, 5, 2.5]
        for (i, height) in heights.enumerated() {
            let bar = NSRect(x: 5.1 + CGFloat(i) * 2.7, y: 10.25 - height / 2, width: 1.7, height: height)
            NSBezierPath(roundedRect: bar, xRadius: 0.85, yRadius: 0.85).fill()
        }
    }
}
