import SwiftUI

// All text colours meet WCAG AAA (7:1, or 4.5:1 for large text) against the
// background they sit on, and controls meet 3:1. Backgrounds are opaque on
// purpose: the default translucent popover material changes with the
// wallpaper, which makes contrast impossible to guarantee.

/// Colours shared by both appearances (the hero card is always dark).
enum Brand {
    static let heroTop = Color(red: 0.29, green: 0.17, blue: 0.10)
    static let heroBottom = Color(red: 0.13, green: 0.08, blue: 0.05)
    static let crema = Color(red: 0.98, green: 0.86, blue: 0.68)
    static let caramel = Color(red: 0.86, green: 0.50, blue: 0.22)
    static let statusDot = Color(red: 0.30, green: 0.85, blue: 0.45)

    /// White at this opacity on the hero card is still above 7:1.
    static let heroSecondaryText = Color.white.opacity(0.92)

    static let heroGradient = LinearGradient(
        colors: [heroTop, heroBottom],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

/// Colours that change between light and dark mode.
struct Palette {
    let page: Color
    let cell: Color
    let text: Color
    let secondaryText: Color
    let destructive: Color
    let buttonFill: Color
    let buttonText: Color
    let switchOn: Color
    let switchOff: Color

    init(_ scheme: ColorScheme) {
        switchOn = Color(red: 0.16, green: 0.58, blue: 0.27)
        if scheme == .dark {
            page = Color(white: 0.07)
            cell = Color(white: 0.17)
            text = Color(white: 0.97)
            secondaryText = Color(white: 0.80)
            destructive = Color(red: 1.0, green: 0.66, blue: 0.64)
            buttonFill = Color(red: 0.93, green: 0.64, blue: 0.36)
            buttonText = Color(red: 0.14, green: 0.07, blue: 0.03)
            switchOff = Color(white: 0.48)
        } else {
            page = Color(white: 0.95)
            cell = .white
            text = Color(white: 0.08)
            secondaryText = Color(white: 0.30)
            destructive = Color(red: 0.64, green: 0.05, blue: 0.05)
            buttonFill = Color(red: 0.47, green: 0.21, blue: 0.05)
            buttonText = .white
            switchOff = Color(white: 0.52)
        }
    }
}

/// Rounded "inset grouped" cell, like iOS Settings.
struct CellBackground: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Palette(scheme).cell)
            )
    }
}

extension View {
    func cell() -> some View { modifier(CellBackground()) }
}

/// Full-width capsule button.
struct PrimaryCapsuleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PrimaryCapsule(configuration: configuration)
    }

    private struct PrimaryCapsule: View {
        let configuration: Configuration
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.colorScheme) private var scheme

        var body: some View {
            let palette = Palette(scheme)
            configuration.label
                .font(.system(.body, design: .rounded).weight(.semibold))
                .foregroundStyle(palette.buttonText)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Capsule(style: .continuous).fill(palette.buttonFill))
                .shadow(color: palette.buttonFill.opacity(isEnabled ? 0.3 : 0), radius: 6, y: 3)
                .opacity(isEnabled ? 1 : 0.4)
                .scaleEffect(configuration.isPressed ? 0.97 : 1)
                .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
        }
    }
}

/// Plain full-width row button for cells.
struct RowButtonStyle: ButtonStyle {
    let tint: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// iOS-style switch.
struct PillSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        PillSwitch(configuration: configuration)
    }

    private struct PillSwitch: View {
        let configuration: Configuration
        @Environment(\.colorScheme) private var scheme

        var body: some View {
            let palette = Palette(scheme)
            HStack {
                configuration.label
                Spacer()
                Capsule(style: .continuous)
                    .fill(configuration.isOn ? palette.switchOn : palette.switchOff)
                    .frame(width: 38, height: 22)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle()
                            .fill(.white)
                            .shadow(color: .black.opacity(0.2), radius: 1.5, y: 1)
                            .padding(2)
                    }
                    .animation(.spring(response: 0.25, dampingFraction: 0.75), value: configuration.isOn)
                    .onTapGesture { configuration.isOn.toggle() }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityValue(configuration.isOn ? "On" : "Off")
        }
    }
}
