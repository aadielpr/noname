---
status: accepted
---

# Use Godot 4.8 (GDScript) with a Pure Headless Core and godot-sqlite

We chose **Godot 4.8 (`GL Compatibility`)** with **GDScript**, **`godot-sqlite` (GDExtension)**, and **GUT (`v9.7.1`)** headless tests for the macOS Apple Silicon desktop-first client (with a mature cross-platform path to iOS/Android), superseding [ADR-0001](./0001-unity6-ui-toolkit-headless-csharp-core.md).

The primary driver is developer hardware footprint and long-term 2D/3D flexibility: Unity 6 Editor idles around **1.3 GB+ RAM** (often climbing past 2 GB and pushing an 8 GB M1 MacBook Air into swap), whereas Godot 4.8 GDScript runs in roughly **150–350 MB RAM**, starts in ~2 seconds with no Hub launcher, keeps full 2D/3D scene/cutscene capabilities open for future visual upgrades, and has mature mobile exports without C# iOS experimental caveats.

## Considered Options

- **Unity 6 LTS + UI Toolkit + C# Core (ADR-0001)**: Strong AI workflow via Unity MCP and fast `.NET 8` simulation loops, but rejected due to 1.3–2.5 GB+ Editor RAM on an 8 GB M1 MacBook Air and ~8–9 GB minimal toolchain footprint.
- **Godot 4.8 (.NET / C#)**: Reuses the existing C# core with zero rewrite, but adds .NET editor/runtime weight and leaves C# iOS export officially less mature than GDScript.
- **Tauri v2 (TypeScript + Rust)**: Lightweight WebView runtime with best-in-class HTML/CSS data tables and MP4 menu video support, but weaker fit if future milestones add real-time 2D/3D arena scenes or cutscenes.
- **Built-in Godot JSON/binary saves**: Simpler than GDExtension, but gives up per-league SQL queries, WAL checkpoint safety, and tiered multi-season history retention from [ADR-0002](./0002-per-league-hybrid-sqlite-persistence.md).

## Consequences

- **Cutover complete**: The Godot 4.8 GDScript Milestone 0 walking skeleton lives in `godot/`. The legacy `unity/`, `src/`, `Frontcourt.sln`, `Directory.Build.props`, and `artifacts/` files have been removed (preserved in git history).
- **Pure headless GDScript core**: Domain, `xoshiro256++` RNG, `MatchSimulator`, `ChoreographyBuilder`, `LiveMatchPlayback`, and persistence value objects live under `godot/scripts/core/` with **zero** `Node`, `Control`, or `SQLite` dependencies, enforced by automated tests.
- **Safe 64-bit unsigned RNG in GDScript**: Because GDScript `int` is signed 64-bit (`int64`), `Xoshiro256PlusPlus` implements explicit logical right shift, rotate-left, and 4×16-bit limb wrapping multiplication (`mul64`) for SplitMix64 seeding and unbiased 63-bit rejection sampling in `next_int`.
- **Two-gear headless loop**: Automated invariants, determinism, playback, persistence, and scene smoke tests run headlessly via GUT (`godot --headless --path godot -s addons/gut/gut_cmdln.gd -gexit`), and batch simulation runs via `godot --headless --path godot -s scripts/cli/cli_runner.gd`.
- **Renderer choice**: Uses `gl_compatibility` on desktop and mobile to minimize Apple Silicon unified memory overhead while rendering crisp procedural 2D courts and `ESPN Studio Desk` UI controls.
- **Persistence**: Uses `godot-sqlite` (`v4.9` GDExtension) + Godot built-in `JSON` in `godot/scripts/persistence/`, keeping the per-league hybrid SQLite schema, `PRAGMA user_version`, and `PRAGMA wal_checkpoint(TRUNCATE)` guarantees from [ADR-0002](./0002-per-league-hybrid-sqlite-persistence.md).
