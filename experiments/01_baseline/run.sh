#!/usr/bin/env bash
# Эксперимент 1: Baseline — без оптимизаций.
# Запускает 100 invocations с интервалом, который гарантирует cold start
# (>> idle timeout). Для каждой функции отдельный прогон.
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
RESULTS="$PROJECT_ROOT/results/01_baseline"
mkdir -p "$RESULTS"

# Idle timeout по умолчанию у OpenWhisk ~10 минут для prewarm pool
# Реально контейнеры падают по pause-resume логике. Здесь
# делаем burst чтобы поймать смесь cold/warm.

for action in light cpu-burn heavy-init memory-heavy mixed; do
    echo ">>> Baseline run: $action"
    python "$PROJECT_ROOT/experiments/runner.py" \
        --action "$action" \
        --requests 100 \
        --concurrency 1 \
        --interval 1.0 \
        --output "$RESULTS/${action}.csv"
    echo ""
done
