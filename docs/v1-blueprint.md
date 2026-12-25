# Frontcourt: Basketball Manager — v1 Blueprint

> Complete v1 planning index for **Frontcourt**: a personal, offline, single-player, NBA-inspired basketball franchise manager — macOS Apple Silicon desktop-first, with a cross-platform architecture ready for mobile post-v1.

## Canonical Artifacts

- **Domain Glossary**: [CONTEXT.md](../CONTEXT.md)
- **Architecture Decision Records**:
  - [ADR-0001: Use Unity 6 with UI Toolkit and a Pure Headless C# Core](./adr/0001-unity6-ui-toolkit-headless-csharp-core.md)
  - [ADR-0002: Use Per-League Hybrid SQLite Databases with Tiered History Retention](./adr/0002-per-league-hybrid-sqlite-persistence.md)
- **Research Reports**:
  - [Tech Stack Survey](https://github.com/aadielpr/noname/blob/research/tech-stack-survey/docs/research/tech-stack-survey.md)
  - [Match Simulation & Probability Math Survey](https://github.com/aadielpr/noname/blob/research/match-sim-architecture/docs/research/match-sim-architecture.md)
- **Interactive Visual Prototypes**:
  - [Visual Direction ("ESPN Studio Desk")](https://github.com/aadielpr/noname/blob/prototype/visual-direction/prototype/visual-direction/index.html)
  - [Key Screens & Live 2D Match Viewer (Variant A — Studio Desk Split)](https://github.com/aadielpr/noname/blob/prototype/key-screens-and-match-viewer/prototype/key-screens-and-match-viewer/index.html)
- **Wayfinder Planning Map**: [Map: Offline NBA-Inspired Basketball Manager v1 Blueprint](https://github.com/aadielpr/noname/issues/1)

---

## Settled Design Decisions

| Area | Decision Ticket | Key Summary |
|---|---|---|
| **Tech Stack & Tooling** | [Choose the tech stack, language, and project tooling](https://github.com/aadielpr/noname/issues/8) | Unity 6 (`6000.7.1f1` installed locally, 2D URP) + UI Toolkit (`UXML`/`USS`, `MultiColumnListView`, native `VectorImage` SVG & `Painter2D` charts) + pure headless `.NET Standard 2.1` core (`src/Frontcourt.Core`, local UPM package) + `com.gilzoide.sqlite-net` + `Newtonsoft.Json` + `CoplayDev/unity-mcp` (`uv`). |
| **League & Season Loop** | [Define core domain model, league structure, and season loop](https://github.com/aadielpr/noname/issues/4) | 30 Franchises (2 Conferences, no divisions), 82-Match day-by-day Regular Season, All-Star Break, Trade Deadline, Play-In Tournament, 16-team Bo7 Playoffs, discrete Offseason phases, 12–15 Roster + max-4 age-≤23 Reserve Squad + Free Agent Pool, single-Franchise Manager (no firing). |
| **Players, Traits & Development** | [Design player attributes, Top Eleven-style special skills, and development](https://github.com/aadielpr/noname/issues/5) | 16 Attributes (1–99) + derived Overall, 5 Primary Positions with adjacent-only Secondary learning (−5% / −25%), 15 Playstyles with Attribute caps, 10 binary Traits (max 2 slots), Training Camp point allocation + Dynamic Potential, split Physical-vs-Skill aging (34–42 retirement), Healthy / Day-to-Day (`Play Hurt` with aggravation risk) / Out injuries. |
| **Economy, Trades, FA & Draft** | [Design franchise economy, contracts, trades, free agency, and draft](https://github.com/aadielpr/noname/issues/6) | Dual Salary Cap (`$115M` Floor / `$140M` Cap / `$175M` Hard Ceiling + progressive Luxury Tax) + persistent Franchise Cash, 4 `Lv. 1–5` Franchise Investments with upkeep, decision-driven Debt austerity, flat guaranteed Contracts with Dead Cap/Stretch, Cap-exempt Reserve Squad deals, 2-Franchise Trades (players, 4-yr unprotected picks, ≤`$10M` cash), 5–7 day Offseason FA bidding, weighted Top-4 Draft Lottery, fixed Rookie Scale, Pre-Draft Workouts. |
| **Match Math & Probability** | [Design possession probability math and rating-to-outcome model](https://github.com/aadielpr/noname/issues/9) | Base-rate-anchored log-odds engine (`r_avg = 72`, `xoshiro256++`) across 5 PBPStats shot zones, 4 Shot Quality openness tiers, Catch-and-Shoot vs. Pull-Up, 4 Shot-Clock Phases, two-axis defense + weak-link hunting, power-law Usage + concave overload curve, all 16 Attributes & 10 Traits wired, convex late-stint fatigue, zero rubber-banding + subtle hot/cold rhythm, ~55% HCA, final-2-min endgame hooks. |
| **Tactics & Live Coaching** | [Design tactics, rotations, and live coaching loop](https://github.com/aadielpr/noname/issues/10) | 6 Offensive + 6 Defensive Schemes (pure Attribute emergence), 4 dials, key-matchup overrides & star double-team, Target Minutes + Depth Chart + Closing Lineup auto-subs, NBA Timeout caps (streak reset, stamina burst, `+0.08` ATO), 4 Auto/override endgame toggles, strict single-engine `CoachCommand` parity across Quick Sim & Live 2D (`1×–8×`, `Sim to Clutch`, `Jump In`, isolated `ChoreographyBuilder` beats). |
| **AI Manager & AI Coach** | [Design AI manager and AI coach decision-making](https://github.com/aadielpr/noname/issues/11) | Dynamic `Competitive Windows` (`Contending` / `Retooling` / `Rebuilding`, twice-yearly hysteresis) + persistent Tendencies, Surplus-Value + Convex Star Curve valuation (`+5–8%` margin, 1-line rejection reasons), ~10–18 AI trades/Season + `Trade Block`, staged FA bidding, symmetric scouting + Draft board, window-driven Tax/Investment budgets, measured pre-Match/halftime/Playoff `CoachCommand` adjustments. |
| **Visual Direction & Screens** | [Explore visual design direction and UI aesthetic options](https://github.com/aadielpr/noname/issues/7) & [Design key gameplay screens and 2D match viewer layouts](https://github.com/aadielpr/noname/issues/12) | `ESPN Studio Desk` palette (`#080A0F` obsidian, `#D61F2C` crimson, stark white TV plates, `#2563EB` royal), Variant A (`Studio Desk Split`) across 5 core screens, mandatory **visual-first / low-text** UI (charts/heatmaps/icons via `Painter2D` & `VectorImage` over prose), `Clean Broadcast` default 2D court + 1-click `Tactical` overlays toggle, desktop-first macOS focus. |
| **Persistence & League Packs** | [Define data persistence, save system, and roster import schema](https://github.com/aadielpr/noname/issues/13) | Per-League SQLite (`saves/<id>.db`), Pragmatic Hybrid schema (~13 tables + JSON columns), between-Match auto-save + manual `Snapshot`s + `PRAGMA wal_checkpoint(TRUNCATE)`, persisted `xoshiro256++` RNG, Tiered Retention (~15–25 MB / 30 Seasons), `PRAGMA user_version` + `.pre-vN.bak` migrations, external JSON `League Pack` / `Draft Class` import-export (`packs/` folder scanner, optional local PNGs), IL2CPP `[Preserve]`/`link.xml` guardrails. |
| **Calibration & Validation** | [Define simulation calibration harness and realism validation benchmarks](https://github.com/aadielpr/noname/issues/15) | 3-tier pyramid: Tier 1 (`dotnet test`, `<2s` accounting/Mirror-72 invariants), Tier 2 (`Category=Calibration`, 3-Season NBA bands: `113.8±2.0` PPG, `98.8±1.5` Pace, `±1.0 pp` shooting, `53–57%` HCA, `4.5–7.5%` OT), Tier 3 (`Frontcourt.Cli calibrate`, 10–20 Season Monte Carlo + tactical A/B sweeps + 10-Season OVR/stat drift guardrail) + single `SimulationTuningConfig`. |
| **Roadmap, Assets & Audio** | [Cut the v1 MVP build roadmap and vertical slice plan](https://github.com/aadielpr/noname/issues/14) | 6 playable milestones (M0–M5), deterministic seeded Canonical 30-Franchise League Pack with geometric SVG crests/Trait icons & monogram portraits, minimal mute-toggleable broadcast SFX (~6–8 cues via `AudioSource`) in M5. |

---

## Repository Target Layout

```text
frontcourt/
├── CONTEXT.md                  # Canonical domain glossary
├── docs/
│   ├── v1-blueprint.md         # This master index & roadmap
│   └── adr/                    # ADR-0001, ADR-0002
├── src/
│   ├── Frontcourt.Core/            # Pure C# (.NET Standard 2.1, linked as local UPM package)
│   ├── Frontcourt.Persistence/     # sqlite-net + Newtonsoft.Json repositories, migrations, pack I/O
│   ├── Frontcourt.Core.Tests/      # xUnit Tier 1 invariants & Tier 2 3-Season calibration gates
│   └── Frontcourt.Cli/             # Headless batch sim, calibration sweeps & CSV-to-JSON helper
└── unity/                      # Unity 6 (2D URP, macOS Apple Silicon)
    ├── Assets/
    │   ├── UI/                 # UI Toolkit UXML/USS + Painter2D charts + VectorImage SVGs
    │   ├── Court2D/            # Clean Broadcast + Tactical 2D court & choreography playback
    │   ├── Audio/              # Minimal broadcast AudioSource cue bank (Milestone 5)
    │   └── Scenes/
    └── Packages/               # CoplayDev/unity-mcp, com.gilzoide.sqlite-net, newtonsoft-json, local Frontcourt.Core
```

*Local toolchain verified during planning:* `.NET 8.0.402` and `Unity 6 (6000.7.1f1)` (via Unity Hub) are already installed.

---

## v1 Build Roadmap (Milestone 0 → Milestone 5)

### Milestone 0 — Walking Skeleton (Playable 1-Match Vertical Slice)
- **Scope:**
  - Scaffold `.sln`, `Frontcourt.Core` (`.NET Standard 2.1`, local UPM `package.json` + `.asmdef`), `Frontcourt.Persistence`, `Frontcourt.Core.Tests`, `Frontcourt.Cli`, and `unity/` (Unity 6 `6000.7.1f1` 2D URP).
  - Wire UPM packages: `CoplayDev/unity-mcp` (`https://github.com/CoplayDev/unity-mcp.git?path=/MCPForUnity#main` + `uv`), `com.gilzoide.sqlite-net`, and `com.unity.nuget.newtonsoft-json`.
  - Minimal 2-Franchise Exhibition Match engine (`xoshiro256++`, `StepPossession`, `ChoreographyBuilder`) + Tier 1 zero-tolerance box-score accounting invariants & Quick Sim bit-for-bit parity test.
  - Minimal Unity 6 **Live 2D Match Viewer**: 2D hardwood court viewport, 10 jersey tokens animating on choreography beats, scorebug, Play-by-Play feed, and 1 live `CoachCommand` (`Timeout` or `Sub`).
- **Exit Gate:** `dotnet test` passes in `< 2s`; `CoplayDev/unity-mcp` reports Connected; one live 2D Exhibition Match can be watched, coached (`Timeout`/sub), and completed in Unity Play Mode.

### Milestone 1 — Full Match Engine, Tactics & NBA Calibration
- **Scope:**
  - Full log-odds possession math: all 16 Attributes, 15 Playstyles, 10 Traits, 5 PBPStats shot zones, 4 Shot Quality tiers, Catch-and-Shoot vs. Pull-Up, 4 Shot-Clock Phases, two-axis defense + weak-link hunting, Usage overload curve, convex fatigue, injuries (`Healthy` / `Day-to-Day` Play-Hurt / `Out`), HCA, and final-2-min endgame hooks.
  - Full coaching & live playback layer: 6 Offensive + 6 Defensive Schemes, 4 tactical dials, key-matchup overrides, star double-team, `Rotation` / `AutoCoach` auto-subs, NBA `Timeout` effects (`+0.08` ATO, streak reset, stamina burst), and `1×–8×` / `Sim to Clutch` / `Jump In`.
  - Seeded Canonical 30-Franchise Benchmark League generator (~450 Players across all 15 Playstyles, mean rotation `Overall ≈ 72.0`) + `SimulationTuningConfig` + `Frontcourt.Cli calibrate` & `sweep`.
- **Exit Gate:** Mirror-72 base rates, **Tier 2** 3-Season NBA calibration gate (`113.8±2.0` PPG, `98.8±1.5` Pace, `±1.0 pp` shooting splits, `53–57%` HCA, `4.5–7.5%` OT), distributional tail checks, and tactical A/B matrix all pass in `dotnet test` / `Frontcourt.Cli`.

### Milestone 2 — Playable Single Season, Playoffs & Core Persistence
- **Scope:**
  - 30-Franchise League (2 Conferences), 82-Match day-by-day calendar, All-Star Break, Trade Deadline, Play-In Tournament, 16-team Best-of-7 Playoffs, and Season Awards.
  - `Frontcourt.Persistence` SQLite v1 (`saves/<id>.db`, Pragmatic Hybrid tables, `PRAGMA user_version` migrations + `.pre-vN.bak`, `PRAGMA wal_checkpoint(TRUNCATE)`, between-Match auto-save + manual `Snapshot`s, IL2CPP `[Preserve]`/`link.xml` guardrails).
  - Core Variant A (`Studio Desk Split`) visual-first Unity UI Toolkit screens: Top Scorebug Ticker + Masthead, **Franchise Hub & Calendar**, **Roster**, **Tactics & Rotation** (with `Painter2D` shot-zone heatmaps/profile bars), and upgraded **Live 2D Match Viewer** (`Clean Broadcast` default + 1-click `Tactical` overlay toggle).
- **Exit Gate:** Play or Quick Sim a complete 82-Match Regular Season + Play-In + Playoffs to a Champion, close Unity, reopen, and resume seamlessly from SQLite with full SQLite round-trip tests passing in `dotnet test`.

### Milestone 3 — Multi-Season Economy, Offseason & AI League
- **Scope:**
  - Dual Salary Cap (`$115M` Floor / `$140M` Cap / `$175M` Hard Ceiling + progressive Luxury Tax) + `Franchise Cash`, 4 `Lv. 1–5` `Franchise Investments` with upkeep, Debt austerity, flat guaranteed Contracts + Dead Cap/Stretch, Cap-exempt `Reserve Squad` (≤4, age ≤23), and Emergency Minimums.
  - Discrete Offseason loop: Awards & Retirements → Draft Lottery & `Pre-Draft Workouts` → 2-Round Draft (fixed Rookie Scale) → Re-Signing Window → 5–7 day Free Agency bidding → `Training Camp` (Training Points, Dynamic Potential, split Physical-vs-Skill aging, Trait/Secondary Position learning) → `Roster Cutdown` + Tiered Retention Regular Season box-score pruning.
  - Full AI Manager & AI Coach (`Competitive Windows`, persistent Tendencies, Surplus-Value + Convex Star Curve Trade engine, `Trade Block`, FA bidding, symmetric Draft scouting/board, window-driven Tax/Investment budgets, measured pre-Match/halftime/Playoff `CoachCommand` adjustments).
- **Exit Gate:** **Tier 3** `Frontcourt.Cli calibrate --mode drift --seasons 10` passes (Season 10 mean rotation `Overall` within `72.0 ± 1.5`, PPG within `±3.0`, active `85+` stars `20–40`, ~10–18 AI trades/Season, zero cap/crash bugs over 10 full Seasons).

### Milestone 4 — Front Office UI, Training Camp UI & Visual-First Polish
- **Scope:**
  - Remaining Variant A visual-first Unity UI Toolkit screens built with native `Painter2D` charts and `VectorImage` SVGs (minimal prose):
    - **Front Office (4 sub-tabs):** Finances & Investments (Cap/Cash/Upkeep visual flow charts), 2-Franchise Trade Machine (`125% + $2M` matching, `Trade Block`, 1-line AI rejection verdicts), multi-day Free Agency bidding desk, and Draft Room (`Pre-Draft Workouts` & prospect scouting fog strips).
    - **Player Dossier & Training Camp:** 16-Attribute radar/spider chart, Potential bands, iconic Trait emblems, manual `+1`/`+2` & `Auto-Allocate` controls, Day-to-Day `Rest` / `Play Hurt` toggle.
    - **League History:** Champions, Awards, retired careers, and archived Playoff Box Scores.
  - Default visual asset bundle: 30 crisp geometric SVG Franchise crests, stylized monogram/silhouette player portraits, and 10 custom SVG Trait icons.
- **Exit Gate:** Every v1 gameplay screen and loop is playable end-to-end inside Unity 6 with visual-first `ESPN Studio Desk` layouts and zero prose-heavy text blocks.

### Milestone 5 — Custom League Packs, Broadcast Audio & v1.0 Release Gate
- **Scope:**
  - External JSON `League Pack` & `Draft Class` import/export (`schemaVersion`, smart defaults, Day-1 Cap grandfathering), `<baseDataPath>/packs/` folder scanner + 1-click macOS "Reveal Packs Folder", optional local PNG crest/portrait overrides, and `Frontcourt.Cli` CSV-to-JSON conversion helper.
  - Minimal mute-toggleable broadcast SFX cue bank via Unity `AudioSource` (~6–8 crisp CC0 cues: shot-clock/quarter buzzer, ref whistle, net swish, rim clank, timeout horn, subtle UI confirm; no background music).
  - Standalone macOS Apple Silicon `.app` build + IL2CPP AOT smoke test (verifying `sqlite-net` + `Newtonsoft.Json` `[Preserve]` serialization) + full Tier 1–3 calibration and save/Snapshot verification.
- **Exit Gate:** Standalone macOS `.app` launches outside Unity Editor, plays multi-Season careers, imports/exports a custom JSON `League Pack`, plays clean muteable audio cues, and passes all Tier 1–3 automated gates.

---

## Explicit Post-v1 Deferrals (Out of Scope for v1.0)

- Mobile (iOS/Android) UI layouts & touch ergonomics *(core architecture, paths, and IL2CPP safety remain cross-platform ready)*.
- Animated 2D player sprites on the court *(v1 uses Clean Broadcast jersey tokens over `ChoreographyBuilder` beats)*.
- In-game Roster / Draft Class editor UI *(v1 uses external JSON + `Frontcourt.Cli` CSV helper)*.
- Mid-Match save & resume and long-term Play-by-Play archiving.
- Dynamic crowd ambience audio & background music.
- Deep player morale/locker-room chemistry, staff hiring, arena/gym builders, 3-team trades, conditional Draft Pick protections, contract options/escalators, leveled Traits, simulated minor-league matches, Manager firing, preseason matches, and online multiplayer.
