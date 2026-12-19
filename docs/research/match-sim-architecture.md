# Match Simulation Architecture, NBA Benchmarks & Probability Math

> **Scope:** Primary-source research report for designing a single deterministic simulation core that drives both a **live 2D top-down match viewer** (with real-time coaching interrupts) and a **fast Quick Sim** (full season in seconds).

---

## 1. Simulation Engine Architectures

Sports manager games converge on three architectural patterns. Choosing the right one determines both how realistic the 2D viewer looks and how fast Quick Sim runs.

| Architecture | Simulation Unit | Speed (82-game season, 1,230 games) | 2D Viewer Fidelity | Coaching Interrupts | Best Example |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Possession-Based State Machine** | 1 possession (~10–24s) | Sub-second (pure math loop) | Text play-by-play or static court dots | Easy (between possessions) | Basketball GM (`zengm-games/zengm`) |
| **Discrete Tick-Based Spatial** | 0.1–0.25s time "slice" (~11,500–24,000 slices/game) | Slower (seconds to minutes unless simplified) | True emergent positioning & physics | Complex (mid-slice reaction / state snapshot) | *Football Manager* (Sports Interactive) |
| **Hybrid Possession-with-Choreography** | 1 possession -> structured sub-events & animation waypoints | Sub-second (discard waypoints in Quick Sim) | Smooth 2D top-down ball movement, cuts, screens & contests | Clean (pause at possession/dead-ball boundary) | Recommended for indie/web 2D basketball managers |

### 1.1 Possession-Based State Machine (Basketball GM)

In the open-source Basketball GM engine ([`zengm-games/zengm`](https://github.com/zengm-games/zengm/blob/master/src/worker/core/GameSim.basketball/index.ts)):

- **Headless Worker Core:** `GameSim` runs inside a Web Worker (`src/worker/core/GameSim.basketball/index.ts`) with zero DOM or renderer coupling.
- **Game Clock & Possessions:** The clock (`this.t`, in seconds) initializes to `quarterLength * 60` and steps down via `advanceClockSeconds(uniform(min, max))` scaled by `this.paceFactor` (e.g., `0.2–0.5s` for rim shot flight, `0.1–0.7s` for rebound scrambles).
- **Play-by-Play Toggle:** `PlayByPlayLogger` records structured event objects (`type`, `t`, `pid`, `clock`) only when play-by-play logging is enabled. Bulk league simulation skips text generation to maximize throughput.
- **Limitation to Note:** Basketball GM calls `Math.random()` directly inside `GameSim.basketball`, so individual games are **not** seed-reproducible out of the box. Our engine should inject a seeded PRNG instead (see Section 1.4).

### 1.2 Tick-Based Spatial Simulation (*Football Manager*)

Sports Interactive's *Football Manager* match engine decouples simulation from visualization using discrete time steps ([Football Manager Match Engine Developer Blog](https://www.footballmanager.com)):

- **0.25s "Slices":** The match is simulated in quarter-second discrete increments (~24,000 slices across a 90-minute football match including stoppages). Every entity re-evaluates positions, velocities, ball physics, attributes, morale, condition, and tactics each slice, and can revise decisions mid-slice.
- **Headless Core + Interpolating Visualizer:** The core outputs coordinate streams, trajectories, and event triggers in 3D space. "Instant Result" skips rendering entirely; the 2D/3D viewer is a pure consumer that interpolates between tick coordinates and triggers blend-tree animations.
- **Trade-off for Basketball:** Basketball has far higher scoring/event frequency than soccer and tight half-court spacing (10 players in 47×50 ft). Building full steering AI + collision + passing-lane geometry at 0.25s ticks is a massive tuning surface (millions of lines in FM's case) where minor bugs cause obvious uncanny behavior ("players staring at loose balls").

### 1.3 Recommended: Hybrid Possession-with-Choreography

A **hybrid engine** gives you ~90% of a tick-based viewer's visual feel at ~5% of the complexity and 10–50× faster Quick Sim:

1. **Authoritative Simulation (Possession Core):** Resolves *what* happens using rating-to-probability math—turnover vs. foul vs. shot, ball-handler, screener, primary defender, shot zone, make/miss/block, rebounder, and clock consumed.
2. **Structured Possession Script (Choreography Output):** Alongside box-score stat deltas, the core emits a lightweight list of timed **beats** (e.g., `bring_up` -> `screen_set` -> `kick_out` -> `catch_shoot` -> `rebound`) mapped to parametric court coordinates `(x, y)` using play templates (PnR, Iso, Motion, Transition).
3. **Mode Switch Without Forking Logic:**
   - **Quick Sim:** Loops `stepPossession()` to final buzzer with `emitChoreography: false` and discards animation beats.
   - **Live 2D Viewer:** Calls `stepPossession()` with `emitChoreography: true`, interpolates the 10 player tokens + ball along beat splines over `~6–18s` (scaled by playback speed `1x/2x/4x`), and pauses cleanly between possessions whenever the coach queues a **Timeout**, **Substitution**, or **Tactical Shift**.

```mermaid
flowchart LR
    subgraph Core["Headless Simulation Core (Pure, Seeded PRNG)"]
        State["GameState\n(clock, score, lineups,\nstamina, fouls, tactics)"]
        Step["stepPossession(state, rng, opts)"]
        Cmd["applyCommand(state, cmd)\n(SUB / TIMEOUT / TACTIC)"]
    end

    subgraph QuickSim["Quick Sim Runner"]
        Loop["while (!gameOver) stepPossession(..., { choreo: false })"]
        Box["BoxScore + SeasonStats"]
    end

    subgraph Live2D["Live 2D Viewer"]
        Queue["Pending Coach Commands"]
        Player["2D Court Renderer\n(interpolates beats & splines)"]
        HUD["HUD / Timeout Modal"]
    end

    State --> Step --> State
    Cmd --> State
    Core --> Loop --> Box
    HUD --> Queue --> Cmd
    Step -- "PossessionResult { stats, events, beats }" --> Player
```

### 1.4 Command-Interrupt Protocol & Decoupling

Because the core is **pure** (`(state, rng, commands) => nextState + result`) with zero timers, `requestAnimationFrame`, or UI imports:

```text
Live loop (UI layer):
  1. Check pending coach commands (sub, timeout, pace/defense shift).
     - Legal at dead ball / end of possession (or timeout call interrupts immediately).
     - Apply via engine.applyCommand(state, cmd).
  2. Call result = engine.stepPossession(state, { emitChoreography: true }).
  3. Animate result.beats on the 2D canvas at selected speed (1x / 2x / 4x).
  4. Repeat until state.phase === 'FINAL'.

Quick Sim (worker / batch):
  1. while (state.phase !== 'FINAL') engine.stepPossession(state, { emitChoreography: false }).
  2. Return final box score + optional compact event log.
```

**Why this guarantees 1:1 parity:** Both modes execute the *exact same* `stepPossession()` function and consume the *exact same* PRNG sequence. **Golden Rule:** Never draw from `rng` inside choreography generation—use a separate visual sub-stream or derive cosmetic curves deterministically from the beat hash. Otherwise enabling `emitChoreography: true` would diverge outcomes from Quick Sim!

### 1.5 Deterministic Seeded PRNG

Using `Math.random()` breaks replayability, bug reproduction, save-scumming prevention, and Quick-Sim-vs-Live-2D parity. All four modern non-cryptographic PRNGs below use fixed-width integer arithmetic and are strictly deterministic across runs:

| PRNG | State / Period | Primary Source | Strengths | Best Fit |
| :--- | :--- | :--- | :--- | :--- |
| **`mulberry32`** | 32-bit / $2^{32}$ | Tommy Ettinger / `bryc` JS PRNG suite ([GitHub Gist](https://gist.github.com/tommyettinger/46a874533244883189143505d203312c)) | Tiny (6 lines), blazing fast in JS/TS via `Math.imul`, zero `BigInt` overhead | Browser/TS game engines needing simple per-game seeds |
| **`sfc32`** | 128-bit / $\ge 2^{32}$ (avg much higher) | Chris Doty-Humphrey / `bryc` suite | Larger state, top JS speed + statistical quality | Long multi-season JS/TS sims sharing one stream |
| **`PCG` (`pcg32`)** | 64-bit / $2^{64}$ (LCG + permutation) | Melissa O'Neill ([pcg-random.org](http://www.pcg-random.org/), [HMC-CS-2014-0905 PDF](https://www.cs.hmc.edu/tr/hmc-cs-2014-0905.pdf)) | Passes TestU01 BigCrush, compact state, built-in independent stream IDs & jump-ahead | Rust/Go/C++/backend sim engines |
| **`xoshiro256++` / `**`** | 256-bit / $2^{256}-1$ | Blackman & Vigna ([prng.di.unimi.it](https://prng.di.unimi.it/)) | Fastest 64-bit throughput, trivial $2^{128}$ parallel jump splitting (seed with **`SplitMix64`**) | High-throughput parallel league/Monte-Carlo sims |

**Reference TypeScript `mulberry32` (32-bit Weyl constant `0x6D2B79F5`):**

```ts
export type Rng = () => number; // [0, 1)

export function createMulberry32(seed: number): Rng {
  let state = seed >>> 0;
  return () => {
    state = (state + 0x6d2b79f5) | 0;
    let r = Math.imul(state ^ (state >>> 15), state | 1);
    r ^= r + Math.imul(r ^ (r >>> 7), r | 61);
    return ((r ^ (r >>> 14)) >>> 0) / 4294967296;
  };
}
```

**Stream Isolation Best Practice:** Derive each game's seed from `(leagueSeed, seasonId, gameId)` via a hash mix so changing play-by-play rendering or simulating games in parallel never alters another game's outcome.

---

## 2. Basketball Statistical Benchmarks (Modern NBA Target Reality)

Your simulator's default league-average outputs (averaged over a full 82-game / 1,230-game season with average rosters) should land within **±1–2%** of modern NBA baselines.

### 2.1 League Averages Per Team Per Game — **2024–25 NBA Regular Season**

Primary source: [Basketball-Reference NBA League Averages](https://www.basketball-reference.com/leagues/NBA_stats_per_game.html) and [2024–25 NBA Season Summary](https://www.basketball-reference.com/leagues/NBA_2025.html). (For context, 2025–26 tracked very close: Pace 99.4, FGA 89.1, 3PA 37.0, ORB% 26.0%, TOV% 12.7%, FT/FGA 0.206.)

| Category | Metric | 2024–25 Avg | Notes / Derivation Check |
| :--- | :--- | ---: | :--- |
| **Scoring & Pace** | **PTS** (Score) | **113.8** | `2(28.2) + 3(13.5) + 16.9 = 113.8` |
| | **Pace** (Poss / 48m) | **98.8** | ~197.6 combined possessions per game (~14.6s avg) |
| | **ORtg** (Pts / 100 poss) | **~115.2** | `113.8 / 98.8 × 100 = 115.18` |
| **Field Goals** | **FGM / FGA** | **41.7 / 89.2** | |
| | **FG%** | **46.7%** | `41.7 / 89.2 = 46.75%` |
| | **eFG%** | **54.3%** | `(41.7 + 0.5 × 13.5) / 89.2 = 54.32%` |
| | **TS%** | **57.6%** | `113.8 / (2 × (89.2 + 0.44 × 21.7)) = 57.62%` |
| **2-Point Split** | **2PM / 2PA** | **28.2 / 51.6** | `41.7 − 13.5` / `89.2 − 37.6` |
| | **2P%** | **54.6%** | `28.2 / 51.6 = 54.65%` |
| **3-Point Split** | **3PM / 3PA** | **13.5 / 37.6** | |
| | **3P%** | **36.0%** | Basketball-Reference rounded (`13.5 / 37.6 ≈ 35.9%`) |
| | **3PAr** (3PA / FGA) | **42.2%** | `37.6 / 89.2 = 42.15%` |
| **Free Throws** | **FTM / FTA** | **16.9 / 21.7** | |
| | **FT%** | **78.0%** | Basketball-Reference rounded (`16.9 / 21.7 ≈ 77.9%`) |
| | **FTr (FT / FGA)** | **0.189** | BBRef convention uses **FTM**/FGA |
| | **FTA / FGA** | **0.243** | `21.7 / 89.2` — **use this** for foul-rate calibration! |
| **Rebounding** | **ORB / DRB** | **11.1 / 33.0** | Total TRB = **44.1** |
| | **ORB%** | **25.2%** | Share of available offensive rebounds secured |
| | **DRB%** | **~74.8%** | Complement of opponent ORB% (`100 − 25.2`) |
| **Ball Security & Events** | **AST** | **26.5** | **AST / FGM ≈ 63.5%** (`26.5 / 41.7`) |
| | **TOV** | **14.3** | **TOV% = 12.6%** (per ~100 plays incl. FTA×0.44) |
| | **STL** | **8.2** | ~57% of opponent turnovers are live-ball steals |
| | **BLK** | **4.9** | ~9.5% of opponent 2PA (most blocks occur inside) |
| | **PF** (Personal Fouls) | **18.6** | Split across shooting fouls & bonus/floor fouls |

### 2.2 Shot Zone Distribution & Accuracy Targets (2023–24 / 2024–25 Macro Range)

Synthesized from tracking/zone breakdowns documented across [Basketball-Reference Shooting Stats](https://www.basketball-reference.com/leagues/NBA_2025_shooting.html), [Cleaning the Glass](https://cleaningtheglass.com), and NBA Second Spectrum tracking summaries (note: exact splits vary ~1–2% by garbage-time filtering and zone cutoff definitions):

| Shot Zone | Share of FGA | League Avg FG% | Expected Pts / Shot (`PPS`) |
| :--- | ---: | ---: | ---: |
| **At Rim / Restricted Area** (0–4 ft) | ~29–31% | **~63–66%** | **~1.26–1.32** |
| **Short Mid-Range / Non-RA Paint** (4–14 ft) | ~13–15% (combined mid) | **~42–46%** | **~0.84–0.92** |
| **Long Mid-Range** (14 ft – 3PT arc) | (~10–11% of total) | **~39–41%** | **~0.78–0.82** |
| **Corner 3-Pointer** | ~10–11% | **~38–39%** | **~1.14–1.17** |
| **Above-the-Break 3-Pointer** | ~27–29% | **~35–36.5%** | **~1.05–1.10** |

> **Calibration Trap:** Make sure `sum(zone_freq × zone_FG%)` matches overall `FG% ≈ 46.7%` and `2P% ≈ 54.6%`. Notice the stark "Moreyball" incentive your coaching AI and shot-selection model should reflect: Rim (`~1.29 PPS`) and Corner 3 (`~1.16 PPS`) crush Mid-Range (`~0.82–0.86 PPS`) for average shooters, so mid-range shots stay viable only for elite creators, late clock, or pull-ups against drop coverage.

### 2.3 Closest-Defender Buckets & Modern Home-Court Benchmarks

- **Closest Defender Distance (NBA / Second Spectrum Tracking Taxonomy):**
  - `0–2 ft` (**Very Tight**): smothering contest, high block risk
  - `2–4 ft` (**Tight**): standard closeout within arm's reach
  - `4–6 ft` (**Open**): space to rise; late contest only
  - `6+ ft` (**Wide Open**): unguarded look; major boost to conversion rate
  - Primary analytics modeling (e.g., [Sloan Sports Analytics Conference](https://www.sloansportsconference.com) causal shot-defense papers and [arXiv logistic shot models](https://arxiv.org/)) confirm defender proximity at release is one of the strongest predictors of make probability alongside distance and angle.
- **Modern Home-Court Advantage (HCA):** Compressed dramatically vs. the 1980s (~68% home win rate):
  - **2023–24:** ~54.3% home win rate.
  - **2020s average:** **~55% regular-season home win rate** (roughly **+1.5 to +2.5 points** per game), higher in playoffs (~58–64%) and heavily modulated by **rest disparity** (rested home vs. tired visitor spikes to ~61–62%; tired home vs. rested visitor drops to ~49.2%).

---

## 3. Rating-to-Probability Math (From First Principles)

### 3.1 How Real Open-Source Engines Do It: Basketball GM (`zengm-games/zengm`)

Inspecting [`src/worker/core/GameSim.basketball/index.ts`](https://github.com/zengm-games/zengm/blob/master/src/worker/core/GameSim.basketball/index.ts) reveals Basketball GM uses **three simple building blocks** rather than opaque ML:

1. **Linear Base Make Probabilities** (on normalized `compositeRating ∈ [0, 1]`):
   ```ts
   // At the rim (dunks, layups, fast breaks)
   probMissAndFoul = 0.37; probAndOne = 0.25;
   probMake = p.compositeRating.shootingAtRim * 0.41 + 0.54;

   // Low post
   probMissAndFoul = 0.33;
   probMake = p.compositeRating.shootingLowPost * 0.32 + 0.34;

   // Mid-range jumper
   probMake = p.compositeRating.shootingMidRange * 0.32 + 0.42;

   // Three-pointer (after piecewise rescaling high/low volume ratings)
   probMake = shootingThreePointerScaled * 0.30 + 0.36;
   ```
   *(Defensive contests, blocks, synergy, and fatigue act separately around `probMake` so realized FG% settles near NBA averages.)*
2. **Ratio Formulas for Opposed Events:**
   ```ts
   // Turnover chance (defense vs. dribbling + passing)
   probTov = boundProb(
     (turnoverFactor * (0.14 * def.compositeRating.defense)) /
     (0.5 * (off.compositeRating.dribbling + off.compositeRating.passing))
   );

   // Steal chance (perimeter defense vs. dribbling + passing)
   probStl = boundProb(
     stealFactor * ((0.45 * def.compositeRating.defensePerimeter) /
     (0.5 * (off.compositeRating.dribbling + off.compositeRating.passing)))
   );

   // Block chance (quadratic in team blocking rating)
   probBlk = blockFactor * 0.2 * def.compositeRating.blocking ** 2;

   // Defensive rebound probability (returns 0.75 when both teams equal 0.5 & orbFactor = 1)
   probDrb = (0.75 * (2 + def.compositeRating.rebounding)) /
             (orbFactor * (2 + off.compositeRating.rebounding));
   ```
3. **Sigmoid Transformations for Team Synergy** (`updateSynergy()`):
   Raw skills pass through `helpers.sigmoid(rating, sharpness, midpoint)` (e.g., `shootingThreePointer` midpoint `0.59`, `passing` `0.63`, `dribbling` `0.68`, `defenseInterior` `0.57`, `defensePerimeter` `0.61`, sharpness `15`) to model diminishing returns when stacking too many players of one archetype.

> **Lesson for a Backend Engineer:** Basketball GM proves you do **not** need neural nets or physics simulations to produce believable box scores. Its linear equations work well around the average, **but** linear math can overshoot `[0, 1]` when you stack many modifiers (openness + badge + fatigue + clutch + home court). Moving to **log-odds (logistic) math** fixes that permanently.

---

### 3.2 Core Math Building Blocks (Explained Simply)

Think of **probability `p ∈ (0, 1)`** as hard to combine safely (adding `+10%` to `95%` gives an impossible `105%`). Think of **log-odds `z ∈ (−∞, +∞)`** as a **score** you can freely add and subtract just like Elo rating differences:

$$\text{logit}(p) = \ln\!\left(\frac{p}{1 - p}\right) \qquad\Longleftrightarrow\qquad p = \sigma(z) = \frac{1}{1 + e^{-z}}$$

| Building Block | Formula | Why Sports Sims Use It |
| :--- | :--- | :--- |
| **Linear** | `p = base + k * (r - r_avg)` | Easy to read, constant effect per rating point. Breaks down at extremes (requires hard clamping). |
| **Logistic / Sigmoid** | `p = 1 / (1 + exp(-z))` | Naturally bounded in `(0, 1)`. Additive modifiers in `z`-space automatically compress near `0%` and `100%` (built-in diminishing returns!). |
| **Base-Rate Anchoring** | `z_0 = logit(p_league)` | Guarantees an average player vs. an average defender hits the exact NBA benchmark (e.g., `42%` mid-range, `36%` 3PT) on day one. |
| **Elo / Log-Odds Diff** | `z = z_0 + a_off*(off - r_avg) - a_def*(def - r_avg)` | Classic Bradley-Terry / Elo matchup math. Setting `\|a_off\| > \|a_def\|` encodes "great offense beats great defense" on jumpers. |
| **Weighted Blending** | `r_eff = Σ w_i * r_i` (`Σ w_i = 1`) | Combines raw 0–100 ratings into composite skills (e.g., Rim Finishing = `0.40*Finishing + 0.25*Strength + 0.20*Athleticism + 0.15*Height`). |
| **Diminishing Returns** | `pow(x, 0.7)` or `sigmoid(r, k, mid)` | Prevents stacking five 99-rated shooters from creating absurd team bonuses (used by Basketball GM's `updateSynergy()`). |
| **Clamping / Soft-Caps** | `clamp(p, p_min, p_max)` | Hard safety rails (e.g., `[0.08, 0.90]` for field goals) so even a `99` shooter vs. a `30` defender never hits absurd `98%` jumpers. |

---

### 3.3 Contextual Modifier Layer

In log-odds space, every real-world basketball effect is a clean, readable additive delta `Δz` (or a multiplier on a specific delta):

```text
z = logit(p_zone_league)
  + α_off  * (r_shooter_eff - r_avg)     // shooter skill in this zone
  - α_def  * (r_defender_eff - r_avg) * contestMult * deadeyeMult
  + Δz_openness                           // spacing / defensive rotation / closeout distance
  + Δz_fatigue                            // non-linear penalty once stamina drops below ~80%
  + Δz_home                               // modern HCA (~+0.05 to +0.08 log-odds ≈ +1.2–2.0 pp)
  + Δz_badges                             // situational skills (Clutch, Catch & Shoot, etc.)
  + Δz_tactics                            // e.g., rush/late-shot-clock penalty

p_make = clamp(sigmoid(z), p_min, p_max)
```

Typical intuition for each modifier:
- **Shot Openness / Spacing:** Derived from the other 4 offensive players' 3PT gravity minus help defense (e.g., `+0.20` for wide-open corner catch-and-shoot, `0.00` for contested pull-up, `-0.18` for smothered late-clock heave).
- **Fatigue / Stamina:** Flat near fresh legs (`stamina ≥ 0.80` -> `0.00` penalty) so normal rotation shifts don't feel noisy, then penalizes linearly or super-linearly below `0.80` (e.g., `Δz_fatigue = -0.90 × max(0, 0.80 - stamina)`). At `0.65` stamina, penalty is `-0.135` log-odds (`≈ -3.4 pp` on a mid-range jumper).
- **Home Court:** Small (~`+0.06` log-odds across offense/defense events), matching the modern ~55% NBA home win rate.
- **Special Skills (Badges):** Keep them **mechanical & conditional**, not raw rating bloat:
  - *Mid-Range Deadeye:* reduces *negative* contest penalties by 50% (does nothing on open shots!).
  - *Clutch:* adds `+0.12` log-odds only in final 2:00 of Q4/OT with score margin `≤ 5`.

---

### 3.4 Worked Numerical Examples (Step-by-Step Arithmetic)

**Setup (Mid-Range Jump Shot):**
- Scale: `0–100` ratings, average starter/rotation anchor `r_avg = 65`
- League-average mid-range FG% anchor: `p_0 = 0.420` → **`z_0 = ln(0.42 / 0.58) = −0.3228`**
- Offense weight: **`α_off = +0.022`** per rating point above `65`
- Defense weight: **`α_def = −0.014`** per rating point above `65`
- Fatigue rule: **`Δz_fatigue = −0.90 × max(0, 0.80 − stamina)`**
- Sanity checks:
  - `65` shooter vs. `65` defender (fresh) -> `z = −0.3228` -> **`42.0%`** (exact league average!)
  - `50` shooter vs. `65` defender (fresh) -> `z = −0.3228 − 0.3300 = −0.6528` -> **`34.2%`**
  - `90` shooter vs. `65` defender (fresh) -> `z = −0.3228 + 0.5500 = +0.2272` -> **`55.7%`**

Now walk through the requested matchups for a **`90 Mid-Range`** shooter:

| Scenario | Step-by-Step Log-Odds (`z`) Calculation | Total `z` | `p = 1 / (1 + e⁻ᶻ)` | Effect vs. Prev |
| :--- | :--- | ---: | ---: | ---: |
| **1. `90` vs. `85` Defender** (fresh, tight contest) | `−0.3228` (base)<br>`+ 0.022 × (90 − 65)` = `+0.5500` (off)<br>`− 0.014 × (85 − 65)` = `−0.2800` (def) | **`−0.0528`** | **`48.7%`** | `−7.0 pp` vs. avg def |
| **2. `90` vs. `60` Defender** (fresh, tight contest) | `−0.3228` (base)<br>`+ 0.022 × (90 − 65)` = `+0.5500` (off)<br>`− 0.014 × (60 − 65)` = `+0.0700` (weak def!) | **`+0.2972`** | **`57.4%`** | **`+8.7 pp` vs. `85` def** |
| **3. `90` vs. `85` Defender + `65%` Stamina** | `−0.0528` (from #1)<br>`− 0.90 × (0.80 − 0.65)` = `−0.1350` (fatigue) | **`−0.1878`** | **`45.3%`** | `−3.4 pp` from fatigue |
| **4. Add `Mid-Range Deadeye`** (halves negative contest penalty) | `−0.1878` (from #3)<br>`+ 0.50 × 0.2800` = `+0.1400` (contest halved to `−0.14`) | **`−0.0478`** | **`48.8%`** | `+3.5 pp` badge value |
| **5. Add `Clutch`** (Q4 < 2:00, margin ≤ 5) | `−0.0478` (from #4)<br>`+ 0.1200` (Clutch) | **`+0.0722`** | **`51.8%`** | `+3.0 pp` clutch lift |
| **6. Extreme Sanity Check** (`99` vs `30` + wide open `+0.25` + Clutch `+0.12` + Home `+0.06`) | `−0.3228 + 0.7480 + 0.4900 + 0.25 + 0.12 + 0.06` | **`+1.3452`** | **`79.3%`** | Soft-compressed (never >100%!) |

> **Aha Moment:** Notice that a `+0.14` Deadeye delta on `z = −0.1878` adds `+3.5 pp` — whereas near the tail (`z = +1.35`), stacking boosts compresses naturally. That keeps stars feeling awesome **without** breaking league-wide stats.

---

### 3.5 Secondary Possession Outcomes (Full Resolution Pipeline)

Every possession resolves as a clean, ordered decision tree so events are mutually exclusive and box scores balance automatically (`FGA + TOV + 0.44*FTA − ORB ≈ Possessions`):

```text
Possession Start (24s shot clock; 14s after ORB)
  ├─ 1. Turnover Check (prob_tov)
  │      ├─ Steal? (~57% live-ball -> credit STL to defender weighted by perimeterDef/stealing,
  │      │          trigger fast-break bonus on next possession!)
  │      └─ Dead-ball TOV (bad pass / travel / offensive foul / 24s violation)
  ├─ 2. Non-Shooting Foul Check (if in bonus -> 2 FTs; else reset clock to 14s & inbound)
  ├─ 3. Select Ball Handler & Shot Zone (softmax over player usage × zone preference × play tactic)
  │      └─ Zones: atRim, shortMid, longMid, corner3, aboveBreak3
  ├─ 4. Block Check (rim/post highest; 3PT very low; credit BLK + miss + loose-ball/rebound)
  ├─ 5. Shooting Foul Check (separate from block; drawFoul rating vs. defender foulTendency)
  │      ├─ Foul on MISS -> 2 or 3 FTs (no FGA recorded, matches NBA scorekeeping!)
  │      └─ Foul on MAKE -> And-1! (count FGM/FGA + 1 FT)
  ├─ 6. Shot Make Check (log-odds formula above)
  │      ├─ MAKE -> Assist Check (prob_ast ~63.5% league avg, weighted by passer rating & play type;
  │      │           never assist iso/putback) -> opponent inbounds
  │      └─ MISS -> Rebound Contest (ORB vs. DRB)
  │             ├─ DRB (~74.8%) -> pick rebounder weighted by rebounding + height + box-out
  │             └─ ORB (~25.2%) -> reset shot clock to 14s (keep possession, optional putback!)
  └─ 7. Clock Consumption (uniform range per phase / this.paceFactor; truncate at 0.0)
```

Key formulas for secondary checks:
- **Shot Zone Selection (Softmax):** Given each player's tendency scores `u_zone` adjusted by coaching tactic (e.g., Pace-and-Space boosts `corner3`/`aboveBreak3`, Post-Up boosts `shortMid`/`atRim`) and defense (Drop Coverage opens `longMid`), sample with `P(zone) = exp(u_zone / T) / Σ exp(u_j / T)`. Temperature `T` controls predictability.
- **Rebound Probability (Team ORB% vs. DRB%):** Using Basketball GM's ratio pattern (returns exact `75.0%` DRB / `25.0%` ORB at parity):
  `p_drb = clamp((0.75 * (2 + team_d_reb)) / (orbFactor * (2 + team_o_reb)), 0.55, 0.90)`
  Worked check: if `team_d_reb = 0.70` and `team_o_reb = 0.40` (`orbFactor = 1.0`), `p_drb = (0.75 × 2.7) / 2.4 = 84.4%` (`15.6%` ORB%). Then sample the individual rebounder from the 5 players on the winning team with weights `(0.45 * rebounding + 0.30 * boxOut/strength + 0.25 * height_norm)^p` (Basketball GM uses power exponent `3` for DRB and `5` for ORB to concentrate boards on bigs).
- **Assist Attribution:** Triggered **only on made shots** (`~63.5%` league target, lower on rim isolations/putbacks, higher on corner 3s/PnR rolls). Never credit the shooter; sample passer with `passing` weight (or directly use the beat's designated passer in hybrid choreography so the 2D animation matches the box score!).
- **Steal & Block Attribution:**
  - *Steals:* Checked conditional on a live-ball turnover; credit the contesting/roaming defender weighted by `stealing` / `defensePerimeter`.
  - *Blocks:* Triggered strongly on `atRim`/`shortMid` attempts (~9–10% of 2PA, negligible on 3PA) weighted by `blocking` and `height`; credit `BLK` + rebound contest (blocked shot stays live in-bounds ~70% of the time).
- **Clock Consumption:** Sample per-phase durations (`bring_up` ~3–5s, `half_court_set` ~6–14s scaled by `1 / paceFactor`, `shot_flight` ~0.2–0.8s, `rebound_scramble` ~0.1–0.7s, fast breaks ~4–7s), clamped so the final play expires cleanly at `0.0`.

---

## 4. Primary Sources & References

1. **Basketball GM (`zengm-games/zengm`)** — Open-source TypeScript possession-based simulation engine (`GameSim`, `compositeRating`, `updateSynergy`, `doShot`, `doReb`, `probTov`, `probStl`, `probBlk`, `advanceClockSeconds`): [github.com/zengm-games/zengm — `src/worker/core/GameSim.basketball/index.ts`](https://github.com/zengm-games/zengm/blob/master/src/worker/core/GameSim.basketball/index.ts)
2. **Football Manager (Sports Interactive)** — Discrete 0.25s "slice" match engine & decoupled headless core/visualizer architecture: [footballmanager.com](https://www.footballmanager.com)
3. **Basketball-Reference (2024–25 & 2025–26 NBA League Averages)** — Per-game, pace, ORB%, TOV%, FT/FGA, shooting splits: [basketball-reference.com/leagues/NBA_stats_per_game.html](https://www.basketball-reference.com/leagues/NBA_stats_per_game.html), [NBA_2025.html](https://www.basketball-reference.com/leagues/NBA_2025.html), [NBA_2025_shooting.html](https://www.basketball-reference.com/leagues/NBA_2025_shooting.html)
4. **Cleaning the Glass** — Garbage-time-filtered NBA shot zone frequency & efficiency taxonomy (Rim, Short Mid, Long Mid, Corner 3, Above-the-Break 3): [cleaningtheglass.com](https://cleaningtheglass.com)
5. **PCG Random Number Generator** — Dr. Melissa E. O'Neill: [pcg-random.org](http://www.pcg-random.org/) & [Harvey Mudd Technical Report HMC-CS-2014-0905 (PDF)](https://www.cs.hmc.edu/tr/hmc-cs-2014-0905.pdf)
6. **xoshiro256++ / SplitMix64** — David Blackman & Sebastiano Vigna: [prng.di.unimi.it](https://prng.di.unimi.it/)
7. **mulberry32 (32-bit JS/TS PRNG)** — Tommy Ettinger / `bryc` JS PRNG reference implementations: [gist.github.com/tommyettinger/46a874533244883189143505d203312c](https://gist.github.com/tommyettinger/46a874533244883189143505d203312c)
8. **Shot Probability & Defender Proximity Literature** — [MIT Sloan Sports Analytics Conference](https://www.sloansportsconference.com) (causal inference of defender proximity on shot probability) & [arXiv](https://arxiv.org/) (logistic/hierarchical spatiotemporal basketball shooting models).
