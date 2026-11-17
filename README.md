# Gotop `08f2:6811` Drawing Tablet Driver for Linux

<p align="center">
  <img src="docs/images/social-preview.png" width="820" alt="Drawing tablet driver for Linux: VINSA 1060 Plus, 10moons G10 / 1060 Plus, Multilaser MX002, Gotop T501. Full active area, 8192 pressure levels, all 12 express keys, Wayland + X11, no Rust needed.">
</p>

**Full-area, pressure-sensitive Linux support for the VINSA 1060 Plus, 10moons G10 / 1060 Plus, Multilaser MX002, Gotop T501 and other tablets built on the Gotop `08f2:6811` chip.**

[![build](https://github.com/SawabS/gotop-t501-tablet-linux/actions/workflows/build.yml/badge.svg)](https://github.com/SawabS/gotop-t501-tablet-linux/actions/workflows/build.yml)
![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-blue)
![Wayland + X11](https://img.shields.io/badge/Wayland%20%2B%20X11-supported-green)

> **Is this my tablet?** Run `lsusb`. If you see
> `ID 08f2:6811 Gotop Information Inc. [T501] Driver Inside Tablet`, yes, whatever brand is printed on the box.

This is a **userspace driver**: you don't compile a kernel module, there's no DKMS, and it keeps working after kernel updates. It is a fork of [feveal/Tablet-VINSA-1060-Plus-Linux-Driver](https://github.com/feveal/Tablet-VINSA-1060-Plus-Linux-Driver). It adds bug fixes, a one-command installer, a systemd service with hot-plug, safer permissions, and documentation. See [What this fork changes](#what-this-fork-changes).

---

## Contents

- [The problem](#the-problem)
- [Supported tablets](#supported-tablets)
- [Install](#install)
- [Usage](#usage)
- [Configuration](#configuration)
- [How it works](#how-it-works)
- [Troubleshooting](#troubleshooting)
- [Uninstall](#uninstall)
- [What this fork changes](#what-this-fork-changes)
- [Related projects](#related-projects)
- [Contributing](#contributing)
- [Credits and license](#credits-and-license)

---

## The problem

Out of the box these tablets start in a reduced compatibility mode meant for **Android phones**. Linux's generic HID driver picks them up in that mode, so you get:

- only a small, phone-shaped part of the surface maps to the screen
- no proper pressure sensitivity
- express keys and the top shortcut strip do nothing

On Windows, the vendor driver (the "Pen Driver" virtual CD-ROM the tablet shows when plugged in) sends a secret USB command that switches the tablet into **full mode**. There is no vendor driver for Linux. This project sends the same command and translates the tablet's raw data into standard Linux input devices.

```mermaid
flowchart LR
    T["Tablet<br/>08f2:6811"]

    subgraph noDrv ["Without this driver"]
        K["Kernel hid-generic"] --> P["Phone-sized area<br/>no real pressure<br/>dead buttons"]
    end

    subgraph withDrv ["With this driver"]
        D["v1060p<br/>(userspace)"] -->|"switch to full mode"| F["Full 10 x 6 in area<br/>8192 pressure levels<br/>12 keys + 10 media zones"]
    end

    T --> K
    T --> D
```

---

## Supported tablets

Every tablet below reports USB ID **`08f2:6811`**. They share the chip and protocol, but the surface size and button layout can differ between models. The button map and top media strip here are calibrated for the **VINSA 1060 Plus**.

| Tablet | Status | Source |
|---|---|---|
| **VINSA 1060 Plus** (10 x 6 in, 12 express keys, top media strip) | ✅ Tested: Fedora 44 GNOME Wayland (this fork), Kubuntu 26.04 KDE Wayland (upstream) | this repo, [upstream](https://github.com/feveal/Tablet-VINSA-1060-Plus-Linux-Driver) |
| **10moons G10 / 1060 Plus** (10 x 6 in) | 🟡 Same chip, expected to work | [mx002 driver](https://github.com/marvinbelfort/mx002_linux_driver), [DIGImend #182](https://github.com/DIGImend/digimend-kernel-drivers/issues/182) |
| **Multilaser MX002** (Brazil) | 🟡 Same chip, expected to work | [mx002 driver](https://github.com/marvinbelfort/mx002_linux_driver) |
| **Gotop T501** (unbranded) | 🟡 Same chip, expected to work | USB descriptor name |
| **Gotop / VINSA / Gadnic T505** | 🟠 Same ID, but area/buttons may need adapting | [Krita Artists thread](https://krita-artists.org/t/solution-to-gotop-vinsa-t505-linux-driver/163760) |
| **BOSTO** tablets reporting `08f2:6811` | 🟠 Reported to use the same ID, larger A4 area; untested | community reports |

**Own one of these?** Please [open a device report](../../issues/new?template=device-report.md) whether it works or not. That's how 🟡 becomes ✅.

> The tablet also appears as a small CD-ROM drive labelled **"Pen Driver"** (shown as `PING IT SZ Internal CDROM`). It holds the Windows installer. It's harmless on Linux and you can ignore it.

---

## Install

### Option A: prebuilt release (easiest, no Rust needed)

```bash
curl -LO https://github.com/SawabS/gotop-t501-tablet-linux/releases/latest/download/gotop-tablet-driver-x86_64-linux.tar.gz
tar xzf gotop-tablet-driver-x86_64-linux.tar.gz
cd gotop-tablet-driver-x86_64-linux
./install.sh
```

Works on x86_64 distros with glibc 2.35 or newer: Ubuntu 22.04+, Debian 12+, Fedora 36+, Arch, openSUSE Leap 15.5+ and most others from 2022 on. You can also download it from the [Releases page](https://github.com/SawabS/gotop-t501-tablet-linux/releases).

### Option B: build from source

```bash
git clone https://github.com/SawabS/gotop-t501-tablet-linux.git
cd gotop-t501-tablet-linux
./install.sh
```

This needs Rust 1.85+ and installs the build dependencies for you. Use it on older distros, other CPU architectures, or if you want to change the code.

---

With either option, **unplug and replug the tablet once** afterwards. Done. The driver starts automatically at every login and whenever you plug the tablet in.

Run `install.sh` as your **normal user**. It asks for `sudo` only for the two system files.

```mermaid
flowchart TD
    A["./install.sh"] --> B{"Tablet<br/>plugged in?"}
    B -->|"yes or no<br/>(only a warning)"| P{"Prebuilt binary<br/>in bin/?"}
    P -->|"yes (release)"| R["Install tray library,<br/>check required libraries"]
    P -->|"no (git clone)"| C["Install build packages<br/>dnf / apt / pacman / zypper"]
    C --> D{"Rust >= 1.85?"}
    D -->|no| X["Stop: install Rust<br/>or use a release"]
    D -->|yes| E["cargo build --release --locked"]
    E --> F["~/.local/bin/v1060p<br/>+ translations + app launcher"]
    R --> F
    F --> G["sudo: udev rule<br/>/etc/udev/rules.d/70-gotop-tablet.rules"]
    G --> H["sudo: autoload uinput<br/>/etc/modules-load.d/"]
    H --> I["systemd user service<br/>enabled and started"]
```

| Flag | Effect |
|---|---|
| `--no-deps` | Don't install packages (you already have them) |
| `--no-system` | Skip the `sudo` steps (you manage udev yourself) |
| `--no-service` | Don't set up the systemd service (you'll run `v1060p` by hand) |
| `-y` | Don't ask for confirmation |

### What gets installed

| File | Purpose |
|---|---|
| `~/.local/bin/v1060p` | The driver |
| `~/.config/systemd/user/gotop-tablet.service` | Starts the driver at login, restarts it after unplug/replug |
| `/etc/udev/rules.d/70-gotop-tablet.rules` | Lets the **logged-in user** open the tablet and `/dev/uinput` (no root, no `0666`) |
| `/etc/modules-load.d/gotop-tablet-uinput.conf` | Loads the `uinput` kernel module at boot |
| `~/.local/share/applications/gotop-tablet.desktop` | App-menu entry to start the driver by hand |
| `~/.local/share/locale/*/LC_MESSAGES/v1060p.mo` | Translations (Spanish included) |

### Manual install

<details>
<summary>Step by step, if you'd rather not run the script</summary>

1. **Dependencies**

   | Distro | Command |
   |---|---|
   | Fedora | `sudo dnf install gcc pkgconf-pkg-config gtk3-devel libxkbcommon-devel libusb1-devel libappindicator-gtk3` |
   | Debian / Ubuntu | `sudo apt install build-essential pkg-config libgtk-3-dev libxkbcommon-dev libusb-1.0-0-dev libayatana-appindicator3-1` |
   | Arch | `sudo pacman -S --needed base-devel pkgconf gtk3 libxkbcommon libusb libappindicator-gtk3` |
   | openSUSE | `sudo zypper install gcc pkg-config gtk3-devel libxkbcommon-devel libusb-1_0-devel libappindicator3-1` |

   You also need **Rust 1.85 or newer** (the code uses edition 2024). Older distros (e.g. Ubuntu 24.04's packaged `cargo`) are too old, so use [rustup](https://rustup.rs).

2. **Build**
   ```bash
   cd driver && cargo build --release --locked
   install -Dm755 target/release/v1060p ~/.local/bin/v1060p
   ```

3. **Permissions**
   ```bash
   sudo install -Dm644 packaging/udev/70-gotop-tablet.rules /etc/udev/rules.d/70-gotop-tablet.rules
   sudo install -Dm644 packaging/modules-load/gotop-tablet-uinput.conf /etc/modules-load.d/gotop-tablet-uinput.conf
   sudo modprobe uinput
   sudo udevadm control --reload-rules && sudo udevadm trigger
   ```
   Then replug the tablet.

4. **Autostart**
   ```bash
   install -Dm644 packaging/systemd/gotop-tablet.service ~/.config/systemd/user/gotop-tablet.service
   systemctl --user daemon-reload
   systemctl --user enable --now gotop-tablet.service
   ```
</details>

---

## Usage

The driver starts in **tablet mode** (absolute positioning, pressure). That's what you want for Krita, GIMP, Inkscape, MyPaint, Xournal++ and similar apps.

### Express keys

<img src="driver/resources/botones.png" width="140" align="right" alt="Express key layout of the VINSA 1060 Plus">

| Row | Left key | Right key |
|---|---|---|
| 1 | **E** → `E` (eraser in Krita) | **B** → toggle **Tablet ⇄ Mouse** mode |
| 2 | **Ctrl −** → zoom out | **Ctrl +** → zoom in |
| 3 | **[** → brush smaller · *mouse mode: slower* | **]** → brush bigger · *mouse mode: faster* |
| 4 | **Mouse up** → `Page Up` | **TAB** → `Tab` (hide UI / fullscreen canvas) |
| 5 | **Mouse down** → `Page Down` | **SPACE** → `Space` (hold to pan) |
| 6 | **CTRL** → `Ctrl` | **ALT** → `Alt` |

On a Spanish keyboard layout the driver adds `AltGr` automatically so **[** / **]** type the right characters. For French, German or Italian, see the [layout notes in the upstream README](docs/UPSTREAM_README.md#-brush-size-button-configuration-----for-other-languages-français-deutsch-italiano).

<br clear="right">

### Top media strip

Tap the pen on the printed icons along the top edge:

| Zone | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 |
|---|---|---|---|---|---|---|---|---|---|---|
| Action | Mute | Vol − | Vol + | Music player | Play / Pause | Previous | Next | Browser home | Calculator | Stop |

### Pen

| Input | Tablet mode | Mouse mode |
|---|---|---|
| Tip | Touch + pressure (0–8191) | Left click |
| Barrel button 1 (raw `4`) | `BTN_STYLUS` (desktop default: middle click) | Middle click |
| Barrel button 2 (raw `6`) | `BTN_STYLUS2` (desktop default: right click) | Right click |
| Hover | Moves the cursor | Moves the cursor (relative) |

### Modes

```mermaid
stateDiagram-v2
    direction LR
    [*] --> Tablet: default (V1060P_MODE=tablet)
    [*] --> Mouse: V1060P_MODE=mouse
    Tablet --> Mouse: press B
    Mouse --> Tablet: press B

    Tablet: Tablet mode
    Tablet: absolute position, pressure
    Tablet: [ and ] change brush size

    Mouse: Mouse mode
    Mouse: relative movement, like a touchpad
    Mouse: [ and ] change pointer speed
```

Switching modes shows a short **desktop notification** ("Mode: Tablet" / "Mode: Mouse"), and so does changing the mouse speed with **[** / **]**. This works on any desktop, with no extension needed. Each notification replaces the previous one, so pressing B several times doesn't pile them up. Turn them off with `V1060P_NOTIFY=0`.

If your desktop also shows tray icons, the icon switches between 🎨 and 🖱️. Right-click it to quit.

---

## Configuration

Settings are environment variables on the service, so you don't need to recompile:

```bash
systemctl --user edit gotop-tablet
```

Add, for example:

```ini
[Service]
Environment=V1060P_MODE=tablet
Environment=V1060P_PRESSURE_REST=1550
Environment=V1060P_PRESSURE_THRESHOLD=40
Environment=V1060P_PRESSURE_SCALE=10
```

Then `systemctl --user restart gotop-tablet`.

| Variable | Range | Default | Meaning |
|---|---|---|---|
| `V1060P_MODE` | `tablet` / `mouse` | `tablet` | Mode at startup |
| `V1060P_PRESSURE_REST` | 1000–2000 | `1550` | Raw sensor value with the pen in the air. **Lower it** if the pen draws while hovering |
| `V1060P_PRESSURE_THRESHOLD` | 0–600 | `40` | Dead zone below `REST`. **Lower** = lighter touches register |
| `V1060P_PRESSURE_SCALE` | 1–40 | `10` | Curve steepness. **Lower** = needs more force for full pressure. **Higher** = reaches full pressure sooner |
| `V1060P_NOTIFY` | `0` / `1` | `1` | Desktop notification on mode / mouse-speed change |
| `V1060P_DEBUG` | `1` | off | Print raw USB packets (see [Contributing](#contributing)) |

How pressure is calculated (the sensor reads high in the air and drops as you press):

```
force    = REST − raw
pressure = 0                                       if force ≤ THRESHOLD
         = min((force − THRESHOLD) × SCALE, 8191)  otherwise
```

The defaults come from a raw capture of a VINSA 1060 Plus: hovering reads **1550–1635** (never lower), the hardest press about **730**. So a touch registers below 1510, and the hardest press reaches about 95%. Your unit may differ slightly. To measure it, run `scripts/capture-raw.sh` and look at the `p=` values. Upstream assumed the sensor rests at 1300, which lost the lightest ~250 units of pressure and topped out around 45%. Invalid values are ignored with a warning in the log.

---

## How it works

### Architecture

```mermaid
flowchart LR
    subgraph HW ["Hardware"]
        TAB["Tablet<br/>08f2:6811"]
    end

    subgraph DRV ["v1060p (runs as your user)"]
        direction TB
        USB["USB reader thread<br/>libusb interrupt reads<br/>64-byte packets"]
        DISP["DeviceDispatcher<br/>decode, dedupe,<br/>pressure curve, mode"]
        UI["Main thread<br/>tray icon + menu"]
        USB --> DISP
        DISP -. "mode changes" .-> UI
    end

    subgraph UIN ["/dev/uinput"]
        PEN["'Wacom HID 0357 Pen'<br/>ABS_X/Y, pressure,<br/>BTN_TOUCH, stylus buttons"]
        MOU["'VINSA Mouse Emulation'<br/>REL_X/Y, L/M/R buttons"]
        KEY["'VINSA Pad Buttons'<br/>keyboard + media keys"]
    end

    subgraph DESK ["Desktop"]
        LI["libinput"] --> COMP["Compositor<br/>GNOME / KDE / X11"] --> APPS["Krita, GIMP,<br/>Inkscape, ..."]
    end

    TAB -- "USB" --> USB
    DISP --> PEN & MOU & KEY
    PEN & MOU & KEY --> LI
```

The driver **detaches the kernel's generic HID driver** from the tablet, reads its raw packets with libusb and re-emits them through **three separate virtual devices**. Keeping pen, mouse and keys apart stops libinput and Wayland compositors from misreading a mixed device. The pen is named `Wacom HID 0357 Pen` because, as upstream found, that name makes libinput and Krita treat it as a real stylus (brush cursor, pressure).

### Startup and the "full mode" command

```mermaid
sequenceDiagram
    autonumber
    participant SD as systemd (user)
    participant D as v1060p
    participant K as Kernel (hid-generic)
    participant T as Tablet

    SD->>D: start (login, or plug-in via udev)
    D->>T: find 08f2:6811 and open (needs udev uaccess ACL)
    alt not found / no permission
        D-->>SD: clear error message, exit 1
        SD->>SD: wait 5 s, retry
    end
    D->>K: detach kernel driver from HID interfaces
    D->>T: claim interfaces, find 64-byte interrupt endpoint
    D->>T: USB reset
    D->>T: SET_REPORT (Feature, ID 8, interface 2)<br/>08 03 00 ff f0 00 ff f0
    Note over T: leaves reduced "phone" mode,<br/>streams full-area raw reports
    D->>D: create 3 uinput devices + tray icon
    loop every pen movement / key press
        T->>D: 64-byte interrupt packet
        D->>D: decode and translate
        D->>K: evdev events via /dev/uinput
    end
    T--xD: unplugged (USB error)
    D-->>SD: exit 1, restarts and waits for the tablet
```

### What happens to each packet

```mermaid
flowchart TD
    P["64-byte packet"] --> DUP{"Same X, Y and pressure<br/>as the last packet?"}
    DUP -->|yes| DROP["Drop (USB flood filter)"]
    DUP -->|no| Y{"Y ≥ 61000?<br/>(pen over top strip)"}
    Y -->|yes| MM["Media zone = X / 410<br/>press key on touch, release on lift"]
    Y -->|no| PB["Pen buttons changed?<br/>→ stylus / mouse buttons"]
    PB --> PR["Pressure curve"]
    PR --> MODE{"Mode"}
    MODE -->|Tablet| ABS["Absolute X/Y + pressure<br/>interpolate big jumps<br/>on virtual pen"]
    MODE -->|Mouse| REL["Delta × speed<br/>on virtual mouse"]
    P --> EK{"Express-key bits changed?"}
    EK -->|yes| KEYS["Press / release keys<br/>B toggles mode"]
```

Byte offsets, value ranges and the USB control transfer are documented in **[docs/PROTOCOL.md](docs/PROTOCOL.md)**.

### Hot-plug and permissions

```mermaid
flowchart LR
    PLUG["Plug in tablet"] --> UDEV["udev: 70-gotop-tablet.rules"]
    UDEV -->|"TAG+=uaccess"| ACL["logind gives the active<br/>local user access to the<br/>USB node and /dev/uinput"]
    UDEV -->|"SYSTEMD_USER_WANTS"| START["systemd --user starts<br/>gotop-tablet.service"]
    ACL --> RUN["Driver running"]
    START --> RUN
    RUN -->|"unplug: exit 1"| RETRY["Restart=on-failure<br/>every 5 s until replugged"]
    RETRY --> RUN
```

**Security note:** `uaccess` only grants access to the user at the **active local session** (not SSH users, not other logged-in users). Access to `/dev/uinput` lets that user's programs create virtual input devices. Steam grants the same access for game controllers. The driver never runs as root.

---

## Troubleshooting

Start here; most problems show up in its output:

```bash
./scripts/diagnose.sh
```

| Symptom | Cause and fix |
|---|---|
| Pen only covers a small, phone-sized area | The driver isn't running, so the kernel's generic driver has the tablet. Check `systemctl --user status gotop-tablet` and `journalctl --user -u gotop-tablet -n 30`. |
| Log says **"Permission denied opening the tablet"** | The udev rule is missing or not applied yet. Run `install.sh` (or step 3 of the manual install), then **replug** the tablet. |
| Log says **"Tablet 08f2:6811 not found"** | Not plugged in, a bad cable/port, or a different chip (check `lsusb`). The service keeps retrying. |
| Two cursors / cursor jumps around | Another driver is fighting over the tablet: OpenTabletDriver, a second `v1060p`, or an old service. `pgrep -a v1060p` should list one process. |
| `v1060p` uses ~100% CPU | You're running an old upstream build with the event-loop bug. Rebuild from this repo. |
| No pressure in GIMP | *Edit → Input Devices*: set the "Wacom HID 0357 Pen" device to **Screen** mode. |
| No pressure in Krita | Check that the brush preset has *Size → Pressure* enabled, and that the global curve in *Settings → Configure Krita → Tablet settings* isn't flat. Then tune `V1060P_PRESSURE_THRESHOLD` / `SCALE`. |
| Light strokes don't register | Lower `V1060P_PRESSURE_THRESHOLD` (see [Configuration](#configuration)). |
| Pen draws while hovering | Your sensor rests lower than 1550. Check the `p=` values from `scripts/capture-raw.sh` and set `V1060P_PRESSURE_REST` just below the lowest hover value. |
| Express keys or B stop working | You're on an old build with the flood-filter bug. Rebuild from this repo. |
| No tray icon on GNOME | GNOME needs the *AppIndicator and KStatusNotifierItem Support* extension. It's optional: mode changes are also shown as notifications. |
| No notification when pressing B | Check that notifications aren't muted (Do Not Disturb) and that `V1060P_NOTIFY` isn't `0`. The driver log says if no notification service was found. |
| `[` / `]` type the wrong character | Keyboard layout differences; see the [layout notes](docs/UPSTREAM_README.md#-brush-size-button-configuration-----for-other-languages-français-deutsch-italiano). |
| Build fails: `edition2024` / `feature not stabilized` | Your Rust is older than 1.85: `rustup update stable`. |
| Build fails: `gtk+-3.0` / `xkbcommon` / `libusb-1.0` not found | Install the development packages from the manual install table. |

Run the driver in a terminal to see everything it prints:

```bash
systemctl --user stop gotop-tablet
~/.local/bin/v1060p
```

---

## Uninstall

```bash
./uninstall.sh
```

This stops and removes the service, the binary, translations, launcher, udev rule and uinput autoload file. Replug the tablet to return it to the kernel's default mode.

---

## What this fork changes

Compared with upstream `v3.0.2` (details in [CHANGELOG.md](CHANGELOG.md)):

- **Fixed ~100% CPU usage.** The tray event loop's 100 ms timer was set only once, so after the first tick it woke up continuously. It's now re-armed every iteration. Measured on a VINSA 1060 Plus: about 95% → 0% CPU.
- **Fixed express keys being dropped.** With the pen away, the tablet keeps reporting its last position, so a key press changes only the button bytes. The flood filter compared position and pressure only, so in mouse mode it threw these packets away. That included **B**, so you could get stuck in mouse mode. Confirmed by replaying a raw capture through the old logic: 10 of 12 keys lost, and 0 after the fix.
- **Pressure calibrated from real data.** Hardest press goes from about 45% to about 95%, and light strokes register sooner. See [Configuration](#configuration).
- **No more pointer jump in mouse mode** after switching modes or lifting the pen and putting it down elsewhere.
- **Fixed pen barrel buttons in tablet mode.** They were looked up in the express-key table and emitted keys the virtual pen never registered, so they did nothing. They now send `BTN_STYLUS` / `BTN_STYLUS2`.
- **Desktop notifications** when B switches mode or [ / ] change mouse speed, so you can see what happened without a tray icon (GNOME has none by default).
- **Raw debug mode** (`V1060P_DEBUG=1`) and a guided `scripts/capture-raw.sh`, for diagnosing problems and adding new models.
- **Hot-plug and clean errors.** A missing tablet or permission problem gives a clear message and exit code 1 instead of a panic and core dump. Unplugging exits cleanly instead of silently retrying forever, so systemd restarts the driver.
- **Starts in tablet mode** by default. Mode and pressure curve are configurable through `V1060P_*` environment variables.
- The tray icon shows the correct mode at startup.
- **Safer permissions.** A `uaccess` udev rule replaces world-writable `MODE="0666"` on all input devices.
- **One-command install/uninstall** for Fedora, Debian/Ubuntu, Arch and openSUSE, a systemd user service, uinput autoload, a diagnostics script, CI builds, and these docs.

---

## Related projects

| Project | What it is |
|---|---|
| [feveal/Tablet-VINSA-1060-Plus-Linux-Driver](https://github.com/feveal/Tablet-VINSA-1060-Plus-Linux-Driver) | Upstream of this fork (Rust, Wayland-focused) |
| [marvinbelfort/mx002_linux_driver](https://github.com/marvinbelfort/mx002_linux_driver) | The original reverse-engineering of this chip that upstream builds on |
| [DIGImend/10moons-tools](https://github.com/DIGImend/10moons-tools) | `10moons-probe`: only switches the tablet to full mode, no pressure or button mapping |
| [inaciogm/t501-tablet-linux-driver](https://github.com/inaciogm/t501-tablet-linux-driver) | Another userspace driver for the same chip |
| [OpenTabletDriver](https://github.com/OpenTabletDriver/OpenTabletDriver) | Cross-platform driver for hundreds of tablets. Users report it doesn't detect `08f2:6811` |

---

## Contributing

- **Device reports** are the most useful contribution right now: [open one](../../issues/new?template=device-report.md).
- **Something not working, or a model with a different layout?** Run `scripts/capture-raw.sh`. It walks you through 10 short steps (corners, pressure, pen buttons, every express key, the media strip) and writes a marked log of raw USB packets to `~/tablet-raw.log`. Attach that log to your issue. It's how this fork's express-key and pressure bugs were found.
- **Translations:** edit or add `driver/po/<lang>.po`, then build it with `msgfmt -o driver/locale/<lang>/LC_MESSAGES/v1060p.mo driver/po/<lang>.po`.
- **Code:** run `cargo build --release --locked` in `driver/` before opening a PR. CI builds every push and runs `shellcheck` on the scripts.

---

## Credits and license

- **[feveal](https://github.com/feveal)**: author of the upstream driver this fork is based on (Wayland support, tray icon, multimedia strip, translations).
- **[marvinbelfort](https://github.com/marvinbelfort)**: original reverse-engineering of the `08f2:6811` protocol.
- **[DIGImend](https://github.com/DIGImend)**: `10moons-tools` and community tablet research.

Licensed under the **GNU General Public License v3.0**, the same as upstream. See [LICENSE](LICENSE). The original upstream README is kept in [docs/UPSTREAM_README.md](docs/UPSTREAM_README.md).

*Not affiliated with VINSA, 10moons, Gotop Information Inc., Multilaser or Wacom. Brand names are used only to identify compatible hardware.*
