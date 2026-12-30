# Frontcourt: Basketball Manager

A personal, offline, single-player, NBA-inspired basketball franchise manager simulator — macOS desktop-first, designed with a cross-platform path to mobile later.

## Status

**Milestone 0 Walking Skeleton (Godot 4.8 GDScript)** built in `godot/` per [ADR-0003](./docs/adr/0003-godot4-gdscript-pure-core-and-sqlite.md). Planning decisions are indexed in [docs/v1-blueprint.md](./docs/v1-blueprint.md) (with canonical domain terminology in [CONTEXT.md](./CONTEXT.md)).

### Quick Commands (Godot 4.8)

- Run game directly (no Godot Editor): `/Applications/Godot.app/Contents/MacOS/Godot --path godot`
- Run fast GUT tests (default): `/Applications/Godot.app/Contents/MacOS/Godot --headless --path godot -s addons/gut/gut_cmdln.gd -gexit`
- Run slow Monte Carlo / soak GUT tests (match-sim / balance changes): `/Applications/Godot.app/Contents/MacOS/Godot --headless --path godot -s addons/gut/gut_cmdln.gd -gconfig= -gdir=res://tests_slow -gexit`
- Run headless CLI benchmark: `/Applications/Godot.app/Contents/MacOS/Godot --headless --path godot -s scripts/cli/cli_runner.gd -- --matches 50 --seed 1`
