import AppKit
import SwiftUI

extension View {
    /// Keeps the menu bar window as tall as this view, with its top edge fixed
    /// under the menu bar.
    ///
    /// `MenuBarExtra`'s window grows when its content grows but never shrinks:
    /// pouring out or folding Keep Awake left the content centred in a window
    /// that was too tall.
    func fitsMenuBarWindow() -> some View {
        modifier(MenuBarWindowFit())
    }
}

private struct MenuBarWindowFit: ViewModifier {
    func body(content: Content) -> some View {
        content.background(
            GeometryReader { proxy in
                WindowHeightSetter(height: proxy.size.height)
            }
        )
    }
}

private struct WindowHeightSetter: NSViewRepresentable {
    let height: CGFloat

    func makeNSView(context: Context) -> SizingView { SizingView() }

    func updateNSView(_ view: SizingView, context: Context) {
        view.contentHeight = height
    }

    final class SizingView: NSView {
        var contentHeight: CGFloat = 0 {
            didSet { if contentHeight != oldValue { fitWindow() } }
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            fitWindow()
        }

        private func fitWindow() {
            guard let window, contentHeight > 0 else { return }
            let content = NSRect(x: 0, y: 0, width: window.frame.width, height: contentHeight.rounded(.up))
            let target = window.frameRect(forContentRect: content).height
            guard abs(window.frame.height - target) >= 0.5 else { return }
            var frame = window.frame
            frame.origin.y += frame.height - target // keep the top edge in place
            frame.size.height = target
            window.setFrame(frame, display: true)
        }
    }
}
