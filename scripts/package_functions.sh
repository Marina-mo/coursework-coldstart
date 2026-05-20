#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FUNCTIONS_DIR="$PROJECT_ROOT/functions"
BUILD_DIR="$PROJECT_ROOT/build"

mkdir -p "$BUILD_DIR"

zip_function() {
    local name="$1"
    local src="$FUNCTIONS_DIR/$name"
    local zip_path="$BUILD_DIR/${name}.zip"
    echo "==> Packaging $name -> $zip_path"
    rm -f "$zip_path"
    (cd "$src" && zip -qr "$zip_path" __main__.py)
}

build_image() {
    local name="$1"
    local tag="coldstart/${name}:latest"
    local src="$FUNCTIONS_DIR/$name"
    echo "==> Building image $tag from $src"
    docker build -t "$tag" "$src"
}

zip_function light
zip_function cpu-burn
zip_function memory-heavy
zip_function heavy-init
zip_function mixed

build_image heavy-init
build_image mixed

echo "==> Done. Artifacts in $BUILD_DIR/"
