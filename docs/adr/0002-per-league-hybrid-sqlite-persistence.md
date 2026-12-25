---
status: accepted
---

# Use Per-League Hybrid SQLite Databases with Tiered History Retention

We store each **League** in its own SQLite `.db` file (`Application.persistentDataPath/saves/<league-id>.db`) using a **Pragmatic Hybrid** schema (normalized core relational tables plus compact JSON columns for nested value objects), **Tiered Retention** for multi-season history, between-Match auto-save with manual **Snapshots**, and **`Newtonsoft.Json`** for IL2CPP-safe serialization.

This keeps 30-season saves compact (~15–25 MB) and portable (copying, backing up, or deleting a League is a single file operation), avoids 25+ micro-join tables with `sqlite-net`, and avoids Unity IL2CPP AOT trimming issues on `.NET Standard 2.1`.

## Considered Options

- **Single shared SQLite database for all Leagues**: Harder to back up, share, or cleanly delete one career (`VACUUM` overhead), and one corrupted file risks every career.
- **Strictly normalized SQL (zero JSON columns)**: ~25–30 tables and heavy `sqlite-net` hydration/migration boilerplate for nested objects (`Gameplan`, `Rotation`, `Franchise Investments`, `Traits`, `Training Camp` progress, scouting fog) that SQL never queries across rows.
- **Single compressed snapshot blob for live state**: Simplifies save/load, but sacrifices ad-hoc SQL inspection and partial dirty-set writes.
- **Retain all Regular Season per-player Box Scores or Play-by-Play forever**: Keeping ~790K Regular Season box scores (~80–110 MB) or ~7.9M Play-by-Play rows (1+ GB) bloats offline saves for rarely accessed Regular Season games from decades ago.
- **Mid-Match save & resume in v1**: Requires serializing and versioning transient `MatchSimulator` stamina, foul, streak, cooldown, and RNG internals across schema updates; deferred to post-v1.
- **`System.Text.Json` reflection serialization**: Prone to IL2CPP AOT stripping friction on Unity `.NET Standard 2.1` compared to Unity's official `com.unity.nuget.newtonsoft-json` package.

## Consequences

- **Storage-agnostic core & fast tests**: `Frontcourt.Core` depends only on repository/serializer interfaces (`ILeagueRepository`, `IHistoryRepository`, `ILeaguePackSerializer`); `Frontcourt.Persistence` targets the shared `sqlite-net` API (`com.gilzoide.sqlite-net` in Unity, NuGet in `Frontcourt.Core.Tests` / `Frontcourt.Cli`), enabling 1–2s SQLite round-trip and migration tests via `dotnet test`.
- **Hot/Cold runtime split**: Loading a League hydrates the active Season into RAM (<10 MB, <50 ms); multi-season history, retired careers, awards, and archived Playoff box scores query SQLite on demand, while auto-saves write only dirty records inside a single transaction.
- **WAL checkpoint discipline**: Any clean close, Snapshot copy, or backup must run `PRAGMA wal_checkpoint(TRUNCATE)` first so uncheckpointed `-wal` frames are never left behind.
- **Pruning at Offseason rollover**: Prior-season Regular Season rows in `player_match_box_scores` are pruned after Season totals are finalized; Playoff/Finals box scores, Season-by-Season stats, Match scorelines, Awards, retired careers, and transactions remain forever.
- **Forward-only versioning**: SQLite uses `PRAGMA user_version` + numbered C# migrations with an automatic `.pre-vN.bak` safety copy before migrating; custom JSON **League Packs** and **Draft Classes** use an integer `schemaVersion`.
- **IL2CPP & mobile-ready paths**: Flat table-row DTOs use `[Preserve]`/`link.xml`, all writable paths inject `baseDataPath` (`Application.persistentDataPath` in Unity), built-in default packs read via `IContentAssetLoader`, and custom packs load via a portable `packs/` folder scanner rather than OS-specific file dialog plugins.
