#!/bin/bash
set -euo pipefail

# Bottle passes every var as both BOTTLE_* and the legacy OPENHOST_*.
CONFIG_DIR="${BOTTLE_APP_DATA_DIR:-/config}"
# With network_host the container shares the host's network, so HA must bind
# the port the router allocated rather than its usual 8123.
PORT="${BOTTLE_LOCAL_PORT:-8123}"

mkdir -p "$CONFIG_DIR/.storage"
cd "$CONFIG_DIR"

# First run: a minimal config. It's the user's to edit from then on.
if [ ! -f configuration.yaml ]; then
    cat > configuration.yaml <<'EOF'
# Loads the standard set of integrations (frontend, discovery, automations, ...).
default_config:

automation: !include automations.yaml
script: !include scripts.yaml
scene: !include scenes.yaml
EOF
    touch automations.yaml scripts.yaml scenes.yaml
fi

# Earlier versions of this app configured HTTP via YAML. HA now ignores that
# (after a one-time import that needs confirming in the UI), so drop it.
sed -i -E '/^http:[[:space:]]*!include[[:space:]]+bottle_http\.yaml/d' configuration.yaml
rm -f bottle_http.yaml

# HA keeps its HTTP settings in .storage/http. Write them as the confirmed
# ("stable") config on every start, since the allocated port is only known at
# runtime. Bind loopback only: host networking would otherwise expose HA on
# the LAN, bypassing the router's owner auth. The router is the only client
# and it sets a sanitized X-Forwarded-For, so trust it from loopback.
python3 -I - "$PORT" > .storage/http.tmp <<'EOF'
import datetime
import json
import sys

stable = {
    "server_host": ["127.0.0.1"],
    "server_port": int(sys.argv[1]),
    "cors_allowed_origins": ["https://cast.home-assistant.io"],
    "use_x_forwarded_for": True,
    "trusted_proxies": ["127.0.0.1/32", "::1/128"],
    "login_attempts_threshold": -1,
    "ip_ban_enabled": True,
    "ssl_profile": "modern",
    "use_x_frame_options": True,
    "created_at": datetime.datetime.now(datetime.UTC).isoformat(),
    "error": None,
    "error_message": None,
}
json.dump(
    {
        "version": 2,
        "minor_version": 2,
        "key": "http",
        "data": {"stable": stable, "pending": None, "yaml_migration_done": True},
    },
    sys.stdout,
    indent=2,
)
EOF
chmod 600 .storage/http.tmp
mv .storage/http.tmp .storage/http

export PATH="/usr/local/lib/bottle/bin:$PATH"

# Same as the image's own s6 run script.
export PYTHONMALLOC="${PYTHONMALLOC:-mimalloc}"
exec python3 -P /usr/local/lib/bottle/run_ha.py --config "$CONFIG_DIR"
