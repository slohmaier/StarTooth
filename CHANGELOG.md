# Changelog

Format based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [1.2.0] - 2026-12-21

### Added
- Starting StarTooth again while it is already running opens the tray menu of the running
  instance instead of exiting silently.

### Fixed
- Connecting a Classic device disables its services before enabling them again, waits until
  Windows reports the link as connected, and reports a failure when the device does not answer
  instead of showing a false success.
- Serial-port (SPP) devices such as braille displays are woken by opening their outgoing COM
  port, because enabling the SPP service alone does not bring the link up.

## [1.1.2] - 2026-12-05

### Changed
- New icon: the star is now an outline around the Bluetooth rune instead of a filled shape with
  the rune cut out, so the rune itself is light rather than taking the frame colour. The star sits
  larger and no longer touches the rune.
- The small icon sizes (16-48 px) come from a second drawing with a bolder rune, because the two
  counters of the B collapse into speckles at those sizes.

### Fixed
- The star path had the two upper side points counted twice, which made the mark look like a
  rounded kite rather than a five-pointed star.

## [1.1.1] - 2026-12-04

### Fixed
- The installer installs for all users again, like the releases before 1.1.0 and the package
  manager entry expect, so it replaces an existing copy instead of adding a second one beside it.
- A copy left behind by 1.1.0 (current user only) is detected and removed before installing. If it
  cannot be removed, the installer stops and says so instead of leaving two copies behind.
- A running StarTooth is detected, closed normally if it reacts and force-closed if not, and the
  installer waits until the process is actually gone before touching its files.

## [1.1.0] - 2026-12-04

### Added
- The tray tooltip names the connected device ("StarTooth – OpenFit by Shokz connected"), so the
  state is readable without opening the menu.
- The menu distinguishes "nothing paired" from "Bluetooth is turned off" and "no Bluetooth adapter",
  and offers to open the Bluetooth settings when the radio is off.
- "Help and release notes" plus the running version at the bottom of the menu.
- A native ARM64 build; the installer carries it alongside the x64 build and picks the matching one.

### Changed
- New app icon in the shared slohmaier.com style: the white-bordered navy tile with the star and
  the Bluetooth rune inside. Tray, taskbar, window titles and the installer all show the same mark.
- The installer installs per user, so there is no administrator prompt. Start Menu entry, desktop
  shortcut and autostart entry all belong to the signed-in user.
- A second launch exits instead of adding a second tray icon.
- A connection attempt that toggles at least one of a device's services now reports success, even
  when Windows refuses another profile of the same device.
- Notifications are attributed to StarTooth instead of an anonymous host.

### Fixed
- Bluetooth LE devices no longer leak a system object on every refresh, and the links StarTooth
  keeps alive are released when it exits.
- The menu no longer rebuilds itself and allocates a new font every fifteen seconds when nothing
  changed.
- StarTooth starts even when its data folder cannot be created (read-only or redirected profile).

### Notes
- If 1.0.0 was installed for all users, uninstall it once before installing this version: the
  install scope changed from per-machine to per-user.

## [1.0.0] - 2026-08-19

First stable release. The connect path (`BluetoothSetServiceState`) still awaits a test on real
hardware; everything else below is verified.

### Packaging
- Self-contained single-file build (win-x64, no .NET runtime required); the German localisation is
  bundled into the single exe.
- Inno Setup installer with a Start Menu entry, optional desktop icon and clean uninstall, built
  and signed by `installer/build_installer.ps1`.
- Both the exe and the installer are Authenticode-signed with the Certum cloud certificate.
- Multi-resolution application icon embedded in the exe.

### Added
- Tray menu that lists every paired Bluetooth device (Classic and BLE) and connects or disconnects
  it with a click.
- Favourites: starred devices sit at the top, the rest under "Other devices"; without a star the
  list stays flat.
- Accessible "Manage Favorites" dialog built on a standard `CheckedListBox` (space bar toggles,
  screen reader announces the state).
- Per-entry state indicators (`●` connected, `○` not connected, `◌` attempt running, `★`
  favourite), each spelled out in `AccessibleName`.
- Windows notifications for the start, success and failure of a connection attempt.
- Settings dialog for language, colour mode and autostart. Language and colour mode in
  `%APPDATA%\StarTooth\settings.json`, autostart in the registry Run key.
- Localisation via satellite assemblies: English (neutral culture) and German, using the
  terminology of the Windows interface.
- Light/dark mode that follows the Windows setting or can be fixed.
- Icon drawn at runtime (a Bluetooth rune on a star).

### Known limitations
- The connect path (`BluetoothSetServiceState`) has not yet been tested on real hardware.
- The announcement of the notifications by NVDA has not yet been verified aloud.
