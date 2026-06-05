#!/usr/bin/env bash
# Запуск OpenWhisk standalone на host JVM.
# Стейт пишется в ~/.openwhisk, логи — в /tmp/openwhisk-standalone.log.
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
JAR="$PROJECT_ROOT/standalone/openwhisk-standalone.jar"
LOG="${OW_LOG:-/tmp/openwhisk-standalone.log}"
PID_FILE="${OW_PID_FILE:-/tmp/openwhisk-standalone.pid}"
JAVA_OPTS_DEFAULT=(
    "-Dwhisk.standalone.host.name=localhost"
    "-Dwhisk.standalone.host.external=localhost"
    "-Dwhisk.standalone.host.ip=127.0.0.1"
    "-Dwhisk.standalone.host.internal=host.docker.internal"
)

if [[ ! -f "$JAR" ]]; then
    echo "ERROR: $JAR not found"
    exit 1
fi

if [[ -f "$PID_FILE" ]] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
    echo "OpenWhisk already running (pid $(cat "$PID_FILE"))"
    exit 0
fi

if [[ ! -S /var/run/docker.sock ]]; then
    if [[ -n "${DOCKER_HOST:-}" && "${DOCKER_HOST}" == unix://* ]]; then
        docker_host_sock="${DOCKER_HOST#unix://}"
        if [[ -S "$docker_host_sock" ]]; then
            echo "ERROR: /var/run/docker.sock missing."
            echo "Create a symlink to the active Docker socket and run again:"
            echo "  sudo ln -sf $docker_host_sock /var/run/docker.sock"
            exit 1
        fi
    fi

    echo "ERROR: /var/run/docker.sock missing."
    echo "On WSL Ubuntu with Docker Desktop, enable WSL integration for this distro"
    echo "and make sure Docker Desktop is running. Then verify:"
    echo "  sudo ls -l /var/run/docker.sock"
    echo "  docker info"
    exit 1
fi

if ! docker info >/dev/null 2>&1; then
    echo "ERROR: docker daemon not reachable. Start Docker Desktop first."
    exit 1
fi

echo "==> Starting OpenWhisk standalone..."
# WSL + Docker Desktop needs explicit host overrides. The standalone defaults
# assume a native Linux docker bridge and may pick 172.17.0.1, which is not
# bindable on the WSL host.
nohup java "${JAVA_OPTS_DEFAULT[@]}" -jar "$JAR" --no-browser >"$LOG" 2>&1 &
echo $! >"$PID_FILE"

echo "==> Waiting for controller (port 3233)..."
for i in {1..120}; do
    if curl -sf http://localhost:3233/api/v1 >/dev/null 2>&1; then
        echo "==> Ready in ${i} attempts"
        echo "    pid:  $(cat "$PID_FILE")"
        echo "    log:  $LOG"
        echo "    api:  http://localhost:3233"
        exit 0
    fi
    sleep 2
done

echo "ERROR: timeout waiting for OpenWhisk. Last log:"
tail -20 "$LOG"
exit 1
