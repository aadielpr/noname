# Testing

Tests are split into two GUT suites so everyday development stays fast:

- **Fast suite (`godot/tests/`)**: unit, math, determinism, persistence, playback, and single-match smoke tests. Runs by default via `godot/.gutconfig.json` in ~15–20s.
- **Slow Monte Carlo suite (`godot/tests_slow/`)**: multi-seed statistical balance, calibration, and soak tests (hundreds of simulated matches, ~6–7 minutes total).

## Commands

Run the default fast suite:

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path godot -s addons/gut/gut_cmdln.gd -gexit
```

Run a single test file:

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path godot -s addons/gut/gut_cmdln.gd -gselect=test_auto_coach.gd -gexit
```

Run the slow Monte Carlo / soak suite:

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path godot -s addons/gut/gut_cmdln.gd -gconfig= -gdir=res://tests_slow -gexit
```

## When to run which suite

- **Always** run the fast suite (`godot/tests/`) when verifying changes.
- Run the slow suite (`godot/tests_slow/`) **only** when modifying match-simulation mechanics, AI coaching, tactics, or `SimulationTuningConfig` balance—or before cutting a milestone release. Skip it for UI, persistence, scheduling, roster, or playback-only changes.

## Writing new tests

- Put unit, math, and small deterministic tests (<= 5 matches) in `godot/tests/`.
- Put multi-seed Monte Carlo batches or soak tests in `godot/tests_slow/`.
- Inside per-possession or nested simulation loops, check invariants with plain `if` statements and call `fail_test("...")` + `return` on violation instead of calling GUT `assert_*()` on every iteration.
