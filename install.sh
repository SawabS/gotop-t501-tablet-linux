#!/usr/bin/env bash
# Installer for the Gotop 08f2:6811 tablet driver
# (VINSA 1060 Plus, 10moons G10 / 1060 Plus, Multilaser MX002, Gotop T501/T505, ...)
#
# Usage: ./install.sh [--no-deps] [--no-system] [--no-service] [-y]
#
#   --no-deps     don't install build/runtime packages with your package manager
#   --no-system   skip the parts that need sudo (udev rule, uinput autoload)
#   --no-service  don't install/enable the systemd user service
#   -y, --yes     don't ask for confirmation
#
# Run as your normal user. sudo is only used for the system-wide bits.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DRIVER_DIR="$REPO_DIR/driver"
BIN_NAME="v1060p"
SERVICE_NAME="gotop-tablet"
UDEV_RULE="70-gotop-tablet.rules"
MODULES_CONF="gotop-tablet-uinput.conf"
VID_PID="08f2:6811"
MIN_RUST="1.85"   # Cargo.toml uses edition 2024

# Release tarballs ship a prebuilt binary in bin/; a git clone builds from source.
PREBUILT_BIN="$REPO_DIR/bin/$BIN_NAME"
if [ -x "$PREBUILT_BIN" ]; then PREBUILT=1; else PREBUILT=0; fi

BIN_DIR="${XDG_BIN_HOME:-$HOME/.local/bin}"
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}"
UNIT_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"

RUNIT_DIR="$REPO_DIR/packaging/runit"
SV_DIR="${RUNSV_DIR:-$HOME/.local/service}"
LOCAL_USER="$(whoami)"
LOCAL_HOME="$HOME"

DO_DEPS=1 DO_SYSTEM=1 DO_SERVICE=1 ASSUME_YES=0
for arg in "$@"; do
    case "$arg" in
        --no-deps)    DO_DEPS=0 ;;
        --no-system)  DO_SYSTEM=0 ;;
        --no-service) DO_SERVICE=0 ;;
        -y|--yes)     ASSUME_YES=1 ;;
        -h|--help)    sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $arg (see --help)" >&2; exit 2 ;;
    esac
done

# ---------- helpers ----------
if [ -t 1 ]; then B=$'\e[1m' G=$'\e[32m' Y=$'\e[33m' R=$'\e[31m' N=$'\e[0m'; else B="" G="" Y="" R="" N=""; fi
step() { printf '\n%s==> %s%s\n' "$B" "$*" "$N"; }
ok()   { printf '%s  ✓ %s%s\n' "$G" "$*" "$N"; }
warn() { printf '%s  ! %s%s\n' "$Y" "$*" "$N"; }
die()  { printf '%s  ✗ %s%s\n' "$R" "$*" "$N" >&2; exit 1; }
confirm() {
    [ "$ASSUME_YES" -eq 1 ] && return 0
    read -r -p "  $1 [Y/n] " reply
    [[ -z "$reply" || "$reply" =~ ^[Yy] ]]
}
version_ge() { [ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -n1)" = "$2" ]; }

[ "$(id -u)" -eq 0 ] && die "Run this as your normal user, not root. sudo is used only where needed."

# ---------- 0. detect tablet ----------
step "Looking for the tablet ($VID_PID)"
if command -v lsusb >/dev/null && lsusb -d "$VID_PID" >/dev/null 2>&1; then
    ok "Found: $(lsusb -d "$VID_PID" | sed 's/^Bus [0-9]* Device [0-9]*: //')"
else
    warn "Tablet not detected right now. Installing anyway; plug it in afterwards."
fi

# ---------- 1. dependencies ----------
if [ "$DO_DEPS" -eq 1 ] && [ "$PREBUILT" -eq 1 ]; then
    # Prebuilt: GTK3, libxkbcommon and libusb are on every desktop already;
    # only the tray-icon library is commonly missing.
    step "Installing runtime dependency (tray icon library)"
    if command -v dnf >/dev/null; then
        PM=(sudo dnf install -y); PKGS=(libappindicator-gtk3)
    elif command -v apt-get >/dev/null; then
        PM=(sudo apt-get install -y); PKGS=(libayatana-appindicator3-1)
    elif command -v pacman >/dev/null; then
        PM=(sudo pacman -S --needed --noconfirm); PKGS=(libappindicator-gtk3)
    elif command -v zypper >/dev/null; then
        PM=(sudo zypper install -y); PKGS=(libappindicator3-1)
    elif command -v xbps-install >/dev/null; then
        PM=(sudo xbps-install -y); PKGS=(libayatana-appindicator-glib)
    else
        PM=(); warn "Unknown package manager. Install libayatana-appindicator3 (or libappindicator3) yourself."
    fi
    if [ "${#PM[@]}" -gt 0 ]; then
        echo "  ${PM[*]} ${PKGS[*]}"
        if confirm "Install it?"; then
            "${PM[@]}" "${PKGS[@]}" || die "Package installation failed."
            ok "Runtime dependency installed"
        else
            warn "Skipped. The driver won't start without an appindicator library."
        fi
    fi
elif [ "$DO_DEPS" -eq 1 ]; then
    step "Installing build and runtime dependencies"
    if command -v dnf >/dev/null; then
        PM=(sudo dnf install -y)
        PKGS=(gcc pkgconf-pkg-config gtk3-devel libxkbcommon-devel libusb1-devel libappindicator-gtk3 gettext)
    elif command -v apt-get >/dev/null; then
        PM=(sudo apt-get install -y)
        PKGS=(build-essential pkg-config libgtk-3-dev libxkbcommon-dev libusb-1.0-0-dev libayatana-appindicator3-1 gettext)
    elif command -v pacman >/dev/null; then
        PM=(sudo pacman -S --needed --noconfirm)
        PKGS=(base-devel pkgconf gtk3 libxkbcommon libusb libappindicator-gtk3 gettext)
    elif command -v zypper >/dev/null; then
        PM=(sudo zypper install -y)
        PKGS=(gcc pkg-config gtk3-devel libxkbcommon-devel libusb-1_0-devel libappindicator3-1 gettext-tools)
    elif command -v xbps-install >/dev/null; then
        PM=(sudo xbps-install -y)
        PKGS=(gcc pkg-config gtk+3-devel libxkbcommon-devel libusb-devel libayatana-appindicator-glib gettext)
    else
        PM=()
        warn "Unknown package manager. Install manually: a C compiler, pkg-config,"
        warn "GTK3 + libxkbcommon + libusb-1.0 development headers, and libappindicator (gtk3)."
    fi
    if [ "${#PM[@]}" -gt 0 ]; then
        echo "  ${PM[*]} ${PKGS[*]}"
        if confirm "Install these packages?"; then
            "${PM[@]}" "${PKGS[@]}" || die "Package installation failed."
            ok "Dependencies installed"
        else
            warn "Skipped. The build may fail if headers are missing."
        fi
    fi
fi

if [ "$PREBUILT" -eq 1 ]; then
    # ---------- 2+3. prebuilt binary: check it can run here ----------
    step "Using the prebuilt driver ($(cat "$REPO_DIR/VERSION" 2>/dev/null || echo "release build"))"
    if command -v ldd >/dev/null; then
        missing="$(ldd "$PREBUILT_BIN" 2>&1 | grep -E 'not found' || true)"
        if [ -n "$missing" ]; then
            printf '%s\n' "$missing" | sed 's/^/    /'
            die "Missing system libraries (above). Install them, or build from source: git clone the repo and run ./install.sh"
        fi
    fi
    ok "All required libraries found"
    SRC_BIN="$PREBUILT_BIN"
else
    # ---------- 2. Rust toolchain ----------
    step "Checking the Rust toolchain (need >= $MIN_RUST)"
    if [ -f "$HOME/.cargo/env" ]; then
        # shellcheck source=/dev/null
        . "$HOME/.cargo/env"
    fi
    command -v cargo >/dev/null || die "cargo not found. Install Rust from https://rustup.rs, or use a prebuilt release instead (see README)."
    RUST_VER="$(rustc --version | awk '{print $2}')"
    version_ge "$RUST_VER" "$MIN_RUST" || die "rustc $RUST_VER is too old (need >= $MIN_RUST). Run: rustup update stable"
    ok "rustc $RUST_VER"

    # ---------- 3. build ----------
    step "Building the driver (release)"
    ( cd "$DRIVER_DIR" && cargo build --release --locked )
    ok "Built $DRIVER_DIR/target/release/$BIN_NAME"
    SRC_BIN="$DRIVER_DIR/target/release/$BIN_NAME"
fi

# ---------- 4. install user files ----------
step "Installing driver to $BIN_DIR"
install -Dm755 "$SRC_BIN" "$BIN_DIR/$BIN_NAME"
for mo in "$DRIVER_DIR"/locale/*/LC_MESSAGES/"$BIN_NAME".mo; do
    [ -e "$mo" ] || continue
    lang="$(basename "$(dirname "$(dirname "$mo")")")"
    install -Dm644 "$mo" "$DATA_DIR/locale/$lang/LC_MESSAGES/$BIN_NAME.mo"
done
install -Dm644 "$DRIVER_DIR/launcher/gotop-tablet.desktop" "$DATA_DIR/applications/gotop-tablet.desktop"
ok "Binary, translations and app launcher installed"
case ":$PATH:" in *":$BIN_DIR:"*) ;; *) warn "$BIN_DIR is not in your PATH (the service doesn't need it)." ;; esac

# ---------- 5. system files (sudo) ----------
if [ "$DO_SYSTEM" -eq 1 ]; then
    step "Installing udev rule and uinput autoload (needs sudo)"
    if [ -d /run/systemd/system ]; then
        SRC_UDEV_RULE="$REPO_DIR/packaging/udev/$UDEV_RULE"
    else
        SRC_UDEV_RULE="$REPO_DIR/packaging/udev/70-gotop-tablet-group.rules"
        if ! id -nG "$LOCAL_USER" | grep -qw input; then
            sudo usermod -aG input "$LOCAL_USER"
            warn "Added $LOCAL_USER to the 'input' group (re-login or restart the watcher service to apply)"
        fi
    fi

    sudo install -Dm644 "$SRC_UDEV_RULE" "/etc/udev/rules.d/$UDEV_RULE"
    sudo install -Dm644 "$REPO_DIR/packaging/modules-load/$MODULES_CONF" "/etc/modules-load.d/$MODULES_CONF"
    sudo modprobe uinput
    sudo udevadm control --reload-rules
    sudo udevadm trigger --action=change --subsystem-match=misc --sysname-match=uinput
    sudo udevadm trigger --action=add --subsystem-match=usb --attr-match=idVendor=08f2 --attr-match=idProduct=6811
    sudo udevadm settle || true
    ok "udev rule: /etc/udev/rules.d/$UDEV_RULE"
    ok "uinput will load at boot: /etc/modules-load.d/$MODULES_CONF"
else
    warn "Skipped system files. Make sure your user can open the tablet and /dev/uinput."
fi

# ---------- 6. systemd user service ----------
if [ "$DO_SERVICE" -eq 1 ]; then
    if [ -d /run/systemd/system ]; then
        SERVICE_NAME+=.service
        step "Installing systemd user service ($SERVICE_NAME)"
        install -Dm644 "$REPO_DIR/packaging/systemd/$SERVICE_NAME" "$UNIT_DIR/$SERVICE_NAME"
        systemctl --user daemon-reload

        # Another copy of the driver would fight over the USB interface.
        if pgrep -x "$BIN_NAME" >/dev/null && ! systemctl --user is-active --quiet "$SERVICE_NAME"; then
            warn "Another '$BIN_NAME' process is running (PID $(pgrep -x "$BIN_NAME" | tr '\n' ' '))."
            warn "Stop it (or the service that starts it) or the two will fight over the tablet."
        fi

        systemctl --user enable "$SERVICE_NAME" >/dev/null
        if systemctl --user restart "$SERVICE_NAME"; then
            sleep 2
            if systemctl --user is-active --quiet "$SERVICE_NAME"; then
                ok "Service running and enabled at login"
            else
                warn "Service enabled but not running yet (tablet unplugged?). Logs:"
                journalctl --user -u "$SERVICE_NAME" -n 5 --no-pager || true
            fi
        fi
    elif [ -d /run/runit ]; then
        step "Installing runit user service ($SERVICE_NAME)"

        mkdir -p "$SV_DIR/$SERVICE_NAME"

        # Create a per-user runsvdir watcher if one isn't running
        if ! pgrep -f "runsvdir $SV_DIR" >/dev/null; then
            WATCHER_DIR="/etc/sv/watcher_$LOCAL_USER"
            sudo install -Dm755 "$RUNIT_DIR/watcher/run" "$WATCHER_DIR/run"
            sudo sed -i \
                -e "s|ph_user|$LOCAL_USER|g" \
                -e "s|ph_home|$LOCAL_HOME|g" \
                -e "s|ph_svdir|$SV_DIR|g"    \
                "$WATCHER_DIR/run"
            sudo ln -sfn "$WATCHER_DIR" "/var/service/watcher_$LOCAL_USER"
        fi

        # install user service
        cp -R "$RUNIT_DIR/sv/." "$SV_DIR/$SERVICE_NAME/"
        chmod -R 755 "$SV_DIR/$SERVICE_NAME/"{run,log/run}
        sed -i "s|ph_home|$LOCAL_HOME|g" "$SV_DIR/$SERVICE_NAME/run"
        sed -i "s|ph_v1060p|$BIN_DIR/$BIN_NAME|g" "$SV_DIR/$SERVICE_NAME/run"

        # Wait briefly for runsvdir to pick up the new service
        for _ in 1 2 3 4 5 6; do
            [ -e "$SV_DIR/$SERVICE_NAME/supervise/ok" ] && break
            sleep 1
        done

        if sv restart "$SV_DIR/$SERVICE_NAME" 2>/dev/null; then
            ok "Service running via runit ($SV_DIR/$SERVICE_NAME)"
        else
            warn "Service installed to $SV_DIR/$SERVICE_NAME; wait a few seconds and check with: sv status $SV_DIR/$SERVICE_NAME"
        fi
    fi
fi

# ---------- 7. hints ----------
step "Done"
if [[ "${XDG_CURRENT_DESKTOP:-}" == *GNOME* ]]; then
    echo "  GNOME: mode changes show as notifications. A tray icon additionally needs the"
    echo "  'AppIndicator and KStatusNotifierItem Support' extension (optional)."
fi
if [ -d /run/systemd/system ]; then
    echo "  Status:     systemctl --user status $SERVICE_NAME"
    echo "  Logs:       journalctl --user -u $SERVICE_NAME -f"
elif [ -d /run/runit ]; then
    echo "  Status:     sv status $SV_DIR/$SERVICE_NAME"
    echo "  Logs:       svlogtail | grep $BIN_NAME"
fi
echo "  Diagnose:   $REPO_DIR/scripts/diagnose.sh"
echo "  Uninstall:  $REPO_DIR/uninstall.sh"
echo
echo "  If the pen doesn't move, unplug and replug the tablet once so the new udev rule applies."
