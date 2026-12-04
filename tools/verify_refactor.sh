#!/usr/bin/env bash
# Runs the three scripts of the hand-in and logs to tools/verify_*.log; then compare with
#   python tools/compare_results.py
#
#   bash tools/verify_refactor.sh              in sequence (about 2 h)
#   PARALLEL=1 bash tools/verify_refactor.sh   all three at once (about 65-70 min, needs 3 free cores)
set -u
cd "$(dirname "$0")/.." || exit 1
ROOT_WIN="$(pwd -W 2>/dev/null || pwd)"     # native path for julia on Windows (git-bash), plain path elsewhere
run() {
    local name="$1"
    local t0=$SECONDS
    echo "[$(date +%H:%M:%S)] start $name.jl -> tools/verify_$name.log"
    julia --project="$ROOT_WIN" "$ROOT_WIN/$name.jl" > "tools/verify_$name.log" 2>&1
    local rc=$?
    echo "[$(date +%H:%M:%S)] end   $name.jl: exit $rc after $(( (SECONDS - t0) / 60 )) min"
    return $rc
}
fail=0
if [ "${PARALLEL:-0}" = "1" ]; then
    run run & p1=$!
    run break_even & p2=$!
    run sensitivities & p3=$!
    wait $p1 || fail=1
    wait $p2 || fail=1
    wait $p3 || fail=1
else
    run run || fail=1
    run break_even || fail=1
    run sensitivities || fail=1
fi
echo "done (fail=$fail). Next: python tools/compare_results.py"
exit $fail
