#!/bin/bash
# Duo1 OpenDuo UX fixes: weather, chromium, konsole, rotation bridge
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

apt-get -q update
apt-get -q -y --no-install-recommends install \
  gnome-weather pulseaudio-utils hunspell-en-us \
  2>&1 | tail -20

install -d /usr/local/lib/duo-apps /usr/local/share/applications

# Chromium: root session needs no-sandbox
cat > /usr/local/lib/duo-apps/chromium-duo << 'EOF'
#!/bin/sh
exec /usr/bin/chromium \
  --no-sandbox \
  --disable-gpu-sandbox \
  --ozone-platform=wayland \
  --enable-features=UseOzonePlatform \
  "$@"
EOF
chmod 755 /usr/local/lib/duo-apps/chromium-duo

cat > /usr/local/share/applications/chromium.desktop << 'EOF'
[Desktop Entry]
Version=1.0
Name=Chromium Web Browser
GenericName=Web Browser
Comment=Access the Internet
Exec=/usr/local/lib/duo-apps/chromium-duo %U
Terminal=false
Type=Application
Icon=chromium
Categories=Network;WebBrowser;
MimeType=text/html;text/xml;application/xhtml+xml;x-scheme-handler/http;x-scheme-handler/https;
StartupNotify=true
StartupWMClass=chromium
EOF

# Konsole profile (empty session name warning)
mkdir -p /root/.local/share/konsole /root/.config
cat > /root/.local/share/konsole/OpenDuo.profile << 'EOF'
[General]
Command=/bin/bash
Name=OpenDuo
Parent=FALLBACK/
EOF
cat > /root/.config/konsolerc << 'EOF'
[Desktop Entry]
DefaultProfile=OpenDuo.profile

[Favorite Profiles]
Favorites=OpenDuo.profile
EOF
cat > /usr/local/bin/konsole-duo << 'EOF'
#!/bin/sh
exec /usr/bin/konsole --profile OpenDuo "$@"
EOF
chmod 755 /usr/local/bin/konsole-duo
cat > /usr/local/share/applications/org.kde.konsole.desktop << 'EOF'
[Desktop Entry]
Type=Application
Name=Konsole
GenericName=Terminal
Comment=Terminal emulator
Exec=konsole-duo
Icon=utilities-terminal
Categories=System;TerminalEmulator;
Terminal=false
StartupNotify=true
EOF
update-desktop-database /usr/local/share/applications 2>/dev/null || true

# duo-posed conf so shell Auto-rotate is not "Locked"
cat > /etc/duo-posed.conf << 'EOF'
# Surface Duo 1 — OpenDuo shell reads this for Auto-rotate tile
enabled = on
auto_pose = on
auto_rotate = on
forward_posture = on
panels = both
admin_socket = /run/user/0/admin.sock
EOF

# Install duo-posed files if staged
t=/tmp/posed/sensors
if [ -f "$t/duo-posed/duo-posed" ]; then
  getent passwd duo-posed >/dev/null || useradd --system --user-group --no-create-home \
    --home-dir /nonexistent --shell /usr/sbin/nologin duo-posed || true
  install -d /usr/local/lib/duo-posed
  install -m 0644 "$t/duo-posed/duo2_ssc.py" "$t/duo-posed/posepolicy.py" /usr/local/lib/duo-posed/
  install -m 0755 "$t/duo-posed/duo-posed" "$t/duo-posed/duo2-ssc" /usr/local/bin/
  sed -i 's/\r$//' /usr/local/bin/duo-posed /usr/local/bin/duo2-ssc
  [ -f "$t/dist/duo-posed.service" ] && install -m 0644 "$t/dist/duo-posed.service" /etc/systemd/system/duo-posed.service
  install -m 0644 "$t/dist/duo-posed.conf" /etc/duo-posed.conf.dist 2>/dev/null || true
fi

# sensor_users in duo-wc conf
if [ -f /etc/duo-wc/duo-wc.conf ]; then
  if grep -q '^#sensor_users' /etc/duo-wc/duo-wc.conf; then
    sed -i 's/^#sensor_users.*/sensor_users = duo-posed,root/' /etc/duo-wc/duo-wc.conf
  elif ! grep -q '^sensor_users' /etc/duo-wc/duo-wc.conf; then
    echo 'sensor_users = duo-posed,root' >> /etc/duo-wc/duo-wc.conf
  fi
fi

# Duo1 rotation bridge (iio-sensor-proxy -> duoctl)
cat > /usr/local/bin/duo1-rotate-bridge << 'EOF'
#!/usr/bin/env python3
import os, subprocess, time
SOCK = os.environ.get("DUO_WC_ADMIN_SOCKET", "/run/user/0/admin.sock")
ENV = {**os.environ, "DUO_WC_ADMIN_SOCKET": SOCK,
       "XDG_RUNTIME_DIR": os.environ.get("XDG_RUNTIME_DIR", "/run/user/0")}
MAP = {"normal": 0, "bottom-up": 180, "left-up": 90, "right-up": 270}

def get_orient():
    try:
        subprocess.run(["busctl", "call", "net.hadess.SensorProxy",
            "/net/hadess/SensorProxy", "net.hadess.SensorProxy", "ClaimAccelerometer"],
            check=False, capture_output=True)
        out = subprocess.check_output([
            "busctl", "get-property", "net.hadess.SensorProxy",
            "/net/hadess/SensorProxy", "net.hadess.SensorProxy",
            "AccelerometerOrientation"], text=True)
        parts = out.strip().split('"', 2)
        if len(parts) >= 2:
            return parts[1].strip()
    except Exception as e:
        print("orient err", e, flush=True)
    return None

def set_rot(deg):
    for outp in ("DSI-1", "DSI-2"):
        subprocess.run(["duoctl", "set_rotation", outp, str(deg)], env=ENV, check=False)

def auto_on():
    conf = "/etc/duo-posed.conf"
    if not os.path.exists(conf):
        return True
    text = open(conf).read().lower()
    if "auto_rotate" in text and ("auto_rotate = off" in text or "auto_rotate=off" in text):
        return False
    return True

def main():
    last = None
    print("duo1-rotate-bridge sock=%s" % SOCK, flush=True)
    while True:
        if auto_on():
            o = get_orient()
            if o and o in MAP:
                deg = MAP[o]
                if deg != last:
                    print("rotate", o, deg, flush=True)
                    set_rot(deg)
                    last = deg
        time.sleep(0.5)

if __name__ == "__main__":
    main()
EOF
chmod 755 /usr/local/bin/duo1-rotate-bridge

cat > /etc/systemd/system/duo1-rotate-bridge.service << 'EOF'
[Unit]
Description=Duo1 accelerometer to duo-wc rotation
After=iio-sensor-proxy.service

[Service]
Environment=DUO_WC_ADMIN_SOCKET=/run/user/0/admin.sock
Environment=XDG_RUNTIME_DIR=/run/user/0
Environment=PATH=/usr/local/bin:/usr/bin:/bin
ExecStart=/usr/local/bin/duo1-rotate-bridge
Restart=on-failure
RestartSec=2

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl restart iio-sensor-proxy 2>/dev/null || true
if pgrep -x duo-wc >/dev/null; then
  systemctl restart duo1-rotate-bridge
  systemctl enable duo1-rotate-bridge 2>/dev/null || true
fi

# restart shell so it re-reads weather app + posed conf
pkill -f '/usr/local/bin/duo-shell' 2>/dev/null || true
# session will restart shell

echo FIXES_APPLIED
ls /usr/share/applications/org.gnome.Weather.desktop 2>/dev/null || ls /usr/share/applications/*eather* 2>/dev/null || echo no_weather_desktop
timeout 2 /usr/local/lib/duo-apps/chromium-duo --version 2>&1 | head -2 || true
systemctl is-active duo1-rotate-bridge iio-sensor-proxy 2>/dev/null || true
busctl call net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy ClaimAccelerometer 2>&1 || true
sleep 1
busctl get-property net.hadess.SensorProxy /net/hadess/SensorProxy net.hadess.SensorProxy AccelerometerOrientation 2>&1 || true
sleep 3
pgrep -af duo-shell | head -2 || echo shell_not_yet
journalctl -u duo1-rotate-bridge -n 8 --no-pager 2>&1 | tail -10
