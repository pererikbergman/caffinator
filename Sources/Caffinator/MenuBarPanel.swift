import AppKit

/// The popover that `MenuBarExtra` shows under the menu bar icon.
enum MenuBarPanel {
    /// Puts the popover away, as if the menu bar icon had been clicked.
    ///
    /// Closing or hiding the window directly leaves `MenuBarExtra` thinking it
    /// is still open, so the next click on the icon does nothing. Clicking our
    /// own status item keeps it in step.
    @MainActor
    static func dismiss() {
        let statusButton = NSApp.windows
            .filter { $0.className.contains("StatusBarWindow") }
            .lazy
            .compactMap { firstButton(in: $0.contentView) }
            .first
        if let statusButton {
            statusButton.performClick(nil)
        } else {
            NSApp.keyWindow?.close()
        }
    }

    private static func firstButton(in view: NSView?) -> NSButton? {
        guard let view else { return nil }
        if let button = view as? NSButton { return button }
        return view.subviews.lazy.compactMap { firstButton(in: $0) }.first
    }
}
