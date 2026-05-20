#!/usr/bin/env bash
# Останавливает standalone и удаляет контейнеры функций.
set -euo pipefail

PID_FILE="/tmp/openwhisk-standalone.pid"

if [[ -f "$PID_FILE" ]]; then
    PID="$(cat "$PID_FILE")"
    if kill -0 "$PID" 2>/dev/null; then
        echo "==> Stopping OpenWhisk (pid $PID)..."
        kill "$PID"
        for i in {1..20}; do
            kill -0 "$PID" 2>/dev/null || break
            sleep 1
        done
        if kill -0 "$PID" 2>/dev/null; then
            echo "==> Force-killing..."
            kill -9 "$PID"
        fi
    fi
    rm -f "$PID_FILE"
fi

echo "==> Removing function containers..."
CONTAINERS=$(docker ps -aq --filter "name=wsk0_" 2>/dev/null || true)
if [[ -n "$CONTAINERS" ]]; then
    docker rm -f $CONTAINERS
fi

echo "==> Done"
