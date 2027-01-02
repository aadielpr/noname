# Frontcourt: Basketball Manager — v1 Blueprint

> Complete v1 planning index for **Frontcourt**: a personal, offline, single-player, NBA-inspired basketball franchise manager — macOS Apple Silicon desktop-first, with a cross-platform architecture ready for mobile post-v1.

## Canonical Artifacts

- **Domain Glossary**: [CONTEXT.md](../CONTEXT.md)
- **Architecture Decision Records**:
  - [ADR-0001: Use Unity 6 with UI Toolkit and a Pure Headless C# Core](./adr/0001-unity6-ui-toolkit-headless-csharp-core.md) *(superseded)*
  - [ADR-0002: Use Per-League Hybrid SQLite Databases with Tiered History Retention](./adr/0002-per-league-hybrid-sqlite-persistence.md)
  - [ADR-0003: Use Godot 4.8 (GDScript) with a Pure Headless Core and godot-sqlite](./adr/0003-godot4-gdscript-pure-core-and-sqlite.md) *(accepted)*
  - [ADR-0004: Adopt Console Sports Career Mode UI and Dark Spotlight Visual System](./adr/0004-console-sports-career-ui-and-dark-spotlight-visual-system.md) *(accepted)*
- **Research Reports**:
  - [Tech Stack Survey](https://github.com/aadielpr/noname/blob/research/tech-stack-survey/docs/research/tech-stack-survey.md)
  - [Match Simulation & Probability Math Survey](https://github.com/aadielpr/noname/blob/research/match-sim-architecture/docs/research/match-sim-architecture.md)
- **Interactive Visual Prototypes**:
  - [Pre-Milestone 2 Console Sports UI Redesign](https://github.com/aadielpr/noname/blob/prototype/m2-ui-redesign/prototype/m2-ui-redesign/index.html) *(archived primary source for ADR-0004 — Dark Spotlight, Space Grotesk + Space Mono, Jersey Badges, Jersey Circles, zero-scroll 1440×900 / 1280×720)*
  - [Visual Direction ("ESPN Studio Desk")](https://github.com/aadielpr/noname/blob/prototype/visual-direction/prototype/visual-direction/index.html) *(archived — superseded by ADR-0004)*
  - [Key Screens & Live 2D Match Viewer (Variant A — Studio Desk Split)](https://github.com/aadielpr/noname/blob/prototype/key-screens-and-match-viewer/prototype/key-screens-and-match-viewer/index.html) *(archived — superseded by ADR-0004)*
- **Wayfinder Planning Map**: [Map: Offline NBA-Inspired Basketball Manager v1 Blueprint](https://github.com/aadielpr/noname/issues/1)

---

## Settled Design Decisions

| Area | Decision Ticket | Key Summary |
|---|---|---|
| **Tech Stack & Tooling** | [ADR-0003](./adr/0003-godot4-gdscript-pure-core-and-sqlite.md) *(supersedes #8 / ADR-0001)* | Godot 4.8 (`GL Compatibility`) + GDScript + pure headless core (`godot/scripts/core/`) + `godot-sqlite` (`v4.9` GDExtension) + built-in `JSON` + GUT (`v9.7.1`) headless test suite + headless CLI benchmark runner. |
| **League & Season Loop** | [Define core domain model, league structure, and season loop](https://github.com/aadielpr/noname/issues/4) | 30 Franchises (2 Conferences, no divisions), 82-Match day-by-day Regular Season, All-Star Break, Trade Deadline, Play-In Tournament, 16-team Bo7 Playoffs, discrete Offseason phases, 12–15 Roster + max-4 age-≤23 Reserve Squad + Free Agent Pool, single-Franchise Manager (no firing). |
| **Players, Traits & Development** | [Design player attributes, Top Eleven-style special skills, and development](https://github.com/aadielpr/noname/issues/5) | 16 Attributes (1–99) + derived Overall, 5 Primary Positions with adjacent-only Secondary learning (−5% / −25%), 15 Playstyles with Attribute caps, 10 binary Traits (max 2 slots), Training Camp point allocation + Dynamic Potential, split Physical-vs-Skill aging (34–42 retirement), Healthy / Day-to-Day (`Play Hurt` with aggravation risk) / Out injuries. |
| **Economy, Trades, FA & Draft** | [Design franchise economy, contracts, trades, free agency, and draft](https://github.com/aadielpr/noname/issues/6) | Dual Salary Cap (`$115M` Floor / `$140M` Cap / `$175M` Hard Ceiling + progressive Luxury Tax) + persistent Franchise Cash, 4 `Lv. 1–5` Franchise Investments with upkeep, decision-driven Debt austerity, flat guaranteed Contracts with Dead Cap/Stretch, Cap-exempt Reserve Squad deals, 2-Franchise Trades (players, 4-yr unprotected picks, ≤`$10M` cash), 5–7 day Offseason FA bidding, weighted Top-4 Draft Lottery, fixed Rookie Scale, Pre-Draft Workouts. |
| **Match Math & Probability** | [Design possession probability math and rating-to-outcome model](https://github.com/aadielpr/noname/issues/9) | Base-rate-anchored log-odds engine (`r_avg = 72`, `xoshiro256++`) across 5 PBPStats shot zones, 4 Shot Quality openness tiers, Catch-and-Shoot vs. Pull-Up, 4 Shot-Clock Phases, two-axis defense + weak-link hunting, power-law Usage + concave overload curve, all 16 Attributes & 10 Traits wired, convex late-stint fatigue, zero rubber-banding + subtle hot/cold rhythm, ~55% HCA, final-2-min endgame hooks. |
| **Tactics & Live Coaching** | [Design tactics, rotations, and live coaching loop](https://github.com/aadielpr/noname/issues/10) | 6 Offensive + 6 Defensive Schemes (pure Attribute emergence), 4 dials, key-matchup overrides & star double-team, Target Minutes + Depth Chart + Closing Lineup auto-subs, NBA Timeout caps (streak reset, stamina burst, `+0.08` ATO), 4 Auto/override endgame toggles, strict single-engine `CoachCommand` parity across Quick Sim & Live 2D (`1×–8×`, `Sim to Clutch`, `Jump In`, isolated `ChoreographyBuilder` beats). |
| **AI Manager & AI Coach** | [Design AI manager and AI coach decision-making](https://github.com/aadielpr/noname/issues/11) | Dynamic `Competitive Windows` (`Contending` / `Retooling` / `Rebuilding`, twice-yearly hysteresis) + persistent Tendencies, Surplus-Value + Convex Star Curve valuation (`+5–8%` margin, 1-line rejection reasons), ~10–18 AI trades/Season + `Trade Block`, staged FA bidding, symmetric scouting + Draft board, window-driven Tax/Investment budgets, measured pre-Match/halftime/Playoff `CoachCommand` adjustments. |
| **Visual Direction & Screens** | [ADR-0004](./adr/0004-console-sports-career-ui-and-dark-spotlight-visual-system.md) *(supersedes [#7](https://github.com/aadielpr/noname/issues/7) & [#12](https://github.com/aadielpr/noname/issues/12))* | **Console Sports Career Mode** (`Dark Spotlight`: deep indigo + volt-lime focal hero + cyan accents, sleek `1px` borders & soft elevation; tokenized for future Light mode), **Space Grotesk** (selective italic on tabs/hero/CTAs) + **Space Mono**, **Stylized Jersey-Badge** portraits, **Expressive Jersey Circles** on the 2D court, zero vertical page scrolling (`1440×900` & `1280×720`), slanted 5-tab shell + bottom shortcut bar, X's & O's scheme diagrams + animated Tactics chalkboard preview, and `Clean Broadcast` default + 1-click `Tactical` overlays toggle. |
| **Persistence & League Packs** | [Define data persistence, save system, and roster import schema](https://github.com/aadielpr/noname/issues/13) | Per-League SQLite (`user://saves/<id>.db`), Pragmatic Hybrid schema (~13 tables + JSON columns), between-Match auto-save + manual `Snapshot`s + `PRAGMA wal_checkpoint(TRUNCATE)`, persisted `xoshiro256++` RNG, Tiered Retention (~15–25 MB / 30 Seasons), `PRAGMA user_version` + `.pre-vN.bak` migrations, external JSON `League Pack` / `Draft Class` import-export (`packs/` folder scanner, optional local PNGs). |
| **Calibration & Validation** | [Define simulation calibration harness and realism validation benchmarks](https://github.com/aadielpr/noname/issues/15) | 3-tier pyramid: Tier 1 (GUT headless tests, accounting/Mirror-72 invariants), Tier 2 (3-Season NBA bands: `113.8±2.0` PPG, `98.8±1.5` Pace, `±1.0 pp` shooting, `53–57%` HCA, `4.5–7.5%` OT), Tier 3 (`godot/scripts/cli/cli_runner.gd` calibrate, 10–20 Season Monte Carlo + tactical A/B sweeps + 10-Season OVR/stat drift guardrail) + single `SimulationTuningConfig`. |
| **Roadmap, Assets & Audio** | [Cut the v1 MVP build roadmap and vertical slice plan](https://github.com/aadielpr/noname/issues/14) | 6 playable milestones (M0–M5), deterministic seeded Canonical 30-Franchise League Pack with geometric SVG crests/Trait icons & monogram portraits, minimal mute-toggleable broadcast SFX (~6–8 cues via `AudioStreamPlayer`) in M5. |

---

## Repository Target Layout

```text
frontcourt/
├── CONTEXT.md                  # Canonical domain glossary
├── docs/
│   ├── v1-blueprint.md         # This master index & roadmap
│   └── adr/                    # ADR-0001 (superseded), ADR-0002, ADR-0003 (accepted)
├── godot/                      # Active Godot 4.8 (GDScript, GL Compatibility) project
│   ├── addons/
│   │   ├── godot-sqlite/       # v4.9 GDExtension SQLite plugin
│   │   └── gut/                # v9.7.1 headless unit test runner
│   ├── scenes/
│   │   └── live_match.tscn     # Live 2D Match Viewer main scene
│   ├── scripts/
│   │   ├── core/               # Pure RefCounted GDScript core (zero Node/Control/SQLite deps)
│   │   ├── persistence/        # SqliteLeagueStore / SqliteLeagueSession (godot-sqlite + JSON)
│   │   ├── match/              # Court2D (_draw()), LiveMatchHud, LiveMatchController
│   │   └── cli/                # Headless SceneTree benchmark runner (cli_runner.gd)
│   └── tests/                  # GUT automated invariants, determinism, playback & persistence tests
```

*Local toolchain:* `Godot 4.8.stable` (`/Applications/Godot.app/Contents/MacOS/Godot`).

---

## v1 Build Roadmap (Milestone 0 → Milestone 5)

### Milestone 0 — Walking Skeleton (Playable 1-Match Vertical Slice)
- **Scope:**
  - Scaffold `godot/` (`GL Compatibility`), install `godot-sqlite` (`v4.9` GDExtension) and GUT (`v9.7.1`).
  - Pure GDScript core under `godot/scripts/core/` (`Xoshiro256PlusPlus`, domain models, `MatchSimulator`, `ChoreographyBuilder`, `LiveMatchPlayback`), plus `godot/scripts/persistence/` (`SqliteLeagueStore` / `SqliteLeagueSession`).
  - Minimal 2-Franchise Exhibition Match engine (`step_possession`, `ChoreographyBuilder`) + Tier 1 zero-tolerance box-score accounting invariants & Quick Sim bit-for-bit parity tests.
  - Godot **Live 2D Match Viewer** (`res://scenes/live_match.tscn`): procedural `_draw()` hardwood court, 10 jersey tokens animating on choreography beats, scorebug, Play-by-Play/Box Score/Lineup tabs, and live `CoachCommand` (`Timeout` & `Sub`).
- **Exit Gate:** Headless GUT suite passes with 0 failures and 0 orphans; `cli_runner.gd` finishes 50 matches cleanly; one live 2D Exhibition Match can be watched, coached (`Timeout`/sub), and completed via `/Applications/Godot.app/Contents/MacOS/Godot --path godot`.

### Milestone 1 — Full Match Engine, Tactics & NBA Calibration
- **Scope:**
  - Full log-odds possession math: all 16 Attributes, 15 Playstyles, 10 Traits, 5 PBPStats shot zones, 4 Shot Quality tiers, Catch-and-Shoot vs. Pull-Up, 4 Shot-Clock Phases, two-axis defense + weak-link hunting, Usage overload curve, convex fatigue, injuries (`Healthy` / `Day-to-Day` Play-Hurt / `Out`), HCA, and final-2-min endgame hooks.
  - Full coaching & live playback layer: 6 Offensive + 6 Defensive Schemes, 4 tactical dials, key-matchup overrides, star double-team, `Rotation` / `AutoCoach` auto-subs, NBA `Timeout` effects (`+0.08` ATO, streak reset, stamina burst), and `1×–8×` / `Sim to Clutch` / `Jump In`.
  - Seeded Canonical 30-Franchise Benchmark League generator (~450 Players across all 15 Playstyles, mean rotation `Overall ≈ 72.0`) + `SimulationTuningConfig` + `godot/scripts/cli/cli_runner.gd` calibrate & sweep modes.
- **Exit Gate:** Mirror-72 base rates, **Tier 2** 3-Season NBA calibration gate (`113.8±2.0` PPG, `98.8±1.5` Pace, `±1.0 pp` shooting splits, `53–57%` HCA, `4.5–7.5%` OT), distributional tail checks, and tactical A/B matrix all pass in GUT / `cli_runner.gd`.

### Milestone 2 — Playable Single Season, Playoffs & Core Persistence
- **Scope:**
  - 30-Franchise League (2 Conferences), 82-Match day-by-day calendar, All-Star Break, Trade Deadline, Play-In Tournament, 16-team Best-of-7 Playoffs, and Season Awards.
  - `godot/scripts/persistence/` SQLite v1 (`user://saves/<id>.db`, Pragmatic Hybrid tables, `PRAGMA user_version` migrations + `.pre-vN.bak`, `PRAGMA wal_checkpoint(TRUNCATE)`, between-Match auto-save + manual `Snapshot`s).
  - Pre-M2 visual redesign gate (`/grill-with-docs` + `/prototype`) establishing the game-forward, no-scroll, lively UI, followed by core visual-first Godot screens (**Franchise Hub & Calendar**, **Roster**, **Tactics & Rotation** with custom `_draw()` shot-zone heatmaps/profile bars, and upgraded **Live 2D Match Viewer** with `Clean Broadcast` default + 1-click `Tactical` overlay toggle) structured as discrete full-viewport pages and child routes.
- **Exit Gate:** Play or Quick Sim a complete 82-Match Regular Season + Play-In + Playoffs to a Champion, close Godot, reopen, and resume seamlessly from SQLite with full SQLite round-trip tests passing in GUT.

### Milestone 3 — Multi-Season Economy, Offseason & AI League
- **Scope:**
  - Dual Salary Cap (`$115M` Floor / `$140M` Cap / `$175M` Hard Ceiling + progressive Luxury Tax) + `Franchise Cash`, 4 `Lv. 1–5` `Franchise Investments` with upkeep, Debt austerity, flat guaranteed Contracts + Dead Cap/Stretch, Cap-exempt `Reserve Squad` (≤4, age ≤23), and Emergency Minimums.
  - Discrete Offseason loop: Awards & Retirements → Draft Lottery & `Pre-Draft Workouts` → 2-Round Draft (fixed Rookie Scale) → Re-Signing Window → 5–7 day Free Agency bidding → `Training Camp` (Training Points, Dynamic Potential, split Physical-vs-Skill aging, Trait/Secondary Position learning) → `Roster Cutdown` + Tiered Retention Regular Season box-score pruning.
  - Full AI Manager & AI Coach (`Competitive Windows`, persistent Tendencies, Surplus-Value + Convex Star Curve Trade engine, `Trade Block`, FA bidding, symmetric Draft scouting/board, window-driven Tax/Investment budgets, measured pre-Match/halftime/Playoff `CoachCommand` adjustments).
- **Exit Gate:** **Tier 3** `cli_runner.gd --mode drift --seasons 10` passes (Season 10 mean rotation `Overall` within `72.0 ± 1.5`, PPG within `±3.0`, active `85+` stars `20–40`, ~10–18 AI trades/Season, zero cap/crash bugs over 10 full Seasons).

### Milestone 4 — Front Office UI, Training Camp UI & Visual-First Polish
- **Scope:**
  - Remaining game-forward, visual-first Godot UI screens (discrete pages/child routes, no long vertical scroll) built with custom `_draw()` charts, sprites, and SVG textures (minimal prose):
    - **Front Office (4 sub-tabs):** Finances & Investments (Cap/Cash/Upkeep visual flow charts), 2-Franchise Trade Machine (`125% + $2M` matching, `Trade Block`, 1-line AI rejection verdicts), multi-day Free Agency bidding desk, and Draft Room (`Pre-Draft Workouts` & prospect scouting fog strips).
    - **Player Dossier & Training Camp:** 16-Attribute radar/spider chart, Potential bands, iconic Trait emblems, manual `+1`/`+2` & `Auto-Allocate` controls, Day-to-Day `Rest` / `Play Hurt` toggle.
    - **League History:** Champions, Awards, retired careers, and archived Playoff Box Scores.
  - Default visual asset bundle: 30 crisp geometric SVG Franchise crests, stylized monogram/silhouette player portraits, and 10 custom SVG Trait icons.
- **Exit Gate:** Every v1 gameplay screen and loop is playable end-to-end inside Godot 4.8 with game-forward, visual-first layouts (no long vertical page scrolls) and zero prose-heavy text blocks.

### Milestone 5 — Custom League Packs, Broadcast Audio & v1.0 Release Gate
- **Scope:**
  - External JSON `League Pack` & `Draft Class` import/export (`schemaVersion`, smart defaults, Day-1 Cap grandfathering), `user://packs/` folder scanner + 1-click macOS "Reveal Packs Folder", optional local PNG crest/portrait overrides, and `cli_runner.gd` CSV-to-JSON conversion helper.
  - Minimal mute-toggleable broadcast SFX cue bank via Godot `AudioStreamPlayer` (~6–8 crisp CC0 cues: shot-clock/quarter buzzer, ref whistle, net swish, rim clank, timeout horn, subtle UI confirm; no background music).
  - Standalone macOS Apple Silicon `.app` export + smoke test (verifying `godot-sqlite` + `JSON` persistence outside the editor) + full Tier 1–3 calibration and save/Snapshot verification.
- **Exit Gate:** Standalone macOS `.app` launches outside Godot, plays multi-Season careers, imports/exports a custom JSON `League Pack`, plays clean muteable audio cues, and passes all Tier 1–3 automated gates.

---

## Explicit Post-v1 Deferrals (Out of Scope for v1.0)

- Mobile (iOS/Android) UI layouts & touch ergonomics *(core architecture and `user://` paths remain cross-platform ready)*.
- Animated 2D player sprites on the court *(revisit sprite vs. jersey-token court presentation during the pre-M2 visual redesign)*.
- In-game Roster / Draft Class editor UI *(v1 uses external JSON + `cli_runner.gd` CSV helper)*.
- Mid-Match save & resume and long-term Play-by-Play archiving.
- Dynamic crowd ambience audio & background music.
- Deep player morale/locker-room chemistry, staff hiring, arena/gym builders, 3-team trades, conditional Draft Pick protections, contract options/escalators, leveled Traits, simulated minor-league matches, Manager firing, preseason matches, and online multiplayer.
