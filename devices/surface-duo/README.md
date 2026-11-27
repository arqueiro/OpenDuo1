# Surface Duo 1 (OpenDuo device track)

**SoC:** Qualcomm SM8150 (Snapdragon 855), codename *epsilon*  
**Upstream OpenDuo:** Surface Duo 2 only — this tree is the **Duo 1 port**  
**Plan:** [docs/PORT-DUO1.md](../../docs/PORT-DUO1.md)  
**Config:** [device.conf](device.conf)

> **Do not** flash Duo 2 release images or run `install-openduo.sh` against a Duo 1.

## What works (bring-up status)

| Area | Status | Notes |
|---|---|---|
| Boot | Works | ABL tethered `fastboot boot` Debian on `win` (PARTLABEL) |
| Both panels | Works | 1350×1800 @ scale 2.55, hinge gap 84 px |
| Touch | Works | iptsd `045E:0C01` / `0C02` → `WL_OUTPUT` DSI-1/2 |
| duo-wc + duo-shell | Works | OpenDuo session via `openduo-start` |
| Power key | Works | logind ignore + duo-wc blank/unblank |
| Weather / Discover / Software | Works | launch wrappers + session D-Bus env |
| Gamepad overlay | Works | hingeboard pad mode, panel follows tap, rotation follow |
| Auto-rotate | Partial | gravity bridge; verify after session changes |
| Camera | Partial | app opens, pipeline incomplete |
| WOA UEFI | Not used | ABL + `win` preferred |

## Safety

- Never lock the bootloader or flash `boot_*` / `vbmeta_*` / custom AVB keys  
- Prefer **tethered** `fastboot boot` (cold boot returns to Android)  
- Address storage by **PARTLABEL / by-name only**  
- One storage-risk change per cycle; verify over SSH first  

## Layout

```
devices/surface-duo/
  README.md
  device.conf
  duo-wc.conf
  logind-power-key.conf
  build-duo-wc-wsl.sh
  deploy-duo-wc.sh
  host-duo-wc.bat
  scripts/          # openduo-start, weather/discover wrappers
  shell-patches/    # launchenv + duo-shell launch hooks
  gamepad/          # hingeboard pad-only OpenDuo install
```

## Host workflow (Windows + USB NCM)

```bat
fastboot --set-active=a
fastboot boot path\to\duo-debian.img

ssh -i path\to\ssh_key root@169.254.66.1

devices\surface-duo\host-duo-wc.bat start-shell
devices\surface-duo\host-duo-wc.bat restore
```

Prefer `169.254.66.1` over `10.66.0.1` on Windows UsbNcm.

## Build duo-wc (aarch64)

```bash
./devices/surface-duo/build-duo-wc-wsl.sh
./devices/surface-duo/deploy-duo-wc.sh
```

Env: `DUO_HINGE_GAP_PX=84` (Duo2 default is 66).

## Gamepad

From [brysonwf/hingeboard](https://github.com/brysonwf/hingeboard) (GPL-2.0), **pad mode only** (no Phosh laptop session):

```bash
# on device
bash devices/surface-duo/gamepad/install-openduo-gamepad.sh   # or copy tree to phone
openduo-gamepad          # opens on the panel you launched from
openduo-gamepad-stop
```

Needs `duoctl exec-trusted` for layer-shell. `HINGEBOARD_ROTATE_AUTO=1` follows panel rotation.

## Touch map (stock duo-hw)

| Digitizer | Panel |
|---|---|
| `045E:0C02` | DSI-1 |
| `045E:0C01` | DSI-2 |

## License

OpenDuo: GPL-3.0. Hingeboard-derived files: GPL-2.0-or-later (compatible).
