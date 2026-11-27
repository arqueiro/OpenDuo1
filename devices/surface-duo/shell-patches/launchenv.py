"""Ensure apps launched from duo-shell get a working session environment.

duo-wc starts the shell with WAYLAND_SOCKET (trusted). Gio.AppInfo.launch
can hand that (or omit DBUS_SESSION_BUS_ADDRESS) to children, which breaks
Qt/KDE apps (Discover) and crashes some GTK apps (Software).
"""

from __future__ import annotations

import os
from pathlib import Path

from gi.repository import Gio

_SESSION_ENV = Path("/run/duo-wc/session.env")

# Apps that should open on the panel the user tapped (not a fixed DSI).
_PANEL_BOUND = {
    "org.openduo.Gamepad.desktop",
    "org.openduo.HingeKeys.desktop",
}


def _load_session_env() -> dict:
    env = {}
    if _SESSION_ENV.is_file():
        for line in _SESSION_ENV.read_text(encoding="utf-8", errors="replace").splitlines():
            line = line.strip()
            if not line.startswith("export "):
                continue
            body = line[len("export ") :]
            if "=" not in body:
                continue
            key, val = body.split("=", 1)
            val = val.strip().strip("'").strip('"')
            env[key] = val
    uid = os.getuid()
    env.setdefault("HOME", os.environ.get("HOME") or "/root")
    env.setdefault("XDG_RUNTIME_DIR", f"/run/user/{uid}")
    env.setdefault("DBUS_SESSION_BUS_ADDRESS", f"unix:path=/run/user/{uid}/bus")
    env.setdefault("WAYLAND_DISPLAY", "/run/duo-wc/wayland-1")
    wd = os.environ.get("WAYLAND_DISPLAY") or ""
    if wd.startswith("/"):
        env["WAYLAND_DISPLAY"] = wd
    env.setdefault("GDK_BACKEND", "wayland")
    env.setdefault("QT_QPA_PLATFORM", "wayland")
    env.setdefault("QT_QUICK_CONTROLS_STYLE", "org.kde.desktop")
    env.setdefault("QT_QUICK_CONTROLS_MOBILE", "0")
    env.setdefault("ADW_DISABLE_PORTAL", "1")
    env.setdefault("DUO_WC_ADMIN_SOCKET", "/run/duo-wc/admin.sock")
    env.setdefault("DUO_WC_SOCKET", "/run/duo-wc/duo-wc.sock")
    env.setdefault("PATH", "/opt/duo/bin:/usr/local/bin:/usr/bin:/bin")
    for k in (
        "LANG",
        "LC_ALL",
        "XDG_DATA_DIRS",
        "DISPLAY",
        "DUO_WC_SOCKET",
        "PIPEWIRE_RUNTIME_DIR",
        "PULSE_SERVER",
    ):
        if k in os.environ and k not in env:
            env[k] = os.environ[k]
    return env


def prepare_context(context=None, output=None, app_id=None):
    if context is None:
        context = Gio.AppLaunchContext()
    for key, val in _load_session_env().items():
        context.setenv(key, val)
    try:
        context.unsetenv("WAYLAND_SOCKET")
    except Exception:
        context.setenv("WAYLAND_SOCKET", "")

    # Gamepad / hinge overlay: bind to the panel that was tapped.
    if output and (app_id in _PANEL_BOUND or (app_id or "").startswith("org.openduo.Gamepad")):
        other = "DSI-1" if output == "DSI-2" else "DSI-2"
        context.setenv("HINGEBOARD_OUTPUT", output)
        context.setenv("HINGEBOARD_OTHER", other)
        context.setenv("HINGEBOARD_ROTATE_AUTO", "1")
    return context


def launch_info(info, context=None, action=None, output=None):
    app_id = ""
    try:
        app_id = info.get_id() or ""
    except Exception:
        app_id = ""
    ctx = prepare_context(context, output=output, app_id=app_id)
    if (
        action
        and isinstance(info, Gio.DesktopAppInfo)
        and action in (info.list_actions() or [])
    ):
        info.launch_action(action, ctx)
    else:
        info.launch([], ctx)
