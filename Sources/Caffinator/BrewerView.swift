import AppKit
import SwiftUI

struct BrewerView: View {
    @ObservedObject var brew: BrewController
    private let loginItem: LoginItem
    @State private var launchAtLogin: Bool
    @State private var showKeepAwake: Bool
    @State private var showLid: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.openURL) private var openURL

    static let buyMeACoffeeURL = URL(string: "https://buymeacoffee.com/bergmanr")!

    init(
        brew: BrewController,
        loginItem: LoginItem = SystemLoginItem(),
        showKeepAwake: Bool = false,
        showLid: Bool = false
    ) {
        self.brew = brew
        self.loginItem = loginItem
        _launchAtLogin = State(initialValue: loginItem.isEnabled)
        _showKeepAwake = State(initialValue: showKeepAwake)
        _showLid = State(initialValue: showLid)
    }

    private var palette: Palette { Palette(scheme) }

    var body: some View {
        VStack(spacing: 12) {
            hero
            if brew.sleepLeftover {
                leftoverBanner
            }
            if let problem = brew.problem {
                Label(problem, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(.footnote, design: .rounded).weight(.medium))
                    .foregroundStyle(palette.destructive)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)
            }
            Button {
                brew.brewCup()
            } label: {
                Label(brew.reading.canBrewMore ? "Brew a Cup" : "Carafe Is Full", systemImage: "cup.and.saucer.fill")
            }
            .buttonStyle(PrimaryCapsuleStyle())
            .disabled(!brew.reading.canBrewMore)

            keepAwakeCell
            lidCell
            // Hidden while the Keep Awake list is open, so the popover still
            // fits a small screen; the Lid Closed row then says "No limit".
            if brew.lid.isEnabled && !brew.lid.batteryLimitOn && !showKeepAwake {
                ThermalWarning(palette: palette)
            }
            settingsCell
            supportCell
        }
        .padding(14)
        .frame(width: 300)
        .foregroundStyle(palette.text)
        .background(palette.page)
    }

    // MARK: - Hero card

    private var hero: some View {
        VStack(spacing: 10) {
            HStack {
                statusPill
                Spacer()
                if let endDate = brew.reading.endDate {
                    Text("Until \(endDate.formatted(date: .omitted, time: .shortened))")
                        .font(.system(.caption, design: .rounded).weight(.medium))
                        .foregroundStyle(Brand.heroSecondaryText)
                }
            }

            CoffeeMachine(fill: brew.reading.carafeFill, brewing: brew.reading.isBrewing)
                // Shrinks while a list is open so the popover fits small screens.
                .frame(height: showKeepAwake || showLid ? 84 : 150)
                .padding(.vertical, 4)
                .accessibilityHidden(true)

            VStack(spacing: 2) {
                Text(brew.reading.timeLeftText)
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
                Text(brew.reading.isBrewing ? "of caffeine left" : "Your Mac is free to nap")
                    .font(.system(.subheadline, design: .rounded).weight(.medium))
                    .foregroundStyle(Brand.crema)
            }

            Text(brew.reading.quip)
                .font(.system(.footnote, design: .rounded))
                .foregroundStyle(Brand.heroSecondaryText)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Brand.heroGradient)
        )
        .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
    }

    private var statusPill: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(brew.reading.isBrewing ? Brand.statusDot : Color.white.opacity(0.5))
                .frame(width: 7, height: 7)
            Text(brew.reading.isBrewing ? "Brewing" : "Idle")
                .font(.system(.caption, design: .rounded).weight(.semibold))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Capsule().fill(.white.opacity(0.14)))
    }


    // MARK: - Keep Awake flags

    private var keepAwakeSummary: String {
        let on = brew.keepAwake.ordered
        if on.count == KeepAwake.allCases.count { return "Everything" }
        return on.map(\.shortTitle).joined(separator: ", ")
    }

    private var keepAwakeCell: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                    showKeepAwake.toggle()
                    if showKeepAwake { showLid = false }
                }
            } label: {
                HStack(spacing: 8) {
                    Label("Keep Awake", systemImage: "bolt.fill")
                    Spacer()
                    Text(keepAwakeSummary)
                        .foregroundStyle(palette.secondaryText)
                        .lineLimit(1)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.secondaryText)
                        .rotationEffect(.degrees(showKeepAwake ? 90 : 0))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
            }
            .buttonStyle(RowButtonStyle(tint: palette.text))
            .accessibilityValue(keepAwakeSummary)
            .accessibilityHint(showKeepAwake ? "Hides the sleep options" : "Shows the sleep options")

            if showKeepAwake {
                ForEach(KeepAwake.allCases) { option in
                    Divider().padding(.leading, 14)
                    keepAwakeRow(option)
                }
            }
        }
        .font(.system(.body, design: .rounded))
        .cell()
    }

    private func keepAwakeRow(_ option: KeepAwake) -> some View {
        let isOn = brew.keepAwake.isOn(option)
        let isLastOn = !brew.keepAwake.canTurnOff(option)
        return Toggle(isOn: Binding(
            get: { isOn },
            set: { brew.setKeepAwake(option, $0) }
        )) {
            Label {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text(option.title)
                        Text(option.flag)
                            .font(.system(.caption, design: .monospaced).weight(.medium))
                            .foregroundStyle(palette.secondaryText)
                            .accessibilityHidden(true)
                    }
                    Text(option.detail)
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(palette.secondaryText)
                        .lineLimit(1)
                }
            } icon: {
                Image(systemName: option.symbol)
                    .frame(width: 20)
            }
        }
        .toggleStyle(PillSwitchStyle())
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .disabled(isLastOn)
        .help(isLastOn ? "At least one option has to stay on" : "")
    }

    // MARK: - Lid closed

    private var lidDetail: String {
        guard brew.lid.isEnabled else { return "Keep brewing with the lid closed" }
        switch brew.lidMode {
        case .off: return "Asks for your password when you brew"
        case .asking: return "Waiting for your password…"
        case .on: return "Awake with the lid closed"
        }
    }

    private var batteryDetail: String {
        brew.lid.batteryLimitOn
            ? "Sleep after \(Int(LidWatch.batteryLimit / 60)) min on battery"
            : "No limit on battery"
    }

    private var lidNoLimit: Bool { brew.lid.isEnabled && !brew.lid.batteryLimitOn }

    private var lidSummary: String {
        guard brew.lid.isEnabled else { return "Off" }
        return brew.lid.batteryLimitOn ? "On" : "No limit"
    }

    private var lidCell: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                    showLid.toggle()
                    if showLid { showKeepAwake = false }
                }
            } label: {
                HStack(spacing: 8) {
                    Label("Lid Closed", systemImage: "laptopcomputer")
                    Spacer()
                    if lidNoLimit {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(palette.destructive)
                            .accessibilityHidden(true)
                    }
                    Text(lidSummary)
                        .foregroundStyle(lidNoLimit ? palette.destructive : palette.secondaryText)
                        .lineLimit(1)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.secondaryText)
                        .rotationEffect(.degrees(showLid ? 90 : 0))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
            }
            .buttonStyle(RowButtonStyle(tint: palette.text))
            .accessibilityValue(lidNoLimit ? "On, no battery limit" : lidSummary)
            .accessibilityHint(showLid ? "Hides the lid options" : "Shows the lid options")

            if showLid {
                Divider().padding(.leading, 14)
                Toggle(isOn: Binding(get: { brew.lid.isEnabled }, set: { brew.setLidEnabled($0) })) {
                    detailLabel("Stay Awake", detail: lidDetail, symbol: "sun.max")
                }
                .toggleStyle(PillSwitchStyle())
                .padding(.horizontal, 14)
                .padding(.vertical, 7)

                if brew.lid.isEnabled {
                    Divider().padding(.leading, 14)
                    Toggle(isOn: Binding(get: { brew.lid.batteryLimitOn }, set: setBatteryLimit)) {
                        detailLabel("Battery Limit", detail: batteryDetail, symbol: "battery.25")
                    }
                    .toggleStyle(PillSwitchStyle())
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                }
            }
        }
        .font(.system(.body, design: .rounded))
        .cell()
    }

    private func detailLabel(_ title: String, detail: String, symbol: String) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                Text(detail)
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)
            }
        } icon: {
            Image(systemName: symbol)
                .frame(width: 20)
        }
    }

    /// Turning the limit back on is instant; turning it off needs the
    /// warning confirmed first.
    private func setBatteryLimit(_ on: Bool) {
        if on || ThermalWarning.confirmTurningOffLimit() {
            brew.setBatteryLimit(on)
        }
    }

    private var leftoverBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(palette.destructive)
            VStack(alignment: .leading, spacing: 6) {
                Text("Your Mac can't sleep")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                Text("Sleep is still off from an earlier lid-closed brew that didn't finish.")
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Let It Sleep Again") { brew.restoreSleep() }
                    .font(.system(.footnote, design: .rounded).weight(.semibold))
                    .buttonStyle(RowButtonStyle(tint: palette.destructive))
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cell()
    }

    // MARK: - Settings

    private var settingsCell: some View {
        VStack(spacing: 0) {
            if brew.reading.isBrewing {
                Button {
                    brew.pourOutAll()
                } label: {
                    Label("Pour It All Out", systemImage: "drop.fill")
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                }
                .buttonStyle(RowButtonStyle(tint: palette.destructive))
                Divider().padding(.leading, 14)
            }

            Toggle(isOn: Binding(get: { launchAtLogin }, set: { setLaunchAtLogin($0) })) {
                Label("Launch at Login", systemImage: "power")
            }
            .toggleStyle(PillSwitchStyle())
            .padding(.horizontal, 14)
            .padding(.vertical, 9)

            Divider().padding(.leading, 14)

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Label("Quit Caffinator", systemImage: "xmark.circle")
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
            }
            .buttonStyle(RowButtonStyle(tint: palette.secondaryText))
        }
        .font(.system(.body, design: .rounded))
        .cell()
    }

    // MARK: - Support

    private var supportCell: some View {
        Button {
            openURL(Self.buyMeACoffeeURL)
            // The browser takes over, so put the popover away.
            MenuBarPanel.dismiss()
        } label: {
            Group {
                if let badge = BuyMeACoffeeBadge.image {
                    Image(nsImage: badge)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                } else {
                    Text("Buy me a coffee")
                        .font(.system(.body, design: .rounded).weight(.semibold))
                        .foregroundStyle(.black)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, maxHeight: 44)
            .background {
                if let yellow = BuyMeACoffeeBadge.yellow {
                    Image(nsImage: yellow).resizable()
                } else {
                    BuyMeACoffeeBadge.fallbackYellow
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(RowButtonStyle(tint: .black))
        .accessibilityLabel("Buy Me a Coffee")
        .accessibilityHint("Opens buymeacoffee.com in your browser")
        .help("buymeacoffee.com/bergmanr")
    }

    private func setLaunchAtLogin(_ on: Bool) {
        // Registration can fail for unsigned or moved builds; the switch
        // reflects the real state either way.
        try? loginItem.setEnabled(on)
        launchAtLogin = loginItem.isEnabled
    }
}

/// The official "Buy me a coffee" button artwork from buymeacoffee.com.
enum BuyMeACoffeeBadge {
    /// The artwork without its rounded, soft edge, so it sits seamlessly on
    /// the full-width yellow button.
    static let image: NSImage? = {
        guard let badge = loadBadge(),
              let cg = badge.cgImage(forProposedRect: nil, context: nil, hints: nil)
        else { return nil }
        let inset = 12
        let rect = CGRect(x: inset, y: inset, width: cg.width - 2 * inset, height: cg.height - 2 * inset)
        guard let trimmed = cg.cropping(to: rect) else { return badge }
        return NSImage(cgImage: trimmed, size: NSSize(width: trimmed.width, height: trimmed.height))
    }()

    /// A pixel of the badge's own yellow. Stretched behind the badge, it is
    /// drawn the same way as the artwork, so the two blend without a seam.
    static let yellow: NSImage? = {
        guard let image,
              let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil),
              let pixel = cg.cropping(to: CGRect(x: 4, y: cg.height / 2, width: 1, height: 1))
        else { return nil }
        return NSImage(cgImage: pixel, size: NSSize(width: 1, height: 1))
    }()

    static let fallbackYellow = Color(.sRGB, red: 1, green: 221 / 255, blue: 0)

    /// The official artwork from buymeacoffee.com: in the app bundle, or next
    /// to the sources when run from `swift build`.
    private static func loadBadge() -> NSImage? {
        if let url = Bundle.main.url(forResource: "BuyMeACoffee", withExtension: "png") {
            return NSImage(contentsOf: url)
        }
        let source = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources/BuyMeACoffee.png")
        return NSImage(contentsOf: source)
    }
}

/// The Thermal and Bag Warning: a card in the popover while the battery limit
/// is off, and the confirmation before turning it off.
struct ThermalWarning: View {
    let palette: Palette

    static let title = "Thermal and Bag Warning"
    static let message = "Your Mac stays awake on battery with the lid closed until the coffee "
        + "runs out. Keep it out of backpacks and sleeves while brewing: it can overheat "
        + "and drain the battery."

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle")
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(Self.title)
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                Text(Self.message)
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 12)
        .padding(.leading, 16)
        .padding(.trailing, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.cell)
        .overlay(alignment: .leading) {
            Rectangle().fill(palette.destructive).frame(width: 4)
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    /// Asks before turning the battery limit off. Keeping the limit is the
    /// default button.
    @MainActor
    static func confirmTurningOffLimit() -> Bool {
        let alert = NSAlert()
        alert.alertStyle = .critical
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "Keep the Limit")
        alert.addButton(withTitle: "Turn Off the Limit")
        alert.buttons[1].hasDestructiveAction = true
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal() == .alertSecondButtonReturn
    }
}
