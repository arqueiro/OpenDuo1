#!/bin/bash
# Start duo-wc on Duo1 for M1 bring-up WITHOUT replacing Plasma permanently.
# Run on the phone as root over SSH after deploy-duo-wc.sh.
#
# Modes:
#   nested   — X11/Wayland nested (if DISPLAY/WAYLAND available) — softest
#   seat     — stop Plasma greeter session briefly and run on KMS (real panels)
#
# Safety: userspace only. Ctrl-C or `systemctl start` Plasma again to recover.
set -euo pipefail
export DUO_HINGE_GAP_PX="${DUO_HINGE_GAP_PX:-84}"
export RUST_LOG="${RUST_LOG:-info}"
CONF="${DUO_WC_CONF:-/etc/duo/duo-wc.conf}"
BIN="${DUO_WC_BIN:-/opt/duo/bin/duo-wc}"

MODE="${1:-help}"

case "$MODE" in
  check)
    echo "kernel=$(uname -r)"
    echo "gap_env=$DUO_HINGE_GAP_PX"
    test -x "$BIN"
    ls -l "$BIN" "$CONF"
    command -v loginctl >/dev/null && loginctl list-sessions || true
    ls /dev/dri/ 2>/dev/null || true
    # connectors if available
    if command -v modetest >/dev/null; then
      modetest -c 2>/dev/null | head -40 || true
    fi
    echo CHECK_OK
    ;;
  seat)
    # Real DRM seat. Stops the graphical session so duo-wc can take the seat.
    echo "Stopping plasma/graphical session (recover: systemctl start sddm or plasma-mobile)..."
    systemctl stop plasma-mobile 2>/dev/null || true
    systemctl stop sddm 2>/dev/null || true
    # common phone plasma unit names
    systemctl stop phosh 2>/dev/null || true
    sleep 1
    # run as user if present (libseat)
    if id user >/dev/null 2>&1; then
      # grant seat access
      loginctl enable-linger user 2>/dev/null || true
      exec sudo -u user env \
        DUO_HINGE_GAP_PX="$DUO_HINGE_GAP_PX" \
        RUST_LOG="$RUST_LOG" \
        XDG_RUNTIME_DIR="/run/user/$(id -u user)" \
        "$BIN" --config "$CONF"
    else
      exec "$BIN" --config "$CONF"
    fi
    ;;
  help|*)
    cat <<EOF
Usage: $0 {check|seat}
  check  — binary, conf, dri, sessions
  seat   — stop Plasma and run duo-wc on both panels (M1)
Env:
  DUO_HINGE_GAP_PX=84 (Duo1 default here)
  DUO_WC_CONF=/etc/duo/duo-wc.conf
Recover Plasma after seat test:
  systemctl start sddm   # or whatever starts your GUI
  # or reboot via ABL tethered image
EOF
    ;;
esac
