#!/bin/bash
# Install Weather + Discover launch wrappers for Duo1 OpenDuo session.
set -euo pipefail
mkdir -p /opt/duo/bin /usr/local/share/applications /usr/local/lib/duo-wc/session.d

cat > /opt/duo/bin/run-weather << 'E'
#!/bin/bash
set -euo pipefail
[ -f /run/duo-wc/session.env ] && . /run/duo-wc/session.env
export HOME="${HOME:-/root}" GDK_BACKEND=wayland ADW_DISABLE_PORTAL=1
export GSK_RENDERER="${GSK_RENDERER:-cairo}"
exec /usr/share/org.gnome.Weather/org.gnome.Weather "$@"
E
chmod 755 /opt/duo/bin/run-weather

cat > /opt/duo/bin/run-discover << 'E'
#!/bin/bash
set -euo pipefail
[ -f /run/duo-wc/session.env ] && . /run/duo-wc/session.env
export HOME="${HOME:-/root}"
export QT_QPA_PLATFORM=wayland
export QT_WAYLAND_DISABLE_WINDOWDECORATION=1
export QT_QUICK_CONTROLS_STYLE=org.kde.desktop
export QT_QUICK_CONTROLS_MOBILE=0
export XDG_CURRENT_DESKTOP="${XDG_CURRENT_DESKTOP:-KDE}"
export GDK_BACKEND=wayland
exec /usr/bin/plasma-discover "$@"
E
chmod 755 /opt/duo/bin/run-discover

cat > /usr/local/share/applications/org.gnome.Weather.desktop << 'E'
[Desktop Entry]
Type=Application
Name=Weather
Icon=org.gnome.Weather
Exec=/opt/duo/bin/run-weather
TryExec=/opt/duo/bin/run-weather
DBusActivatable=false
StartupNotify=true
Categories=GNOME;GTK;Utility;Core;
E

cat > /usr/local/share/applications/org.kde.discover.desktop << 'E'
[Desktop Entry]
Type=Application
Name=Discover
Icon=plasmadiscover
Exec=/opt/duo/bin/run-discover %F
TryExec=/opt/duo/bin/run-discover
DBusActivatable=false
StartupNotify=true
Categories=Qt;KDE;System;
GenericName=Software Center
E

update-desktop-database /usr/local/share/applications 2>/dev/null || true
echo weather-discover-wrappers-ok
