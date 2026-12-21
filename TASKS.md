# StarTooth - Tasks

Open work that is not part of a release yet. Keep this file short; release history lives in
`CHANGELOG.md`.

## Done

- [x] Single-instance relaunch opens the tray menu of the running instance; connect verifies
      `fConnected`, toggles services off/on and wakes SPP devices via their outgoing COM port.
      Verified on a Focus 40 BT; menu foreground opening still needs a normal Start menu launch.
- [x] App icon rebuilt on the shared slohmaier.com frame (white border, navy radial gradient,
      light marks): `Resources/StarTooth.svg` plus `tools/make-icons.py` as the generator, and the
      `.ico` embedded so tray, taskbar, dialogs and installer share one mark.
- [x] Single instance, BLE object lifecycle, partial connection success, radio-off message,
      notification attribution, tray tooltip, menu font reuse, read-only profile tolerance.
- [x] Tests (xUnit, no hardware) and CI on GitHub Actions; `.editorconfig`; dev commands debug-only.
- [x] Installer: per-user scope, ARM64 payload, signing retries for the Certum login window.
- [x] Documentation and screenshots regenerated from synthetic devices.

## Open

- [ ] Verify Classic disconnect on hardware after the connect change.
- [ ] Verify the single-instance menu opens in the foreground from a normal Start menu launch.
- [ ] The notification announcement by NVDA has been checked as text, not heard aloud.
