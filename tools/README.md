# Checks for the code cleanup (not part of the hand-in)

The cleanup of the run scripts (no `src/config.jl`, plain loops, `sensitivities.jl`) must not change any result.

| File | What it does |
|---|---|
| `smoke_test.jl` | 4 runs (about 4 min): Iceland 2030 no cable and size chosen, as in `run.jl`; C3S wind sensitivity, as in `sensitivities.jl`. Compares with commit 3f2ee1e and the report |
| `verify_refactor.sh` | runs `run.jl`, `break_even.jl`, `sensitivities.jl` in sequence (about 2 h; `PARALLEL=1` about 70 min), logs to `tools/verify_*.log` |
| `compare_results.py` | compares every `results/**/*.csv` with commit 3f2ee1e (same case names, max abs difference per numeric column; PASS if costs differ by < 0.01 M EUR and capacities by < 0.1 MW) and `results/sensitivities.csv` with the numbers cited in the report |

```
julia --project=. tools/smoke_test.jl
bash tools/verify_refactor.sh
python tools/compare_results.py
```
