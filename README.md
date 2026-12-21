# StarTooth

<img src="docs/icon.png" alt="StarTooth icon" width="64" align="left" hspace="12">

A Windows tray tool that lists every paired Bluetooth device and connects or disconnects it with
a click. Devices can be starred; favourites then sit at the top of the list, with everything else
grouped below under "Other devices".

<br clear="left">

![The StarTooth tray menu with favourites at the top and other devices below](docs/screenshot-menu.png)

## Download

Grab the latest build from the [Releases](https://github.com/slohmaier/StarTooth/releases) page. Two
forms, both self-contained - no .NET runtime to install:

- **Installer** (`StarTooth-Setup-<version>.exe`) - installs for all users, so Windows asks for
  administrator rights once. Start Menu entry, optional desktop icon, clean uninstall via
  Programs & Features. The one installer carries both the x64 and the ARM64 build.
- **Portable** (`StarTooth.exe`) - a single file, just run it. Nothing is written outside
  `%APPDATA%\StarTooth` (settings and favourites) and, if you enable autostart, the registry Run
  key.

Requires Windows 10 build 19041 or newer, x64 or ARM64. Both files are Authenticode-signed, but
not with an extended-validation certificate, so SmartScreen may still warn on a machine that has
not seen the app before - choose "More info → Run anyway".

Only one copy runs at a time: a second launch asks the running instance to open its device menu
and exits, so you never get two tray icons.

## Usage

| Action | Effect |
| --- | --- |
| Left- or right-click the tray icon | Open the device list |
| Click or press Enter on a device | Connect or disconnect it |
| "Manage Favorites…" | Dialog for starring devices |
| "Settings…" | Language, colour mode, autostart |
| "Help and release notes" | Opens the project page |

Every entry carries an indicator for its state:

| Indicator | Meaning |
| --- | --- |
| `●` | Connected (also bold) |
| `○` | Not connected |
| `◌` | A connection attempt is running |
| `★` | Favourite |

As long as no device is starred, the list stays flat and ungrouped.

A connection attempt, its result and any failure are also reported as a Windows notification. This
is necessary because activating an entry closes the menu, so the menu itself cannot show the
progress.

The tray tooltip names the connected device, so the one question that needs no menu - "is my
headset connected?" - is answered by hovering. When the list is empty, the menu distinguishes
"nothing paired" from "Bluetooth is turned off" and offers to open the Bluetooth settings.

### Accessibility

The menu needs no mouse gestures and no modifier keys: stars are not assigned in the menu itself
but in a separate dialog built on a standard `CheckedListBox`, where the space bar toggles them
and the screen reader announces the state on its own.

![The "Manage Favorites" dialog with a checkbox list of all devices](docs/screenshot-favorites.png)

Bold text and the symbols `● ○ ◌ ★` are purely visual. Screen readers speak such symbols
inconsistently - whether a glyph is spoken at all depends on the configured symbol verbosity - so
none of them is the sole carrier of its state: every entry also spells it out in `AccessibleName`
("Shokz OpenFit, favourite, connected") and describes the effect of activating it in
`AccessibleDescription`.

Running connection attempts stay deliberately activatable rather than being set to
`Enabled = false`: ToolStrip skips disabled items during keyboard navigation, which would make the
running attempt the one state a keyboard or screen reader user could never reach. A second
activation is refused by the caller instead.

The "Other devices" heading is a disabled entry and therefore not reachable either. That is
harmless, because it carries nothing that is not already in each entry's `AccessibleName` -
favourites are named as such there.

All menu items and dialog controls have access keys.

### Settings

Language, colour mode and autostart live under "Settings…". Language and colour mode are stored in
`%APPDATA%\StarTooth\settings.json` and take effect immediately - the menu is rebuilt every time it
opens, and dialogs are created fresh anyway.

![The settings dialog with choices for language, colour mode and autostart](docs/screenshot-settings.png)

Autostart is deliberately **not** kept in that file but solely in the registry Run key
(`HKCU\Software\Microsoft\Windows\CurrentVersion\Run`). This leaves a single source of truth: an
entry removed by hand or by another tool shows up as removed rather than being restored from a
stale copy. If Windows refuses the change, the dialog stays open and says so instead of claiming a
change that did not happen.

The chosen colour mode is applied in two places that must agree: the tool's own palette in `Theme`
and the WinForms colour mode via `Application.SetColorMode`. If the latter stayed on "System" while
"Light" is selected, the combo boxes, check boxes and title bar would still come out dark.

### Languages

StarTooth follows the Windows display language. English (the neutral culture) and German ship as a
satellite assembly; a further language is exactly one additional
`Resources/Strings.<culture>.resx`.

Translations use the terminology of each language's Windows interface, not a literal rendering of
the English. In German it is therefore "gekoppelte Geräte" rather than "gepairte", and the state
is "Nicht verbunden" instead of "getrennt" - matching the Windows Bluetooth settings. The `.resx`
files carry a comment on every ambiguous entry explaining what the placeholders mean, so later
translations do not have to guess.

For checking, the language can be forced independently of Windows and of the stored settings. This
applies to the application as well as to the render commands:

```powershell
StarTooth.exe --lang de
StarTooth.exe --lang en-US
```

**Adding a language:**

1. Copy `Resources/Strings.resx` (English) and name it after the culture code, e.g.
   `Resources/Strings.fr.resx` for French or `Strings.pl.resx` for Polish.
2. Translate the `<value>` texts in the copy. The `<data name="…">` keys and the placeholders
   (`{0}`, `{1}`) stay unchanged; the comments explain what they stand for.
3. The ampersand (`&amp;`) marks the access key of a menu item or field - in the target, place it
   on a distinct letter rather than copying it literally.
4. Build. The SDK produces a satellite assembly from the new `.resx` automatically
   (`<culture>\StarTooth.resources.dll`); no entry in the project file is needed.
5. Check with `StarTooth.exe --lang <culture>` and add an entry to the picker in
   [`SettingsForm.cs`](SettingsForm.cs) (the `Populate` method) so the language is also selectable
   in the settings dialog.

### Dark mode

The colour mode either follows the Windows setting (including a switch at runtime) or is fixed to
light or dark in the [settings](#settings). WinForms menus stay light regardless, so
`ThemedMenuRenderer` supplies its own colours; the remaining controls go through
`Application.SetColorMode`.

## Layout

| File | Purpose |
| --- | --- |
| `Native/BluetoothApis.cs` | P/Invoke into `bthprops.cpl` (radios, devices, `BluetoothSetServiceState`) |
| `Bluetooth/ClassicBluetooth.cs` | List and connect Classic devices |
| `Bluetooth/SerialPortWake.cs` | Opens the outgoing COM port to wake an SPP device |
| `Bluetooth/LowEnergyBluetooth.cs` | BLE via WinRT |
| `Bluetooth/BluetoothStateProbe.cs` | Distinguishes "nothing paired" from "radio off" and "no adapter" |
| `Bluetooth/DeviceService.cs` | Merges and caches both lists |
| `Favorites.cs` | Stars, stored in `%APPDATA%\StarTooth\favorites.json` |
| `FavoritesForm.cs` | Accessible dialog for assigning stars |
| `TrayApplicationContext.cs` | Tray icon, notifications, the flow of an attempt |
| `DeviceMenuBuilder.cs` | Builds the device entries and their indicators |
| `TrayIcons.cs` | Loads the embedded multi-size icon for tray, taskbar and dialogs |
| `Theme.cs`, `ThemedMenuRenderer.cs` | Light/dark mode |
| `Settings.cs`, `SettingsForm.cs`, `Autostart.cs` | Settings and their storage |
| `AppSetup.cs` | Applies language and colour mode to the running process |
| `Resources/Strings*.resx`, `Resources/Strings.cs` | Translations and typed access to them |
| `SingleInstance.cs` | Keeps one tray instance per session and forwards a second launch to its menu |
| `Spike.cs` | Diagnostic and render commands (`--list`, `--render-*`), not part of the UI |
| `Resources/StarTooth.svg`, `tools/make-icons.py` | Icon source and its generator (see [Icon](#icon)) |
| `tests/StarTooth.Tests` | xUnit tests, no hardware required |
| `.github/workflows/build.yml` | CI: Release build plus tests on every push and PR |

Windows offers no general "connect" API. For Classic devices StarTooth therefore toggles all of a
device's installed services through `BluetoothSetServiceState`: connecting disables them first and
enables them again, because enabling a service that is already enabled does nothing. The call only
requests the change, so StarTooth waits until Windows reports the device as connected and otherwise
reports a failure.

A device whose only service is the Serial Port Profile (for example a braille display) needs one
more step: enabling SPP only installs its outgoing COM port, and the link comes up when that port
is opened. StarTooth opens the port briefly to wake the device and closes it again so the screen
reader can take it over.

For BLE there is not even that: the connection arises as a side effect of a GATT access and holds
only as long as the device object stays alive.

## Building

```powershell
dotnet build
.\bin\Debug\net9.0-windows10.0.19041.0\StarTooth.exe
```

Requires the .NET 9 SDK and Windows 10 build 19041 or newer.

### Tests

```powershell
dotnet test tests\StarTooth.Tests\StarTooth.Tests.csproj
```

xUnit, no hardware needed: favourites persistence (including a corrupt file and an unwritable
profile directory), settings defaults, resx key parity between English and German, the device menu
states and grouping, the address formatting, and the embedded icon frames. The same commands run in
GitHub Actions on every push and pull request.

### Icon

`Resources/StarTooth.svg` is the source of truth, drawn on the shared slohmaier.com app icon
frame (white border, navy radial gradient, light marks). It is never edited as a bitmap:

```powershell
pip install skia-python Pillow
python tools\make-icons.py   # writes Resources\StarTooth.ico and docs\icon.png
```

The generator renders both masters at 512 px with skia and downsamples each ICO size (16-256 px)
separately with LANCZOS, so no frame is upscaled or chained. `StarTooth.svg` carries the rune with
its two counters and is used from 64 px up; `StarTooth-small.svg` is the same motif with a bolder
rune for 16-48 px, where the counters would collapse. The `.ico` is embedded in the exe and is
also what `TrayIcons` hands to the tray and every dialog.

### Packaging

`installer/build_installer.ps1` produces the release artifacts: it publishes two self-contained
single-file builds (win-x64 and win-arm64, no trimming), signs both with the Certum cloud
certificate via `ssign`, compiles the [Inno Setup](https://jrsoftware.org/isinfo.php) installer
around them, and lets ISCC sign Setup.exe and the uninstaller while it compiles.

```powershell
installer\build_installer.ps1              # full build, signed
installer\build_installer.ps1 -SkipSign    # unsigned, for a quick local test
```

The version is read from `<Version>` in the `.csproj`; nothing is hard-coded in the installer.
Trimming is deliberately off - WinForms and the satellite resource assemblies rely on reflection.
The German localisation is bundled into the single file, so the portable exe is genuinely one file.

### Diagnostics

These commands exist in **debug builds only**; the shipped binary is not a diagnostic tool. `--lang`
works everywhere.

```powershell
dotnet build
StarTooth.exe --list                      # list paired Classic devices
StarTooth.exe --connect AA:BB:CC:DD:EE:FF # test connecting
StarTooth.exe --disconnect AA:BB:CC:DD:EE:FF
StarTooth.exe --render-icon <directory>   # write the icon out as PNGs
StarTooth.exe --render-dialog <file.png>  # write the favourites dialog out as PNG
StarTooth.exe --render-menu <file.png>    # write the menu in all states as PNG, and
                                          # print the screen reader texts to the console
StarTooth.exe --render-settings <file.png>
```

The `--render-*` commands use a fixed synthetic device list, so the output does not depend on which
devices happen to be paired, and the screenshots in this README can be regenerated anywhere.

`--render-icon` stops at 128 px: that is the largest frame .NET's `Icon(Stream, Size)` resolves. The
256 px frame is only read by Explorer, which parses the `.ico` itself.

The renders are good for layout and text, **not for background colours**: `DrawToBitmap` draws the
window background dark even when `BackColor` is white and `Application.ColorMode` is `Classic`.
Whether light mode is in effect is told by the values `--render-settings` prints alongside - or by
a look at the running dialog.

All diagnostic output is English, since it addresses developers rather than users; only what
appears in the UI is localised. `--lang <culture>` can be prepended to any invocation and overrides
both the Windows language and the stored setting for that run.

## Status

| Area | State |
| --- | --- |
| Listing devices (Classic + BLE) | verified against real hardware |
| Menu, favourites, settings, languages, dark mode | verified, partly via the render commands |
| Connecting Classic devices (`BluetoothSetServiceState`, SPP COM port) | verified against a Focus 40 BT |
| Disconnecting Classic devices | implemented, not yet re-verified after the connect change |
| Screen reader output (NVDA) | `AccessibleName`/`Description` set and checked as text, not yet heard aloud |

See the [CHANGELOG](CHANGELOG.md) for the history.

## License

MIT - see [LICENSE](LICENSE).
