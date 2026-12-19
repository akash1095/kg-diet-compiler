#!/usr/bin/env bash
# Run every experiment in order, unattended. A failed step is logged and the next step still runs.
#   bash scripts/run_all.sh [jobs] [results-folder]
# Defaults: 9 parallel jobs, results/. Log: <results>/run_all.log
# The scale step needs data_scale/ (python scripts/build_scale_pools.py).

set -uo pipefail  # no -e: a failed step must not stop the remaining steps

cd "$(dirname "$0")/.." || exit 1
JOBS="${1:-9}"
OUT="${2:-results}"
export KGDIET_BACKEND="${KGDIET_BACKEND:-memory}"
export PYTHONPATH="src"

mkdir -p "$OUT"
log="$OUT/run_all.log"

step() {
    local name="$1"
    shift
    echo "[$(date +%H:%M:%S)] START ${name}" | tee -a "$log"
    "$@" 2>&1 | tee -a "$log"
    local exit_code=${PIPESTATUS[0]}
    echo "[$(date +%H:%M:%S)] END   ${name} (exit ${exit_code})" | tee -a "$log"
}

for part in ladder solvers sensitivity scale pareto; do
    step "$part" poetry run python scripts/run_all.py "$part" --results "$OUT" --jobs "$JOBS"
done

echo "[$(date +%H:%M:%S)] ALL DONE" | tee -a "$log"
