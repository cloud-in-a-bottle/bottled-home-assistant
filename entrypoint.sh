#!/bin/bash
set -euo pipefail

# Bottle passes every var as both BOTTLE_* and the legacy OPENHOST_*.
CONFIG_DIR="${BOTTLE_APP_DATA_DIR:-/config}"
# With network_host the container shares the host's network, so HA must bind
# the port the router allocated rather than its usual 8123.
PORT="${BOTTLE_LOCAL_PORT:-8123}"

mkdir -p "$CONFIG_DIR"
cd "$CONFIG_DIR"

# First run: a minimal config that pulls the http block from a file we own.
# Everything else in configuration.yaml is the user's to edit.
if [ ! -f configuration.yaml ]; then
    cat > configuration.yaml <<'EOF'
# Loads the standard set of integrations (frontend, discovery, automations, ...).
default_config:

# Managed by the Bottle wrapper and rewritten on every start; don't edit it,
# and keep this include so HA listens where the Bottle router expects.
http: !include bottle_http.yaml

automation: !include automations.yaml
script: !include scripts.yaml
scene: !include scenes.yaml
EOF
    touch automations.yaml scripts.yaml scenes.yaml
fi

# Rewritten every start, since the allocated port is only known at runtime.
# Bind loopback only: host networking would otherwise expose HA on the LAN,
# bypassing the router's owner auth. The router is the only client and it
# sets a sanitized X-Forwarded-For, so trust it from loopback.
cat > bottle_http.yaml <<EOF
server_host: 127.0.0.1
server_port: $PORT
use_x_forwarded_for: true
trusted_proxies:
  - 127.0.0.1
  - ::1
EOF

if ! grep -qE '^http:[[:space:]]*!include[[:space:]]+bottle_http\.yaml' configuration.yaml; then
    echo "WARNING: configuration.yaml does not contain 'http: !include bottle_http.yaml';" \
         "Home Assistant may not listen on 127.0.0.1:$PORT and the Bottle router won't reach it." >&2
fi

# Same as the image's own s6 run script.
export PYTHONMALLOC="${PYTHONMALLOC:-mimalloc}"
exec python3 -P -m homeassistant --config "$CONFIG_DIR"
