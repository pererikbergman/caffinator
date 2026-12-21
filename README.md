<p align="center">
  <img src="Resources/AppIcon.png" width="160" alt="Caffinator app icon: a white filter coffee machine on an espresso-brown background">
</p>

# Caffinator ☕

A small macOS menu bar app that keeps your Mac awake, one cup of coffee at a time.

Caffinator puts a friendly face on Apple's built-in `caffeinate` tool. Each cup you brew buys
30 minutes of being awake. Two cups is an hour, four cups is two hours. When the coffee runs out,
your Mac is free to nap again.

<p align="center">
  <img src="docs/screenshots/brewing-light.png" width="300" alt="Caffinator brewing in light mode, with one hour left">
  &nbsp;
  <img src="docs/screenshots/brewing-dark.png" width="300" alt="Caffinator brewing in dark mode, with one hour left">
</p>

## Features

- **Lives in the menu bar.** The icon is a coffee carafe that fills up while it's brewing. No Dock icon.
- **Brew a cup, get 30 minutes.** Each press adds 30 minutes on top of what's left, up to 8 hours.
- **Countdown at a glance.** Shows how much caffeine is left and the time it runs out.
- **Choose what stays awake.** Display, system idle sleep, hard disk, system sleep while
  plugged in, or "user active". Each one maps to a `caffeinate` flag, and your choice is saved.
- **Keep brewing with the lid closed**, if you turn it on. Plugged in, your Mac stays awake with
  the lid closed until the coffee runs out. On battery it sleeps after 15 minutes, unless you
  turn that limit off (after a warning). Asks for your admin password once per brew.
- **Cleans up after itself.** `caffeinate` stops when the time is up, when you pour it out, and
  when the app quits, even if it crashes or is force-killed.
- **Accessible.** All text meets WCAG AAA contrast (7:1) in light and dark mode, and the controls
  have VoiceOver labels.
- **Launch at login**, if you want it.

<p align="center">
  <img src="docs/screenshots/keep-awake.png" width="300" alt="The Keep Awake section, with a switch for each caffeinate flag">
  &nbsp;
  <img src="docs/screenshots/lid-closed.png" width="300" alt="The Lid Closed section with Stay Awake on and the Battery Limit off, and the Thermal and Bag Warning below it">
</p>

## Requirements

- macOS 13 Ventura or later
- Xcode or the Xcode command line tools (`xcode-select --install`), for Swift 5.9 or later

## Install

### Download

1. Download `Caffinator-0.3.0.zip` from the
   [latest release](https://github.com/pererikbergman/caffinator/releases/latest).
2. Double-click the zip to unpack it.
3. Drag **Caffinator.app** into your **Applications** folder.
4. Open it. The carafe shows up in your menu bar. There is no Dock icon and no window.

The app is universal: it runs on Apple Silicon and Intel Macs with macOS 13 or later.

Releases are signed with a Developer ID and notarised by Apple, so macOS opens them without
a warning. (0.2.0 and older were only ad-hoc signed: to open one of those, allow it once in
**System Settings → Privacy & Security → Open Anyway**.)

**Verifying the download (optional).** Each release includes a SHA-256 checksum. In the folder
where you downloaded both files:

```sh
shasum -a 256 -c Caffinator-0.3.0.zip.sha256
```

If you'd rather not trust a binary at all, build it yourself from source. It takes a few
seconds, and a locally built app is not blocked by Gatekeeper.

To check the signature and notarisation of the app you installed:

```sh
spctl --assess --verbose=2 /Applications/Caffinator.app
# accepted
# source=Notarized Developer ID
```

### Build from source

```sh
git clone https://github.com/pererikbergman/caffinator.git
cd caffinator
scripts/build-app.sh --install    # builds and copies it to /Applications
open /Applications/Caffinator.app
```

### Uninstall

Quit Caffinator from its menu, then delete `/Applications/Caffinator.app`. If you turned on
**Launch at Login**, turn it off first, or remove it in **System Settings → General → Login Items**.

## Usage

Click the coffee carafe in the menu bar.

| Control | What it does |
|---|---|
| **Brew a Cup** | Adds 30 minutes. Keeps going up to 8 hours ("Carafe Is Full"). |
| **Keep Awake** | Opens the list of things to keep awake. At least one has to stay on. |
| **Lid Closed** | Opens the lid options: **Stay Awake** with the lid closed, and the **Battery Limit**. |
| **Pour It All Out** | Stops right away. Your Mac can sleep again. |
| **Launch at Login** | Starts Caffinator when you log in. |
| **Quit Caffinator** | Quits the app and stops `caffeinate`. |

### Keep Awake options

| Option | Flag | Effect |
|---|---|---|
| Display | `-d` | Keeps the screen from sleeping |
| System Idle Sleep | `-i` | Keeps the Mac from sleeping when nobody is using it |
| Hard Disk | `-m` | Keeps disks from idling |
| System Sleep | `-s` | Keeps the Mac from sleeping at all, only while plugged in |
| Declare User Active | `-u` | Acts as if someone is using the Mac |

The default is **Display** and **System Idle Sleep**. See `man caffeinate` for the details.

## How it works

Brewing runs:

```sh
/usr/bin/caffeinate <flags> -t <seconds left> -w <Caffinator's pid>
```

- `-t` makes `caffeinate` stop by itself when the time is up.
- `-w` makes it stop when Caffinator exits, however it exits, so it never keeps your Mac awake
  on its own.
- Adding a cup or changing a flag replaces the running process with a new one that has the new
  settings and the time that is left.

You can see the active process with `pgrep -fl caffeinate`, and what it is holding with
`pmset -g assertions`.

### With the lid closed

No `caffeinate` flag keeps a Mac awake with its lid closed, so **Lid Closed → Stay Awake** uses
`pmset -a disablesleep 1` instead. That setting is system-wide and needs root, so when a brew
starts Caffinator asks for your admin password and starts a small script as root. The script:

- turns `disablesleep` on, and back off when the coffee runs out, when you pour it out or turn
  Stay Awake off, and when Caffinator quits, crashes or is force-killed (it watches the app's
  pid, like `caffeinate -w`);
- takes its orders from a file Caffinator writes in `~/Library/Application Support/Caffinator/`.
  The script itself is passed inline, never read from a file, and it only understands "hold"
  and "sleep" plus an end time, so the file can't make it run anything else;
- runs `pmset sleepnow` when Caffinator says the battery limit is up.

Caffinator checks the lid and the power source every second while brewing. With the lid
closed on battery for 15 minutes (and the Battery Limit on), it lets the Mac sleep. Plugging in
lifts the limit; unplugging with the lid closed starts the 15 minutes from then.

If the Mac restarts mid-brew, nothing is left to turn `disablesleep` back off. Caffinator looks
for this when it starts and offers to fix it. To check or fix it by hand:

```sh
pmset -g | grep SleepDisabled      # 1 means sleep is disabled
sudo pmset -a disablesleep 0       # let the Mac sleep again
```

## Project layout

```
Package.swift                      Swift package, macOS 13+
Sources/Caffinator/
  CaffinatorApp.swift              App entry point and the MenuBarExtra
  BrewSession.swift                The rules: cups, time left, carafe fill (no clock, no I/O)
  KeepAwakeSettings.swift          The Keep Awake flags: rules, order and saving
  KeepAwake+Display.swift          Titles and icons for each flag
  CaffeinateRunner.swift           The seam to caffeinate, and the real Process adapter
  BrewClock.swift                  The seam to time: SystemClock and ManualClock
  BrewController.swift             Runs a brew session on a CaffeinateRunner and a BrewClock
  LidWatch.swift                   The lid rules: 15 minutes on battery, and the lid switches
  MachineSensor.swift              The seam to the lid and the power source (IOKit)
  SleepGuard.swift                 The seam to pmset disablesleep, and the root script
  LoginItem.swift                  The seam to launch at login (SMAppService)
  BrewerView.swift                 The popover
  MenuBarWindowFit.swift           Shrinks the menu bar window to fit the popover
  MenuBarPanel.swift               Puts the popover away, as a click on the menu bar icon would
  CoffeeMachine.swift              The coffee machine drawing
  BrewerIcon.swift                 The menu bar icon (template image)
  Theme.swift                      Colours and the iOS-style controls
  Snapshot.swift                   Renders the popover to PNGs for design review (fixed clock,
                                   no caffeinate, default settings)
Tests/CaffinatorTests/             Swift Testing tests (swift test)
GLOSSARY.md                        Domain terms: cup, brew session, reading, …
scripts/build-app.sh               Builds and signs Caffinator.app (universal); notarises
                                   --release builds signed with a Developer ID
scripts/notarise-release.sh        Replaces a GitHub release's zip with a notarised local build
scripts/make-icon.py               Turns the icon artwork into AppIcon.png and AppIcon.icns
Resources/                         App icon: source artwork, 1024 px master and .icns
VERSION                            The app version, used by the build script
docs/screenshots/                  Images used in this README
```

## Development

```sh
swift build                        # debug build
swift test                         # run the tests
.build/debug/Caffinator            # run without bundling (shows in the menu bar)
scripts/build-app.sh               # release build as Caffinator.app
scripts/build-app.sh --release     # also zip it with a checksum into dist/
```

`build-app.sh` signs with a *Developer ID Application* certificate when the keychain has one
(hardened runtime and secure timestamp), otherwise ad-hoc. A `--release` build signed with a
Developer ID is also notarised and stapled, using the `notarytool` keychain profile
`caffinator-notary` (`NOTARY_PROFILE` to change it). Create it once with
`xcrun notarytool store-credentials caffinator-notary --apple-id <email> --team-id <team>`
and an app-specific password.

### Making a release

Releases are built by GitHub Actions (`.github/workflows/release.yml`).

1. Bump the number in `VERSION`, commit and push.
2. Tag that commit with the same version and push the tag:
   ```sh
   git tag -a v$(cat VERSION) -m "Caffinator $(cat VERSION)"
   git push origin v$(cat VERSION)
   ```
3. The workflow builds the universal app on a macOS runner, checks the tag matches `VERSION`,
   verifies the signature, and publishes the release with the zip and its checksum. The release
   notes come from `.github/release-notes.md`, followed by a list of the changes since the
   last release.
4. CI has no signing certificate (it stays off GitHub, since the repo is public), so its zip
   is ad-hoc signed. Replace it with a notarised build from a Mac with the Developer ID
   certificate:
   ```sh
   git checkout v$(cat VERSION)
   scripts/notarise-release.sh
   git checkout main
   ```
   The script checks the checkout matches the tag, builds, notarises and staples the app,
   uploads the zip and checksum over the CI ones and updates the SHA-256 in the notes.

For a test build without releasing, run the **Release** workflow by hand from the Actions tab.
The zip is attached to the run as an artifact.

To check the design without clicking through the menu bar, render the popover in several
states, in light and dark mode:

```sh
.build/debug/Caffinator --snapshot /path/to/output-folder
```

The app icon artwork is `Resources/AppIcon-source.png`. After replacing it, run
`python3 scripts/make-icon.py` (needs Pillow) to cut it to the macOS icon shape and rebuild
`AppIcon.icns`.

All colours live in `Palette` and `Brand` in `Theme.swift`. If you change one, check that text
still has at least 7:1 contrast against its background.

## License

MIT. See [LICENSE](LICENSE).
