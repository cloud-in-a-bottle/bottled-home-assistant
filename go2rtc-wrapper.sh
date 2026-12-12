#!/bin/sh
# Stands in for go2rtc, which HA runs as `go2rtc -c CONFIG`. HA hardcodes some
# of its listeners to all interfaces, so move them to loopback, and refuse to
# start if any listener is still elsewhere.
set -eu

if [ "${1:-}" = "-c" ] && [ -n "${2:-}" ]; then
    sed -i -E 's/^([[:space:]]*listen:[[:space:]]*)":/\1"127.0.0.1:/' "$2"
    if grep -E '^[[:space:]]*listen:' "$2" | grep -vqE 'listen:[[:space:]]*"(127\.0\.0\.1:[^"]*)?"[[:space:]]*$'; then
        echo "go2rtc wrapper: refusing to start, a listener in $2 isn't on loopback:" >&2
        grep -E '^[[:space:]]*listen:' "$2" >&2
        exit 1
    fi
fi

exec /bin/go2rtc "$@"
