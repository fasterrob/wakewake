# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

WakeWake is a macOS menu bar app (Swift, AppKit + SwiftUI) that wraps `pmset -a disablesleep 0|1` and `caffeinate -d`. User-facing UI strings are in Thai.

## Build & run

There is no Xcode project and no Swift package: `scripts/build.sh` compiles `Sources/WakeWake/*.swift` directly with `swiftc` and assembles the `.app` bundle in `build/` (Info.plist and icon come from `Resources/`). There are no tests and no linter.

```sh
./scripts/build.sh            # build build/WakeWake.app
./scripts/build.sh --install  # build, replace /Applications/WakeWake.app, relaunch
```

- Always relaunch through `--install` (it opens the app via Finder). Starting the app with `open` from a terminal makes macOS attribute it to the terminal, so the admin password dialog shows "iTerm" instead of "WakeWake".
- `main.swift` holds top-level code, so any new source file just needs to live in `Sources/WakeWake/`.
- The icon is rendered by `scripts/make_icon.swift` only if `Resources/AppIcon.icns` is missing.
- Bundle id `local.wakewake` is what the login item is registered under; changing it makes macOS treat it as a new app.

## Architecture

- **`WakeState`** is the single source of truth, shared by every UI surface: main window (`MainWindowView`), menu bar panel (`PopoverView`), right-click menu, and the menu bar icon. `AppDelegate` subscribes to `objectWillChange` to update the icon and resize the panel.
- **`refresh()` reads real system state** rather than trusting stored flags: `pmset -g` (SleepDisabled), `sudo -n -l` (permission), `SMAppService.mainApp.status` (login item). Call it after any action and whenever a UI surface opens, since state can change outside the app.
- **caffeinate** is a child `Process` started with `-w <our pid>`, so it dies with the app; it is not persisted.
- **Privilege model**: "Grant Permission" installs `/etc/sudoers.d/wakewake` (checked with `visudo -cf` first) allowing exactly `/usr/bin/pmset -a disablesleep 0` and `... 1` without a password. With the rule present, actions run `sudo -n pmset ...`; otherwise they fall back to an AppleScript `with administrator privileges` prompt (`runAsAdmin` in `Shell.swift`). If you change the pmset invocation, update the sudoers rule text, the `sudo -n -l` permission check, and the call site together, because sudo matches the arguments exactly.
- **Menu bar panel** is a custom borderless, non-activating `NSPanel` (`MenuBarPanel`), deliberately not `NSPopover`. NSPopover sat too far below the bar and its transient behavior swallowed clicks. These details make the panel work, so keep them if you refactor:
  - left click toggles the panel and right/ctrl-click shows an `NSMenu` (attached to the status item only temporarily);
  - a global mouse monitor plus `windowDidResignKey` close the panel when the user clicks elsewhere;
  - `lastPanelClose` (0.3s guard) keeps the mouse-up of a click on the icon from reopening the panel that mouse-down just closed.
- **Activation policy** is `.accessory` (menu bar only). It switches to `.regular` while the main window is open, and back when the window closes.
- **Launch at login** uses `SMAppService.mainApp`. On first run the app registers itself automatically, guarded by the UserDefaults key `didSetupLoginItem`. When launched as a login item (Apple Event check in `AppDelegate`), it skips showing the main window.

## Workflow

`main` is protected (enforced for admins): no direct pushes. Every change goes issue → branch (`feat|fix|chore|docs|refactor/<issue#>-<name>`) → PR with `Closes #N`. Release steps (bump `Resources/Info.plist`, tag `vX.Y.Z`, `gh release create` with a `ditto` zip) are in `CONTRIBUTING.md`. Builds are ad-hoc signed and not notarized.
