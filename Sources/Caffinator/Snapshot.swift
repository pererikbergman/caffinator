import AppKit
import SwiftUI

/// `Caffinator --snapshot <dir>` renders the popover in a few states to PNGs
/// and exits. Used to review the design without clicking the menu bar.
enum Snapshot {
    @MainActor
    static func renderIfRequested() {
        let args = CommandLine.arguments
        guard let index = args.firstIndex(of: "--snapshot"), index + 1 < args.count else { return }
        let dir = URL(fileURLWithPath: args[index + 1], isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        // (name, cups brewed, minutes since brewing, Keep Awake open)
        let states: [(String, Int, Double, Bool)] = [
            ("idle", 0, 0, false),
            ("2cups", 2, 0, false),
            ("9cups", 9, 1, false),
            ("keepawake", 2, 0, true),
        ]
        let now = Date()
        for (name, cups, minutesAgo, expanded) in states {
            var session = BrewSession()
            for _ in 0..<cups { session.brew(at: now.addingTimeInterval(-minutesAgo * 60)) }
            for scheme in [ColorScheme.light, .dark] {
                let view = BrewerView(brew: BrewController(preview: session), showKeepAwake: expanded)
                    .environment(\.colorScheme, scheme)
                let renderer = ImageRenderer(content: view)
                renderer.scale = 2
                guard let tiff = renderer.nsImage?.tiffRepresentation,
                      let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])
                else { continue }
                let file = dir.appendingPathComponent("\(name)-\(scheme == .dark ? "dark" : "light").png")
                try? png.write(to: file)
            }
        }
        exit(0)
    }
}
