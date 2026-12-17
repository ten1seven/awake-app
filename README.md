# Awake

**[Download the latest release](https://github.com/ten1seven/awake-app/releases/latest/download/Awake.zip)** · [Website](https://ten1seven.github.io/awake-app/)

A tiny macOS menu bar app that turns `/usr/bin/caffeinate` on and off.

- **One click**: left-click the eye to toggle. Open (`eye.fill`) keeps the Mac and its display awake; closed (`eye.slash`) lets them sleep as usual. Awake starts On when it launches.
- **Right-click menu** (or Control-click): Launch at Login, Check for Updates…, the version, and Quit.
- **Notifications**: "Wide awake" or "Drifting off" each time it changes, however it changed. Each one replaces the last.
- **Never stuck awake**: Awake runs `caffeinate -di -w <its own pid>`, so caffeinate exits when Awake does, even after a crash or force-quit.
- **Updates**: Sparkle checks the appcast on the website once a day and installs updates signed with the project's key. When a background check finds one, the right-click menu shows Install Awake x.y.z….

AppKit, macOS 13+, universal (Apple silicon and Intel). The only dependency is [Sparkle](https://sparkle-project.org) for updates.

## Install

Download `Awake.zip` from the [latest release](https://github.com/ten1seven/awake-app/releases/latest), unzip it, drag Awake to Applications and open it. It's signed with a Developer ID and notarized by Apple.

## Build and run

The Xcode project is generated from `project.yml` with [XcodeGen](https://github.com/yonaskolb/XcodeGen) and isn't checked in. After you edit `project.yml` or add files, run it again:

```bash
xcodegen generate
open Awake.xcodeproj
```

`scripts/package.sh` builds a Release copy into `dist/` and zips it, signed with the Apple Development certificate, for local installs. Debug builds and copies run from DerivedData never update themselves.

## Releasing

`scripts/release.sh 1.0.1` bumps the version in `project.yml` (and commits it), builds a universal Release, signs it with Developer ID and hardened runtime (Sparkle's helpers inside out, then the app), notarizes and staples it, checks it with Gatekeeper, and signs the zip for Sparkle. It needs the Developer ID certificate, the `notarytool-profile` notary credential and the Sparkle key (keychain account `awake`) on this Mac. `--dry-run` builds and signs the current version without notarizing or committing.

Then add an `<item>` to `docs/appcast.xml` with the printed `edSignature` and `length`, tag the version, upload `build/release/Awake.zip` to a GitHub release with that tag, and push `main`, in that order so the appcast never points at a missing zip. The website (`docs/`, on GitHub Pages) reads the newest version from the appcast. `swift scripts/render-og.swift` re-renders its social preview image.

The Sparkle private key lives only in this Mac's login keychain. Back it up (`generate_keys --account awake -x key.txt`, from `build/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin`) and keep it somewhere safe: without it, installed copies can't be updated.

## App icon

`scripts/make-icon.swift` draws the icon and writes every size into `Awake/Assets.xcassets/AppIcon.appiconset`. The eye is drawn by hand because SF Symbols can't be used in app icons. After editing the script, run:

```bash
swift scripts/make-icon.swift Awake/Assets.xcassets/AppIcon.appiconset
```

## Layout

- `Awake/AwakeApp.swift`: the status item (left-click toggles, right-click or Control-click shows the menu) and the app delegate (stops caffeinate on quit)
- `Awake/CaffeinateController.swift`: starts and stops the one `caffeinate -di -w <pid>` process
- `Awake/Notifier.swift`: posts the On/Off notifications
- `Awake/Updater.swift`: Sparkle, with gentle reminders for a background app
- `Awake/NotchbarBridge.swift`: publishes the On/Off state to Notchbar if it's installed, and tells Ohm, its desktop pet, when to have a coffee
- `docs/`: the GitHub Pages site and `appcast.xml`

## Check it's working

```bash
pmset -g assertions | grep -i caffeinate
```

```bash
pgrep -fl caffeinate
```
