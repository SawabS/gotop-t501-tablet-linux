# `08f2:6811` USB protocol notes

How the driver talks to the tablet, as implemented in [`driver/src/physical_device.rs`](../driver/src/physical_device.rs) and decoded in [`driver/src/virtual_device.rs`](../driver/src/virtual_device.rs). Values were reverse-engineered by the community on a VINSA 1060 Plus. Other models on the same chip may use different ranges.

## Device

| Field | Value |
|---|---|
| Vendor ID | `0x08f2` (Gotop Information Inc.) |
| Product ID | `0x6811` |
| USB name | `[T501] Driver Inside Tablet` |
| Extra function | Mass-storage "CD-ROM" (`PING IT SZ Internal CDROM`, label `Pen Driver`) holding the Windows driver |
| Data path | HID interfaces, one interrupt-IN endpoint with `wMaxPacketSize = 64` |

## Initialisation

1. Enable libusb auto-detach, then detach the kernel driver (`hid-generic`) from every HID interface.
2. Claim each HID interface. Remember the interrupt endpoint whose max packet size is 64.
3. USB port reset.
4. Send one **HID SET_REPORT** control transfer, which switches the tablet from its reduced "phone" mode to full-area raw reporting:

| Field | Value | Meaning |
|---|---|---|
| `bmRequestType` | `0x21` | Host→device, class, interface |
| `bRequest` | `0x09` | `SET_REPORT` |
| `wValue` | `0x0308` | Report type 3 (**Feature**), report ID 8 |
| `wIndex` | `2` | Interface 2 |
| Data | `08 03 00 ff f0 00 ff f0` | Full-mode command |

Without step 4 the tablet keeps behaving like a generic HID digitiser with a small active area. That's the "phone screen size" symptom.

## Input report (64 bytes, interrupt IN)

Multi-byte values are **big-endian** (high byte first).

Values below were confirmed with a step-by-step raw capture (`scripts/capture-raw.sh`) on a VINSA 1060 Plus.

| Byte(s) | Field | Notes |
|---|---|---|
| 0 | Report ID | Always `0x06` |
| 1–2 | X | **0–4095**, full range reached at the left/right edges |
| 3–4 | Y | **0–4095**, full range reached at the top/bottom edges. **61440–61640** (`0xF0xx`, i.e. wrapped negative) when the pen is over the top media strip |
| 5–6 | Pressure (inverted) | **1550–1655 while hovering**, down to **~690–730** at full force. Driver uses `force = REST − raw` (REST default 1550) |
| 7, 8 | Constant | Always `0x06`, `0x7d` |
| 9 | Pen buttons | `2` = none, `4` = button 1 (closest to the tip), `6` = button 2 |
| 10 | Status (not decoded) | Seen as `0x05`, `0x0a`, `0x0f`. `0x0a` is mostly hovering, `0x05` often (not always) touching. Not reliable enough to use as a touch flag |
| 11 (low), 12 (high) | Express keys | 14-bit bitmask, **active low** (bit cleared = pressed). Idle = `0x33ff`. The driver ORs in `0xcc00` to mask unused bits |
| 13–15 | Unknown | Vary with pen position, possibly tilt or sensor data |

**When the pen is out of range**, the tablet stops streaming movement but still sends a packet whenever an express key changes. That packet repeats the **last (stale) position and pressure**, so the key bytes are the only thing that changes. Any de-duplication must compare the button bytes too.

### Endpoints

| Interface | Endpoint | Max packet | Traffic in full mode |
|---|---|---|---|
| 1 | `0x83` interrupt IN | 64 | **All** pen, express-key and media-strip data (the reports above) |
| 2 | `0x85` interrupt IN | 8 | Nothing during a full capture (only used in the reduced default mode) |

### Express-key bit → key (VINSA 1060 Plus)

Pressing the keys row by row (left, then right) produces bits `9, 12, 7, 8, 6, 13, 5, 0, 4, 1, 3, 2`.

| Bit | Label on tablet | Emitted |
|---|---|---|
| 0 | TAB | `KEY_TAB` |
| 1 | SPACE | `KEY_SPACE` |
| 2 | ALT | `KEY_LEFTALT` |
| 3 | CTRL | `KEY_LEFTCTRL` |
| 4 | Mouse down | `KEY_PAGEDOWN` |
| 5 | Mouse up | `KEY_PAGEUP` |
| 6 | `[` | `KEY_LEFTBRACE` (+`KEY_RIGHTALT` on Spanish layouts) · mouse mode: speed − |
| 7 | Ctrl − | `KEY_LEFTCTRL` + `KEY_KPMINUS` |
| 8 | Ctrl + | `KEY_LEFTCTRL` + `KEY_KPPLUS` |
| 9 | E | `KEY_E` |
| 12 | B | *(internal)* toggle tablet/mouse mode |
| 13 | `]` | `KEY_RIGHTBRACE` (+`KEY_RIGHTALT` on Spanish layouts) · mouse mode: speed + |

### Top media strip

When Y ≥ 61000 the pen is over the strip. The tablet **snaps X to one of exactly 10 values**, one per icon: `200, 609, 1018, 1427, 1836, 2245, 2654, 3063, 3472, 3881` (200 + 409·n). The driver's `zone = clamp(X / 410, 0, 9)` maps each to the right icon. A "touch" is `raw < REST − 350` (1200 with defaults). Real taps measured 750–1060.

| Zone | Key |
|---|---|
| 0 | `KEY_MUTE` |
| 1 | `KEY_VOLUMEDOWN` |
| 2 | `KEY_VOLUMEUP` |
| 3 | `KEY_PLAYER` |
| 4 | `KEY_PLAYPAUSE` |
| 5 | `KEY_PREVIOUSSONG` |
| 6 | `KEY_NEXTSONG` |
| 7 | `KEY_HOMEPAGE` |
| 8 | `KEY_CALC` |
| 9 | `KEY_STOPCD` |

## Virtual devices (uinput)

| Name | Capabilities |
|---|---|
| `Wacom HID 0357 Pen` | `ABS_X` 0–4096, `ABS_Y` 0–4096, `ABS_PRESSURE` 0–8191, `BTN_TOOL_PEN`, `BTN_TOUCH`, `BTN_STYLUS`, `BTN_STYLUS2` |
| `VINSA Mouse Emulation` | `REL_X`, `REL_Y`, `BTN_LEFT`, `BTN_RIGHT`, `BTN_MIDDLE` |
| `VINSA Pad Buttons` | All express-key and media keys listed above |

## Inspecting it yourself

```bash
scripts/capture-raw.sh         # guided raw capture -> ~/tablet-raw.log (RAW lines = endpoint 0x83, RAW2 = others)
V1060P_DEBUG=1 v1060p          # same raw dump, free-form (stop the service first)
lsusb -v -d 08f2:6811          # descriptors, interfaces, endpoints
sudo libinput list-devices     # the three virtual devices
sudo libinput debug-events     # live events while you draw
sudo evtest                    # raw evdev events per device
```
