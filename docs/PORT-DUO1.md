# Port OpenDuo → Surface Duo 1 (SM8150)

**Status:** M1 userspace bring-up usable (OpenDuo shell on ABL Debian)  
**Repo:** `OpenDuo working tree` (clone of github.com/arqueiro/OpenDuo)  
**Phone:** Surface Duo 1 serial *(your Duo 1)* (epsilon / SM8150)  
**Existing stack:** linuxduobench/sam1am — Debian 13 Plasma on `win`, ABL `fastboot boot`, kernel 6.19.0-00092  

OpenDuo upstream is **Duo 2 only**. This document is the Duo 1 port track. Do not install Duo 2 release images on this phone.

## Safety (absolute)

From OpenDuo + linuxduobench brick record:

- Never `fastboot flashing lock` / lock_critical  
- Never flash `boot_*`, `vbmeta_*`, custom AVB keys  
- Prefer **ABL tethered boot** (`fastboot boot`) until Duo1 WOA path is proven  
- Never address partitions only by `sdX` letter — use PARTLABEL / by-name  
- Keep `GAMES_COMPLETE` and partition backups offline  
- One risky change per boot cycle; RAM-boot / SSH verify before writing storage  

## Goals

| Milestone | Deliverable | Done when |
|---|---|---|
| **M0** | Scaffold + docs | `devices/surface-duo/` + this plan exist |
| **M1** | Shared UX on current kernel | `duo-wc` (and later shell) runs on Duo1 Debian via ABL, both panels |
| **M2** | Device services | touch/sensors/power wired to Duo1 (iptsd/libssc paths) |
| **M3** | Kernel track | SM8150 series builds (6.19 carry-forward and/or 7.x port) |
| **M4** | Image + install | Duo1 rootfs/esp recipe; still restore-friendly |
| **M5** | Optional WOA UEFI | Only if needed; after M1–M4 stable |

## Architecture choice (boot)

**Phase 1 (now):** Keep **ABL + existing `win` root** (or a second directory on `win`).  
Install OpenDuo userspace (compositor/shell) **on top of** or **beside** current Debian without flashing boot.

**Phase 2 (later):** Full OpenDuo image layout (userdata→root, stock partitions kept) with Duo1-specific install script, still no careless `fastboot flash`.

## What is shared vs device-specific

### Shared (reuse from OpenDuo as-is or with small config)

- `compositor/duo-wc` (panel size / hinge gap via config)  
- `shell/duo-shell`, `shell/duo-settings`  
- Most of `hotspot/`, `firewall/`, `homecrypt/`, `maint/`, `devmode/`, `android/` (Waydroid)  
- Posture *policy* ideas in `sensors/` (not Duo2 hexagon registry)

### Device-specific (must be Duo1 / SM8150)

| Area | Duo 2 | Duo 1 source |
|---|---|---|
| Kernel + DTB | `kernel/patches` SM8350 | linuxduobench series SM8150 |
| Touch | `duo2-touchd` + libsurfacetouch | **iptsd** + spi-hid-duo (045E:0C01/0C02) |
| Sensors | hexagonrpcd duo2 conf | libssc + duo-ssc-read + hexagonrpcd sdsp (existing) |
| Audio UCM | sm8350 SurfaceDuo2 | sm8150 / wcd934x paths from linuxduobench |
| Firmware tree | `qcom/sm8350/microsoft` | `qcom/sm8150/microsoft` from phone partitions |
| Boot | WOA UEFI Duo2 + systemd-boot | ABL `make-abl-image` + duo-debian.img first |
| Panels | 1344×1892, gap 66 px | ~1350×1800 (or 1587×2118 native), gap ~33 logical @2.55 ≈ measure |
| Pen | Slim Pen 2 stack | optional / later |

## Existing assets on this machine

| Asset | Path |
|---|---|
| OpenDuo tree | `OpenDuo working tree` |
| Duo1 kernel/modules | `debian-root/kernel-out/`, WSL `/root/build-duo` |
| Boot images | `images/duo-debian.img` (00092) |
| Debian root tarball | `debian-root/duo-debian-root.tar.zst` |
| Sensor debs | `debian-root/sensor-debs/` |
| linuxduobench | `linuxduobench-sam1am/` |
| Boot script | `boot-duo-debian.bat` |
| Games backup | `backup\...\GAMES_COMPLETE\` |

## M1 procedure (next engineering work)

1. Read `compositor/duo-wc/dist/duo-wc.conf` and document every Duo2-hardcoded size.  
2. Add Duo1 section: connectors `DSI-1`/`DSI-2`, physical size, hinge gap, scale ~2.5–2.55.  
3. Cross-build `duo-wc` aarch64 (`compositor/duo-wc/build-aarch64.sh`) on WSL/Docker.  
4. Install binary + conf onto phone over SSH (`win` root); run under seat of user `user` **or** a nested session first.  
5. Verify: both CRTCs, touch mapping, no brick path (userspace only).  
6. Only then pull in `duo-shell`.

### Completion criteria for M1

- [x] aarch64 `duo-wc` built (WSL, no Docker) → `devices/surface-duo/out/duo-wc`  
- [x] Duo1 conf + `DUO_HINGE_GAP_PX` runtime override in layout  
- [ ] Deploy + `run-duo-wc-m1.sh check` on device  
- [ ] Both panels light under duo-wc  
- [ ] Touch hits correct panel  
- [ ] Can exit back to Plasma or getty without reboot loop  
- [ ] Documented start/stop commands in `devices/surface-duo/README.md`

## Non-goals (for now)

- Flashing Duo2 ESP/rootfs images  
- Replacing working ABL boot with untested UEFI  
- Claiming call/SMS parity until modem path is ported and tested  

## References

- OpenDuo `docs/DEVICES.md` (multi-device proposal)  
- OpenDuo `docs/INSTALL.md` / `RESTORE.md` / `AGENTS.md`  
- linuxduobench `CLAUDE.md` / `docs/brick-record.md`  
- Local `README-BOOT.md`


## Public GitHub notes

- Device track lives under `devices/surface-duo/` (scripts, conf, gamepad, shell patches).
- Do **not** commit: built `duo-wc` binaries, SSH keys, `*.log`, screenshot dumps, personal `local.env`.
- Upstream remote may still be Duo2-focused; keep Duo1 work on branch `duo1-port` until reviewed.
- Fork of [brysonwf/hingeboard](https://github.com/brysonwf/hingeboard) gamepad bits are vendored under `devices/surface-duo/gamepad/` with OpenDuo-specific launch/rotation/panel binding.
