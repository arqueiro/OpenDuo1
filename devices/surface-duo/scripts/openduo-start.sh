#!/bin/bash
# Start OpenDuo shell on Duo1 (ABL + Debian on win).
# Touch: leave stock duo-hw mapping alone (do not rewrite WL_OUTPUT).
# Power: logind must ignore KEY_POWER so duo-wc blanks/unblanks only.
set -euo pipefail

# logind owns poweroff by default — that is what sent us to the boot menu
install -d /etc/systemd/logind.conf.d
cat > /etc/systemd/logind.conf.d/50-duo-wc-power-key.conf <<'L'
# duo-wc owns the power key: short press blanks/unblanks panels.
[Login]
HandlePowerKey=ignore
HandlePowerKeyLongPress=ignore
L
systemctl kill -s HUP systemd-logind 2>/dev/null || true

mkdir -p /etc/duo-wc /run/duo-wc /root/.config/duo2
cat > /etc/duo-wc/duo-wc.conf <<'C'
hinge_gap = on
scale = 2.55
idle_timeout = 0
touch_wake = off
power_key_suspend = off
edge_swipe = off
edge_zone = 8
back_swipe = off
full_redraw = off
scanout = on
sensor_users = duo-posed,root
C
echo squeekboard > /root/.config/duo2/osk

# stock duo-hw owns touch — do not thrash udev maps
cat > /opt/duo/bin/openduo-touch-map <<'T'
#!/bin/bash
echo "openduo-touch-map: stock duo-hw rules (no override)"
cat /run/udev/rules.d/90-duo-touch.rules 2>/dev/null || true
T
chmod 755 /opt/duo/bin/openduo-touch-map
rm -f /etc/udev/rules.d/90-duo-touch-openduo.rules

# stop plasma / old compositor
systemctl stop duo-wc-m1 2>/dev/null || true
pkill -9 -x duo-wc 2>/dev/null || true
pkill -9 -f '/usr/local/bin/duo-shell' 2>/dev/null || true
pkill -9 -x phosh-osk-stub 2>/dev/null || true
pkill -9 -x squeekboard 2>/dev/null || true
systemctl stop sddm 2>/dev/null || true
pkill -u user -9 -f 'kwin|plasmashell|startplasma' 2>/dev/null || true
sleep 2

cat > /etc/systemd/system/duo-wc-m1.service <<'U'
[Unit]
Description=OpenDuo duo-wc + shell (Duo1)
After=local-fs.target duo-hw.service

[Service]
Type=simple
Environment=PATH=/usr/local/bin:/opt/duo/bin:/usr/bin:/bin
Environment=XDG_RUNTIME_DIR=/run/duo-wc
Environment=DUO_HINGE_GAP_PX=84
Environment=RUST_LOG=info
Environment=HOME=/root
Environment=DUO_WC_ADMIN_SOCKET=/run/duo-wc/admin.sock
ExecStartPre=/bin/mkdir -p /run/duo-wc
ExecStart=/opt/duo/bin/duo-wc --config /etc/duo-wc/duo-wc.conf --scale 2.55 --hinge-gap on -- /usr/local/lib/duo-wc/session
Restart=on-failure
RestartSec=2
PrivateTmp=no

[Install]
WantedBy=multi-user.target
U
systemctl daemon-reload
systemctl reset-failed duo-wc-m1 2>/dev/null || true
systemctl start duo-wc-m1
systemctl start duo1-rotate-bridge 2>/dev/null || true

for i in $(seq 1 40); do
  if systemctl is-active --quiet duo-wc-m1 && test -S /run/duo-wc/admin.sock; then
    break
  fi
  sleep 0.25
done

export DUO_WC_ADMIN_SOCKET=/run/duo-wc/admin.sock
export XDG_RUNTIME_DIR=/run/duo-wc
export PATH=/usr/local/bin:$PATH
duoctl set_edge_swipe off >/dev/null 2>&1 || true
duoctl set_idle_timeout 0 >/dev/null 2>&1 || true
duoctl set_power DSI-2 off >/dev/null 2>&1 || true
sleep 1
duoctl set_power all on >/dev/null 2>&1 || true
for b in /sys/class/backlight/*; do
  max=$(cat "$b/max_brightness" 2>/dev/null || echo 1023)
  echo $((max*8/10)) >"$b/brightness" 2>/dev/null || true
done

echo "duo-wc-m1=$(systemctl is-active duo-wc-m1) pid=$(pgrep -n -x duo-wc || true)"
echo "HandlePowerKey=$(busctl get-property org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager HandlePowerKey 2>/dev/null || true)"
pgrep -af "duo-shell|squeek" | grep -v bash | head -3 || true
test -S /run/duo-wc/admin.sock && echo SOCK_OK
echo OPENDUO_START_OK
