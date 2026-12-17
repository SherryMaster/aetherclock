# Games Research — 60 Findings for Aetherclock

Aetherclock is an infinitely progressive incremental game about winding a celestial
orrery, inscribing a permanent upgrade tree, and ascending through cycles of time.
This document records 60 design findings across six categories. Each finding names
the game, the mechanic or craft decision, why it works, and the concrete lesson
Aetherclock borrows.

The findings are grouped as required:

1. Incremental / idle games (10)
2. Games with upgrade trees and how they implement them (10)
3. Games with infinite-progression features players love (10)
4. Interface design for incremental games (10)
5. Games with outstanding design styles (10)
6. Games with outstanding graphics craft (10)

---

## 1. Incremental and idle games — 10 findings

### 1.1 Cookie Clicker — the prestige layer is the real game
**What it does.** Cookie Clicker's Heavenly Chips convert a finished run into
permanent multipliers, and later updates add heavenly upgrades, dragon auras and
garden systems that only exist after the first reset.
**Why it works.** The first reset feels like loss, then immediately reveals a new
economy. The player is not replaying the same game; they are unlocking the meta-game.
**Aetherclock takes.** Ascension is introduced as a story event ("the Meridian
opens"), grants Stardust, and immediately shows Attunements and Doctrines so the
reset has visible destinations rather than a bare multiplier.

### 1.2 Clicker Heroes — active play must stay relevant
**What it does.** Click damage, skills and critical hits remain a meaningful share
of progress long after idle DPS dominates, through skills that scale from click
damage and cooldown bursts.
**Why it works.** A player who wants to participate can always outpace pure idle
for a short window, while idle remains the baseline.
**Aetherclock takes.** Manual winding never becomes obsolete: click power gains
a percentage of APS, critical winds and echo winds create burst moments, and
Momentum rewards rhythmic tapping. Auto-Wind exists, but it supplements rather
than replaces the dial.

### 1.3 AdVenture Capitalist — readable exponential pacing
**What it does.** Each business has a clear cost curve, a milestone multiplier at
25/50/100/200/300/400 units, and a simple angel-investor prestige.
**Why it works.** Players can see exactly why the next purchase matters, and the
milestone cadence gives a reliable dopamine rhythm without complex UI.
**Aetherclock takes.** Engines have transparent per-unit costs, bulk ×10/×100/Max
buttons, and percentage-of-total production readouts so the next milestone is
always legible.

### 1.4 Realm Grinder — factions make resets feel different
**What it does.** The player chooses a faction each run; factions change production
rules, spell behaviour and upgrade trees, and later abdications deepen those
choices.
**Why it works.** A reset changes *how* the game is played, not only how fast.
**Aetherclock takes.** Doctrines are voluntary burdens with real trade-offs, and
Attunements let the player bias future cycles toward clicking, idle production,
Insight or comets. The Loom adds permanent rule-bending upgrades after the third
Ascension.

### 1.5 NGU Idle — dense systems with a clear next action
**What it does.** NGU Idle stacks many systems (NGU training, augments, rebirth,
evil difficulties, challenges) but its UI always surfaces the next affordable
upgrade and the current best source of progress.
**Why it works.** Complexity is acceptable when the interface answers "what now?"
without requiring a spreadsheet.
**Aetherclock takes.** Every screen has a primary action: the Orrery highlights the
next affordable engine, the Tree shows affordable nodes with notification dots,
and Ascend shows the exact requirement and reward before the reset.

### 1.6 Antimatter Dimensions — notation is a feature
**What it does.** The game embraces enormous numbers with scientific notation,
break-infinity mechanics, and a UI that treats number formatting as part of the
fiction.
**Why it works.** Players of incremental games enjoy the fantasy of scale. Hiding
the scale behind friendly abbreviations weakens it; naming it strengthens it.
**Aetherclock takes.** A switchable Named/Scientific notation setting, a compact
number formatter with named tiers, and a Codex entry that explains how magnitudes
work. Numbers are allowed to become absurd; the interface stays readable.

### 1.7 Universal Paperclips — a narrative arc inside an idle game
**What it does.** The game moves through distinct acts (business, space, drift)
with new interfaces and a final philosophical choice, all driven by the same
paperclip counter.
**Why it works.** The story gives the exponential curve meaning; each act redefines
what the number is for.
**Aetherclock takes.** The Orrery is not only a machine but an archive with a
Clockkeeper, Alignments, Starfall Comets and a Codex. Prestige is framed as
turning the wheel of time, and the Continuum adds a late-game identity shift.

### 1.8 Kittens Game — long-horizon resource webs
**What it does.** Dozens of resources feed each other through crafting chains,
storage caps and seasonality; progress is slow but every unlock changes the web.
**Why it works.** Players form mental models of interdependent systems, and the
pleasure comes from optimising flows rather than clicking faster.
**Aetherclock takes.** Five tree branches interact: Flow boosts Aether, Gear
automates, Astral converts observation into Insight, Chrono improves absence and
time, Nova amplifies touch. Doctrines and Alignments add cross-system modifiers.

### 1.9 Melvor Idle — respect for the player's time
**What it does.** Melvor adapts RuneScape-style skill training into an idle game
with offline progress, banks, mastery and a clean "you were away" report.
**Why it works.** Offline progress is not a patch; it is the core promise. The
return screen tells the player exactly what happened and what to do next.
**Aetherclock takes.** A dedicated offline modal reports elapsed time, capped time,
efficiency, Aether and Insight gained, with a single "Claim and continue" action.
Offline efficiency and cap are upgradeable through the tree and Doctrines.

### 1.10 Egg, Inc. — prestige as a prestige fantasy
**What it does.** Prestiging into a new farm with Soul Eggs is presented as a
grand reincarnation, with visual spectacle and a clear multiplier preview.
**Why it works.** The reset is emotionally framed as advancement. Players look
forward to it instead of fearing it.
**Aetherclock takes.** Ascension has a full-screen gate illustration, a Stardust
formula preview, a confirm dialog that lists what is kept and lost, and a flash /
shake / audio payoff on confirmation.

---

## 2. Games with upgrade trees — 10 findings

### 2.1 Path of Exile — the passive tree as a build identity
**What it does.** A single enormous graph connects every class to hundreds of
notables and keystones; travel nodes create opportunity cost and planning is done
in external tools as much as in-game.
**Why it works.** The tree is the character. Choosing a path is a statement about
how you want to play, and respec cost makes that statement weighty.
**Aetherclock takes.** Five themed lanes with visible cross-lane gates, capstone
nodes that change rules, and infinite nodes that absorb excess Insight. Full
refunds and free respec keep experimentation friendly rather than punishing.

### 2.2 Diablo II — synergy through prerequisites
**What it does.** Skill trees gate powerful abilities behind earlier ranks, and
synergies make previously spent points increase the damage of a later skill.
**Why it works.** Early investments keep paying off; the tree rewards commitment
without making old choices dead.
**Aetherclock takes.** Branch ranks unlock tiers at 4/10/18 ranks, and many nodes
have "per rank of another node" scaling. Capstones require a specific tier-2 node,
so the path to them is legible.

### 2.3 Final Fantasy X — the Sphere Grid as a journey
**What it does.** Characters move along a shared board, spending spheres to unlock
stats and abilities; the board is a map of the journey rather than a menu.
**Why it works.** Spatial movement makes progression feel like travel, and lock
nodes create anticipation.
**Aetherclock takes.** The Tree Canvas is a hand-drawn constellation map with
connector lines, lane headers, tier gates and a travelling inspector. Nodes are
places, not list rows.

### 2.4 Civilization VI — tech and civics as parallel trees
**What it does.** Two trees (science and culture) interlock, with boosts from
in-world actions accelerating specific nodes.
**Why it works.** Parallel progression gives players meaningful choice about
which axis to push, and boosts connect the map to the tree.
**Aetherclock takes.** Parallel branches share one currency but different
fantasies; Observations and comets act as external "boosts" that feed Insight,
mirroring how world actions accelerate tree progress.

### 2.5 Factorio — the tree as a production plan
**What it does.** Technologies unlock recipes and machines, and the tree is
tightly coupled to what the factory can physically build.
**Why it works.** Unlocks are not abstract; they immediately change the production
chain the player is looking at.
**Aetherclock takes.** Tree nodes directly modify engine costs, auto-buy behaviour,
offline efficiency, comet frequency and wind power. Buying a node should change
the Orrery screen within seconds.

### 2.6 Hades — the Mirror of Night as a respec-friendly meta-tree
**What it does.** Darkness is spent on paired upgrades; the player can reset the
Mirror for a small cost and experiment freely between runs.
**Why it works.** Meta-progression supports experimentation instead of locking
players into a first choice.
**Aetherclock takes.** Free full respec, three loadout slots, share/import build
codes, and per-node refunds. The tree is a laboratory, not a trap.

### 2.7 Rogue Legacy — the tree as a family legacy
**What it does.** Gold persists across generations and is spent on a manor with
class, stat and ability upgrades; each heir benefits from the family's history.
**Why it works.** Death feeds the tree, so failure advances the meta-game.
**Aetherclock takes.** There is no fail state; cycles end in Ascension, and every
run leaves Stardust, Insight, Observations and achievements behind.

### 2.8 Skyrim — constellation framing for perks
**What it does.** Perks are arranged as constellations, with skill rank gates and
a clear visual identity per school.
**Why it works.** The constellation metaphor makes abstract upgrades memorable and
gives each branch a mood.
**Aetherclock takes.** Each branch has its own sigil, color, lore title and
constellation-like lane; the whole tree sits on a starfield canvas.

### 2.9 Borderlands — capstones that redefine a build
**What it does.** Each skill tree ends in a capstone that is powerful enough to
justify the investment and change how the character plays.
**Why it works.** The capstone is a promise; the tree's shape tells a story about
what the character will become.
**Aetherclock takes.** Five capstones (one per branch) are rule-benders: extra
auto-buy slots, permanent momentum, comet magnetism, offline mastery and Zenith
extension. Each has a named fantasy and a distinct icon.

### 2.10 Slay the Spire — small trees, high information density
**What it does.** The map is a branching path where each node type is visible
before committing, and the route is a series of informed risks.
**Why it works.** Choice is interesting when the player can read the consequences.
**Aetherclock takes.** Node cards show rank, max rank, cost, current contribution
and next-rank contribution. Locked tiers state the exact rank requirement. The
player never has to guess what a purchase does.

---

## 3. Infinite-progression features players love — 10 findings

### 3.1 Diablo III — Paragon levels
**What it does.** After level 70, infinite Paragon points go into four stat
categories with no cap.
**Why it works.** There is always a next point, and the player chooses which axis
to feed. The curve is simple but the fantasy of endless growth is strong.
**Aetherclock takes.** Each branch ends in an infinite node with escalating cost
and no rank cap, so Insight always has a sink. Infinite nodes are visually distinct
from capstones.

### 3.2 Disgaea — absurd level ceilings and reincarnation
**What it does.** Levels, stats and item worlds can grow into the millions, and
reincarnation converts progress into permanent aptitudes.
**Why it works.** The game celebrates broken numbers instead of apologising for
them, and reincarnation turns resets into optimisation.
**Aetherclock takes.** Ascension levels, Stardust and Aeons can grow without a
hard ceiling; the Codex and number formatter embrace large magnitudes.

### 3.3 Warframe — mastery rank from everything
**What it does.** Mastery Rank rises from levelling frames, weapons, companions and
nodes, giving a long-term account-wide progression that is not tied to one loadout.
**Why it works.** Every activity feeds the same meta-track, so nothing feels wasted.
**Aetherclock takes.** Achievements, Observations, comets, alignments and tree
ranks all feed Codex completion and account-wide statistics, not only the current
cycle's Aether.

### 3.4 Path of Exile — Atlas and infinite mapping
**What it does.** The Atlas is an infinite map of maps; players chase completion,
awakening and deeper layers without a final level cap.
**Why it works.** The endgame is a direction, not a destination. Completion
bonuses make even "failed" maps contribute.
**Aetherclock takes.** The Continuum Loom is an infinite upgrade layer unlocked
after Ascension Level 3, with six Loom tracks and no final state. Rewinds always
grant Aeons.

### 3.5 NGU Idle — rebirth and difficulty layers
**What it does.** Rebirth resets progress for permanent bonuses; later "evil" and
"sadistic" difficulties replay the game with new constraints and rewards.
**Why it works.** Each layer is a fresh puzzle using familiar systems, and the
player's knowledge is the real carry-over.
**Aetherclock takes.** Doctrines let the player voluntarily add constraints for
extra Stardust, turning self-imposed difficulty into a progression currency.

### 3.6 Antimatter Dimensions — infinity and eternity
**What it does.** The game introduces Infinity, then Eternity, then Reality, each
one resetting the previous layer and adding new mechanics.
**Why it works.** Each prestige layer is a genre shift, not just a multiplier.
**Aetherclock takes.** Three prestige layers: Ascension (Stardust, Attunements),
Doctrines (run modifiers), and the Continuum (Aeons, Loom). Each has its own tab,
currency, art and audio cue.

### 3.7 Melvor Idle — mastery and 120-level skills
**What it does.** Every skill has a mastery pool and individual masteries, and
skills extend to level 120 with post-99 content.
**Why it works.** The number keeps going, and mastery gives fine-grained goals
inside a broad skill.
**Aetherclock takes.** Infinite nodes and Attunement ranks provide per-system
mastery; achievements track both broad milestones and narrow playstyles.

### 3.8 Cookie Clicker — heavenly upgrades as permanent rule changes
**What it does.** Prestige points buy permanent upgrades that alter starting
conditions, golden cookie behaviour and whole production chains.
**Why it works.** The meta-layer is not only a multiplier; it changes the rules of
the next run.
**Aetherclock takes.** Attunements change starting engines, click power, insight,
comet rewards and offline gains. The Loom's Dawn Chorus starts cycles with engines
already built.

### 3.9 Terraria — progression through gear and world state
**What it does.** There is no level cap; power comes from gear, accessories,
consumables and world bosses, and the world permanently changes as bosses fall.
**Why it works.** Infinite progression is horizontal as well as vertical; the
player collects tools that change movement and combat.
**Aetherclock takes.** Capstones and Attunements are horizontal rule changes
(auto-buy, echo winds, comet rewards), not only "+X% production".

### 3.10 RuneScape — 99/120/200M experience long tails
**What it does.** Skills cap at 99 but continue to 120 or 200 million experience,
with capes and prestige cosmetics for extreme dedication.
**Why it works.** The long tail gives completionists a horizon and gives everyone
else a visible sign of mastery.
**Aetherclock takes.** Achievements include long-horizon deeds (total Aether,
winds, comets, tree ranks, ascensions), and statistics persist across cycles so
the player's history is visible.

---

## 4. Interface design for incremental games — 10 findings

### 4.1 Cookie Clicker — the big number is the interface
**What it does.** The cookie count dominates the screen, animated and clickable,
while upgrades and buildings sit in clear columns.
**Why it works.** The core fantasy is always visible and always interactive.
**Aetherclock takes.** The Orrery dial is the largest element on the home screen,
with Aether and APS in the header and a dedicated wind affordance. The dial is
clickable and keyboard-accessible (Space).

### 4.2 Universal Paperclips — progressive disclosure
**What it does.** New panels appear only when relevant, so the interface grows with
the player's understanding.
**Why it works.** The first minute is simple; the late game is dense without an
overwhelming first screen.
**Aetherclock takes.** Stardust, Aeons and Level chips are hidden until relevant;
the Continuum tab is locked until Ascension Level 3; Observations and comets
appear when their systems unlock.

### 4.3 Antimatter Dimensions — compact tabs and hotkeys
**What it does.** Dense information is split into tabs with keyboard shortcuts and
a persistent currency header.
**Why it works.** Players can move between systems quickly without losing context.
**Aetherclock takes.** Five top-level tabs with 1–5 hotkeys, a persistent header,
and a second-row nav with notification dots.

### 4.4 Melvor Idle — offline report as a first-class screen
**What it does.** Returning after time away produces a clear summary of gains and
progress, with no ambiguity about what was earned.
**Why it works.** Trust is essential in an idle game; the player must believe the
numbers.
**Aetherclock takes.** The Welcome Back modal lists elapsed time, capped time,
efficiency, Aether and Insight, and explains how to improve both.

### 4.5 NGU Idle — "next upgrade" affordances
**What it does.** Affordable upgrades are highlighted, and the UI constantly points
at the most useful next purchase.
**Why it works.** It removes decision paralysis in a game with dozens of systems.
**Aetherclock takes.** Engine cards show cost and affordability; tree nodes are
colour-coded by state; nav dots flag affordable nodes, claimable observations,
available attunements and unseen achievements.

### 4.6 Realm Grinder — faction identity in the chrome
**What it does.** The UI palette and iconography shift with the chosen faction,
so the current run's identity is always visible.
**Why it works.** Visual identity reinforces mechanical identity.
**Aetherclock takes.** Branch colors (teal, amber, violet, cyan, rose) appear on
tree lanes, node frames, engine cards and event accents. The Ascend tab uses a
distinct darker, ceremonial treatment.

### 4.7 Egg, Inc. — prestige preview and spectacle
**What it does.** The prestige button shows the exact soul-egg gain and animates
the reset as a launch.
**Why it works.** The player can evaluate the trade-off before committing, and the
payoff feels earned.
**Aetherclock takes.** The Ascension panel shows the requirement, the Stardust
formula and the exact gain; confirmation triggers a flash, shake and dedicated
audio.

### 4.8 Kittens Game — tables that respect density
**What it does.** Resource and building tables are compact, sortable and readable,
with tooltips for formulas.
**Why it works.** Experienced players can scan; new players can drill down.
**Aetherclock takes.** Engine cards use a compact stat block (rate, each, share,
costs) and tooltips; the Codex explains formulas in prose for players who want
them.

### 4.9 Cell to Singularity — a museum-like progression map
**What it does.** The tech tree is presented as a visual journey through history,
with cinematic 3D nodes and clear branch identities.
**Why it works.** The interface makes progression feel like exploration.
**Aetherclock takes.** The tree canvas is a constellation map with lane headers,
connector lines and a selected-node inspector; the Codex is an archive with
categories and lore entries.

### 4.10 A Dark Room — restraint and atmosphere
**What it does.** Minimal text, dark backgrounds and slow reveal create tension
with almost no UI chrome.
**Why it works.** Atmosphere can carry an incremental game; not every screen needs
a dashboard.
**Aetherclock takes.** The background starfield, serif display type, brass rules
and muted palette keep the interface atmospheric. Motion is used for meaning
(crit shake, comet pulse) and can be reduced in Settings.

---

## 5. Games with outstanding design styles — 10 findings

### 5.1 Hollow Knight — cohesive hand-drawn melancholy
**What it does.** Every enemy, UI element and environment shares an inked line
style, a limited palette and a consistent gothic-insect vocabulary.
**Why it works.** Cohesion makes a small team's assets feel like one world.
**Aetherclock takes.** A single "astral clockwork archive" language: brass rules,
engraved capitals, constellation diagrams, ink-blue panels and bone text.

### 5.2 Hades — color-coded myth
**What it does.** Each god has a signature color, icon and boon frame; the UI
reads at a glance during combat.
**Why it works.** Color becomes a navigation system, not decoration.
**Aetherclock takes.** Five branch colors, event colors, rarity-like node states
and consistent icon frames. Colorblind mode remaps the branch palette.

### 5.3 Ori and the Blind Forest — light as a material
**What it does.** Glowing spirits, soft bloom and layered parallax make light feel
physical.
**Why it works.** A single visual idea (light in darkness) unifies character,
environment and UI.
**Aetherclock takes.** The Orrery dial glows from its center; comets, alignment
icons and currency chips use restrained bloom-like glows rather than flat color.

### 5.4 Cuphead — committed period pastiche
**What it does.** 1930s rubber-hose animation, watercolor backgrounds and jazz
define every frame.
**Why it works.** Total commitment to a period makes the game instantly recognizable.
**Aetherclock takes.** A committed celestial-clockwork/archival pastiche: Cinzel
display capitals, engraved dividers, parchment ribbon labels and brass ornament
corners.

### 5.5 Journey — wordless emotional arc
**What it does.** Sand, cloth, light and music tell the story without text.
**Why it works.** Restraint creates room for the player's own projection.
**Aetherclock takes.** The Orrery's lore is delivered in short Codex entries and
tooltips, not cutscenes. The dial and sky carry the mood; the UI stays quiet.

### 5.6 Gris — color as emotional progression
**What it does.** The palette expands as the protagonist recovers, so color itself
is the narrative.
**Why it works.** Progression is felt visually before it is explained.
**Aetherclock takes.** Currency and branch colors are introduced gradually;
Stardust violet and Aeon teal only appear when those systems unlock.

### 5.7 Monument Valley — impossible architecture as puzzle language
**What it does.** Escher-like geometry is both the art style and the puzzle rule.
**Why it works.** The visual identity *is* the mechanic.
**Aetherclock takes.** The Orrery dial is an impossible clock: concentric rings,
orbit marks and constellation lines that also communicate engine slots and
alignment state.

### 5.8 Disco Elysium — typography as voice
**What it does.** Distinct fonts and text treatments give each skill and faction a
voice; the interface feels like a printed dossier.
**Why it works.** Typography carries character and hierarchy at once.
**Aetherclock takes.** Three type families: Cinzel for display, Outfit for body,
JetBrains Mono for numbers and labels. Uppercase tracking and rules create an
archival, engraved feel.

### 5.9 Bloodborne — Victorian gothic cohesion
**What it does.** Architecture, clothing, UI frames and sound all serve a single
gothic-horror aesthetic.
**Why it works.** A strong mood makes even mundane menus memorable.
**Aetherclock takes.** Ink-blue and brass, ornament corners, serif capitals and a
restrained vermilion for irreversible actions.

### 5.10 The Legend of Zelda: Breath of the Wild — systemic visual clarity
**What it does.** A soft painterly world with strong silhouettes and color-coded
systems (shrines, towers, guardians) remains readable at any distance.
**Why it works.** Systems are legible because their visual language is consistent.
**Aetherclock takes.** Icons are simple, high-contrast glyphs in consistent frames;
state is communicated by color, border and label rather than by decoration alone.

---

## 6. Games with outstanding graphics craft — 10 findings

### 6.1 Ori and the Will of the Wisps — layered parallax and particle restraint
**What it does.** Multiple parallax layers, volumetric light and hand-painted
particles create depth without visual noise.
**Why it works.** Depth is built from a few strong layers, and particles support
silhouettes instead of covering them.
**Aetherclock takes.** The background uses a painted sky, a tint layer, a
starfield, and a foreground UI with clear separation. Motion is subtle and
toggleable.

### 6.2 Cuphead — hand-inked animation pipeline
**What it does.** Every frame is drawn and inked on paper, then composited; the
result has weight and imperfection that digital tweening rarely matches.
**Why it works.** Craft is visible in the line quality and timing.
**Aetherclock takes.** Icons and illustrations are authored as SVG with consistent
stroke weights, then rasterized at high resolution; sprites are authored in
Aseprite with a limited palette.

### 6.3 Hollow Knight — silhouette-first character design
**What it does.** Characters read as shapes before details; the white mask and
dark cloak remain legible at small sizes.
**Why it works.** Silhouette survives scaling, effects and UI frames.
**Aetherclock takes.** Engine sprites and icons are designed as bold silhouettes
first, with detail added only where it survives at 16–24 px.

### 6.4 Hades — readable effects in chaos
**What it does.** Bright, color-coded telegraphs and hit effects stay readable
against busy environments.
**Why it works.** Effects are designed around a small number of strong colors and
shapes.
**Aetherclock takes.** Crit, comet and alignment feedback use distinct colors and
short, controlled flashes; screen shake is small and optional.

### 6.5 God of War (2018) — cinematic camera discipline
**What it does.** The one-shot camera and restrained cuts make the world feel
continuous and intimate.
**Why it works.** Continuity creates immersion; the camera is a storytelling tool.
**Aetherclock takes.** Screen transitions are quick fades rather than hard cuts,
and the Orrery remains the visual anchor across tabs.

### 6.6 Red Dead Redemption 2 — material honesty
**What it does.** Leather, brass, paper and cloth have distinct specular and wear
patterns; UI feels like physical objects.
**Why it works.** Material contrast makes interfaces feel tactile.
**Aetherclock takes.** Panels use subtle gradients and brass borders; chips and
cards feel like engraved plaques rather than flat rectangles.

### 6.7 The Last of Us Part II — restrained color grading
**What it does.** A narrow, desaturated palette with selective saturation for
story-critical elements.
**Why it works.** Restraint makes emphasis meaningful.
**Aetherclock takes.** The base palette is ink, bone and brass; saturated teal,
violet, rose and vermilion are reserved for systems and irreversible actions.

### 6.8 Journey — sand and cloth shaders
**What it does.** A few physically motivated shaders (sand sparkle, cloth sheen)
carry the entire look.
**Why it works.** A small number of strong materials beats many weak ones.
**Aetherclock takes.** The Orrery is built from a few materials: brass rings, cool
glass, warm light, and star specks. Icons reuse the same stroke and fill logic.

### 6.9 Inside — negative space and scale
**What it does.** Large empty areas and tiny figures create unease and focus.
**Why it works.** Empty space is an active compositional tool.
**Aetherclock takes.** The Orrery screen leaves generous space around the dial;
the Codex uses wide margins and a single reading column.

### 6.10 Ghost of Tsushima — wind as a guiding visual
**What it does.** Wind, grass and particles guide the player without a minimap,
turning navigation into atmosphere.
**Why it works.** Guidance can be embedded in the world instead of the HUD.
**Aetherclock takes.** The starfield, comet trail and sky hint line guide attention
without extra panels; the next alignment is shown as a quiet countdown in the
header.

---

## Cross-cutting conclusions

1. **The reset must be a reveal.** Every prestige layer needs a new verb, not only
   a bigger multiplier. Aetherclock's Ascension reveals Attunements and Doctrines;
   the Continuum reveals the Loom.
2. **The next action must always be visible.** Affordable nodes, claimable
   observations and available attunements are surfaced through nav dots and card
   states.
3. **Offline progress is a promise.** The return modal must be precise, generous
   and upgradeable.
4. **Infinite progression needs horizontal options.** Infinite ranks alone become
   numb; capstones, Doctrines and Loom tracks keep the long tail interesting.
5. **Cohesion beats variety.** A single astral-clockwork language across icons,
   type, color and sound makes a small asset set feel like a complete world.
6. **Accessibility is part of polish.** Notation, text scale, colorblind palette,
   reduced motion, screen-shake toggle and haptics are designed in, not patched on.

## References and further reading

- Anthony Pecorella, *The Math of Idle Games* (GDC talk) — cost curves, prestige
  pacing and offline progress.
- Developer blogs and patch notes for Cookie Clicker, Clicker Heroes, AdVenture
  Capitalist, Realm Grinder, NGU Idle, Antimatter Dimensions, Universal Paperclips,
  Kittens Game, Melvor Idle and Egg, Inc.
- Design analyses of Path of Exile's passive tree, Diablo II synergies, Final
  Fantasy X's Sphere Grid, Hades' Mirror of Night and Slay the Spire's map.
- Art and rendering breakdowns for Hollow Knight, Hades, Ori and the Blind Forest,
  Cuphead, Journey, Gris, Monument Valley, Disco Elysium and Ghost of Tsushima.
- Game UI Database entries for incremental and idle games (layout, density and
  progression affordances).
