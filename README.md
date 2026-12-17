# Aetherclock

**An infinitely progressive incremental game set in an astral clockwork archive.**

Wind the Great Orrery, wake engines that turn themselves, inscribe a five-branch
upgrade tree, and ascend through cycles of time — then rewind the Continuum for
Aeons and rule-bending Loom ranks.

![Aetherclock — the Orrery screen](screenshots/orrery-web.png)

Built with **Godot 4.7.2** (GL Compatibility renderer). Web-first, with desktop
and mobile export presets included.

---

## Downloads

Prebuilt binaries are attached to the **[v1.0.0 GitHub Release](https://github.com/SherryMaster/aetherclock/releases/tag/v1.0.0)**:

| Build | Release asset |
|---|---|
| Linux x86_64 | `Aetherclock-linux-x86_64` (make executable, run) |
| Windows x86_64 | `Aetherclock-windows-x86_64.exe` |
| macOS universal | `Aetherclock-macos-universal.zip` (unsigned) |
| Web (HTML5/WASM) | `Aetherclock-web.zip` (serve with any static server) |
| Android (debug APK) | `Aetherclock-android-debug.apk` |
| iOS (Xcode project) | `Aetherclock-ios-xcode.zip` |

---

## Highlights

- **Three prestige layers**: Ascension → Stardust & Attunements; Doctrines as
  voluntary burdens for bonus Stardust; the Continuum → Aeons & the Loom.
- **70-node Orrery Tree** across five colour-coded branches: 5 rule-changing
  capstones (auto-buy production, comet magnetism, offline mastery, auto-claim,
  Auto-Wind) and 5 infinite nodes.
- **10 engine tiers** with ×1 / ×10 / Max bulk purchase, per-engine Auto-Buy and
  live production share, plus Auto-Wind after the Nova capstone.
- **24 Observations**, **26 achievements**, **14 codex entries**, a seven-step
  onboarding guide, and a persistent statistics archive.
- **Celestial Alignments** and clickable **Starfall Comets** (Aether, Zenith ×7
  surge, Insight) with timers, toasts and audio.
- **Offline progress** with a detailed "Welcome Back" report, upgradeable cap and
  efficiency.
- **Quality of life**: free respec, per-node refund with orphan cascade, three
  loadout slots, build share codes (`AC1-…`), save export/import (`ACLK-…`),
  named/scientific notation, text scaling, colourblind palette, reduced motion,
  screen-shake toggle and haptics.
- **Complete presentation**: 69 icons with SVG sources, 10 illustrations,
  Aseprite pixel-art engine sprites, bundled Cinzel/Outfit/JetBrains Mono fonts,
  28 mastered SFX and two seamless music loops.
- **583-assertion headless test suite** covering the whole rules engine.

---

## Playing

### Web (recommended)

The web build lives in `builds/web/` (no-threads HTML5/WASM, works on any static
host without COOP/COEP headers):

```bash
cd builds/web
python3 -m http.server 8000
# open http://localhost:8000/index.html
```

> Audio starts after your first click or key press (browser autoplay policy).

### Desktop

Local build outputs live in `builds/` (git-ignored). The same artifacts are
attached to the [v1.0.0 release](https://github.com/SherryMaster/aetherclock/releases/tag/v1.0.0).

| Platform | Artifact | Notes |
|---|---|---|
| Linux x86_64 | `builds/linux/Aetherclock.x86_64` | Run directly. |
| Windows x86_64 | `builds/windows/Aetherclock.exe` | Embedded PCK, branded icon. |
| macOS universal | `builds/macos/Aetherclock.zip` | Unsigned app bundle; see signing note below. |

### Mobile

| Platform | Artifact | Notes |
|---|---|---|
| Android | `builds/android/Aetherclock.apk` | Debug-signed with the default Godot debug keystore; landscape. |
| iOS | `builds/ios/Aetherclock-xcode.zip` | Xcode project exported on Linux; requires macOS + Xcode to build/sign. |

### Controls

| Input | Action |
|---|---|
| Click / tap Orrery, `Space` or `Enter` | Wind the Orrery |
| `1`–`5` | Switch screens: Orrery, Upgrade Tree, Ascend, Codex, Settings |
| `F11` | Toggle fullscreen |
| `Esc` | Close modal |
| Mouse / touch | Everything else |

---

## Project layout

```
scripts/
  autoload/data.gd      JSON content loader
  autoload/game.gd      rules engine, economy, save/load, prestige, offline
  autoload/audio.gd     SFX pool, crossfaded looping music
  autoload/overlay.gd   toasts, modals, confirm/code dialogs, flash/shake
  core/num.gd           number, time and notation formatting
  ui/                   main shell, style system, dial, starfield, tree canvas, cards
  views/                Orrery, Upgrade Tree, Ascend, Codex, Settings
data/                   all content as JSON (engines, tree, attunements, ...)
assets/                 icons (+SVG sources), illustrations, sprites, fonts, audio
scenes/main.tscn        entry scene
tests/                  headless engine test suite + preview-save builder
tools/art/              art generation scripts
tools/audio/            REAPER + ffmpeg audio build pipeline
export_presets.cfg      Web, Linux, Windows, macOS, Android, iOS presets
GamesResearch.md        60 findings across six categories
Master document.md      full GDD, formulas, architecture, art/audio bible, roadmap
```

---

## Development

### Requirements

- Godot **4.7.2 stable** (standard build, not .NET)
- Export templates **4.7.2** (`~/.local/share/godot/export_templates/4.7.2.stable/`)
- Python 3, ffmpeg, REAPER 7 (only for regenerating audio)
- ImageMagick / Inkscape / Aseprite (only for regenerating art)

### First-time import

```bash
XDG_DATA_HOME=/tmp/opencode/aetherclock_test_home godot --headless --path . --import
```

`class_name` scripts need this import pass after being added or renamed.

### Run

```bash
godot --path .
```

### Tests

```bash
XDG_DATA_HOME=/tmp/opencode/aetherclock_test_home godot --headless --path . res://tests/run_tests.tscn
# ==== Aetherclock engine tests: 583 passed, 0 failed ====
```

The suite covers generators, bulk/max purchasing, the tree and refund cascade,
loadouts and share codes, observations and achievements, ascension and
attunements, doctrines, sky events, automation, the Continuum and Loom, offline
progress, save round-trips and content sanity.

### Build exports

```bash
# Web (primary)
godot --headless --path . --export-release "Web" builds/web/index.html

# Desktop
godot --headless --path . --export-release "Linux" builds/linux/Aetherclock.x86_64
godot --headless --path . --export-release "Windows" builds/windows/Aetherclock.exe
godot --headless --path . --export-release "macOS" builds/macos/Aetherclock.zip

# Mobile
godot --headless --path . --export-debug "Android" builds/android/Aetherclock.apk
godot --headless --path . --export-release "iOS" builds/ios/Aetherclock.zip
```

`builds/` is git-ignored. Local build tools used for the artifacts above:

- **Android**: Godot editor settings point to a Java SDK and an Android SDK
  (`platform-tools`, `build-tools;34.0.0`, `platforms;android-34`) installed in
  `/tmp/opencode/android-sdk`. The debug APK is signed with Godot's default
  debug keystore. A **release** APK additionally requires a keystore configured
  in the Android preset (`keystore/release`, user and password) — none is
  committed to this repository.
- **iOS**: the preset uses a placeholder Team ID (`0000000000`). Exporting on
  Linux produces an Xcode project; Godot warns that `.ipa` packaging must be
  done on macOS with Xcode and your real Apple Team ID.
- **macOS**: the exported `.zip` is unsigned/unnotarised. Distribution requires
  signing with an Apple Developer ID on macOS.
- **Android/iOS**: `project.godot` enables ETC2/ASTC texture import, which
  Godot requires for mobile and universal Apple builds.

### Continuous QA

- Headless import must complete with no script errors.
- `tests/run_tests.tscn` must report 0 failures.
- Web build is smoke-tested in headless Chrome (software WebGL) — the game boots
  to the Orrery, loads content JSON and renders without console errors.
- Engine formulas and data are the single source of truth; see
  [Master document.md](Master%20document.md) §6.

---

## Audio pipeline

Everything in `assets/audio/` is generated by `tools/audio/build_audio.py`:

```bash
# Rebuild only selected jobs (office/fast iteration)
python3 -u tools/audio/build_audio.py --only click,tab,toggle,music_ascend,ascend

# Skip the REAPER .rpp authoring step / skip rendering
python3 -u tools/audio/build_audio.py --skip-build
python3 -u tools/audio/build_audio.py --skip-render
```

How it works:

1. Each SFX/music job is composed as a REAPER project (ReaSynth voices, JS
   filters/delay, ReaVerbate) with a **unique stem** (`music_*` for music) so
   names never collide (`ascend` SFX vs `music_ascend`).
2. REAPER 7 renders headlessly under `xvfb-run` with a silent audio sink.
3. ffmpeg masters each file: music normalised with EBU R128 loudness and a
   true-peak ceiling, then tail-wrapped into a seamless OGG loop; SFX mastered
   to per-sound LUFS targets, with very short one-shots peak-normalised because
   they fall below the R128 gate.
4. Outputs:

| Asset | Spec |
|---|---|
| 28 SFX (`assets/audio/sfx/*.wav`) | 48 kHz stereo WAV, audible peaks, 0.07–5.5 s |
| `assets/audio/music/orrery.ogg` | 45.714 s seamless loop |
| `assets/audio/music/ascend.ogg` | 53.333 s seamless loop |

Runtime playback is handled by `scripts/autoload/audio.gd`: 10-voice SFX pool,
round-robin wind variation with ±4% pitch, 1.6 s music crossfade, volumes bound
to Settings.

---

## Art pipeline

- **Icons**: 69 icons authored as SVG (`assets/svg/icons/`) with one stroke
  grammar and system-colour accents, rasterised to PNG at multiple sizes.
- **Illustrations**: 10 SVG/PNG pieces (Orrery hero art, Ascend gate, sky,
  emblems, ornament corners, app icon) under `assets/svg/` and `assets/ui/`.
- **Engine sprites**: three Aseprite pixel-art sprites (`assets/sprites/`) with
  a limited palette and bold silhouettes.
- **Procedural visuals**: animated starfield, Orrery dial and tree canvas are
  custom-drawn in GDScript and respect the reduced-motion setting.
- **UI chrome**: generated in code (`scripts/ui/ui_style.gd`) from the palette
  in the GDD: ink `#0B1018`, panels `#131B2A`, bone `#E9E0CB`, brass `#D9A24B`,
  teal `#5FD6C8`, violet `#A58BFF`, rose `#FF7AA8`, vermilion `#E2564A`.
- **Type**: Cinzel (display), Outfit (body), JetBrains Mono (numbers), all
  bundled under the SIL Open Font License (`assets/fonts/OFL-*.txt`).

---

## Documentation

- [Master document.md](Master%20document.md) — vision, pillars, core loop,
  currencies, canonical formulas, all progression systems, screen specs, art
  bible, audio bible, accessibility, architecture, save/offline/sharing,
  balance targets, export matrix, roadmap, test plan, risks and data schemas.
- [GamesResearch.md](GamesResearch.md) — 60 findings across incremental games,
  upgrade trees, infinite progression, incremental UI, design styles and
  graphics craft, each with what Aetherclock borrows.

---

## Credits and licences

- **Design, code, art and audio**: Shaheer Ahmed (SherryMaster).
- **Engine**: Godot Engine 4.7.2 (MIT).
- **Fonts**: Cinzel, Outfit, JetBrains Mono — SIL Open Font License 1.1; licence
  texts are included alongside the font files.
- **Audio tools**: REAPER, ReaSynth/ReaVerbate, ffmpeg.

All game content (data, scripts, icons, illustrations, sprites, audio) is
original work created for Aetherclock.
