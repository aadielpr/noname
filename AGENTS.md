## Agent skills

### Issue tracker

Issues and specs are tracked in GitHub Issues on `aadielpr/noname` via the `gh` CLI. See `docs/agents/issue-tracker.md`.

### Triage labels

Uses the default five canonical triage labels (`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`). See `docs/agents/triage-labels.md`.

### Domain docs

Single-context layout (`CONTEXT.md` and `docs/adr/` at the repo root). See `docs/agents/domain.md`.

### Testing

GUT tests are split into a fast default suite (`godot/tests/`) and an opt-in slow Monte Carlo suite (`godot/tests_slow/`). Read `docs/agents/testing.md` before running tests, adding simulation tests, or changing match-sim/tuning code.
