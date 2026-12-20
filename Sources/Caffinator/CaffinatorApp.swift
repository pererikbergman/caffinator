import SwiftUI

@main
struct CaffinatorApp: App {
    @StateObject private var brew = BrewController()

    init() {
        Snapshot.renderIfRequested()
    }

    var body: some Scene {
        MenuBarExtra {
            BrewerView(brew: brew)
                .fitsMenuBarWindow()
        } label: {
            Image(nsImage: BrewerIcon.image(fill: brew.reading.carafeFill, brewing: brew.reading.isBrewing))
        }
        .menuBarExtraStyle(.window)
    }
}
