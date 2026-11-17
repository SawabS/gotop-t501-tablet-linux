# Changelog

## 3.1.0: first release of this fork

Based on [feveal/Tablet-VINSA-1060-Plus-Linux-Driver](https://github.com/feveal/Tablet-VINSA-1060-Plus-Linux-Driver) v3.0.2.

### Fixed
- **Express keys dropped (and stuck in mouse mode)**: the flood filter compared only position and pressure. With the pen away, key packets repeat the stale position, so in mouse mode every key, including B, was discarded. Button bytes are now part of the comparison. Replaying a raw capture through the old logic: 10 of 12 keys lost, and 0 after the fix.
- **Pressure range**: upstream assumed the sensor rests at 1300. It actually reads 1550–1635 while hovering and ~730 at full force, so light strokes were lost and the hardest press reached only ~45%. New `V1060P_PRESSURE_REST` (default 1550), scale 10, giving ~95% at the hardest press and no false touches in 2,065 hover samples.
- **Pointer jump in mouse mode** after a mode switch or when the pen re-enters range.
- The tablet-mode repeat check used the flood filter's *raw* pressure field to store *normalized* pressure. These are now separate fields.
- **~100% CPU usage**: `ControlFlow::WaitUntil` was set once before `event_loop.run()`. After that deadline passed, winit woke continuously. It's now re-armed every iteration (measured ~95% → 0%).
- **Pen barrel buttons did nothing in tablet mode**: they were looked up in the express-key map and emitted keys not registered on the virtual pen. They now use the pen map (`BTN_STYLUS` / `BTN_STYLUS2`).
- **Panics and core dumps when the tablet is missing or not permitted**: replaced with clear messages and exit code 1.
- **Silent dead loop after unplugging**: USB errors other than timeouts now exit with code 1 so systemd can restart the driver.
- Tray icon and status text now show the actual startup mode.
- Removed a deprecated `std::u16` import.

### Added
- `V1060P_MODE`, `V1060P_PRESSURE_REST`, `V1060P_PRESSURE_THRESHOLD` and `V1060P_PRESSURE_SCALE` environment variables. Default mode is now **tablet**.
- `V1060P_DEBUG=1` raw packet dump (all interrupt endpoints) and the guided `scripts/capture-raw.sh`.
- Desktop notifications on mode switch and mouse-speed change via `org.freedesktop.Notifications` (gio D-Bus, no new dependency). They replace each other instead of stacking. `V1060P_NOTIFY=0` disables them.
- Translations are also looked up in `$XDG_DATA_HOME/locale` (`~/.local/share/locale`).
- `install.sh` / `uninstall.sh` (Fedora, Debian/Ubuntu, Arch, openSUSE).
- systemd user service with automatic restart and udev-triggered start on plug-in.
- `uaccess`-based udev rule (replaces world-writable `0666`) and `uinput` autoload.
- `scripts/diagnose.sh` for bug reports.
- GitHub Actions build + shellcheck, and a device-report issue template.
- README with architecture diagrams, plus `docs/PROTOCOL.md`.
