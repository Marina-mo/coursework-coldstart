#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="$PROJECT_ROOT/build"

: "${WSK:=$HOME/bin/wsk -i}"
: "${KIND:=python:3.11}"
# Префикс образов blackbox-функций. Standalone делает docker pull, поэтому
# локальные образы должны лежать в доступном реестре. Для локального реестра:
#   IMG_PREFIX=localhost:5000/coldstart  (см. scripts/push_images.sh)
: "${IMG_PREFIX:=coldstart}"

echo "==> Deploying light"
$WSK action update light "$BUILD_DIR/light.zip" \
    --kind "$KIND" --memory 128 --timeout 60000

echo "==> Deploying cpu-burn"
$WSK action update cpu-burn "$BUILD_DIR/cpu-burn.zip" \
    --kind "$KIND" --memory 128 --timeout 60000

echo "==> Deploying memory-heavy"
$WSK action update memory-heavy "$BUILD_DIR/memory-heavy.zip" \
    --kind "$KIND" --memory 128 --timeout 60000

echo "==> Deploying heavy-init (custom image)"
$WSK action update heavy-init "$BUILD_DIR/heavy-init.zip" \
    --docker "$IMG_PREFIX/heavy-init:latest" --memory 128 --timeout 120000

echo "==> Deploying mixed (custom image)"
$WSK action update mixed "$BUILD_DIR/mixed.zip" \
    --docker "$IMG_PREFIX/mixed:latest" --memory 128 --timeout 120000

echo "==> All actions:"
$WSK action list
