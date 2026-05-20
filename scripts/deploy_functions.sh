#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="$PROJECT_ROOT/build"

: "${WSK:=$HOME/bin/wsk -i}"
: "${KIND:=python:3.11}"

echo "==> Deploying light"
$WSK action update light "$BUILD_DIR/light.zip" \
    --kind "$KIND" --memory 64 --timeout 60000

echo "==> Deploying cpu-burn"
$WSK action update cpu-burn "$BUILD_DIR/cpu-burn.zip" \
    --kind "$KIND" --memory 64 --timeout 60000

echo "==> Deploying memory-heavy"
$WSK action update memory-heavy "$BUILD_DIR/memory-heavy.zip" \
    --kind "$KIND" --memory 128 --timeout 60000

echo "==> Deploying heavy-init (custom image)"
$WSK action update heavy-init "$BUILD_DIR/heavy-init.zip" \
    --docker coldstart/heavy-init:latest --memory 256 --timeout 120000

echo "==> Deploying mixed (custom image)"
$WSK action update mixed "$BUILD_DIR/mixed.zip" \
    --docker coldstart/mixed:latest --memory 256 --timeout 120000

echo "==> All actions:"
$WSK action list
