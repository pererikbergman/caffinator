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
        } label: {
            Image(nsImage: BrewerIcon.image(cups: brew.cups, brewing: brew.isBrewing))
        }
        .menuBarExtraStyle(.window)
    }
}
