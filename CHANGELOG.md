# Changelog

## 3.1.0: first release of this fork

Based on [feveal/Tablet-VINSA-1060-Plus-Linux-Driver](https://github.com/feveal/Tablet-VINSA-1060-Plus-Linux-Driver) v3.0.2.

### Fixed
- **~100% CPU usage**: `ControlFlow::WaitUntil` was set once before `event_loop.run()`. After that deadline passed, winit woke continuously. It's now re-armed every iteration (measured ~95% → 0%).
- **Pen barrel buttons did nothing in tablet mode**: they were looked up in the express-key map and emitted keys not registered on the virtual pen. They now use the pen map (`BTN_STYLUS` / `BTN_STYLUS2`).
- **Panics and core dumps when the tablet is missing or not permitted**: replaced with clear messages and exit code 1.
- **Silent dead loop after unplugging**: USB errors other than timeouts now exit with code 1 so systemd can restart the driver.
- Tray icon and status text now show the actual startup mode.
- Removed a deprecated `std::u16` import.

### Added
- `V1060P_MODE`, `V1060P_PRESSURE_THRESHOLD` and `V1060P_PRESSURE_SCALE` environment variables. Default mode is now **tablet**; the default pressure curve is 40 / 7 (upstream: 20 / 12).
- Translations are also looked up in `$XDG_DATA_HOME/locale` (`~/.local/share/locale`).
- `install.sh` / `uninstall.sh` (Fedora, Debian/Ubuntu, Arch, openSUSE).
- systemd user service with automatic restart and udev-triggered start on plug-in.
- `uaccess`-based udev rule (replaces world-writable `0666`) and `uinput` autoload.
- `scripts/diagnose.sh` for bug reports.
- GitHub Actions build + shellcheck, and a device-report issue template.
- README with architecture diagrams, plus `docs/PROTOCOL.md`.
