---
status: superseded
---

> **Superseded by [ADR-0003](./0003-godot4-gdscript-pure-core-and-sqlite.md)** (migrating side-by-side to Godot 4.8 GDScript for lower RAM footprint on 8 GB Apple Silicon).

# Use Unity 6 with UI Toolkit and a Pure Headless C# Core

We chose **Unity 6 LTS (2D URP)** with **C#**, **Unity UI Toolkit (`UXML`/`USS`)**, and a pure headless **`.NET Standard 2.1` core library (`src/Frontcourt.Core`)** for the macOS desktop-first v1 client, rather than a web-wrapper stack (Tauri v2) or Flutter.

The primary driver is wanting a proper native game engine paired with **Unity MCP (`CoplayDev/unity-mcp`)** so AI coding agents can inspect and drive scenes, UI layouts, and Play Mode directly, while avoiding web-shell runtimes. Keeping simulation, economy, and AI logic inside a zero-Unity-dependency C# library gives us instant `dotnet test` and headless batch-calibration loops without waiting on Unity Editor domain reloads, and avoids cross-language FFI glue.

## Considered Options

- **Tauri v2 + TypeScript/Web UI** (with optional Rust core): Top-ranked in the tech-stack survey for data-table speed and typography, but rejected because it relies on a WebView shell rather than a proper game engine.
- **Flutter (Dart)**: Strong cross-platform desktop/mobile runtime, but rejected for the same game-engine preference plus lack of Unity MCP workflow.
- **Godot 4 (GDScript or C#)**: Lightweight open-source engine, but lacks a built-in virtualized multi-column table control (`MultiColumnListView`) and Godot 4 C# iOS export remains officially experimental.
- **Low-level native (C + SDL3/Clay/ImGui or Rust + egui/iced)**: Poor ROI on solo dev hours for broadcast-grade typography, layouts, and dense sortable tables.

## Consequences

- **UI & agent workflow**: Management screens and `ESPN Studio Desk` tables live in plain-text `UXML`/`USS` (UI Toolkit) so AI agents can author and diff layouts cleanly; the live 2D hardwood court renders via a dedicated 2D Camera viewport using Clean Broadcast Tactical 2D tokens (animated sprites remain an optional post-v1 upgrade on the same choreography beats).
- **Two-gear dev loop**: Core simulation, domain rules, and multi-season calibration run via `dotnet test` / `Frontcourt.Cli` in 1–2 seconds; scene wiring, UI styling, and Play Mode verification run via Unity MCP.
- **Shared source packaging**: `src/Frontcourt.Core` is referenced by `unity/` as a local UPM package (`.asmdef`) targeting `.NET Standard 2.1` so CLI tests and Unity compile the exact same files.
- **SQLite on Apple platforms**: Unity uses `com.gilzoide.sqlite-net` (UPM) bound to built-in macOS/iOS `libsqlite3` to avoid IL2CPP native binary/linker issues.
- **Toolchain footprint**: Requires installing Unity Hub + Unity 6 LTS (~8–9 GB minimal macOS-only install) before implementation begins.
