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

- **Lives in the menu bar.** The icon is a filter coffee brewer. Its carafe fills up while it's brewing. No Dock icon.
- **Brew a cup, get 30 minutes.** Each press adds 30 minutes on top of what's left, up to 8 hours.
- **Countdown at a glance.** Shows how much caffeine is left and the time it runs out.
- **Choose what stays awake.** Display, system idle sleep, hard disk, system sleep while
  plugged in, or "user active". Each one maps to a `caffeinate` flag, and your choice is saved.
- **Cleans up after itself.** `caffeinate` stops when the time is up, when you pour it out, and
  when the app quits, even if it crashes or is force-killed.
- **Accessible.** All text meets WCAG AAA contrast (7:1) in light and dark mode, and the controls
  have VoiceOver labels.
- **Launch at login**, if you want it.

<p align="center">
  <img src="docs/screenshots/keep-awake.png" width="300" alt="The Keep Awake section, with a switch for each caffeinate flag">
</p>

## Requirements

- macOS 13 Ventura or later
- Xcode or the Xcode command line tools (`xcode-select --install`), for Swift 5.9 or later

## Install

```sh
git clone <this repo> caffinator
cd caffinator
scripts/build-app.sh
cp -R Caffinator.app /Applications/
open /Applications/Caffinator.app
```

`scripts/build-app.sh --install` copies the app to `~/Applications` instead.

The app is ad-hoc signed, not notarised. If macOS refuses to open a copy that was downloaded
rather than built locally, right-click it and choose **Open**.

## Usage

Click the coffee brewer in the menu bar.

| Control | What it does |
|---|---|
| **Brew a Cup** | Adds 30 minutes. Keeps going up to 8 hours ("Carafe Is Full"). |
| **Keep Awake** | Opens the list of things to keep awake. At least one has to stay on. |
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

## Project layout

```
Package.swift                      Swift package, macOS 13+
Sources/Caffinator/
  CaffinatorApp.swift              App entry point and the MenuBarExtra
  BrewController.swift             Session state, timer and the caffeinate process
  BrewerView.swift                 The popover
  CoffeeMachine.swift              The coffee machine drawing
  BrewerIcon.swift                 The menu bar icon (template image)
  Theme.swift                      Colours and the iOS-style controls
  Snapshot.swift                   Renders the popover to PNGs for design review
scripts/build-app.sh               Builds and signs Caffinator.app
docs/screenshots/                  Images used in this README
```

## Development

```sh
swift build                        # debug build
.build/debug/Caffinator            # run without bundling (shows in the menu bar)
scripts/build-app.sh               # release build as Caffinator.app
```

To check the design without clicking through the menu bar, render the popover in several
states, in light and dark mode:

```sh
.build/debug/Caffinator --snapshot /path/to/output-folder
```

All colours live in `Palette` and `Brand` in `Theme.swift`. If you change one, check that text
still has at least 7:1 contrast against its background.

## License

MIT. See [LICENSE](LICENSE).
