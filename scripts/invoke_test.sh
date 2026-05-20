#!/usr/bin/env bash
set -euo pipefail

: "${WSK:=$HOME/bin/wsk -i}"

invoke() {
    local action="$1"
    local label="$2"
    echo "==> [$label] $action"
    $WSK action invoke "$action" --result --blocking | tee /tmp/${action}_${label}.json
    echo ""
}

for action in light cpu-burn memory-heavy heavy-init mixed; do
    invoke "$action" cold
    sleep 1
    invoke "$action" warm
done

echo "==> Activations (recent):"
$WSK activation list --limit 15
