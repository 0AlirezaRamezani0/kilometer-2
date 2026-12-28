# Kilometer 2 — Testing & QA Report

## Current source-only release — v0.3.4 stable camera correction

Current release: **v0.3.5.3** · Android `versionCode` **30** · Windows metadata **0.3.5.3.30**. <!-- k2-release -->

This source-only release is based on v0.3.5; the requested label is not a rollback to the older v0.3.4. No APK, desktop executable or PCK is included.

- The old implementation refitted the Studio projection every 0.35 s and on drag release. A deterministic 60 Hz headless probe on v0.3.5 measured a maximum **12.737 px single-frame shift** of a fixed world point at 1280×720. After fitting the complete rotation envelope and removing recurring/drag-release refits, the same simulated probe measured **0.000 px** shift. These are screen-space geometry observations, not measurements of device frame rate or display tearing.
- `tests/test_studio_camera_stability.gd`: **3,793/3,793**. It verifies steady projection during auto-turn and drag, reduced motion, six vehicles, four ride-height presets, 24 orientations and six simulated window/scale configurations from 360×240 to 1280×720. The camera remains inside the garage and sampled vehicle mesh bounds stay above the editor dock. Camera and card-flow tests also passed in sequence against a pre-edited profile, restoring its settings file byte-for-byte. These checks do not prove coverage of every device or viewport.
- Isolated `qa/ci.sh --gates`: **41 entrypoints, 24,242 checks, 0 failures, 0 counted engine errors**; `reports/ci_summary_v0.3.4_stable_camera.json` records the results. Python release tooling passed 18 tests and version metadata synchronization passed. As in previous releases, known ObjectDB/resources-in-use shutdown messages are excluded from counted CI engine errors, not claimed fixed.
- The actual Godot scene was inspected as two still renders at different angles using Linux/Xvfb, OpenGL and software rendering. The driver reported an unsupported V-Sync warning; this does not measure physical GPU or display smoothness. Physical Android, touch hardware, native Windows and real device performance remain untested.

## Historical card-based release — v0.3.5

- Isolated `qa/ci.sh --gates`: **40 entrypoints, 20,449 passing checks, 0 failures**; `reports/ci_summary_v0.3.5.json` records the results. The gate excludes documented shutdown-resource messages from the counted engine-error total.
- `test_ui_spacing_v035.gd`: **1,903/1,903**, including real multirow geometry, focus after resizing and scrolling, and simulated 360×240 through 1280×720 windows. Button-layout **7,981/7,981**, customization responsive **6,727/6,727**, card flow **135/135**, and Python release tooling **17/17**.
- Linux x86-64 release started headlessly and for 12 graphical frames under Xvfb; Windows x86-64 release started headlessly under Wine. The Android ARM64 APK passed signature/CRC/alignment inspection, but is signed with a temporary testing certificate and was not run on a device. Native Windows, physical touch, gamepad, screen reader and physical network are untested.
- Seven real scene captures under Xvfb include focus within the control, a fully visible scrolled choice and an actual two-row engine group. Some forced exits logged ObjectDB/resource warnings; one verbose startup associated them with an Ogg music stream. Their root cause is not claimed fixed. See `QUALITY_REPORT_v0.3.5_FA.md`.

## Historical core integration release — v0.3.4, before cards

Environment: Godot 4.7.2-stable Linux x86_64, headless, isolated user data and a warm import cache. The engine version was not changed.

- `bash qa/ci.sh --gates --import --json=reports/ci_summary_v0.3.4.json`: **35 entrypoints, 18,556/18,556 checks, 0 failures, 0 script errors and 0 counted engine errors**. This comprises 31 suites / 18,491 checks and perf, soak, one-process LAN and smoke gates / 65 checks. The real CI now fails on counted engine errors, nonzero/failed import, no checks, unmatched filters and timeouts. The import completed without errors on this warm cache.
- `tests/test_core_hardening.gd`: **140/140**. Before the fix, the malformed settings/customization and transform cases reproduced 22 failed checks and script errors; the custom-port regression also exposed a script error despite a zero process exit. Type/range/NaN/Inf cases, valid neighboring values, legacy numeric settings, outlier recovery and proper rotations are covered.
- `tests/test_component_integration.gd`: **44/44**. Before the control fix, three checks failed (blocked synthetic input activating or latching). Replay/ghost, actual vehicle visual and tuning wiring, modal focus, pedals/analog input, telemetry and icons are exercised directly.
- Clean ZIP extraction with an empty `.godot` and isolated empty XDG profile: the first import produced only the known Estedad cache errors; the CI performed the required second import with no remaining errors. The extracted project then passed the core **140/140**, component **44/44**, Studio button **7,962/7,962**, Python release-tool **17/17** and ENet game host/client **16/16 + 15/15** checks. This is a fresh Linux headless extraction, not a new binary or hardware test.
- Previous Studio protections remain green: button geometry **7,962/7,962**, responsive layout **7,381/7,381**, workbench **1,605/1,605**. These are headless/simulated-window checks, not new rendered screenshots.
- `python3 tests/test_release_tools.py`: **17 tests passed** using temporary projects and a fake engine to verify the gate's failure paths and version/static-audit regressions. `python3 tools/sync_version.py --check` and `python3 tools/skills_sync.py check` also passed (43 mirrored skills).
- `python3 tools/audit_project.py --json reports/static_audit_v0.3.4.json`: **0 defects, 27 warnings** for existing path-only `.tscn` scene headers without UIDs. The audit is a heuristic, not proof of complete test coverage; a test's intentional negative existence check does not excuse a positive load of the same missing file.
- `qa/lan_game_e2e.sh` runs the real `LanSession → LoadingScene → LanGame` flow in two separate processes and user profiles: different selected cars/customization, movement reaching the remote replica, a malformed customization RPC, and disconnect back to lobby. ENet and WebSocket runs each passed **16 host + 15 client checks** with no captured engine errors. A separate ENet run on port 43888 passed while UDP/TCP port 42424 was deliberately occupied. All are loopback tests, not two physical devices. The older `qa/lan_debug.sh` ENet, WebSocket and discovery probes also passed on loopback.

**Log scope and limits:** CI and the LAN harness exclude documented Godot shutdown-resource messages; the CI toolkit self-test alone excludes its deliberately emitted `K2_TOOLKIT_PROBE_ERROR`, `K2_TOOLKIT_ATTRIBUTION` and `K2_TOOLKIT_REPEAT` errors. The two-process logs did print shutdown resource-use messages after their successful checks; zero *counted/captured* errors is not a claim that every raw log is error-free. A first completely cold import can emit four transient Estedad font-cache messages; CI accepts only those exact messages and requires a clean second import. No APK, EXE, production signing, physical-device Wi-Fi/touch/cutout, native Windows, or device-GPU performance validation was performed for this source release. See `documentation/RELEASE_SIGNING.md` and the asset licences before any commercial distribution.

---

## Historical v0.3.3 — Studio button/text correction

Godot 4.7.2-stable Linux x86_64; headless suites use isolated user settings and a warm import
cache. At that time the six-car project was **v0.3.3**, Android `versionCode` **19**, Windows
metadata **0.3.3.19**. No Android or Windows export was built for this correction.

- `bash qa/ci.sh --gates --json=reports/ci_summary_v0.3.3_buttonfix.json`: **33 entrypoints,
  18,371/18,371 checks, 0 failures, 0 script errors and 0 counted engine errors**. This is
  29 suites / 18,306 checks plus perf, soak, LAN and smoke gates / 65 checks. The included
  JSON's engine-error and per-entrypoint script-error counts were inspected independently:
  the CI exit-status rule itself does not fail solely on counted engine errors. CI excludes
  known shutdown-resource messages and the toolkit's intentionally generated errors.
- `tests/test_customization_button_layout.gd`: **7,962/7,962** across 15 simulated
  size/scale rows (one repeated resize). It checks text plus icon/gap and maximum state padding,
  target sizes, accessibility names, gaps and non-overlap, header labels, scrolled reachability,
  swatches, confirmation, and a pointer-selected tint. It also tests a reduced usable-height
  calculation and verifies that a short-window reset restores both scroll and selected value.
  Cases include 480×216/150%, 480×270 and smaller synthetic windows; they do not model a real
  device cutout or physical touch size.
- `tests/test_customization_responsive.gd`: **7,381/7,381**. Twenty-one simulated window/scale
  combinations cover RTL reflow, button fit, scroll/focus, guarded reset, synthetic pointer
  input, per-car persistence, contrast, camera eye and mesh bounds for six vehicles. Strengthened
  pre-fix checks reproduced 38 button-fit failures before the correction.
- `tests/test_customization_workbench.gd`: **1,605/1,605**. The existing vehicle customization
  core is byte-identical to the prior source (SHA-256
  `87559255821f9f77362d2adfcb6624a0ccf33979c2d83329584921b0c0679350`). The suite continues
  to cover the per-car save/reset and navigation behavior.
- `python3 tools/sync_version.py --check` and `python3 tools/skills_sync.py check` passed;
  43 skills are mirrored in both trees.

The **10 correction screenshots** were rendered directly from source with Linux/Xvfb and Mesa
llvmpipe, not from an APK or EXE. The harness used pointer clicks for paint, engine, height,
tint and cancel, a motion-enabled hover on Back, and screenshots of 844×390/120%,
512×320/150%, 480×270/150% and 480×216/150% including scrolled controls and reset. All capture
checks passed; the rendered compact blue preview had 2,306 qualifying pixels. The capture log
contains an unsupported V-Sync warning. Other headless `--script` runs may log ObjectDB or
resources-in-use shutdown messages, which are excluded as described above.

These are simulated windows, not physical phones. Physical touch, actual safe-area/cutout
behavior, screen reader, native Windows and device GPU/frame performance remain unverified;
the results do not guarantee every resolution. The previous 21-image v0.3.3 responsive pass
and `reports/ci_summary_v0.3.3_responsive.json` predate this button fix and are historical
baseline evidence only. See `documentation/CUSTOMIZATION_REDESIGN.md` for reproduction steps.

---

## Historical v0.4.1 — six-vehicle landscape refresh — 2026-12-01 (round 7)

Environment: Godot 4.7.2-stable Linux x86_64; headless suites, with the existing import cache.
Historical source release version: **v0.4.1**, Android `versionCode` **19**, Windows file/product version **0.4.1.19**.

| Change / gate | Evidence |
|---|---|
| Clean import | `godot --headless --path . --import` exit 0; no import errors reported |
| Fleet, scene and audio alignment | `test_vehicle_catalog_integrity.gd`: **50/50**; six ordered catalog entries, 18 catalogued vehicle scenes, six matching engine streams/pitch/sub-gain slots, and no retired carpack or loading plates |
| Explicit vehicle selection | `test_vehicle_rail.gd`: **68/68**; drag/wheel/arrow scroll does not change the chosen vehicle; tapping or activating a card does |
| Landscape-only menu policy | `test_layout_modes.gd`: **16/16**; handheld orientation is `landscape`, square/portrait ratios do not select a second layout mode, and the vehicle rail remains one row |
| Showroom camera safety | `test_showroom_camera_bounds.gd`: **194/194** across four landscape viewports and 12 tour phases; camera position and sightline remain inside the measured clear garage volume |
| Fleet integration and customization | `test_carpack_integration.gd`: **124/124**; `test_garage_customization.gd`: **61/61**; six showcase vehicles verified |
| Full CI | `bash qa/ci.sh --gates` (historical report no longer included): **30 entrypoints, 1,421 checks, 0 failures, 0 script errors, 0 counted engine errors** (26 suites / 1,356 checks + 65 gate checks; documented CI exclusions apply) |
| Six-car rig audit | `qa/vehicle_rig_audit.gd -- --all`: **6 vehicles, 0 findings, 0 captured engine errors** |
| Six-car drive-feel probe | `qa/drive_feel_probe.gd -- --all`: **6 vehicles, 0 captured engine errors**; report in `reports/drive_feel.json` |
| Version synchronization | `python3 tools/sync_version.py --check` → OK; Android code/name and Windows version fields align with `VersionInfo` |

### Rail and layout acceptance checks

- A drag can settle the rail on another card while the selected marker stays on the explicitly chosen vehicle.
- Wheel and arrow-key navigation advance or reverse the visual rail by one adjacent center position without selecting a vehicle.
- A deliberate card tap and keyboard/programmatic activation still update the selected vehicle.
- Android handheld orientation is fixed to landscape. The menu no longer chooses square or portrait layout modes; the portrait-shaped test resize is a synthetic unsupported-viewport regression check only.
- The showroom camera is bounded by `GARAGE_CAM_MAX_ORBIT_M` and its vertical clear range; the test samples the full idle tour at wide and short landscape sizes.

### Export and capture verification

- Android: `k2-v0.4.1-arm64-debug.apk` is a **debuggable, debug-key-signed test APK**, not a release-signed build. `aapt` confirmed package `org.saipa.drivingtemplate`, version `v0.4.1` / code 19, arm64-v8a only, min/target API 24/36 and landscape orientation. `zipalign -c` and `apksigner verify` passed (v2/v3); APK ZIP integrity passed and no entry name contains the retired car. A release export still requires the owner's release keystore and credentials.
- Windows: the release export is an unsigned PE32+ x86-64 EXE plus an adjacent PCK. File/product resource versions read `0.4.1.19`. Windows ZIP integrity passed; hashes of both ZIP members matched the original export. The PCK was launched headlessly with the Linux Godot binary and exited 0, with the known shutdown-resource messages. The matching exported Windows EXE + PCK were subsequently launched under Wine/Xvfb (software-rendered OpenGL) to capture the main menu, garage, scrolling, selection and track. This is not native Windows hardware testing. The Windows export file list has no `shahin` asset paths.
- Source-rendered visuals: eight current landscape rail screenshots were saved successfully at 1280×720, 1600×900, 1920×1080 and 844×390, each before/after scrolling. The refreshed rail clip is 106 frames, 20 fps, 5.3 seconds. The script feeds simulated touch and later explicitly calls selection; it is not a physical-input recording. The screenshot run logged a missing ALSA device and dummy-audio fallback, plus ObjectDB/resource-use shutdown messages. The video render also logged the ALSA fallback. The older portrait and retired-car media were removed from the delivery. See the READMEs in `reports/screenshots/` and `reports/videos/`. Fresh packaged-EXE captures are supplied separately, not inside this source archive.
- Source archive: extracted into a fresh directory, `sync_version.py --check` passed and the catalog integrity suite passed 50/50. The first cold-cache import exited 0 but printed four error lines about the not-yet-imported `Estedad-Medium.ttf`; a second import exited 0 with no raw `ERROR:` lines. The suite still logged its documented shutdown-resource messages.
- Static audit after artifact cleanup: `tools/audit_project.py --json reports/static_audit.json` returned exit 2 and 27 missing-UID warnings. Its three missing-resource defects are false positives: `test_vehicle_catalog_integrity.gd` deliberately asserts that the retired model directory and two loading plates do not exist. No runtime resource is expected at those paths.
- `qa/ci.sh` reports **0 counted engine errors** after explicitly excluding known shutdown-resource messages and intentional `K2_TOOLKIT_*` harness errors; this is not a claim that every raw log is error-free.

Not covered: physical Android installation/runtime, execution on native Windows hardware, device-specific safe areas and frame timing, a real gamepad, screen-reader output, and two-device LAN over a physical hotspot. CI's LAN probe is an in-process test, not a substitute for hardware testing.

---

## v0.1-b4 (desert-garage showroom stage) — 2026-11-26

Environment: identical to the v0.1-b3 run below (Godot 4.7.2-stable, Debian, no GPU, Xvfb +
Mesa llvmpipe for captures).

| Change | Evidence |
|---|---|
| Showroom stage replaced by the desert-garage diorama | **`test_garage_stage` (30 checks)**: model imports (49 meshes), 35 textured meshes survive the import, the menu stages `ShowroomGarage`, the diorama is merged to 16 surfaces / 1 mesh node, the roof slabs above 6.3 m are culled, the walls stay (top 12.10 m), the floor is seated on y = 0, the wheels rest exactly on the turntable disc (wheel bottom 0.148 vs disc 0.144 — the "wheels sink into the turntable" bug), the CC BY-NC credit + licence file ship, and the help panel shows author/licence/source |
| Bug fix: wheels floated 0.26 m above (and were visually cut by) the turntable rim | `test_garage_stage › wheels_rest_on_turntable_disc` — the disc surface is measured from raw vertices in the central 2 m radius and the car is seated on it; low-angle close-ups (`reports/screenshots/`, `cu_side_low.png`) confirm contact |
| Version bump to v0.1-b4 (code 4) | `test_ui_v3_design_system › version_is_v0_1_b4`; `tools/sync_version.py --check` reports OK |
| Regression | **17 suites / 842 checks / 0 failures** (`bash qa/run_tests.sh`) |
| Visual | `qa/capture_uiux.gd --only=menu` re-rendered the 7-window matrix (1280×720, 1920×1080, 1280×800, 1024×768, 2560×1080, 844×390, 720×1280); every configuration keeps the RTL hero card clear of the car |
| Cost | RenderingServer counters, identical first-frame measurement: garage stage **343 draw calls / 354 038 primitives / 467 nodes**, v0.1-b3 procedural hangar **338 / 397 109 / 418** — the diorama is ~11 % cheaper in primitives, 5 draw calls more, so the stage swap does not raise the menu's GPU cost (the `--hangar-stage` flag exists for A/B captures) |

Not covered: the same hardware/device gaps as the v0.1-b3 run below (no physical Android
device, no GPU timing) — the diorama adds 35 textured meshes on screen, so an on-device
profile of the menu is still recommended.

## v0.1-b3 ("Proving Ground" redesign) — 2026-11-26

Environment: Godot 4.7.2-stable (official Linux binary, SHA-512 verified), Debian 12, 2 vCPU,
3.8 GB RAM, no GPU — headless for suites; Xvfb + Mesa llvmpipe (OpenGL 4.5) for captures.

| Suite | Checks | Result |
|---|---|---|
| test_audio_system | 33 | ✅ |
| test_b9_ui_responsive (reflow section rewritten) | 108 | ✅ |
| test_camera_lag | 4 | ✅ |
| test_carpack_integration | 124 | ✅ |
| test_engine_audio | 27 | ✅ |
| test_engine_rpm_model | 29 | ✅ |
| test_gamepad_mapping | 25 | ✅ |
| test_kilometer2_regression | 53 | ✅ |
| test_layout_modes (geometry assertions) | 15 | ✅ |
| test_pass3_ui_camera | 34 | ✅ |
| test_phase3_model_audit | 14 | ✅ |
| test_phase5_vehicle_physics | 24 | ✅ |
| test_phase9_full_integration (cluster readout) | 45 | ✅ |
| test_project_integrity | 152 | ✅ |
| test_touch_gamepad_coexist | 25 | ✅ |
| **test_ui_v3_design_system (new)** | 101 | ✅ |
| **Total — 16 suites** | **813** | **0 failures** |

Runtime/visual verification: `qa/capture_uiux.gd` renders the same states for the baseline and
the redesign at 1280×720, 1920×1080, 1280×800, 1024×768, 2560×1080, 844×390 and 720×1280
(portrait window); the responsive matrix and the before/after comparison sheets are in the
session reports. `qa/probe_focus.gd` reports focus owners per screen (baseline vs redesign).

Not covered by automation: physical Android hardware (performance, safe-area insets,
real multi-touch feel), a real gamepad, screen-reader output (AccessKit names are set but were
not exercised with NVDA/TalkBack), and two-device LAN play.

---


## 1. Test environment

- Godot **4.7.2-stable** Linux x86_64 binary, headless mode for suites; Xvfb + OpenGL3 (`--rendering-driver opengl3`) for genuine rendering captures.
- Project imported from a cold cache (`.godot/` deleted) before the runs below.
- Date: 2026-10-30. Version under test: 4.0.0 (post-audit).

## 2. Tests performed

### 2.1 Import & compilation
- `godot --headless --path . --import`: exit 0, **0 script errors, 0 errors** on warm cache.
- Known Godot behavior, documented honestly: on a *completely cold* cache the first import prints a transient `Vazirmatn-Medium.ttf` load error because `project.godot` requests the custom font before its import finishes; a second import is fully clean. This exists in the pre-audit build as well and is not a regression.

### 2.2 Automated suites (all headless SceneTree)

| Suite | Checks | Result | Covers |
|---|---|---|---|
| `tests/test_kilometer2_regression.gd` | 27 | ✅ 27/0 | InputMap persistence, pause/resume, locked-vehicle invariant |
| `tests/test_carpack_integration.gd` | 124 | ✅ 124/0 | All 6 vehicles: scenes, catalog, preview integration, spawn |
| `tests/test_phase3_model_audit.gd` | 14 | ✅ 14/0 | Model geometry: wheel positions, doors, LHD cabin |
| `tests/test_phase5_vehicle_physics.gd` | 24 | ✅ 24/0 | Acceleration, braking, steering, surfaces, reset (writes `reports/physics_metrics.json`) |
| `tests/test_phase9_full_integration.gd` | 43 | ✅ 43/0 | End-to-end flow, project name, settings, graphics ownership (writes `reports/integration_metrics.json`) |
| `tests/test_pass3_ui_camera.gd` | 34 | ✅ 34/0 | Unified UI, showroom (incl. 4-wheel regression checks for the 3.1.1 bug), single follow camera, pause settings |
| `tests/test_project_integrity.gd` *(new in 4.0.0)* | 136 | ✅ 136/0 | Every scene loads+instantiates (25), every production script compiles (17), catalog 6×3 scenes resolve, input actions, font, icon |
| **Total** | **402** | ✅ **402 passed, 0 failed** | |

Deletion safety was additionally proven empirically: after removing the 7 duplicate textures, cold import produced no missing-resource errors and 165 model/integration/regression checks passed.

### 2.3 Runtime & visual verification
- 15 screenshots captured from the real running game via `tools/capture_previews.gd` (Xvfb): all six showroom cars with wheels and intact materials, menu settings, controls help, driving HUD at start/speed/cornering, pause, pause settings, rotary-wheel and analog-bar steering modes.
- 1 genuine Godot editor capture (project structure + main scene viewport).
- All 16 images visually inspected; see `reports/screenshots/`.

### 2.4 Shipped-artifact verification
The delivered `Kilometer 2 - Final.zip` was extracted to a clean directory, imported (0 errors) and re-tested (integrity + UI/camera suites green) to prove the archive itself is valid.

## 3. Errors fixed during this audit

- None functional — by design. The audit fixed structural issues only: project naming, dead preset/camera code, one write-only HUD field, an unreferenced getter, stale export-exclusion paths, and four superseded tooling scripts.
- Pre-existing, fixed in 3.1.1 before this audit: showroom cars rendered without wheels (`visual_scene` → `showcase_scene`); regression checks included above.

## 4. Remaining bugs / limitations

- **Cold-cache first-import font message** (cosmetic, self-heals on second import; upstream Godot import-order behavior).
- **Not tested:** real Android hardware (no device/emulator in this environment) — the Android preset is configured but an APK was not built or run; performance on low-end GPUs is inferred from tier design, not measured.
- **Not tested:** export build itself (`--export-release`) — requires Android SDK + export templates not present here.
- Long-session memory/soak testing and multiplayer (not a feature) are out of scope.
- Settings saved under the pre-4.0 project name live in the old `user://` folder and will not migrate (documented in CHANGELOG).

## 5. Compatibility verification

- Godot 4.7.2 opens/imports/runs the project with zero errors; project remains on the 4.7 feature tag (no version upgrade performed or needed).
- Renderer GL Compatibility, Jolt physics, input map and export preset all validated by the suites above.
- Behavior parity with 3.1.1: physics/UI suites from previous releases pass unchanged (same 266 checks), proving the cleanup changed no gameplay behavior.
