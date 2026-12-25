# Frontcourt: Basketball Manager

An offline, single-player, NBA-inspired basketball franchise manager covering league structure, seasonal progression, roster management, and live 2D match simulation.

## Language

### League & Organization

**League**:
A self-contained playable basketball universe consisting of 30 franchises split across two conferences, advancing across multiple seasons.
_Avoid_: World, Game, Save

**Conference**:
One of two 15-franchise regional groupings (Eastern and Western) that organize standings and playoff seeding.
_Avoid_: Division, Group

**Franchise**:
A persistent basketball organization that competes across seasons, owns a roster, and is run by a single manager.
_Avoid_: Club, Org, Team (when referring to the persistent organization rather than a match side)

**Manager**:
The human or AI decision-maker responsible for both front-office operations and in-match coaching of a franchise.
_Avoid_: GM, Head Coach, User

**Competitive Window**:
A franchise's current multi-season strategic posture (`Contending`, `Retooling`, or `Rebuilding`) reflecting its competitive timeline.
_Avoid_: Team Mode, AI State, Rebuild Status

### Roster & Players

**Roster**:
The active group of 12 to 15 contracted players belonging to a franchise.
_Avoid_: Squad, Team

**Reserve Squad**:
A developmental squad of up to four contracted players (age 23 or under) held by a franchise outside the main roster, who develop in the background and can be promoted or sent down until Playoffs.
_Avoid_: G-League, Farm Team, Youth Academy, B-Team

**Lineup**:
The five players from a franchise's roster currently on the court during a match.
_Avoid_: Starting Five, Rotation (when referring to the five players currently on court)

**Free Agent**:
An uncontracted player available to be signed by any franchise from the Free Agent Pool.
_Avoid_: Unattached Player, Waiver

**Free Agent Pool**:
The league-wide market of all currently uncontracted players, including veterans and undrafted rookies.
_Avoid_: Free Agent List, Transfer Market, Player Pool

### Player Identity & Development

**Primary Position**:
A player's natural court role (PG, SG, SF, PF, or C) played without positional penalty and required to qualify for position-specific Traits.
_Avoid_: Main Position, Natural Role

**Secondary Position**:
An additional court role a player can cover with a small discomfort penalty, either innate or learned along adjacent positions.
_Avoid_: Alt Position, Off-Position

**Playstyle**:
A player's foundational basketball archetype tied to their Primary Position that shapes their Attribute profile and per-Attribute ceilings.
_Avoid_: Archetype, Class, Build

**Attribute**:
A numeric rating measuring a specific basketball skill, physical quality, or durability trait of a player.
_Avoid_: Stat, Ability Score

**Overall**:
A derived summary score reflecting a player's general strength at their Primary Position, weighted from their Attributes.
_Avoid_: Power Level, Player Score

**Potential**:
A player's projected career ceiling, shown as an imprecise scouted estimate that narrows with age and can shift slightly through on-court development.
_Avoid_: Max Rating, Cap

**Trait**:
A binary, trainable special ability unlocked by meeting Attribute prerequisites—either universal or limited to a player's Primary Position—that provides a distinct tactical effect in matches.
_Avoid_: Special Skill, Signature Skill, Badge, Perk

**Training Points**:
A per-player development budget earned over a Season and spent during Training Camp to raise Attributes, learn Traits, or learn adjacent Secondary Positions.
_Avoid_: Skill Points, XP, Upgrade Points

**Injury Status**:
A player's medical availability state—Healthy, Day-to-Day (playable at reduced effectiveness with aggravation risk), or Out (unavailable until healed).
_Avoid_: Health State, Fitness Status

### Competition & Calendar

**Season**:
One complete yearly cycle of league competition, progressing from Regular Season tip-off through Playoffs and Offseason.
_Avoid_: Year, Campaign

**Regular Season**:
The 82-match phase played on a day-by-day calendar that determines conference standings and playoff qualification.
_Avoid_: League Phase, Group Stage

**Trade Deadline**:
The fixed Regular Season date after which franchise-to-franchise trades are locked until the Playoffs conclude.
_Avoid_: Transfer Window Close

**Match**:
A single basketball contest between a home franchise and an away franchise.
_Avoid_: Game, Fixture

**Playoffs**:
The post-season elimination tournament that crowns the season's League Champion.
_Avoid_: Postseason, Cup

**Play-In Tournament**:
A brief single-match elimination bracket among conference seeds 7 through 10 to determine the final two Playoffs seeds in each conference.
_Avoid_: Wildcard Round

**Playoff Series**:
A best-of-seven matchup between two franchises within a Playoffs round.
_Avoid_: Tie, Fixture Set

**Offseason**:
The non-playing phase between the end of the Playoffs and the start of the next Regular Season, covering awards, Draft, Free Agency, and player progression.
_Avoid_: Preseason, Summer Break

**All-Star Break**:
A mid-season calendar pause featuring league-wide rest days and All-Star player selections recorded for history and awards.
_Avoid_: Mid-Season Break

**Draft Lottery**:
A weighted random drawing among non-playoff franchises that determines the top selection order of the annual Draft.
_Avoid_: Draft Draw

**Draft**:
The annual two-round selection event where franchises pick newly entering young prospects in order determined by the Draft Lottery and Regular Season standings.
_Avoid_: Rookie Draft, Entry Draft

**Draft Class**:
The annual cohort of newly entering young prospects eligible for selection in a season's Draft.
_Avoid_: Rookie Pool, Prospects List

**Draft Pick**:
A franchise's tradeable right to select a player in a specific round and year of the Draft.
_Avoid_: Selection, Slot

**Award**:
An official end-of-season honor recorded in league history, such as MVP, Finals MVP, Rookie of the Year, Defensive Player of the Year, All-Star, or All-League selection.
_Avoid_: Trophy, Accolade

**Training Camp**:
The final Offseason phase where player aging, attribute progression, Reserve Squad development, and Roster Cutdown occur before Regular Season tip-off.
_Avoid_: Preseason Camp

**Roster Cutdown**:
The deadline at the end of Training Camp when every franchise must trim its Roster to within the 12-to-15 player limit before the Regular Season begins.
_Avoid_: Waiver Cut, Squad Registration

### Economy, Contracts & Transactions

**Salary Cap**:
The league-wide baseline payroll threshold that regulates Free Agent signing space and triggers Luxury Tax when exceeded.
_Avoid_: Cap Limit, Budget Cap

**Salary Floor**:
The league-wide minimum payroll threshold every franchise must meet each Season, with any shortfall paid out to its Roster.
_Avoid_: Min Payroll, Spend Floor

**Hard Ceiling**:
The absolute maximum player payroll a franchise may reach, even when re-signing its own players or completing trades.
_Avoid_: Hard Cap, Second Apron, Max Cap

**Luxury Tax**:
A progressive league fee paid out of Franchise Cash on player payroll exceeding the Salary Cap.
_Avoid_: Cap Penalty, Over-Cap Fee

**Franchise Cash**:
A franchise's persistent operating balance funded by revenue and spent on payroll, Luxury Tax, Franchise Investments, and trade cash.
_Avoid_: Club Funds, Bankroll, Treasury

**Franchise Investment**:
One of four upgradeable franchise infrastructure tiers (Arena & Commercial, Training Facility, Medical Center, Scouting Network) carrying recurring annual upkeep.
_Avoid_: Facility, Building, Upgrade Slot

**Contract**:
A guaranteed multi-season salary agreement between a franchise and a player.
_Avoid_: Deal, Agreement

**Dead Cap**:
Remaining guaranteed salary obligation kept on a franchise's payroll and cash ledger after waiving a contracted player.
_Avoid_: Sunk Salary, Buyout Penalty

**Re-Signing Window**:
The Offseason phase before Free Agency when a franchise may re-sign its own expiring players up to the Hard Ceiling.
_Avoid_: Bird Window, Retention Period

**Pre-Draft Workout**:
A limited pre-Draft evaluation slot used to narrow a Draft Class prospect's Attribute and Potential ranges and reveal innate Traits.
_Avoid_: Scout Visit, Combine Session

**Trade Block**:
The league-visible list of players and Draft Picks a franchise has marked as available to solicit trade offers.
_Avoid_: Transfer List, Shopping List

### Match Simulation

**Possession**:
A single offensive turn by one Franchise ending in a made shot, a missed shot recovered by the defense, a turnover, or a free-throw trip.
_Avoid_: Play, Turn, Sequence

**Shot Quality**:
The contextual difficulty of a shot attempt determined by court zone, defender openness, shot-clock pressure, and whether it is assisted or self-created.
_Avoid_: Openness Score, Shot Difficulty, ESQ

**Usage**:
The share of a Franchise's offensive Possessions finished by a player through field-goal attempts, free-throw trips, or turnovers.
_Avoid_: Touch Share, Ball Dominance, Shot Volume

**Shot-Clock Phase**:
The urgency window of a Possession (`Transition`, `Half-Court`, `Late Clock`, or `Desperation`) that governs tempo and late-clock shooting pressure.
_Avoid_: Clock Bucket, Tempo State

### Tactics & Coaching

**Gameplan**:
A franchise's configured set of Offensive Scheme, Defensive Scheme, tactical dials, defensive matchup overrides, and Rotation used to govern a Match.
_Avoid_: Playbook, Strategy Preset, Tactics Profile

**Rotation**:
A franchise's planned minute-target distribution, depth-chart substitution order, and Closing Lineup across a Match, distinct from the five-player Lineup currently on the court.
_Avoid_: Depth Order, Minutes Chart

**Offensive Scheme**:
The primary offensive structure (such as Pace & Space, Pick & Roll, Motion, Paint/Post, or Iso) that shapes a franchise's shot-zone profile, Usage distribution, and spacing.
_Avoid_: Playbook, Offensive System

**Defensive Scheme**:
The primary team defensive coverage (such as Drop Coverage, Switch Everything, Blitz/Trap, Pack the Paint, or 2–3 Zone) that governs rim deterrence, contest pressure, and weak-link protection.
_Avoid_: Defensive Coverage, Defensive System

**Timeout**:
A limited mid-Match coaching stoppage that enables immediate substitutions and tactical adjustments, resets hot/cold shooting streaks, restores a burst of stamina, and advances the ball late in a Match.
_Avoid_: Break, Pause

### Persistence & Custom Content

**League Pack**:
An importable and exportable custom league definition file containing Franchises, Players, Contracts, and optional Draft Pick or rule configurations used to start a new League.
_Avoid_: Roster File, Mod Pack, Custom Save

**Snapshot**:
A forked point-in-time backup copy of a League preserved so a Manager can revisit or branch from an earlier date without altering the original career.
_Avoid_: Save Slot, Backup Save, Checkpoint
