import AppKit

/// Menu bar icon: a small filter carafe. Drawn as a template image so it
/// follows the menu bar's light/dark appearance.
enum BrewerIcon {
    /// `fill` is the carafe level from the brew session, 0 to 1.
    static func image(fill: Double, brewing: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.set()

            // Carafe
            let carafe = NSBezierPath(
                roundedRect: NSRect(x: 4.5, y: 1.5, width: 9, height: 7),
                xRadius: 2, yRadius: 2
            )
            carafe.lineWidth = 1.2

            if brewing {
                // At 18 pt a low level is invisible, so show at least 30%.
                let fraction = max(0.3, CGFloat(fill))
                NSGraphicsContext.saveGraphicsState()
                carafe.addClip()
                NSRect(x: 4, y: 1, width: 10, height: 7 * fraction).fill()
                NSGraphicsContext.restoreGraphicsState()
            }
            carafe.stroke()

            // Filter funnel
            let funnel = NSBezierPath()
            funnel.move(to: NSPoint(x: 2.5, y: 16))
            funnel.line(to: NSPoint(x: 15.5, y: 16))
            funnel.line(to: NSPoint(x: 10.5, y: 9.5))
            funnel.line(to: NSPoint(x: 7.5, y: 9.5))
            funnel.close()
            funnel.lineWidth = 1.2
            funnel.stroke()

            // A drip falling from the funnel while brewing
            if brewing {
                NSBezierPath(ovalIn: NSRect(x: 8.25, y: 7.5, width: 1.5, height: 1.5)).fill()
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
