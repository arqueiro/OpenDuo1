#!/bin/bash
# Install hingeboard gamepad/keys overlay for OpenDuo Duo1 (no laptop session).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
HB_SRC="${HINGEBOARD_SRC:-/opt/src/hingeboard}"
if [ ! -f "$HB_SRC/hingeboard" ]; then
  # allow running from host-mounted tree after copy
  if [ -f "$ROOT/../../../../hingeboard/hingeboard" ]; then
    HB_SRC="$(cd "$ROOT/../../../../hingeboard" && pwd)"
  elif [ -f /tmp/hingeboard/hingeboard ]; then
    HB_SRC=/tmp/hingeboard
  fi
fi
if [ ! -f "$HB_SRC/hingeboard" ]; then
  echo "hingeboard source not found (set HINGEBOARD_SRC=...)" >&2
  exit 1
fi

echo "Using hingeboard from $HB_SRC"

apt-get update -qq
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
  python3-gi python3-gi-cairo python3-cairo python3-evdev \
  gir1.2-gtk-4.0 gir1.2-gtk4layershell-1.0 libgtk4-layer-shell0 \
  >/dev/null

install -d /usr/local/bin /opt/duo/bin /usr/local/share/applications /etc/udev/rules.d /usr/local/share/openduo

# core hingeboard bits (no session/dock)
tr -d '\r' < "$HB_SRC/hingeboard" > /usr/local/bin/hingeboard
tr -d '\r' < "$HB_SRC/hingeboard-touchpad.py" > /usr/local/bin/hingeboard-touchpad.py
tr -d '\r' < "$HB_SRC/hingeboard-dictate.py" > /usr/local/bin/hingeboard-dictate.py
chmod 755 /usr/local/bin/hingeboard
# strip CR if source came from Windows
sed -i "s/$//" /usr/local/bin/hingeboard /usr/local/bin/hingeboard-*.py /opt/duo/bin/openduo-* 2>/dev/null || true
 /usr/local/bin/hingeboard-touchpad.py /usr/local/bin/hingeboard-dictate.py

# OpenDuo stubs + launchers
install -m 755 "$ROOT/bin/hingeboard-display-mode" /usr/local/bin/hingeboard-display-mode
install -m 755 "$ROOT/bin/openduo-gamepad" /opt/duo/bin/openduo-gamepad
install -m 755 "$ROOT/bin/openduo-hingekeys" /opt/duo/bin/openduo-hingekeys
# also on PATH
ln -sfn /opt/duo/bin/openduo-gamepad /usr/local/bin/openduo-gamepad
ln -sfn /opt/duo/bin/openduo-hingekeys /usr/local/bin/openduo-hingekeys

install -m 644 "$ROOT/org.openduo.Gamepad.desktop" /usr/local/share/applications/
install -m 644 "$ROOT/org.openduo.HingeKeys.desktop" /usr/local/share/applications/
install -m 644 "$ROOT/70-hingeboard-uinput.rules" /etc/udev/rules.d/
udevadm control --reload 2>/dev/null || true
udevadm trigger --subsystem-match=misc 2>/dev/null || true
chmod 666 /dev/uinput 2>/dev/null || true

# ensure input group exists; root already can open uinput
getent group input >/dev/null || groupadd -r input || true

update-desktop-database /usr/local/share/applications 2>/dev/null || true

# mark install
echo "openduo-gamepad $(date -u +%Y%m%dT%H%M%SZ)" > /usr/local/share/openduo/gamepad-installed
echo "Installed: Gamepad + Hinge Keys (no laptop session)"
echo "  Launch: openduo-gamepad   (or app drawer: Gamepad)"
echo "  Panel:  HINGEBOARD_OUTPUT=DSI-2 (default); set DSI-1 to flip"
echo "  Exit:   Phone/Exit on the overlay closes it (does not leave OpenDuo)"
