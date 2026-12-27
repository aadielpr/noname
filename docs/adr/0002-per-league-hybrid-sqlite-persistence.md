---
status: accepted
---

# Use Per-League Hybrid SQLite Databases with Tiered History Retention

We store each **League** in its own SQLite `.db` file (`user://saves/<league-id>.db`) using a **Pragmatic Hybrid** schema (normalized core relational tables plus compact JSON columns for nested value objects), **Tiered Retention** for multi-season history, between-Match auto-save with manual **Snapshots**, and Godot built-in `JSON` serialization with **`godot-sqlite` (`v4.9` GDExtension)** per [ADR-0003](./0003-godot4-gdscript-pure-core-and-sqlite.md).

This keeps 30-season saves compact (~15–25 MB) and portable (copying, backing up, or deleting a League is a single file operation) and avoids 25+ micro-join tables for nested objects that SQL never queries across rows.

## Considered Options

- **Single shared SQLite database for all Leagues**: Harder to back up, share, or cleanly delete one career (`VACUUM` overhead), and one corrupted file risks every career.
- **Strictly normalized SQL (zero JSON columns)**: ~25–30 tables and heavy hydration/migration boilerplate for nested objects (`Gameplan`, `Rotation`, `Franchise Investments`, `Traits`, `Training Camp` progress, scouting fog) that SQL never queries across rows.
- **Single compressed snapshot blob for live state**: Simplifies save/load, but sacrifices ad-hoc SQL inspection and partial dirty-set writes.
- **Retain all Regular Season per-player Box Scores or Play-by-Play forever**: Keeping ~790K Regular Season box scores (~80–110 MB) or ~7.9M Play-by-Play rows (1+ GB) bloats offline saves for rarely accessed Regular Season games from decades ago.
- **Mid-Match save & resume in v1**: Requires serializing and versioning transient `MatchSimulator` stamina, foul, streak, cooldown, and RNG internals across schema updates; deferred to post-v1.
- **Built-in Godot JSON/binary saves**: Simpler than a GDExtension plugin, but gives up ad-hoc SQL inspection, WAL checkpoint safety, and tiered multi-season querying.

## Consequences

- **Storage-agnostic core & fast tests**: The pure headless core (`godot/scripts/core/`) has zero SQLite or engine dependencies; `godot/scripts/persistence/` wraps `godot-sqlite` (`v4.9`) and Godot built-in `JSON`, enabling headless SQLite round-trip and WAL checkpoint tests via GUT (`godot --headless --path godot -s addons/gut/gut_cmdln.gd -gexit`).
- **Hot/Cold runtime split**: Loading a League hydrates the active Season into RAM (<10 MB, <50 ms); multi-season history, retired careers, awards, and archived Playoff box scores query SQLite on demand, while auto-saves write only dirty records inside a single transaction.
- **WAL checkpoint discipline**: Any clean close, Snapshot copy, or backup must run `PRAGMA wal_checkpoint(TRUNCATE)` first so uncheckpointed `-wal` frames are never left behind.
- **Pruning at Offseason rollover**: Prior-season Regular Season rows in `player_match_box_scores` are pruned after Season totals are finalized; Playoff/Finals box scores, Season-by-Season stats, Match scorelines, Awards, retired careers, and transactions remain forever.
- **Forward-only versioning**: SQLite uses `PRAGMA user_version` + numbered GDScript migrations with an automatic `.pre-vN.bak` safety copy before migrating; custom JSON **League Packs** and **Draft Classes** use an integer `schemaVersion`.
- **Mobile-ready paths**: All writable paths inject `base_data_path` (`user://` in Godot), and custom packs load via a portable `packs/` folder scanner rather than OS-specific file dialog plugins.
