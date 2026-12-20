import AppKit

/// Menu bar icon: the glass carafe from the popover's coffee machine, with its
/// lid, handle and shine. Drawn as a template image so it follows the menu
/// bar's light/dark appearance.
enum BrewerIcon {
    static let size = NSSize(width: 18, height: 18)

    /// `fill` is the carafe level from the brew session, 0 to 1.
    static func image(fill: Double, brewing: Bool) -> NSImage {
        let image = NSImage(size: size, flipped: true) { _ in
            NSColor.black.set()

            // Lid
            NSBezierPath(roundedRect: NSRect(x: 6.5, y: 0.75, width: 8.5, height: 1.75),
                         xRadius: 0.875, yRadius: 0.875).fill()

            // Glass body: rounded shoulders, straight sides, rounded bottom
            let body = NSBezierPath()
            body.move(to: NSPoint(x: 7.5, y: 3.5))
            body.line(to: NSPoint(x: 14, y: 3.5))
            body.curve(to: NSPoint(x: 16.75, y: 7), controlPoint1: NSPoint(x: 16.25, y: 3.5),
                       controlPoint2: NSPoint(x: 16.75, y: 5))
            body.line(to: NSPoint(x: 16.75, y: 15))
            body.curve(to: NSPoint(x: 15.25, y: 16.75), controlPoint1: NSPoint(x: 16.75, y: 16),
                       controlPoint2: NSPoint(x: 16.25, y: 16.75))
            body.line(to: NSPoint(x: 6.25, y: 16.75))
            body.curve(to: NSPoint(x: 4.75, y: 15), controlPoint1: NSPoint(x: 5.25, y: 16.75),
                       controlPoint2: NSPoint(x: 4.75, y: 16))
            body.line(to: NSPoint(x: 4.75, y: 7))
            body.curve(to: NSPoint(x: 7.5, y: 3.5), controlPoint1: NSPoint(x: 4.75, y: 5),
                       controlPoint2: NSPoint(x: 5.25, y: 3.5))
            body.close()
            body.lineWidth = 1.2

            // Coffee, filling up from the bottom with the cups. At 18 pt a low
            // level is invisible, so show at least 30%.
            let level = 13.25 * max(0.3, CGFloat(fill))
            let coffee = NSRect(x: 4.5, y: 16.75 - level, width: 12.5, height: level)
            if brewing {
                NSGraphicsContext.saveGraphicsState()
                body.addClip()
                coffee.fill()
                NSGraphicsContext.restoreGraphicsState()
            }
            body.stroke()

            // Handle on the left
            let handle = NSBezierPath(roundedRect: NSRect(x: 1, y: 6, width: 3.75, height: 7.5),
                                      xRadius: 1.75, yRadius: 1.75)
            handle.lineWidth = 1.2
            handle.stroke()

            // Glass shine: a line on the empty glass, cut out of the coffee
            let shine = NSBezierPath()
            shine.move(to: NSPoint(x: 7, y: 8.5))
            shine.line(to: NSPoint(x: 7, y: 14))
            shine.lineWidth = 1
            shine.lineCapStyle = .round
            shine.stroke()
            if brewing {
                NSGraphicsContext.saveGraphicsState()
                coffee.clip()
                NSGraphicsContext.current?.compositingOperation = .clear
                shine.stroke()
                NSGraphicsContext.restoreGraphicsState()
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
