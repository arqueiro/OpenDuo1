#!/usr/bin/env bash
# Hardened M1 control for duo-wc on Surface Duo 1 (run ON the phone as root).
set -euo pipefail
BIN="${DUO_WC_BIN:-/opt/duo/bin/duo-wc}"
CONF="${DUO_WC_CONF:-/etc/duo-wc/duo-wc.conf}"
DUOCTL="${DUOCTL:-/opt/duo/bin/duoctl}"
LOG="${DUO_WC_LOG:-/var/log/duo/duo-wc-m1.log}"
export DUO_HINGE_GAP_PX="${DUO_HINGE_GAP_PX:-84}"
export RUST_LOG="${RUST_LOG:-info,duo_wc::input=info,smithay::backend::libinput=info}"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/0}"
export DUO_WC_ADMIN_SOCKET="${DUO_WC_ADMIN_SOCKET:-$XDG_RUNTIME_DIR/admin.sock}"
SCALE="${DUO_WC_SCALE:-2.55}"
die() { echo "ERR: $*" >&2; exit 1; }

stop_plasma() {
  systemctl stop sddm 2>/dev/null || true
  # seatd can race libseat; stop during duo-wc bring-up
  systemctl stop seatd 2>/dev/null || true
  pkill -u user -9 -f kwin 2>/dev/null || true
  pkill -u user -9 -f plasmashell 2>/dev/null || true
  pkill -u user -9 -f startplasma 2>/dev/null || true
  pkill -u user -9 -f plasma-dbus 2>/dev/null || true
  sleep 1
  for i in $(seq 1 20); do
    if ! fuser /dev/dri/card0 >/dev/null 2>&1; then echo "card0 free"; return 0; fi
    sleep 0.5
  done
  echo "WARN: card0 still busy"
}

stop_duo_wc() {
  pkill -x duo-wc 2>/dev/null || true
  sleep 1
  pkill -9 -x duo-wc 2>/dev/null || true
}

power_fix() {
  test -x "$DUOCTL" || die "duoctl missing"
  test -S "$DUO_WC_ADMIN_SOCKET" || die "admin socket missing"
  echo "power-fix: DSI-2 then all"
  "$DUOCTL" set_power DSI-2 off || true; sleep 1
  "$DUOCTL" set_power DSI-2 on || true; sleep 0.5
  "$DUOCTL" set_power all off || true; sleep 1
  "$DUOCTL" set_power all on || true; sleep 0.5
  for b in /sys/class/backlight/*; do
    max=$(cat "$b/max_brightness" 2>/dev/null || echo 1023)
    echo $(( max * 8 / 10 )) >"$b/brightness" 2>/dev/null || true
  done
  "$DUOCTL" set_full_redraw on || true
  "$DUOCTL" set_idle_timeout 0 || true
  echo POWER_FIX_OK
}

start_client() {
  local which="${1:-both}"
  export WAYLAND_DISPLAY=wayland-1
  command -v konsole >/dev/null || { echo "no konsole"; return 0; }
  case "$which" in
    left|DSI-1) "$DUOCTL" expect_window DSI-1 8000 || true; nohup konsole >/var/log/duo/client-left.log 2>&1 & ;;
    right|DSI-2) "$DUOCTL" expect_window DSI-2 8000 || true; nohup konsole >/var/log/duo/client-right.log 2>&1 & ;;
    *) "$DUOCTL" expect_window DSI-1 8000 || true; nohup konsole >/var/log/duo/client-left.log 2>&1 &
       sleep 1
       "$DUOCTL" expect_window DSI-2 8000 || true; nohup konsole >/var/log/duo/client-right.log 2>&1 & ;;
  esac
  sleep 1
  echo "CLIENT_OK ($which)"
}

wait_touch() {
  # iptsd virtual devices often appear ~5–10s after libinput init
  echo "waiting for IPTSD touch devices (up to 15s)..."
  udevadm trigger --subsystem-match=input --action=change 2>/dev/null || true
  for i in $(seq 1 30); do
    if grep -q "IPTSD Virtual Touchscreen" "$LOG" 2>/dev/null; then
      grep "IPTSD Virtual Touchscreen" "$LOG" | tail -5
      echo TOUCH_BOUND
      return 0
    fi
    sleep 0.5
  done
  echo "WARN: IPTSD not seen in log yet (touch may still work later)"
  return 0
}

cmd_start() {
  test -x "$BIN" || die "missing $BIN"
  test -f "$CONF" || die "missing $CONF"
  mkdir -p /var/log/duo "$XDG_RUNTIME_DIR"
  chmod 700 "$XDG_RUNTIME_DIR" 2>/dev/null || true
  # ensure iptsd running
  pgrep -x iptsd >/dev/null || {
    for h in /dev/hidraw0 /dev/hidraw1; do
      test -c "$h" && /opt/duo/bin/iptsd "$h" &
    done
    sleep 1
  }
  stop_duo_wc
  stop_plasma
  : >"$LOG"
  nohup env XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" DUO_HINGE_GAP_PX="$DUO_HINGE_GAP_PX" RUST_LOG="$RUST_LOG" \
    "$BIN" --config "$CONF" --scale "$SCALE" --hinge-gap on >>"$LOG" 2>&1 &
  local pid=$!
  echo "duo-wc pid=$pid gap=$DUO_HINGE_GAP_PX"
  for i in $(seq 1 40); do
    grep -q "duo-wc is up" "$LOG" 2>/dev/null && break
    kill -0 "$pid" 2>/dev/null || { tail -40 "$LOG"; die "duo-wc exited"; }
    sleep 0.25
  done
  grep -q "duo-wc is up" "$LOG" || { tail -40 "$LOG"; die "not up"; }
  wait_touch
  sleep 0.5
  power_fix
  start_client both
  cmd_status
  echo START_OK
}

cmd_stop() { stop_duo_wc; echo STOP_OK; }
cmd_restore() {
  stop_duo_wc
  systemctl start sddm
  # leave seatd disabled unless user wants it
  sleep 2
  systemctl is-active sddm || true
  echo RESTORE_OK
}
cmd_status() {
  echo "kernel=$(uname -r) gap_env=$DUO_HINGE_GAP_PX"
  pgrep -a duo-wc || echo no_duo_wc
  systemctl is-active sddm 2>/dev/null | sed "s/^/sddm=/" || true
  pgrep -a iptsd || echo no_iptsd
  if test -S "$DUO_WC_ADMIN_SOCKET" && test -x "$DUOCTL"; then
    "$DUOCTL" get_state 2>/dev/null | python3 -c "
import sys,json
d=json.load(sys.stdin).get(\"ok\") or {}
print(\"lit\",d.get(\"lit\"),\"gap_px\",d.get(\"hinge_gap_px\"),\"scale\",d.get(\"scale\"),\"blanked\",d.get(\"blanked\"))
print(\"windows\",len(d.get(\"windows\") or []))
for w in d.get(\"windows\") or []:
  print(\" \",w.get(\"id\"),w.get(\"app_id\"),w.get(\"placement\"))
" || true
    "$DUOCTL" get_outputs 2>/dev/null | python3 -c "
import sys,json
for o in (json.load(sys.stdin).get(\"ok\") or {}).get(\"outputs\") or []:
  print(o[\"name\"],\"power\",o.get(\"power\"),\"frames\",o.get(\"frames_presented\"),\"xy\",o.get(\"x\"),o.get(\"y\"))
" || true
  fi
  grep "IPTSD Virtual Touchscreen" "$LOG" 2>/dev/null | tail -4 || echo "(no IPTSD lines in log yet)"
}
cmd_touch_check() {
  echo "=== IPTSD processes ==="; pgrep -a iptsd || true
  echo "=== udev WL_OUTPUT ==="
  for e in /dev/input/event261 /dev/input/event263; do
    test -e "$e" || continue
    echo -n "$e "
    udevadm info "$e" 2>/dev/null | grep -E "NAME=|WL_OUTPUT=" | tr "\n" " "
    echo
  done
  echo "=== duo-wc log touch ==="
  grep -E "IPTSD|ignoring a touch|input device" "$LOG" 2>/dev/null | tail -20 || true
  echo "Tap left then right panel; if Konsole focuses, touch works."
  echo "Expected: 0C02→DSI-1 (left), 0C01→DSI-2 (right)"
  echo TOUCH_CHECK_DONE
}
cmd_power_fix() { power_fix; }

case "${1:-help}" in
  start) cmd_start ;;
  stop) cmd_stop ;;
  restore) cmd_restore ;;
  status) cmd_status ;;
  power-fix) cmd_power_fix ;;
  client) start_client "${2:-both}" ;;
  touch-check) cmd_touch_check ;;
  *) echo "Usage: $0 {start|stop|restore|status|power-fix|client|touch-check}" ;;
esac
