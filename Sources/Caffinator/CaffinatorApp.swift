import SwiftUI

@main
struct CaffinatorApp: App {
    @StateObject private var brew: BrewController

    init() {
        Snapshot.renderIfRequested()
        let brew = BrewController()
        _brew = StateObject(wrappedValue: brew)
        // Give a lid guard left by a crashed run time to restore sleep by
        // itself, then look for sleep left disabled (e.g. after a restart).
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
            brew.checkForLeftoverSleep()
        }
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
