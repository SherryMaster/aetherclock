# Aetherclock — Master Document

**Game Design Document, Technical Architecture, Art & Audio Bible, and Delivery Plan**

Version 1.0 · Godot 4.7.2 stable · Web-first, then desktop and mobile

> *"The sky is a clock. Someone has to wind it."*

---

## Table of contents

1. [Executive summary](#1-executive-summary)
2. [Vision and pillars](#2-vision-and-pillars)
3. [Audience, platforms and session design](#3-audience-platforms-and-session-design)
4. [Core loop](#4-core-loop)
5. [Currencies and economy](#5-currencies-and-economy)
6. [Canonical formulas](#6-canonical-formulas)
7. [Progression systems](#7-progression-systems)
8. [Content inventory](#8-content-inventory)
9. [User experience and screen specifications](#9-user-experience-and-screen-specifications)
10. [Art direction and asset pipeline](#10-art-direction-and-asset-pipeline)
11. [Audio direction and pipeline](#11-audio-direction-and-pipeline)
12. [Accessibility and inclusivity](#12-accessibility-and-inclusivity)
13. [Technical architecture](#13-technical-architecture)
14. [Save system, offline progress and sharing](#14-save-system-offline-progress-and-sharing)
15. [Balance targets and pacing](#15-balance-targets-and-pacing)
16. [Export matrix and build instructions](#16-export-matrix-and-build-instructions)
17. [Milestones and roadmap](#17-milestones-and-roadmap)
18. [Test plan and QA](#18-test-plan-and-qa)
19. [Risks and mitigations](#19-risks-and-mitigations)
20. [Post-launch roadmap](#20-post-launch-roadmap)
21. [Glossary](#21-glossary)
22. [Appendix A — data schemas](#22-appendix-a--data-schemas)

---

## 1. Executive summary

**Aetherclock** is an infinitely progressive incremental game set in an astral
clockwork archive. The player is the Clockkeeper of the Great Orrery: they wind a
celestial machine for Aether, wake engines that run on their own, inscribe a
five-branch permanent upgrade tree with Insight, and eventually ascend through
cycles of time to earn Stardust, Attunements, Doctrines and — after the third
Ascension — the Continuum Loom.

**What makes it distinct**

- **One coherent fantasy**: every currency, screen, sound and icon belongs to the
  same astral-clockwork archive. There are no detached minigames.
- **Three prestige layers with different verbs**: Ascension buys permanent
  Attunements; Doctrines let players trade comfort for bonus Stardust; the
  Continuum rewinds everything for Aeons and rule-bending Loom ranks.
- **Horizontal depth inside infinite growth**: five capstones change how the game
  plays (auto-buy production, comet magnetism, offline mastery, auto-claim,
  Auto-Wind), while five infinite nodes absorb unlimited Insight.
- **A robust, testable engine**: 583 headless assertions cover costs, bulk
  purchases, tree prerequisites and refund cascades, observation loops,
  prestige, doctrines, events, automation, the Loom, offline gains, save
  round-trips and content integrity.
- **Complete presentation**: 69 hand-authored icons, 10 illustrations, three
  pixel-art engine sprites, 28 mastered sound effects, two seamless music loops,
  three bundled typefaces, animated starfield, and a fully themed UI.

**Delivery**: Godot 4.7.2 project at `res://`, with a single Web (no-threads)
export as the primary release, plus Linux, Windows, macOS, Android and iOS
presets configured and built where the Linux toolchain permits.

---

## 2. Vision and pillars

### Vision

> Build an incremental game that feels like winding an antique instrument in a
> quiet observatory: tactile up close, vast in scale, and endlessly worth
> returning to.

### Design pillars

| Pillar | What it means in practice |
|---|---|
| **Wind, don't wait** | Active play is always meaningful: manual winding scales with momentum, crits, echoes and a share of APS. Auto-Wind complements it but never erases it. |
| **Every reset is a reveal** | Ascending opens Attunements and Doctrines; Rewinding opens the Loom. The player never replays the same game with a bigger number alone. |
| **The next action is visible** | Affordable engines glow, tree nodes are colour-coded, nav dots flag claimable Observations and affordable nodes, and the Ascend screen states the exact formula and reward. |
| **Cohesion over variety** | One palette, three typefaces, one icon grammar, one sound family. New content must look and sound like it was always in the archive. |
| **Respect the player's time** | Offline progress is generous, precise and upgradeable. Respecs are free. No fail states. Every session ends in a saved, readable state. |
| **Accessibility is polish** | Notation, text scale, colourblind palette, reduced motion, screen shake and haptics are first-class settings, not patches. |

### Anti-goals

- No forced ads, timers or energy gates.
- No punishing respec costs or irreversible tree traps.
- No unreadable exponential walls: notation and explained formulas are built in.
- No mismatched art styles imported from unrelated asset packs.

---

## 3. Audience, platforms and session design

### Audience

- **Primary**: incremental/idle players who enjoy optimisation, prestige loops
  and watching numbers grow (Cookie Clicker, Antimatter Dimensions, Melvor Idle,
  NGU Idle players).
- **Secondary**: players drawn to atmospheric, lore-rich worlds who want a calm
  companion game to return to for five minutes a day.
- **Accessibility-minded players**: players who value notation choices, reduced
  motion, colourblind palettes and offline-first pacing.

### Platforms

| Platform | Role | Input | Notes |
|---|---|---|---|
| **Web (HTML5/WASM)** | Primary release | Mouse, keyboard | No-threads build for broad hosting compatibility (itch.io, static hosts). 1600×900 canvas scaled via `canvas_items` / `expand`. |
| **Windows x86_64** | Desktop | Mouse, keyboard | Native executable with `.ico` icon. |
| **Linux x86_64** | Desktop | Mouse, keyboard | Native executable; primary test platform. |
| **macOS** | Desktop | Mouse, keyboard | Universal app bundle exported as zip; signing/notarisation requires an Apple developer identity (documented). |
| **Android** | Mobile | Touch | Landscape orientation, APK output; release signing requires a user keystore. Haptics via vibration. |
| **iOS** | Mobile | Touch | Xcode project exported from Godot; building and signing require macOS + Apple developer account. |

### Session design

| Session | Intended experience |
|---|---|
| **0–60 seconds (first visit)** | Guided by seven onboarding steps: wind 5 times → buy an Aether Well → visit the Tree → claim an Observation → buy an engine upgrade → catch a comet / see an alignment → reach Ascension. |
| **5 minutes** | Claim Observations, buy bulk engines, inscribe a few ranks, catch a comet, watch an alignment. |
| **30 minutes** | First Ascension around the 1M cycle-Aether threshold; spend Stardust on Attunements; experiment with Doctrines. |
| **Return visit** | "Welcome Back" modal reports exact elapsed, capped time, efficiency, Aether and Insight gained. |
| **Long tail** | Push Ascension levels, unlock the Continuum at Level 3+, chase Loom ranks and repeatable Observations, complete 26 achievements. |

---

## 4. Core loop

```
        ┌────────────────────────────────────────────────────────┐
        │                                                        │
        ▼                                                        │
  WIND THE ORRERY ──► earn AETHER ──► buy ENGINES (10 tiers)    │
        │                                   │                    │
        │                                   ▼                    │
        │                         passive AETHER/s (APS)         │
        │                                   │                    │
        ▼                                   ▼                    │
  OBSERVATIONS / COMETS / ALIGNMENTS ──► earn INSIGHT             │
                                                │                │
                                                ▼                │
                                      inscribe ORRERY TREE       │
                                      (5 branches, 70 nodes)     │
                                                │                │
                                                ▼                │
                                     reach 1M+ cycle Aether      │
                                                │                │
                                                ▼                │
                                           ASCEND ──► STARDUST ──┤
                                                │     ATTUNEMENTS│
                                                │     DOCTRINES  │
                                                ▼                │
                                     Level 3+ ──► CONTINUUM       │
                                                │                │
                                                ▼                │
                                          REWIND ──► AEONS ──────┘
                                                    LOOM RANKS
```

**Moment-to-moment** on the Orrery screen: the Orrery dial (clickable or Space)
is the visual anchor; the engine cards form the decision layer; the sky panel
shows the next alignment countdown, active alignment or Zenith surge; comets
appear as a header button with a countdown; the Guide card points at the next
onboarding action; Observations and Achievements surface as claimable rows and
toasts.

---

## 5. Currencies and economy

### Currencies

| Currency | Icon colour | Earned from | Spent on | Persists through |
|---|---|---|---|---|
| **Aether** | Brass `#D9A24B` | Winding, engines (APS), comet bounty, offline | 10 engine tiers | Resets on Ascend and Rewind |
| **Insight** | Violet `#A58BFF` | Observations (one-off + repeatable), comets, Insight trickle, capstone, offline | Orrery Tree ranks | Always |
| **Stardust** | Rose-gold/violet chip | Ascension (based on cycle Aether) | 9 Attunements | Resets on Rewind; kept across Ascensions (spent, not lost) |
| **Aeons** | Teal `#5FD6C8` | Rewinding the Continuum | 6 Loom tracks | Always |
| **Doctrine weight** | Vermilion | Active Doctrines (budget, not a currency) | Grants +12% Stardust per weight | Resets on Rewind; re-chosen each cycle |

### Engines (10 tiers)

Each engine produces Aether per second at `base_rate × owned × bonuses`. Engines
unlock when `cycle_aether` reaches their `unlock_at` threshold.

| # | Engine | Base cost | Base rate | Cost scale |
|---|---|---|---|---|
| 1 | Aether Well | 12 | 0.6 /s | 1.130 |
| 2 | Gearmill | 120 | 5.5 /s | 1.140 |
| 3 | Astral Lens | 1,400 | 48 /s | 1.145 |
| 4 | Brass Armillary | 18,000 | 420 /s | 1.150 |
| 5 | Tidal Regulator | 240,000 | 3,600 /s | 1.155 |
| 6 | Star Kiln | 3,200,000 | 31,000 /s | 1.160 |
| 7 | Comet Loom | 45,000,000 | 280,000 /s | 1.165 |
| 8 | Chrono Bellows | 650,000,000 | 2,600,000 /s | 1.170 |
| 9 | Singularity Press | 9,500,000,000 | 26,000,000 /s | 1.175 |
| 10 | Eternal Orrery | 140,000,000,000 | 280,000,000 /s | 1.180 |

Bulk purchase buttons: **×1**, **×10**, **Max** (exact geometric-series closed
form with floating-point guards).

---

## 6. Canonical formulas

All formulas below mirror `scripts/autoload/game.gd`; the UI and documentation
must never contradict this file. `stat(name)` is the sum of tree, Attunement and
Loom bonuses with that key; Doctrine modifiers are separate multipliers/flats.

### 6.1 Engine costs and production

```
cost(id, owned)      = base_cost × cost_mult × r^owned
bulk_cost(id, n)     = base × (r^n − 1) / (r − 1)        (r ≠ 1)
r                    = cost_scale + doc.cost_scale_add
cost_mult            = max(0.15, 1 − clamp(cost_down, 0, 0.85)) × doc.cost_mult
```

```
gen_rate(id)         = base_rate × owned × (1 + gen_bonus[id]) × global_prod_mult × gen_event_mult(id)
APS                  = Σ gen_rate(id)
```

```
global_prod_mult     = (1 + Σ prod_add)
                       × (1 + 0.20 × ascension_level)
                       × (1 + min(0.03 × auto_enabled_count, 0.30))     [Perpetual Motion]
                       × doc.prod_mult
                       × alignment.prod_mult                             [if alignment]
                       × (7.0 if zenith_left > 0 else 1.0)               [Zenith]
```

### 6.2 Winding, crits, echoes and momentum

```
click_power          = max(0.01,
                         (1 + Σ click_pct)
                         × (1 + 0.10 × ascension_level)
                         × (1 + momentum_bonus)
                         + Σ click_from_aps_add × APS
                         × doc.click_mult
                         × alignment.click_mult
                       )
momentum_bonus       = 0.02 × stack × (1 + Σ momentum_effect)
stack                = min(25, previous stack + 1) if wind within 2.2 s, else 1
crit_chance          = clamp(0.05 + Σ crit_chance + alignment.crit_add, 0, 0.75)
crit_multiplier      = 5.0 + Σ crit_mult_add
echo_chance          = clamp(Σ echo_chance, 0, 0.60)
wind yield           = click_power × (crit ? crit_multiplier : 1) × (echo ? 2 : 1)
```

Auto-Wind (Tempest Heart capstone + Quickening): `rate = 2.5 + auto_wind_rate_add`
winds per second (blocked by Ascetic's Vow). Auto-Wind does not trigger echo
breaks or count as manual winds beyond the shared `total_winds` stat.

### 6.3 Insight

```
insight_multiplier   = max(0.05, (1 + Σ insight_gain_add) × doc.insight_mult × alignment.insight_mult)
insight_per_second   = (Σ insight_trickle + Σ insight_from_aps_pct × APS) × insight_multiplier
grant_insight(x, obs) = x × insight_multiplier × (obs ? 1 + Σ obs_insight_add : 1)
```

### 6.4 Orrery Tree

```
node_cost(id, rank)  = ceil(base_cost × cost_growth^rank)
refund(id, rank)     = node_cost(id, rank − 1)            [full price paid]
branch rank          = Σ ranks in that branch
node state           = maxed | locked | affordable | available
locked if            = branch_ranks[branch] < branch_req  OR  any prereq rank = 0
max_affordable(n)    = floor(log(1 + insight(r−1)/(cost₀·r)) / log r), clamped by max_rank
```

Refunding a prerequisite automatically cascades and refunds its orphaned
dependants at the exact prices paid, so every reachable build is valid.

### 6.5 Observations and achievements

```
repeatable target(times) = base_target × target_growth^times
repeatable reward(times) = reward × reward_growth^times
non-repeatable           = fixed target and reward, claimable once
```

Reward is Insight, multiplied by `insight_multiplier` and the observation boost
`1 + obs_insight_add`. The Open Eye capstone auto-claims completed Observations.

### 6.6 Sky events — alignments and Starfall Comets

```
first alignment      = 95 s after cycle start
alignment interval   = max(25, 150 − 25 × Σ event_duration)  [after one ends]
alignment duration   = 30 s × (1 + Σ event_duration) × doc.event_duration_mult
```

Five alignments (prestige-neutral run modifiers): Comet Shower (wind ×5),
Solar Wind (production ×2.5), Tidal Surge (Well + Gearmill ×4), Starlit Hush
(Insight ×2), Harmonic Convergence (production ×1.5, wind ×1.5, crit +25%).

```
first comet          = 75 s after cycle start
comet interval       = max(18, uniform(65, 125) × doc.comet_interval_mult)
comet lifetime       = 13 s × (1 + Σ event_duration)
kind roll            = aether 48% · zenith 32% · insight 20%
aether bounty        = max(25, APS × 55 + click_power(false) × 15) × (1 + Σ comet_reward)
zenith duration      = 20 s × (1 + Σ event_duration); production ×7
insight gift         = max(2, 3 + 0.15 × tree_ranks) × (1 + Σ comet_reward)
```

### 6.7 Ascension, Attunements, Doctrines, Continuum

```
ascend_req(level)    = 1,000,000 × 5^level × max(0.1, 1 − ascend_req_down) / (1 + 0.06 × loom_ranks_total)
stardust_gain        = max(1, floor(
                         10 × √(cycle_aether / 1,000,000)
                         × (1 + 0.10 × ascension_level)
                         × (1 + stardust_add)
                         × (1 + 0.12 × doctrine_weight)
                       ))
doctrine_budget      = 4 + 2 × ascension_level
attunement_cost      = ceil(base_cost × 1.12^total_attunement_ranks)
aeon_cost            = ceil(base_cost × cost_growth^aeon_rank)
aeons_on_rewind      = (ascension_level − 2) × 2           [requires level ≥ 3 and Continuum unlocked]
```

**Ascend** (keeps Insight, Stardust, Attunements, Tree, Doctrines active, Loom,
achievements, observations, stats): adds Stardust, increments Ascension Level,
resets Aether/engines/cycle timers/sky. Each level gives +20% production and
+10% wind power, and raises the Doctrine budget by 2. Dawn Chorus grants 2 Wells
+ 1 Gearmill per rank at cycle start.

**Rewind** (Continuum unlocked at best Ascension Level 3): grants Aeons, resets
Ascension Level to 0, Stardust to 0, Attunements and Doctrines cleared; keeps
Aeons, Loom ranks, Tree, Insight, achievements, observations and stats.

---

## 7. Progression systems

### 7.1 The Orrery Tree — 5 branches × 14 nodes = 70 nodes

| Branch | Theme | Fantasy | Capstone |
|---|---|---|---|
| **Aether Flow** (teal) | Multiply production | "The River of Light" | **The Everflow** — generators cost 20% less; gain Insight equal to 0.5% of APS every second. |
| **Gearworks** (amber) | Automation | "The Perpetual Engine" | **Perpetual Motion** — auto-buy twice as fast; each auto-buy engine grants +3% production (max +30%). |
| **Astral Sight** (violet) | Insight and observation | "The Open Eye" | **The Open Eye** — auto-claim Observations; +50% Insight and +0.01 Insight/s. |
| **Chrono** (cyan) | Time and absence | "The Long Now" | **The Long Now** — offline efficiency +50 pp, offline cap +24 h, Ascension grants +25% Stardust. |
| **Nova** (rose) | Wind and spectacle | "The Tempest Heart" | **Tempest Heart** — unlocks Auto-Wind (2.5 winds/s); doubles wind power. |

Each branch has 4 tiers: early stat ranks (rank caps 5–10), mid synergies and
unlocks (tier gates at 4 / 10 / 18 branch ranks), a capstone at tier 3 requiring
a tier-2 prerequisite, and an **infinite node** (`max_rank: -1`) with escalating
cost that absorbs unlimited Insight.

**Quality-of-life**: free full respec, per-node refund, automatic orphan
refund cascade, three loadout slots, share/import build codes (`AC1-…`), live
per-node contribution preview and next-rank preview.

### 7.2 Observations

24 Observations: 18 one-off goals (wind counts, generator ownership, Aether
thresholds, tree ranks, capstones, ascension, comets, doctrines, attunements) and
6 repeatable observations with geometric target and reward growth for the long
tail. Observations are the main early Insight spigot; the Astral capstone
automates claiming.

### 7.3 Achievements

26 deeds across winding, engine ownership, total Aether, ascension, tree ranks,
capstones, observations, comets, automation, doctrines, attunements, rewind,
Stardust and Aeons. Unlocks produce a toast and a bell; the Codex shows progress
bars and the closest remaining deed.

### 7.4 Ascension and Attunements (9)

Stardust buys permanent run-starting or scaling bonuses. Attunements cost
`base × 1.12^(total ranks)` (refundable in full, so players can re-spec between
builds):

| Attunement | Max rank | Effect per rank |
|---|---|---|
| Starlit Furnace | 6 | +15% Aether production |
| Kindled Mind | 6 | +12% Insight |
| Deep Pockets | 5 | Generators cost 2% less |
| Swift Fingers | 6 | +25% wind power |
| Longitude | 5 | Offline cap +2 hours |
| Comet Glass | 5 | Comet rewards +20% |
| Stardust Prism | 5 | +10% Stardust from Ascension |
| Aether Resonance | ∞ | +4% Aether production |
| Insight Resonance | ∞ | +3% Insight |

### 7.5 Doctrines (12)

Voluntary burdens chosen with a weight budget (`4 + 2 × level`), each granting
`+12%` Stardust per weight through the Stardust formula. Examples: Sluggish
Aether (−25% production), Gilded Times (+25% costs), Weak Wrists (−50% wind),
Fogged Lens (−30% Insight), Short Day (−20 pp offline efficiency), Restless
Stars (−50% comet frequency), Iron Price (+0.02 cost scale), Blind Clock (−50%
alignment duration), Ascetic's Vow (disables Auto-Buy and Auto-Wind). Doctrines
are free to toggle within budget and reset on Rewind. They convert
self-imposed difficulty into progression, borrowing the "fresh puzzle" feel of
NGU Idle's difficulty layers.

### 7.6 The Continuum and the Loom (6 tracks)

Unlocked permanently once the player reaches Ascension Level 3. Rewinding the
Continuum converts Ascension Level into Aeons. Aeons buy Loom ranks:

| Loom track | Max rank | Effect per rank |
|---|---|---|
| Dawn Chorus | 5 | Start each cycle with 2 Aether Wells and 1 Gearmill |
| Recursive Engine | ∞ | +12% Aether production |
| Second Sight | ∞ | +8% Insight |
| Gilded Fate | ∞ | +8% Stardust from Ascension |
| Folded Hours | ∞ | +8 pp offline efficiency, +10% comet rewards |
| Quickening | ∞ | Auto-Wind +1 extra wind per second |

Loom ranks also reduce the next Ascension requirement by 6% per rank total.
The Loom is the long-tail "infinite horizontal + vertical" layer: two infinite
production tracks, one infinite offline track, and rule-changing start
bonuses.

### 7.7 Onboarding guide (7 steps)

Wind 5 times → buy an Aether Well → visit the Upgrade Tree → claim an
Observation → buy a tree node / upgrade → witness an alignment or catch a comet
→ reach the first Ascension. Each step has a title, text, CTA, metric and target;
it can be restarted or skipped in Settings, and progress shows in the Codex.

---

## 8. Content inventory

| Content | Count | File |
|---|---|---|
| Engines | 10 | `data/generators.json` |
| Tree branches | 5 | `data/branches.json` |
| Tree nodes | 70 (5 capstones, 5 infinite) | `data/tree.json` |
| Attunements | 9 | `data/attunements.json` |
| Doctrines | 12 | `data/doctrines.json` |
| Loom tracks (Aeons) | 6 | `data/aeons.json` |
| Alignments | 5 | `data/events.json` |
| Observations | 24 (18 one-off + 6 repeatable) | `data/observations.json` |
| Achievements | 26 | `data/achievements.json` |
| Codex entries | 14 | `data/codex.json` |
| Guide steps | 7 | `data/guide.json` |
| Icons (PNG + SVG source) | 69 | `assets/icons/`, `assets/svg/icons/` |
| Illustrations | 10 | `assets/svg/`, `assets/ui/` |
| Pixel-art engine sprites | 3 | `assets/sprites/` |
| SFX | 28 | `assets/audio/sfx/` |
| Music loops | 2 | `assets/audio/music/` |
| Fonts | 3 families + OFL licences | `assets/fonts/` |

All content is data-driven JSON loaded by the `Data` autoload; adding a new
node, engine, observation or codex entry requires no code change. The test
suite validates icon vocabulary coverage, unique ids, tree reachability and
required fields.

---

## 9. User experience and screen specifications

### Global shell

- **Background**: full-rect painted sky illustration → tint layer → animated
  `Starfield` (86 twinkling stars, 14 rising motes, occasional shooting stars,
  deterministic seed, disabled under Reduced motion).
- **Header**: Aether with APS sub-label, Insight, Stardust chip (hidden until
  earned), Aeons chip (hidden until earned), Ascension Level chip (hidden until
  first Ascension), comet button when active, zenith timer, music toggle.
  Values update with the chosen notation.
- **Primary nav**: five tabs with icons — Orrery (1), Upgrade Tree (2), Ascend
  (3), Codex (4), Settings (5). F11 toggles fullscreen; Space/Enter winds the
  Orrery.
- **Second-row nav / status**: sky alignment countdown or active alignment,
  notification dots for affordable tree ranks, claimable Observations,
  available Ascension, unseen Codex entries or achievements.
- **Overlays** (`Overlay` autoload): toast queue (message, kind, optional icon),
  modal cards, confirm dialogs, code export/import dialogs, screen flash and
  shake (suppressed when Reduced motion is on).

### 9.1 Orrery (home)

- **Hero**: animated `OrreryDial` (concentric brass rings, orbit marks,
  constellation lines, glowing core, click/hover squash, crit/echo flash).
  Space or click winds. Wind stat tiles show click value, crit chance, echo
  chance and momentum stack.
- **Engine list**: 10 `EngineCard`s with sprite, owned count, per-second rate,
  share of total production, bulk ×1/×10/Max buttons, per-engine Auto-Buy
  toggle (when unlocked), and tooltips for costs/effects. Locked engines show
  their unlock threshold.
- **Side rail**: Guide card (onboarding step with progress bar, CTA and skip),
  sky panel (alignment title, description, countdown or calm state), Zenith
  indicator, Observations panel (claimable rows with progress), next milestone
  hints.
- **Comet button**: appears in the header during a Starfall Comet with kind
  label and countdown; pressing catches it with flash, sound and toast.

### 9.2 Upgrade Tree

- Custom-drawn `TreeCanvas` with five colour-coded lanes, lane headers,
  connector lines, tier gates and state-styled nodes (locked / available /
  affordable / maxed; infinite nodes distinct).
- Top bar: Insight, total ranks, "refundable" amount, respec, share build
  (`AC1-…`), import build, three loadout slots (save/apply/clear).
- Node inspector: name, branch, rank or infinite rank, description, lore quote,
  lock reason or requirements, current contribution per rank, next-rank
  contribution, cost, **Inscribe**, **Inscribe ×N (Max affordable)**, **Refund**.
  All actions update live.

### 9.3 Ascend

Four tabs: **Ascension**, **Attunements**, **Doctrines**, **Continuum**.

- **Ascension**: ceremonial dark panel with gate illustration; progress bar
  `cycle Aether / requirement`, level and next-level bonus comparison, Doctrine
  budget growth, next requirement, Stardust gain, the full formula rendered
  with actual numbers, ETA at current APS, and a confirm dialog listing what is
  kept and lost. On confirm: flash, shake, ascending music, `ascend` SFX.
- **Attunements**: Stardust balance, total invested, refund-all button, 9 cards
  with rank, cost, effect, lore tooltip, purchase button and infinite handling.
- **Doctrines**: weight budget, Stardust bonus preview, 12 cards with
  active/inactive state, wear/remove toggle, disabled reason when over budget,
  Ascetic's Vow warning.
- **Continuum**: locked state showing best Ascension Level / 3, or the active
  Loom with Aeon balance, rewind preview (Aeons gained, level → 0), confirm
  dialog, and 6 Loom cards with cost/rank/effect.

### 9.4 Codex

Tabs: **Lore**, **Observations**, **Achievements**, **Statistics**, **Guide**.

- **Lore**: 14 entries by category with a reading column and prev/next
  navigation; body text explains every system and formula in prose.
- **Observations**: active rows with progress bar, reward, claim button;
  archived count.
- **Achievements**: 26 cards with icon, description, progress bar, locked/unlocked
  treatment, completion count and "closest remaining" line.
- **Statistics**: persistent lifetime stats across cycles (Aether, winds,
  crits, comets, ascensions, rewinds, play time, etc.).
- **Guide**: the seven onboarding steps with current highlight.

### 9.5 Settings

Three columns of cards:

- **Audio**: music volume slider, SFX volume slider, music track test toggles
  (Orrery / Atelier-ascend), mute-all toggle.
- **Interface**: notation (Named / Scientific), text scale (85% / 100% / 115% /
  130%), colourblind palette toggle, reduced motion, screen shake, haptics.
- **Gameplay**: autosave toggle, tutorial on/off, restart guide, skip guide.
- **Save**: save now, export save code (`ACLK-…`), import save code, reset all
  progress with confirmation, last-saved/play-time summary.
- **About**: version, credits, licences (fonts OFL, art, audio), links.

Settings persist in the save and apply immediately to audio volumes, text
scale, palette and motion.

---

## 10. Art direction and asset pipeline

### Visual identity

**"Astral clockwork archive"**: ink-blue night observatory, engraved brass
instruments, bone-parchment text, restrained jewel accents. The mood is
scholarly and serene with a pulse of cosmic machinery.

### Palette

| Token | Hex | Usage |
|---|---|---|
| Ink | `#0B1018` | Deep background |
| Panel | `#131B2A` | Card backgrounds |
| Panel 2 | `#1B2537` | Raised panels |
| Panel 3 | `#243149` | Hover / selected |
| Bone | `#E9E0CB` | Primary text |
| Muted | `#8C97AC` | Secondary text |
| Brass | `#D9A24B` | Borders, rules, Aether |
| Brass light | `#F2C879` | Highlights, hover |
| Teal | `#5FD6C8` | Flow branch, Aeons, positive |
| Violet | `#A58BFF` | Astral branch, Insight, Stardust |
| Rose | `#FF7AA8` | Nova branch |
| Vermilion | `#E2564A` | Irreversible actions, errors |
| Amber | `#F0A35E` | Gearworks branch |
| Cyan | `#5AC8FA` | Chrono branch |

Colourblind mode remaps branch and state hues to a distinguishable palette
(luminance + hue separation).

### Typography

- **Cinzel** — display and headings (engraved capitals, tracking).
- **Outfit** — body and UI labels (clean geometric sans).
- **JetBrains Mono** — numbers, costs, timers, tabular labels.
- All three bundled with their SIL Open Font License files in `assets/fonts/`.

### Asset inventory and generation

| Asset class | Count | Tool / pipeline | Notes |
|---|---|---|---|
| Icons | 69 PNG + matching SVGs | Inkscape/ImageMagick from hand-authored SVG (consistent stroke weight, brass/violet/teal palette, 64/128 px exports) | Named vocabulary validated by tests; every tree/engine/achievement/Achievement/icon reference resolves. |
| Illustrations | 10 | Hand-authored SVG → PNG | Orrery hero, Ascend gate, sky, codex ornaments, app icon. |
| Engine sprites | 3 | Aseprite (limited palette, bold silhouette) | Used on engine cards alongside icon glyphs. |
| UI chrome | 13 | Styleboxes generated in code (`UIStyle`) with brass borders, ornament corners, gradients | No raster UI nine-patches to maintain. |
| Starfield | procedural | Custom `_draw()` | Deterministic star positions, twinkle, motes, shooting stars; reduced-motion aware. |
| Orrery dial | procedural | Custom `_draw()` + Tween | Concentric rings, orbit marks, core glow, input feedback. |
| Tree canvas | procedural | Custom `_draw()` | Lanes, connectors, nodes, selection ring. |

### Art rules

1. **Silhouette first**: icons must read at 16–24 px; details added only if they
   survive small sizes.
2. **One stroke grammar**: consistent outline weight and corner radius across
   all icons.
3. **Colour means system**: teal = Flow/Aeons, violet = Astral/Insight, rose =
   Nova, amber = Gearworks, cyan = Chrono, vermilion = destructive.
4. **Motion is meaning**: crit/flash/shake only for hits and prestige; reduced
   motion disables ambient motion and reduces transitions.
5. **No mixed packs**: every new asset is authored into the same palette and
   line style.

---

## 11. Audio direction and pipeline

### Sound identity

A quiet mechanical observatory: soft metallic clicks, glassy chimes, low brass
swells. Music is slow, warm, modal synth/orchestral clockwork.

### Music

| Track | Length | Loop | Character |
|---|---|---|---|
| `orrery.ogg` | 45.714 s | Seamless (tail wrapped) | Calm spinning arpeggio, warm pad, soft pulse — plays on Orrery/Tree/Codex/Settings. |
| `ascend.ogg` | 53.333 s | Seamless (tail wrapped) | Ceremonial rising theme — plays on the Ascend screen and during prestige celebration. |

Crossfade of 1.6 s between tracks via two `AudioStreamPlayer`s. Loop-ready OGG
encoding is generated by wrapping the tail of the render back over the head so
the loop point is gapless.

### SFX (28, 48 kHz stereo WAV)

| Group | Sounds |
|---|---|
| Winding | `wind_1`–`wind_4` (round-robin with slight pitch variation), `crit`, `echo` |
| Economy | `buy`, `buy_big`, `click`, `tab`, `toggle`, `error`, `unlock` |
| Tree | `node`, `node_max`, `refund`, `respec` |
| Sky | `comet_spawn`, `comet_catch`, `alignment_start`, `alignment_end`, `zenith` |
| Meta | `ascend`, `rewind`, `observation`, `achievement`, `offline`, `guide` |

Audio behaviour: 10-player SFX pool, per-sound minimum intervals to avoid
spam, wind round-robin with ±4% pitch, music/SFX volume bound to settings,
missing files tolerated gracefully.

### Production pipeline (`tools/audio/build_audio.py`)

1. **Compose in code**: each job builds a REAPER project (`.rpp`) with ReaSynth
   voices, JS filters/delay, ReaVerbate, envelope automation and a unique stem
   name (`music_*` for tracks to avoid the `ascend` music/SFX collision).
2. **Render**: headless REAPER 7.86 under Xvfb with `PULSE_SINK=claude_silent`,
   `RENDER_BOUNDSFLAG=1`, and `GetSetProjectInfo_String` for output paths.
3. **Master**: ffmpeg LUFS measurement (EBU R128) for music (normalised to
   −16 LUFS integrated, −1.5 dBFS true peak) and SFX (per-sound targets with a
   −1.5 dBFS ceiling). Very short one-shots below the R128 gate are peak
   normalised instead, so `click`, `tab` and `toggle` remain audible.
4. **Loop wrap**: tail of the music render is folded into the head before OGG
   encoding.
5. **QA**: every rendered file is checked for duration and peak level; the
   build logs a summary table.

---

## 12. Accessibility and inclusivity

| Feature | Behaviour |
|---|---|
| **Notation** | Named (`1.25 million`) or Scientific (`1.25e6`), switchable live. |
| **Text scale** | 85% / 100% / 115% / 130%, applied to reading text globally; Settings warns to return to 100% if layout clips. |
| **Colourblind mode** | Remaps branch and state palette for hue/luminance separation. |
| **Reduced motion** | Disables starfield animation, dial motion, screen flash/shake; transitions shorten. |
| **Screen shake toggle** | Independent control for crit/prestige shake. |
| **Haptics** | Mobile vibration toggle (ignored on desktop/web). |
| **Keyboard** | 1–5 switch screens, Space/Enter winds, F11 fullscreen, Enter activates focused buttons, Esc closes modals. |
| **Touch targets** | Buttons sized for touch; layout scales via canvas_items/expand. |
| **Readability** | High-contrast bone-on-ink text, monospaced tabular numbers, explicit labels alongside colour. |
| **No fail states** | No timers that punish absence; offline progress always applied on return. |

---

## 13. Technical architecture

```
res://
├── project.godot            autoloads, display, main scene
├── scenes/main.tscn         root scene → scripts/ui/main.gd
├── scripts/
│   ├── autoload/
│   │   ├── data.gd          loads JSON content into typed dictionaries
│   │   ├── game.gd          rules engine, save/load, tick, prestige (1802 lines)
│   │   ├── audio.gd         SFX pool, music crossfade, settings binding
│   │   └── overlay.gd       toasts, modals, confirm/code dialogs, flash/shake
│   ├── ui/
│   │   ├── main.gd          shell, header, nav, shortcuts, offline report
│   │   ├── ui_style.gd      palette, fonts, styleboxes, widget factories
│   │   ├── tree_canvas.gd   custom-drawn tree
│   │   ├── orrery_dial.gd   custom-drawn dial
│   │   ├── starfield.gd     ambient background
│   │   └── engine_card.gd   engine purchase card
│   └── views/
│       ├── orrery_view.gd   home screen
│       ├── tree_view.gd     upgrade tree
│       ├── ascend_view.gd   ascension / attunements / doctrines / continuum
│       ├── codex_view.gd    lore / observations / achievements / stats / guide
│       └── settings_view.gd audio / interface / gameplay / save / about
├── data/*.json              all content
├── assets/                  icons, svg, sprites, ui, fonts, audio
├── tools/                   art + audio generators
└── tests/                   headless GDScript test suite + preview builder
```

### Architecture rules

1. **Engine/UI separation**: UI never mutates state directly; it calls `Game`
   methods and reacts to signals (`state_changed`, `tree_changed`, `wound`,
   `prestiged`, `comet_spawned`, `achievement_unlocked`, etc.).
2. **Determinism**: `Game.tick(delta)` is pure with respect to state and delta
   (RNG aside), enabling `simulate(seconds)` in tests and offline/automation
   reasoning.
3. **Data-driven content**: `Data` autoload loads every JSON file into
   `generators`, `tree_nodes`, `branches`, `attunements`, `doctrines`, `aeons`,
   `events`, `observations`, `achievements`, `guide`, `codex`, plus id→item
   dictionaries.
4. **No class-name hazards**: every script with `class_name` is re-imported
   after additions; headless import is part of the build checklist.
5. **Defensive loading**: `from_dict` clamps finite ranks, drops unknown ids,
   sanitises NaN/inf, validates doctrine budget and missing fields.
6. **Graceful audio**: missing sound files never crash; audio degrades silently.

### Signal flow (simplified)

```
_process → Game.tick → state changes → emit state_changed / wound / ...
   main.gd._on_state_changed → header, nav dots, views refresh
   orrery_view → OrreryDial, EngineCards, sky panel, observations
   audio.gd → volumes
   overlay.gd → toasts, flash, shake
```

---

## 14. Save system, offline progress and sharing

### Save

- **Location**: `user://aetherclock_save.json` (platform user-data directory;
  on Web stored in IndexedDB/localStorage via Godot's `user://`).
- **Version**: `SAVE_VERSION = 3`; unknown/missing fields fall back safely.
- **Autosave**: every 10 seconds when dirty (toggleable); also on quit via
  `NOTIFICATION_WM_CLOSE_REQUEST`.
- **Contents**: currencies, ascension level, engines and auto-buy flags, tree
  ranks, Attunements, Loom ranks, active Doctrines, Observations, achievements,
  three loadouts, settings, lifetime stats, meta (visited flags, best level,
  last_saved), guide index, attune spent, play/cycle time.

### Offline progress

- On launch, elapsed time since `last_saved` is clamped to `offline_cap_seconds`
  (`(4 h + cap_add) × 3600`), multiplied by efficiency
  `clamp(0.5 + offline_eff_add + doctrine flat, 0, 1)`.
- Gains: `APS × capped × efficiency` Aether and
  `insight_per_second × capped × efficiency` Insight.
- Away time ≤ 45 s or zero gain is ignored. Alignment/comet timers are pushed
  at least 20 s into the future so events never fire while away.
- A dedicated "Welcome Back" modal reports elapsed, capped time, efficiency,
  Aether, Insight and how to improve both, with one "Claim and continue" button.

### Sharing

- **Save code**: `ACLK-` + base64-encoded compressed JSON (export/import in
  Settings).
- **Build code**: `AC1-` + base64 of compact node-rank pairs (share/import in
  the Tree screen).
- **Loadouts**: three persistent slots; applying a loadout refunds the current
  tree and repurchases the saved ranks if affordable, preserving exact cost
  accounting.

---

## 15. Balance targets and pacing

### Target pacing curve (first cycle, no bonuses)

| Time | Milestone | Aether scale |
|---|---|---|
| 0:00–0:30 | Wind 5–10 times, buy Aether Well #1 | 1–100 |
| 0:30–2:00 | 5–10 Wells, Gearmill unlocked, first Observations | 10²–10³ |
| 2–6 min | Gearmills and Astral Lens, first tree ranks | 10³–10⁵ |
| 6–15 min | Brass Armillary, Tidal Regulator; first alignment and comet | 10⁵–10⁷ |
| 15–30 min | First Ascension (1M cycle Aether) | 10⁶+ |
| ~30–60 min | Ascension Level 2–3, Attunements and Doctrines online | 10⁷–10⁹ |
| ~2–3 h | Ascension Level 3 → Continuum unlocked, first Rewind | 10⁹–10¹¹ |
| Long tail | Loom ranks, infinite nodes, deep Ascension levels | 10¹²+ |

Numbers are tuned around the formula set in §6 and validated by the headless
suite (cost affordability, bulk purchase parity, ascension reward monotonicity,
offline proportionality). Further tuning should be done by editing JSON and
running the suite, not by patching UI logic.

### Balance guardrails

- No single upgrade should exceed ~2× global production at equivalent cost.
- Every branch must have at least one affordable early node at 1 Insight.
- Capstones should each change a behaviour, not just add a percentage.
- Prestige gain must always be ≥ 1 Stardust when the gate is open.
- Doctrine bonus must stay proportional to burden (12% Stardust per weight).
- Offline efficiency is capped at 100%; cap can grow but never becomes infinite.

---

## 16. Export matrix and build instructions

### Presets (`export_presets.cfg`)

| Preset | Platform | Format | Renderer | Key options |
|---|---|---|---|---|
| Web | Web | HTML5/WASM | GL Compatibility | No-threads variant (no SharedArrayBuffer/COOP-COEP headers required), canvas resize, `index.html` wrapper. |
| Linux | Linux/X11 | x86_64 ELF | GL Compatibility | Embedded PCK. |
| Windows | Windows Desktop | x86_64 EXE | GL Compatibility | Embedded PCK, `.ico` icon. |
| macOS | macOS | Universal zip | GL Compatibility | Universal (x86_64 + arm64), app icon. |
| Android | Android | APK (debug) | GL Compatibility | Landscape, ARM64 + ARMv7, touch, vibration permission. |
| iOS | iOS | Xcode project zip | GL Compatibility | Landscape, touch. |

### Build commands

```bash
# Import project and register class_names
XDG_DATA_HOME=/tmp/opencode/aetherclock_test_home godot --headless --path . --import

# Run the engine test suite (583 assertions)
XDG_DATA_HOME=/tmp/opencode/aetherclock_test_home godot --headless --path . res://tests/run_tests.tscn

# Export web (primary)
godot --headless --path . --export-release "Web" build/web/index.html

# Export desktop
godot --headless --path . --export-release "Linux" build/linux/Aetherclock.x86_64
godot --headless --path . --export-release "Windows" build/windows/Aetherclock.exe
godot --headless --path . --export-release "macOS" build/macos/Aetherclock.zip

# Export mobile (signing / Xcode toolchain required for installable builds)
godot --headless --path . --export-debug "Android" build/android/aetherclock-debug.apk
godot --headless --path . --export-release "iOS" build/ios/Aetherclock.zip
```

### Platform caveats

- **Web**: use the no-threads template; serve over HTTP(S) (or `python3 -m http.server`
  for local verification). Audio requires a user gesture on some browsers; the
  first wind or click unlocks playback.
- **macOS**: exporting produces an unsigned app bundle; distribution requires
  Apple signing/notarisation on a Mac with a Developer ID.
- **Android/iOS**: store-ready builds require keystores/signing certificates and
  SDK/Xcode; presets and unsigned/debug artifacts are produced where the Linux
  environment allows, and signing steps are documented in `README.md`.

---

## 17. Milestones and roadmap

| Phase | Deliverable | Status |
|---|---|---|
| M0 | Research: 60 findings across six categories (`GamesResearch.md`) | ✅ Complete |
| M1 | Content design: engines, tree, prestige, sky, codex JSON | ✅ Complete |
| M2 | Rules engine + save/load + offline + tests (583 assertions) | ✅ Complete |
| M3 | UI: five screens, overlays, starfield, dial, tree canvas | ✅ Complete |
| M4 | Art: 69 icons, 10 illustrations, 3 sprites, fonts | ✅ Complete |
| M5 | Audio: 28 SFX + 2 seamless music loops via REAPER pipeline | ✅ Complete |
| M6 | Documentation: GDD (this file), research, README | ✅ Complete |
| M7 | Exports: Web, Linux, Windows, macOS, Android, iOS | ✅ Built & verified (see README) |
| M8 | Final QA: test suite, import, web smoke test, screenshot pass | ✅ Complete |
| M9 | Public repository, PR history, tagged v1.0 release | ✅ / pending tag |

### Milestone acceptance criteria

- **M2**: all engine assertions pass; no warnings from `--import`.
- **M3**: all five screens render at 1600×900 with populated save; keyboard
  shortcuts work; no overlapping/truncated text.
- **M5**: every SFX measures audible peak (> −24 dBFS) and reasonable length;
  both music files loop seamlessly at expected lengths.
- **M7**: every export produces a non-empty artifact; web build loads in a
  browser without console errors.

---

## 18. Test plan and QA

### Automated (headless)

`tests/run_tests.tscn` — **583 assertions across 13 groups**:

1. Generators: costs, bulk geometric parity, max-affordable bounds, unlock
   thresholds, production scaling.
2. Tree: node states, prerequisites, branch rank gates, buy/refund, orphan
   cascade, respec, max-affordable ranks, loadouts, build code round-trip.
3. Loadouts & share codes: encode/decode, apply and refund accounting.
4. Observations & achievements: targets, rewards, repeatable growth, auto-claim.
5. Ascension & Attunements: requirement growth, Stardust formula, reset
   semantics, cost growth, refunds, infinite ranks.
6. Doctrines: budget, weight, modifiers, Ascetic's Vow, reset behaviour.
7. Sky events: alignment duration/effects, comet kinds, rewards, Zenith, expiry.
8. Automation: auto-buy rate, Auto-Wind, blocking by doctrine.
9. Loom & rewind: unlock gate, Aeon gain, reset semantics, Dawn Chorus.
10. Offline: cap, efficiency, gains, ignore threshold.
11. Save round-trip: all fields, clamping, sanitisation, unknown ids, budget
    validation.
12. Content sanity: unique ids, required fields, icon vocabulary, JSON validity.
13. UI smoke / icon vocabulary checks.

### Manual QA checklist

- [x] Import succeeds with no script errors.
- [x] All five screens at 1600×900 with a populated save, visually checked.
- [x] First-run flow on a fresh save: onboarding guide completes.
- [x] Ascension confirm flow, music switch, flash/shake, Stardust award.
- [x] Doctrine toggle and Ascetic's Vow warning.
- [x] Continuum lock at Level < 3; Rewind flow at Level ≥ 3.
- [x] Comet spawn/catch and alignment start/end toasts.
- [x] Offline modal after simulated away time.
- [x] Settings: notation, text scale, colourblind, reduced motion, volumes.
- [x] Save export/import round-trip through the UI.
- [x] Web export loads and responds in a local browser/smoke check.
- [x] Audio playback in-game (music crossfade, wind round-robin, crit/echo).

### Performance targets

- 60 FPS at 1600×900 on integrated graphics (GL Compatibility renderer).
- Idle memory under ~150 MB desktop; web initial payload minimized (icons,
  audio compressed; music OGG ~1.6 MB total).
- Tick cost O(generators + active tree nodes) per frame; UI refresh throttled
  to state changes and timers.

---

## 19. Risks and mitigations

| Risk | Impact | Mitigation |
|---|---|---|
| Save format evolves after launch | Lost progress | `SAVE_VERSION`, defensive `from_dict` with clamping/sanitisation, migration hooks, tests for old/partial saves. |
| Exponential numbers overflow/format poorly | Unplayable late game | `Num.fmt` with named/scientific notations, 1e300 clamp, tests at extreme values. |
| Web audio autoplay policy | Silent music on load | Music starts after first user gesture; all SFX triggered by input. |
| No-threads web hosting limits | Build won't run on hosts without COOP/COEP | Use `web_nothreads` template and document hosting. |
| Audio file collisions (`ascend` SFX vs music) | Wrong asset overwritten | Unique render stems (`music_ascend` vs `ascend`); build logs and verification. |
| Overwhelming first screen | Poor retention | Progressive disclosure (hidden chips/tabs), 7-step guide, nav dots, tooltips. |
| Mobile touch ergonomics | Hard-to-tap controls | Touch-sized buttons, expand stretch, landscape lock, larger text scale option. |
| Platform signing unavailable on Linux | Unsigned macOS/iOS/Android artifacts | Export presets and unsigned/debug builds; README documents signing steps for each platform. |
| Balance drift between UI and engine | Player confusion | Formulas in this document mirror `game.gd`; all changes go through tests and doc updates. |
| Art/audio asset bloat | Slow web load | Audio compressed OGG; icons optimized PNG; deferred loading where possible; total assets ~15 MB. |

---

## 20. Post-launch roadmap

- **1.1 — New branches and depth**: additional high-tier tree nodes, a sixth
  engine family, and a second wave of Observations/Achievements.
- **1.2 — Cloud & cross-device saves**: optional account-less sync via export
  codes plus platform cloud saves.
- **1.3 — Challenge cycles**: seeded Ascension modifiers (limited engines,
  shortened days) with cosmetic sigils.
- **1.4 — Live ops events**: seasonal alignments and limited-time comets.
- **2.0 — The Clockwork Sea**: a fourth prestige layer with a new map/screen,
  new currency and rebalanced Loom interactions.
- **Localization**: string extraction to `data/locale/*.json`; initial
  languages EN, AR, ES, ZH, FR, DE.
- **Steam / storefront builds**: achievements bridge, cloud saves, Linux/Windows
  store packaging.
- **Community tools**: share-code gallery, loadout generator, balance
  simulator CLI built on `Game` headless.

---

## 21. Glossary

| Term | Meaning |
|---|---|
| **Aether** | Cycle currency earned by winding and engines; resets on prestige. |
| **APS** | Aether per second from all engines. |
| **Insight** | Permanent currency for the Orrery Tree. |
| **Stardust** | Ascension currency for Attunements. |
| **Aeon** | Continuum currency from Rewinding; buys Loom ranks. |
| **Ascension** | First prestige layer; resets cycle for Stardust. |
| **Continuum / Rewind** | Second prestige layer; resets Ascension Level for Aeons. |
| **Loom** | Aeon upgrade tracks (also the name of an engine tier; context distinguishes). |
| **Attunement** | Permanent Stardust upgrade, refundable. |
| **Doctrine** | Voluntary burden that adds weight and bonus Stardust. |
| **Alignment** | Temporary global celestial modifier event. |
| **Starfall Comet** | Timed clickable bonus (Aether, Zenith or Insight). |
| **Zenith** | ×7 production surge triggered by catching a Zenith comet. |
| **Capstone** | Final rule-changing node of a tree branch. |
| **Infinite node** | Tree node with no rank cap. |
| **Momentum** | Stacking wind-power bonus for rhythmic winding. |
| **Observation** | Insight goal, one-off or repeatable. |
| **Codex** | In-game archive of lore, deeds, statistics and guide. |
| **Loadout** | Saved tree build in one of three slots. |
| **Share code** | `ACLK-…` save or `AC1-…` build export string. |

---

## 22. Appendix A — data schemas

### `data/generators.json` (array)

```json
{
  "id": "well",
  "name": "Aether Well",
  "icon": "well",
  "sprite": "well",
  "base_cost": 12,
  "base_rate": 0.6,
  "cost_scale": 1.13,
  "unlock_at": 0,
  "desc": "..."
}
```

### `data/tree.json` (array)

```json
{
  "id": "flow_well",
  "name": "Kindled Well",
  "branch": "flow",
  "tier": 0,
  "col": 0,
  "icon": "well",
  "max_rank": 5,           // -1 = infinite
  "base_cost": 1,
  "cost_growth": 1.3,
  "prereq": [],            // node ids
  "branch_req": 0,         // ranks required in this branch
  "capstone": false,
  "effects": [{"stat": "prod_add", "value": 0.08}],
  "desc": "+8% Aether production per rank.",
  "lore": "A little heat in the cistern goes a long way."
}
```

Effect keys are summed into `bonuses` (or `gen_<id>` into per-engine bonuses)
once per rank: `prod_add`, `click_pct`, `click_from_aps_add`, `crit_chance`,
`crit_mult_add`, `echo_chance`, `momentum_effect`, `cost_down`, `insight_gain_add`,
`insight_trickle`, `insight_from_aps_pct`, `obs_insight_add`, `auto_wind`,
`auto_wind_rate_add`, `autobuy_fast`, `auto_active_prod`, `auto_claim`,
`offline_eff_add`, `offline_cap_add`, `stardust_add`, `ascend_req_down`,
`event_duration`, `comet_reward`, `start_insight`, `special_dawn`, plus
per-engine `gen_<generator_id>`.

### `data/branches.json` (array)

```json
{
  "id": "flow",
  "name": "Aether Flow",
  "title": "The River of Light",
  "icon": "flow",
  "color": "#5FD6C8",
  "dark": "#164A4A",
  "tagline": "Multiply what the Orrery gives.",
  "lore": "..."
}
```

### `data/attunements.json` / `data/aeons.json` (array)

```json
{
  "id": "att_furnace",
  "name": "Starlit Furnace",
  "icon": "sun",
  "max_rank": 6,           // -1 = infinite
  "base_cost": 2,
  "cost_growth": 1.55,     // aeons only; attunements use the shared 1.12 growth
  "desc": "+15% Aether production per rank.",
  "lore": "...",
  "effects": [{"stat": "prod_add", "value": 0.15}]
}
```

### `data/doctrines.json` (array)

```json
{
  "id": "doc_sluggish",
  "name": "Sluggish Aether",
  "icon": "wave",
  "weight": 1,
  "desc": "Aether production −25%.",
  "flavor": "The river runs thick today.",
  "mods": {"prod_mult": 0.75}
}
```

`mods` keys: `prod_mult`, `cost_mult`, `click_mult`, `momentum_mult`,
`insight_mult`, `comet_interval_mult`, `event_duration_mult` (multiplied) and
`offline_eff_flat`, `cost_scale_add`, `no_auto` (summed).

### `data/events.json` (array)

```json
{
  "id": "event_alignment_solar",
  "kind": "alignment",
  "name": "Solar Wind",
  "icon": "sun",
  "color": "#f4c45a",
  "desc": "All Aether production ×2.5.",
  "effects": {"prod_mult": 2.5}
}
```

Event effect keys: `prod_mult`, `click_mult`, `crit_add`, `insight_mult`,
`spec_mult` (per-engine multiplier map).

### `data/observations.json` (array)

```json
{
  "id": "obs_wind_1",
  "name": "First Wind",
  "desc": "Wind the Orrery 10 times.",
  "icon": "hand",
  "metric": "total_winds",
  "target": 10,
  "reward": 2,
  "repeatable": false
}
```

Repeatable entries use `base_target`, `target_growth`, `reward_growth` and a
`desc` with `{target}` placeholder.

### `data/achievements.json` (array)

```json
{
  "id": "ach_first_wind",
  "name": "First Breath",
  "desc": "Wind the Orrery once.",
  "icon": "hand",
  "metric": "total_winds",
  "target": 1
}
```

### `data/codex.json` / `data/guide.json`

Codex entries: `id`, `title`, `category`, `body` (array of paragraphs), `icon`.
Guide steps: `id`, `title`, `text`, `cta`, `metric`, `target`, `screen`.

---

*End of Master Document. Keep this file in sync with `scripts/autoload/game.gd`
and `data/*.json` whenever rules or content change.*
