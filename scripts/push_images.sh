#!/usr/bin/env bash
# Поднимает локальный Docker-реестр на localhost:5000 и публикует туда
# образы blackbox-функций. Нужно потому, что OpenWhisk standalone для
# blackbox-действий всегда делает `docker pull` — локальных образов из
# `docker images` ему недостаточно.
#
# После запуска деплоить с тем же префиксом:
#   IMG_PREFIX=localhost:5000/coldstart ./scripts/deploy_functions.sh
set -euo pipefail

REGISTRY_HOST="${REGISTRY_HOST:-localhost:5000}"
REGISTRY_NAME="${REGISTRY_NAME:-coldstart-registry}"
IMAGES=(heavy-init mixed)

if ! docker info >/dev/null 2>&1; then
    echo "ERROR: docker daemon not reachable. Start Docker first."
    exit 1
fi

if ! docker ps --format '{{.Names}}' | grep -qx "$REGISTRY_NAME"; then
    echo "==> Starting local registry '$REGISTRY_NAME' on $REGISTRY_HOST"
    docker run -d --restart=always -p 5000:5000 --name "$REGISTRY_NAME" registry:2
else
    echo "==> Registry '$REGISTRY_NAME' already running"
fi

for img in "${IMAGES[@]}"; do
    src="coldstart/${img}:latest"
    dst="${REGISTRY_HOST}/coldstart/${img}:latest"
    echo "==> Tagging and pushing $src -> $dst"
    docker tag "$src" "$dst"
    docker push "$dst"
done

echo "==> Done. Deploy with: IMG_PREFIX=${REGISTRY_HOST}/coldstart ./scripts/deploy_functions.sh"
