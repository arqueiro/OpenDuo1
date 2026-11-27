#!/usr/bin/env bash
# Deploy duo-wc binary + Duo1 conf to the phone over SSH (userspace only).
# Usage (from WSL or git-bash with ssh):
#   SSH_HOST=169.254.66.1 bash devices/surface-duo/deploy-duo-wc.sh
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
BIN="$HERE/out/duo-wc"
CONF="$HERE/duo-wc.conf"
KEY="${SSH_KEY:-/mnt/d/CODE/DUO/Linux/keys/duo_bench_ed25519}"
# Windows path fallback when run from git-bash
if [ ! -f "$KEY" ]; then
  KEY="D:/CODE/DUO/Linux/keys/duo_bench_ed25519"
fi
HOST="${SSH_HOST:-169.254.66.1}"
SSH=(ssh -i "$KEY" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=8)
SCP=(scp -i "$KEY" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=8)

test -x "$BIN" || { echo "missing $BIN — build first"; exit 1; }
test -f "$CONF" || { echo "missing $CONF"; exit 1; }

echo "==> $HOST"
"${SSH[@]}" "root@$HOST" 'uname -a; id; test -d /home/user && echo HAS_USER || true'
"${SSH[@]}" "root@$HOST" 'mkdir -p /opt/duo/bin /etc/duo /var/log/duo'
"${SCP[@]}" "$BIN" "root@$HOST:/opt/duo/bin/duo-wc"
"${SCP[@]}" "$CONF" "root@$HOST:/etc/duo/duo-wc.conf"
"${SSH[@]}" "root@$HOST" 'chmod 755 /opt/duo/bin/duo-wc; ls -l /opt/duo/bin/duo-wc; file /opt/duo/bin/duo-wc || true'
# runtime deps check
"${SSH[@]}" "root@$HOST" 'ldd /opt/duo/bin/duo-wc 2>&1 | head -40'
echo DEPLOY_OK
