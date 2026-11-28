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

        let states: [(String, TimeInterval, Bool)] = [
            ("idle", 0, false),
            ("2cups", 3600, false),
            ("9cups", 9 * 1800 - 60, false),
            ("keepawake", 3600, true),
        ]
        for (name, seconds, expanded) in states {
            for scheme in [ColorScheme.light, .dark] {
                let view = BrewerView(brew: BrewController(previewRemaining: seconds), showKeepAwake: expanded)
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
