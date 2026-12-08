# Kilometer 2

**Kilometer 2** is a Persian (RTL) 3D driving game built with **Godot 4.7** for desktop and Android. The player chooses one of six Iranian-market cars in a live 3D showroom, then drives solo or with a friend over local Wi-Fi / Android hotspot (LAN multiplayer) on «MAP V3», a walled industrial depot, with Jolt vehicle physics, a single smooth free-follow camera, and a unified dark-sport UI. Android is locked to landscape orientation.

This repository is the authoritative six-car source: a **landscape-only Android menu**, the **«MAP V3» industrial depot**, local LAN, per-car garage customization, and a gesture-owning vehicle rail. Dragging, wheel input, and arrow keys scroll the rail without changing the chosen car; activating a card selects it. The 16 px drag deadzone, inertial settling, segmented progress, and slab-coloured edge fades remain. Older version labels in the changelog are historical.

Current release: **v0.3.4.26** (display label `v0.3.4 stable`) · Android `versionCode` **26** · Windows metadata **0.3.4.26**. <!-- k2-release -->

**UI/UX redesign handoff (`0.3.4.23`, 2026-12-04):** this tree includes the V6 dark-sport UI refresh — WCAG-AA token palette (`PRIMARY_CONTAINER #BC3E0A` 5.18:1), role-based Persian typography (Estedad display/numeric, Sahel prose/settings, Shabnam captions/eyebrows), `offset_transform`-based motion with full reduced-motion coverage, a two-column Help layout, content-hugging HUD quick settings, and responsive LAN/wheel fixes across 8 viewport/scale targets. Requires **Godot 4.7.2-stable** (GL Compatibility + Jolt; no third-party addons). Open `project.godot`, let the first `--import` finish, and run `res://scenes/ui/main_menu.tscn` (or `F5`). See `CHANGELOG.md` (`0.3.4.23`) and `tests/test_v6_motion_and_typography.gd`.

This source-only camera-fix release is based on the prior v0.3.5 card Studio, retaining its focus, spacing, multirow and scroll improvements. The Studio now fits the complete vehicle rotation instead of changing the camera projection every 0.35 seconds or when a drag ends. Its requested display name is **v0.3.4 stable**; this label does not mean the project was rolled back to the older v0.3.4 source. Builds are not committed to the tree — download the signed Android APK and the Windows/Linux packages from [Releases](https://github.com/0AlirezaRamezani0/kilometer-2/releases). See `documentation/TESTING.md` for checks and limitations.

## Gallery

<p align="center">
  <img src="docs/gallery/brand/06-kilometer-logotype.png" width="360" alt="KILOMETER">
</p>

<p align="center">
  <b>v0.3.4.26</b> — six Iranian-market cars · «MAP V3» depot · LAN co-op · landscape Android<br>
  <sub>Every plate below is a real Blender Cycles render lifted straight out of this source tree
  (<code>assets/ui/loading/</code>, <code>assets/ui/vehicle_cards/</code>, <code>docs/gallery/</code>) —
  no mockups, no screenshots of mockups.</sub>
</p>

<p align="center">
  <img src="docs/renders/v0.3.4.26/hero/intro-dena-plus.jpg" width="100%" alt="Dena Plus — the v0.3.4.26 loading-screen hero plate">
</p>

<p align="center"><sub><b>The hero plate</b> · the loading screen now opens on a single registered
<b>IKCO Dena Plus</b>, three-quarter front, on the black studio floor with new lamp-glass brake lenses.</sub></p>

### The three replacement cars — new in 0.3.4.26

<table>
<tr>
<td width="33%" align="center"><img src="docs/renders/v0.3.4.26/cars/dena-plus.jpg" alt="IKCO Dena Plus"><br><b>IKCO Dena Plus</b><br><sub>merged <code>Headlights_And_Taillights</code> mesh · no floating lamp parts</sub></td>
<td width="33%" align="center"><img src="docs/renders/v0.3.4.26/cars/pars-tu5.jpg" alt="Peugeot Pars TU5"><br><b>Peugeot Pars TU5</b><br><sub>red-segment tail-lens mask baked by <code>tools/make_tail_lens_masks.gd</code></sub></td>
<td width="33%" align="center"><img src="docs/renders/v0.3.4.26/cars/206-sd.jpg" alt="Peugeot 206 SD"><br><b>Peugeot 206 SD</b><br><sub>sedan body, corrected wheel rotation and ride height</sub></td>
</tr>
</table>

<p align="center">
  <img src="docs/renders/v0.3.4.26/cars/dena-plus-portrait.jpg" width="24%" alt="Dena Plus — portrait plate">
  <img src="docs/renders/v0.3.4.26/cars/pars-tu5-portrait.jpg" width="24%" alt="Pars TU5 — portrait plate">
  <img src="docs/renders/v0.3.4.26/cars/206-sd-portrait.jpg" width="24%" alt="206 SD — portrait plate">
</p>

<p align="center"><sub><b>Portrait plates</b> · the same three cars on the 900 × 1600 vertical layout,
for phones held both ways — each one ships with the game as a loading plate.</sub></p>

### The rest of the roster

<table>
<tr>
<td width="33%" align="center"><img src="docs/renders/v0.3.4.26/cars/pride.jpg" alt="Sport Pride"><br><b>Sport Pride</b><br><sub>baseline default · white show livery</sub></td>
<td width="33%" align="center"><img src="docs/renders/v0.3.4.26/cars/tara.jpg" alt="IKCO Tara"><br><b>IKCO Tara</b><br><sub>silver, the newest IKCO platform in the set</sub></td>
<td width="33%" align="center"><img src="docs/renders/v0.3.4.26/cars/megan.jpg" alt="Renault Megan"><br><b>Renault Megan</b><br><sub>the odd one out — French, quiet, quick</sub></td>
</tr>
</table>

### Where you actually drive

<table>
<tr>
<td width="62%"><img src="docs/renders/v0.3.4.26/hero/map-v3-depot.jpg" width="100%" alt="«MAP V3» industrial depot — oblique aerial"></td>
<td width="38%"><img src="docs/renders/v0.3.4.26/env/sky-06-panorama.jpg" width="100%" alt="Sky 06 panorama"></td>
</tr>
<tr>
<td><sub><b>«MAP V3»</b> — 446 × 398 m walled depot: hangars, oil tanks, containers, pipes, imported as one
merged mobile GLB (61 draw calls instead of 1 863) with 832 surveyed collision boxes.</sub></td>
<td><sub><b>Sky 06</b> — the panorama swapped in for this build (Screaming Brain Studios, CC0,
1024 × 512, ETC2 + S3TC), with tone-map exposure trimmed to 0.88.</sub></td>
</tr>
</table>

### Identity

<table>
<tr>
<td width="25%" align="center"><img src="docs/renders/v0.3.4.26/brand/app-icon-512.png" width="88" alt="App icon"><br><sub>App icon</sub></td>
<td width="25%" align="center"><img src="docs/renders/v0.3.4.26/brand/android-launcher-512.png" width="88" alt="Android launcher"><br><sub>Android launcher</sub></td>
<td width="25%" align="center"><img src="docs/renders/v0.3.4.26/brand/k2-mark.png" width="88" alt="K2 mark"><br><sub>K2 mark</sub></td>
<td width="25%" align="center"><img src="docs/renders/v0.3.4.26/brand/boot-splash.png" width="88" alt="Boot splash"><br><sub>Boot splash</sub></td>
</tr>
</table>

<p align="center">
  <b>Full render gallery</b> — every landscape + portrait plate, the vehicle cards and the brand set:
  <a href="docs/gallery/README.md">docs/gallery/</a> ·
  <a href="docs/renders/v0.3.4.26/">docs/renders/v0.3.4.26/</a> ·
  <b>Builds:</b>
  <a href="https://github.com/0AlirezaRamezani0/kilometer-2/releases/tag/v0.3.4.26">Releases → v0.3.4.26</a>
</p>

## Overview

- **Desert-garage showroom (v0.1-b4).** The main-menu showroom is staged inside the
  "Car Garage | Desert Garage Environment" diorama (CC BY-NC 4.0, DevPoly3D), shipped as a
  1.4 MB optimised mesh (6.0 MB → 1.4 MB, 10 315 → 5 458 triangles, textures capped at
  512 px; see `assets/environment/garage/OPTIMIZATION_VERIFICATION.md`): dark night-workshop
  grade, the car's wheels resting on the model's own turntable, the orbit camera inside the
  workshop. The v0.1-b3 procedural hangar is kept as a fallback/comparison stage
  (`godot --path . -- --hangar-stage`). See `THIRD_PARTY_ASSETS.md` §6 for the licence terms.
- **Showroom-first flow.** Vehicle selection happens only in the main-menu 3D showroom (prev/next, rotating stage, live specs). The choice is persisted and locked for the whole driving session — there is no in-game vehicle switching anywhere.
- **One camera.** A single free-follow chase camera (SpringArm3D) with adjustable FOV, smoothing and distance. No camera modes, no switching.
- **One settings system.** One shared settings panel (menu + pause) backed by a static ConfigFile store. Graphics tier is owned by settings alone and is applied at scene start or on explicit user change — never as a side effect of spawning/switching anything.
- **Six vehicles.** Sport Pride (baseline default), IKCO Tara, Renault Megan, IKCO Dena Plus, Peugeot Pars TU5, and Peugeot 206 SD — each with measured mass, wheelbase, and wheel radius. The catalog, engine-audio arrays, previews, and vehicle scenes are kept in sync.
- **Persian RTL UI — "Proving Ground" design system.** One token-driven theme (`UiTheme`), Estedad headings/buttons, Vazirmatn body/captions, explicit RTL paragraphs, Persian digits in prose and Latin digits in instruments, focus-trapped overlays, device-aware prompts (keyboard / gamepad / touch), UI scale 85–150 % and reduced motion. Android multi-touch controls (buttons / rotary wheel / analog bar), keyboard and gamepad support. See `documentation/DESIGN_SYSTEM.md` and `documentation/UX_ARCHITECTURE.md`.
- **«MAP V3» industrial depot (v0.3.3).** A 446 × 398 m walled depot — hangars, oil tanks, cargo containers, pallets, pipes — imported as **one merged mobile GLB: 61 draw calls instead of 1,863**, 255,306 tris, 55 embedded textures at half resolution (50.9 MB decoded; 19.0 MB file), and collision surveyed offline into 832 boxes (`tools/map_survey/survey.py`) baked into a single concave shape — the driving scene is *lighter* than before the map (514 nodes vs 572). The circuit game mode (lap clock, sector gates, start-lights countdown) is retired; the map is free driving.
- **Unified Garage & Vehicle Customization.** The new Custom Studio places the car at centre stage above a full-width bottom editing dock, with circular paint/rim swatches, a separate screen header, responsive RTL controls, live tuning effects, per-car saving, and guarded reset. The original graphite/vermilion palette is retained; small layouts wrap, stack and scroll while preserving the vehicle preview. See `documentation/CUSTOMIZATION_REDESIGN.md`. The main-menu dock opens a dedicated **«گاراژ و خودروها»** submenu over the live 3D turntable: **«انتخاب خودرو»** (six vehicles) and the **«شخصی‌سازی»** studio (12 body paint presets, 4 finishes including gloss/metallic/matte/chrome, 5 cabin-window tint levels isolated from clear lamps, rim colors where the rig supports them, 4 ride-height levels, and Jolt tuning for engine, brakes, suspension, and tire grip — persisted per vehicle and synced over LAN).
- **Studio button/text fix.** The existing Studio measures Persian text, icons and state padding when sizing controls, keeps visible gaps, separates the header from the dock, and preserves scroll access in compact windows. A guarded, compact reset view prevents fragments of scrolled buttons from appearing behind confirmation. `tests/test_customization_button_layout.gd` and `qa/capture_button_fix.gd` cover the correction; physical-device validation remains outstanding.
- **Two-Card Play Mode Selection.** Clicking **«شروع رانندگی»** opens the **«انتخاب حالت بازی»** modal offering **رانندگی تک‌نفره (Solo)** (loading screen → depot map) and **چندنفره شبکه‌ای (LAN)** (LAN multiplayer lobby) with a live active-vehicle badge and landscape-oriented cards. Android is locked to landscape.
- **Seamless Black Asphalt Road, Shadows & Reflections (v0.3.1).** The v0.3 circuit road featured a seamless world-scale dark asphalt PBR material (VRAM-compressed mipmapped albedo + normal + roughness), baked-once Sky IBL reflections (`Sky.RADIANCE_SIZE_128`), clearcoat car paint, 2-triangle underbody contact shadows on every tier (including Mobile Fast), ~95% shadow-pass triangle pruning on terrain/road decks, and SoA `PackedFloat32Array` telemetry (`~5.3 µs/tick`).
- **Local LAN multiplayer (v0.3+).** Two-device play over local Wi-Fi or Android mobile hotspot without internet: automatic UDP host discovery (directed subnet broadcast + `/24` unicast sweep + hotspot `.1` gateway probe + periodic beacons), manual IP entry with Persian/Arabic numeral normalization, reliable customization/vehicle handshake, and 30 Hz kinematic replica sync.

## Objectives

1. A stable, maintainable Godot project that any developer or AI agent can open, understand and extend without archaeology (`AGENTS.md` + `PROJECT_INDEX.md`).
2. One authoritative implementation per system (UI, camera, settings, vehicle, customization, input, LAN session).
3. Verified quality: run `bash qa/ci.sh --gates` and `python3 tests/test_release_tools.py`; current counts, documented log exclusions and limitations are recorded in `documentation/TESTING.md`.

## Godot version & requirements

| Item | Value |
|---|---|
| Engine | Godot **4.7.2-stable** (project feature tag `4.7`; do not open with Godot 3.x) |
| Renderer | GL Compatibility (`gl_compatibility`, desktop + mobile) |
| Physics | Jolt Physics, 60 ticks/s |
| OS (dev) | Windows / Linux / macOS with the Godot 4.7 editor |
| Runtime | Desktop, or Android (export preset included, min. armeabi-v7a / arm64-v8a) |
| Display | 1280×720 design resolution, `canvas_items` stretch, expand aspect |

No third-party addon/plugin needs installation. Four MIT-licensed AntiSlop development-guidance skills are pinned and mirrored (provenance: `third_party/antislop/`); they are not runtime code. Two small MIT-licensed reusable UI components are adapted directly in `scripts/ui/components/`; attribution and the upstream licence are in `third_party/godot-reusable-ui-components/`. External assets: the Estedad, Vazirmatn and Changa fonts (OFL-1.1), the vehicle models and the showroom
garage diorama (CC BY-NC 4.0, not for commercial release as-is) — see `LICENSES.md`,
`THIRD_PARTY_ASSETS.md` and `documentation/ASSET_CATALOG.md`.

> **Licence attribution (required):** This work is based on "Car Garage | Desert Garage
> Environment" by DevPoly3D (Sketchfab), licensed under CC-BY-NC-4.0.
> https://sketchfab.com/3d-models/car-garage-desert-garage-environment-ef8bb81713814d688487a81ae2467a51 UI icons and the instrument cluster are drawn in code.

## Installation & opening the project

1. Install Godot 4.7.2-stable from [godotengine.org](https://godotengine.org/download/) (or use the matching binary).
2. Clone/copy this folder anywhere. The folder name itself does not matter; `project.godot` is the project root.
3. Open Godot → **Import** → select `project.godot` → **Import & Edit**.
4. Wait for the first import to finish. On a completely cold cache you may see a one-time font error in the output while the font is still importing; running the import a second time completes cleanly with 0 errors (verified).

## Running the game

- **From the editor:** press ▶ (F5). The main scene is `res://scenes/ui/main_menu.tscn`.
- **From the command line:**
  ```bash
  godot --path .            # run
  godot --headless --path . --import   # import only
  ```
- **Showroom stage flags:** the desert-garage diorama is the default stage; pass
  `-- --hangar-stage` to stage the v0.1-b3 procedural hangar instead (comparison captures,
  or if the diorama has to be dropped for a commercial release), and `-- --no-shadows` to
  turn the diorama's shadow casting off (mobile performance testing).
- **Controls (desktop):** W/↑ throttle, S/↓ brake/reverse, A/D or arrows steering, Space handbrake, R reset vehicle, Esc/P pause. On Android, equivalent multi-touch pads are shown.

## Running the tests

Twenty-eight headless SceneTree suites live in `tests/` (`bash qa/run_tests.sh` prints a summary):

```bash
for t in tests/test_*.gd; do godot --headless --path . --script "res://$t"; done
```

Rendering-dependent captures use Xvfb + OpenGL3 via the maintained tool:

```bash
xvfb-run godot --path . --script res://tools/capture_previews.gd --rendering-driver opengl3
# writes the official review screenshots to reports/screenshots/

# v0.1-b3/b4 before/after matrix (7 window configurations, every overlay):
xvfb-run -a -s "-screen 0 2600x1440x24" godot --path . --script res://qa/capture_uiux.gd \
    --rendering-driver opengl3 -- --out=/abs/output/dir
```

Android release signing is **not configured** in the shared preset. Supply the owner’s release
keystore path and alias in the editor Export settings; keep the password out of source control
(using local credentials or the `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER`, and `_PASSWORD`
environment variables as documented in `documentation/RELEASE_SIGNING.md`). The previously delivered v0.4.1 APK was a
**debuggable, debug-key-signed test build**, not a release-signed build; it is historical and is not an export of the current source. An install may not
upgrade an existing app signed by a different key. A store release additionally requires
checking publishing requirements, asset licences and any signing continuity requirements.

## Project layout

```
Kilometer 2/
├── project.godot            # engine config (main scene, input, rendering)
├── export_presets.cfg       # Android export preset
├── README.md / CHANGELOG.md / LICENSES.md
├── documentation/           # ARCHITECTURE, DEVELOPMENT, CLEANUP_REPORT, DEPOT_MAP,
│                            # TESTING, ASSET_CATALOG, MAINTENANCE
├── scenes/                  # camera/ main/ map/ multiplayer/ preview/ ui/ vehicle/
├── scripts/                 # mirrors scenes/ (camera/ main/ multiplayer/ preview/ ...)
├── assets/fonts/            # Estedad + Vazirmatn + Changa, all OFL-1.1
├── assets/vehicle/          # Sport Pride GLBs + carpack/ (six catalog vehicles)
├── assets/map/              # MAP V3 depot GLB (61 draw calls) + surveyed obstacles/ground JSON
├── tests/                   # headless suites and release-tool regression tests
├── qa/                      # run_tests.sh, ci.sh, lan_debug.sh, smoke/soak/perf (dev-only, export-excluded)
├── tools/                   # capture_previews.gd, capture_map_plate.gd, sync_version.py,
│                            # tools/map_survey/ (depot → collision/spawn survey, dev-only)
└── reports/                 # screenshots/ + test-output metrics (JSON)
```

Full details: `documentation/ARCHITECTURE.md`. Cleanup provenance: `documentation/CLEANUP_REPORT.md`. Testing evidence: `documentation/TESTING.md`.

## Repository meta

| Item | Value |
|---|---|
| Status | Six cars, landscape-only Android UI, «MAP V3» depot, hardened LAN |
| Source version | See the Current release line above and `VersionInfo` |
| Engine | Godot **4.7.2-stable**, GL Compatibility, Jolt 60 Hz |
| Language of code | English (GDScript) · UI strings Persian (RTL) |
| **AI agents: start here** | **[`AGENTS.md`](AGENTS.md)** & **[`PROJECT_INDEX.md`](PROJECT_INDEX.md)** — fast file/symbol map, run/test commands, invariants, 43 mirrored skills |
| Docs index | `documentation/ARCHITECTURE.md` → `DEVELOPMENT.md` → `DESIGN_SYSTEM.md` / `UX_ARCHITECTURE.md` → `TESTING.md` |
| Tests | `bash qa/ci.sh --gates` + `python3 tests/test_release_tools.py`; see `documentation/TESTING.md` for current results and limitations |

## License

Source code and procedural content: MIT (see `LICENSES.md`). Vehicle models and font carry their own terms — read `LICENSES.md` before any commercial publication.
