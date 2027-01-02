---
status: accepted
---

# Adopt Console Sports Career Mode UI and Dark Spotlight Visual System

We chose a **Console Sports Career Mode** UI architecture (inspired by EA FC / FIFA Career Mode and NBA 2K MyGM) paired with a **Dark Spotlight** visual theme, **Space Grotesk + Space Mono** typography, **Stylized Jersey-Badge** player portraits, and **Expressive Jersey Circles** on the Live 2D court—replacing the earlier archived "ESPN Studio Desk" concept before Milestone 2 implementation.

The decision was validated interactively via the throwaway visual prototype archived on [`prototype/m2-ui-redesign`](https://github.com/aadielpr/noname/blob/prototype/m2-ui-redesign/prototype/m2-ui-redesign/index.html).

## Settled Visual & Layout Decisions

- **Zero Vertical Page Scrolling:** Every top-level screen and child route must fit inside a fixed `1440×900` desktop frame and remain clean at `1280×720` with zero vertical page scrollbars. Secondary information is accessed through dot pagination (`● ○ ○`), sub-tabs, or discrete child routes (e.g. Player Full Dossier, Live 2D Match Viewer).
- **Persistent Career Shell:**
  - Compact top Franchise header (geometric SVG crest, Franchise name/record/seed, last-5 W/L form dots, calendar date, Salary Cap / Franchise Cash summary, Competitive Window pill).
  - Slanted horizontal 5-tab navigation bar (`Hub | Roster | Tactics | Front Office | League`) plus quick Live 2D Match access.
  - Subtle bottom shortcut hint bar (`1–5` tabs, `Space`, `T`, `O`, `D`, `L`, `Esc`).
- **Visual Theme (`Dark Spotlight` default, Light theme switch planned):**
  - Deep arena indigo backdrop (`#0c1024` → `#090c1b`) with subtle atmospheric glow, translucent dark-navy surfaces (`rgba(20, 26, 54, 0.86)`), crisp `1px` translucent slate borders, and soft ambient elevation shadows.
  - High-contrast **electric volt-lime** (`#d7ff38`) focal hero card (`PLAY MATCH`) and active tab/CTA highlights paired with **cyan** (`#38bdf8`) secondary accents.
  - Tokenized theme palette designed to support a matching `Light` theme toggle later using the same component geometry.
- **Typography:**
  - **Space Grotesk** for display headings and UI labels, with **selective italic** reserved strictly for kinetic sports moments (nav tabs, `PLAY MATCH` hero headline, chunky Hub action tiles, and primary CTA buttons). Body copy, tables, and ratings remain upright.
  - **Space Mono** for clocks, scores, stats, ratings, minutes, and financial figures.
- **Player Identity & Court Visuals:**
  - **Stylized Jersey-Badge Cards** as the default procedural portrait representation (with optional local PNG portrait overrides remaining supported in Milestone 5 League Packs).
  - **Expressive Jersey Circles** for the 10 on-court actors in the Live 2D Match Viewer, paired with `Clean Broadcast` default presentation and a 1-click `Tactical` overlay toggle (matchup lines, stamina rings, 5-zone shot heat, hot/cold streaks).
- **Visual-First Tactics Presentation:**
  - Each of the 6 Offensive Schemes and 6 Defensive Schemes renders a coaching chalkboard **X's & O's** diagram icon rather than text-only labels.
  - The Tactics Gameplan screen pairs a **live animated X's & O's chalkboard preview** (reacting to selected schemes and Pace / Glass / Pressure / Double-Team dials) with a 1-click toggle to the **5-Zone Shot Heatmap** and profile bars.

## Considered Options

- **ESPN Studio Desk / Analytics Dashboard (archived prior prototype):** Rejected as too dark, corporate, and spreadsheet-heavy; lacked console sports career energy.
- **Neo-Brutalist Arcade (`2px` heavy ink borders + `4px` hard offset shadows):** Explored across both Warm Maple and Dark Neon/City Pop palettes; rejected after hands-on testing because harsh thick borders and comic offset shadows clashed with the sleek dark arena aesthetic.
- **Team-Colored Bold / Light Arena Glass / City Pop / Cyber Court:** Evaluated side-by-side in the prototype; `Dark Spotlight` (deep indigo + volt-lime focal + cyan) won on readability, focal hierarchy, and low eye strain, while keeping the tokenized theme architecture ready for a future Light mode toggle.
- **Condensed Display Fonts (`Barlow Condensed`, `Oswald`, `Bebas Neue`, `Saira Condensed`, `Anton`, `Archivo Black`, `Syne`):** Evaluated live; **Space Grotesk** won for its clean geometric character across both headlines and dense HUD cards.
- **Procedural Vector Avatars & Tiny 2D Animated Hoopers:** Evaluated live; deferred in favor of **Stylized Jersey-Badge Cards** and **Expressive Jersey Circles** for visual clarity and low asset maintenance in v1.

## Consequences

- **Godot 4.8 Theme Resource:** All Milestone 2 and Milestone 4 UI scenes share a single centralized Godot `Theme` and token script (`FrontcourtTheme`) encoding the `Dark Spotlight` palette, `1px` border styles, soft shadow styles, and bundled OFL `Space Grotesk` + `Space Mono` fonts under `godot/assets/fonts/`.
- **Strict Viewport Fit Verification:** Every Godot screen scene (`Hub`, `Roster`, `Player Dossier`, `Tactics & Rotation`, `Live 2D Match Viewer`) must fit cleanly inside both `1440×900` and `1280×720` viewports without introducing a page-level `ScrollContainer`.
- **Custom `_draw()` Visual Components:** Spatial half-court lineup board, X's & O's scheme diagrams, live animated Tactics chalkboard preview, 5-zone shot heatmap, 240-minute stint bars, 6-axis attribute radar, and the Live 2D court with `Clean Broadcast` / `Tactical` overlays are implemented as lightweight Godot `Control` / `_draw()` nodes and procedural SVGs.
- **Iterative Polish Path:** The Tactics chalkboard preview concept is accepted for Milestone 2 and remains open for visual refinement in later polish passes without changing the underlying pure GDScript `Gameplan` / `Rotation` core.
