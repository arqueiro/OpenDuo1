#!/bin/bash
# Apply working OpenDuo Duo1 touch map (user-confirmed):
#   left  045E:0C02 -> DSI-2
#   right 045E:0C01 -> DSI-1
#   identity calibration matrix
set -euo pipefail
python3 - <<'PY'
import glob, os
rules = []
for path in sorted(glob.glob("/sys/class/input/event*/device/name")):
    name = open(path).read().strip()
    ev = path.split("/")[4]
    if name == "IPTSD Virtual Touchscreen 045E:0C02":
        rules.append(
            f'KERNEL=="{ev}", ENV{{WL_OUTPUT}}="DSI-2", '
            f'ENV{{LIBINPUT_CALIBRATION_MATRIX}}="1 0 0 0 1 0"'
        )
    elif name == "IPTSD Virtual Touchscreen 045E:0C01":
        rules.append(
            f'KERNEL=="{ev}", ENV{{WL_OUTPUT}}="DSI-1", '
            f'ENV{{LIBINPUT_CALIBRATION_MATRIX}}="1 0 0 0 1 0"'
        )
    elif name.startswith("IPTSD Virtual Stylus"):
        rules.append(f'KERNEL=="{ev}", ENV{{LIBINPUT_IGNORE_DEVICE}}="1"')
text = "\n".join(rules) + "\n"
os.makedirs("/run/udev/rules.d", exist_ok=True)
os.makedirs("/etc/udev/rules.d", exist_ok=True)
open("/run/udev/rules.d/90-duo-touch.rules", "w").write(text)
open("/etc/udev/rules.d/90-duo-touch-openduo.rules", "w").write(text)
print(text, end="")
PY
udevadm control --reload 2>/dev/null || true
for e in /sys/class/input/event*; do
  n=$(cat "$e/device/name" 2>/dev/null || true)
  case "$n" in IPTSD*) udevadm trigger --action=change "$e" 2>/dev/null || true ;; esac
done
udevadm settle -t 3 2>/dev/null || true
