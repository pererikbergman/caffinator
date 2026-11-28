import ServiceManagement
import SwiftUI

struct BrewerView: View {
    @ObservedObject var brew: BrewController
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var showKeepAwake: Bool
    @Environment(\.colorScheme) private var scheme

    init(brew: BrewController, showKeepAwake: Bool = false) {
        self.brew = brew
        _showKeepAwake = State(initialValue: showKeepAwake)
    }

    private var palette: Palette { Palette(scheme) }

    var body: some View {
        VStack(spacing: 12) {
            hero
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
            settingsCell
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
                // Shrinks while Keep Awake is open so the popover fits small screens.
                .frame(height: showKeepAwake ? 84 : 150)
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
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { showKeepAwake.toggle() }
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

    private func setLaunchAtLogin(_ on: Bool) {
        do {
            if on {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            // Registration can fail for unsigned or moved builds; the switch
            // reflects the real state either way.
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }
}
