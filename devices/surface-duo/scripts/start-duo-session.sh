#!/bin/bash
export PATH=/usr/local/bin:/opt/duo/bin:/usr/bin:/bin
export XDG_RUNTIME_DIR=/run/user/0
export DUO_HINGE_GAP_PX=84
export RUST_LOG=info
export HOME=/root
exec /opt/duo/bin/duo-wc --config /etc/duo-wc/duo-wc.conf --scale 2.55 --hinge-gap on -- /usr/local/lib/duo-wc/session
