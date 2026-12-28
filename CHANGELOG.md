# Changelog (`CHANGELOG.md`)
All notable changes to Kilometer 2 are documented in this file.

## [v0.3.5.3 — sea water texture restored]

- Rio coast sea: the flat two-colour sea was replaced with a photo-textured sea again, as the owner asked («the water texture back to how it was»). `assets/race/rio_package/rio_sea_water.jpg` is a 1024×1024 seamless tile built from the owner's Lionello Del Piccolo Unsplash water photo (Unsplash License); `assets/shaders/rio_sea.gdshader` maps it tiled (16 m) and fades it into the turquoise shallow colour next to the beach. Sand, shore tables and the enlarged sea size are unchanged. Licence: `rio_coast_license.txt`, `THIRD_PARTY_ASSETS.md` §11.
- Release build: version metadata synced to v0.3.5.3 / Android code 30 / Windows 0.3.5.3.30; fresh Windows x64 export and source archive delivered in `D:\Agent\gd\K2\0.3.5.3`.

## [v0.3.5.2 — start/finish line fix]

- Rio race: a lap now ends only when the car crosses the START/FINISH banner (`RioTrackData.START_PROGRESS`, 1093.37 m). Before, lap counting used the seam at arc length 0, about 340 m past the banner. The first crossing after the grid starts lap 1 and its lap clock; three full banner-to-banner laps finish the race.
- Minimap: the yellow start/finish dot is now drawn at the banner instead of survey sample 0.
- Rio race sky: the procedural sky is replaced by the owner's skybox photo «sky_37» (Poly Haven, CC0, 2048×1024 equirect PNG in `assets/environment/sky/k2_race_sky_37.png`). One `PanoramaSkyMaterial` texture is both the background and the light source; its lower half is open sea and meets the extended sea plane at the horizon. Exposure 0.68, ambient 0.86, bluish depth fog. The package's baked `Sky_Dome` shell is hidden so it no longer covers the new sky. The earlier «Wasteland Clouds» files are no longer used.
- Rio race textures: the package's baked «Rio de Janeiro» artwork is replaced at runtime with 1:1 K2 RACE rebranded textures in `assets/race/rio_package/` (billboards, checkpoint banner, track/city atlas, grandstand spectators). The four files are now the full-resolution art from the owner's Tex rep folder (same file names, same material slots; e.g. atlas 2048² → 4096²). No change to `rio_track.glb`; collision, triggers, billboards' own START/FINISH override and gameplay are unchanged.
- Rio coast: bigger beach and open sea (`scripts/race/rio_coast_extension.gd`, runtime meshes beside the package, GLB untouched). The new sand beach starts 4.5 m inside the old sand line and covers the old ~30 m sea band plus 26 m more (sand photo `rio_beach_sand.jpg`); the new unshaded sea plane (y 0.40, above the old sea band at 0.31) reaches 2400 m out and blends into the sky's own sea half through the fog. Both taper to zero just past the map ends. Preview captures: `qa/capture_rio_coast.gd`.
- Release build: fresh Windows x64 export (`Kilometer2.exe` + `Kilometer2.pck`, metadata 0.3.5.2.29) from this source, plus preview captures in `qa/previews/rebrand/`.

## [v0.3.5 — race UI integration fix] — free-drive HUD reused in race mode

- Correction after owner review: the first race HUD was a separate minimal layer and diverged from free driving (no touch pads, pause drawer or gauge cluster). Race mode now instantiates the same `VehicleHud` + `VehicleCameraRig` as free driving, bound to the player car; race panels (standings, position/lap/times chip, minimap, countdown, results) are an additive layer placed around the HUD zones (top bar, cluster, steering zone, pedal column). The duplicated speed readout was removed — the cluster shows speed.
- Grid/countdown hold is re-asserted after the HUD touch poll each physics tick, so touch pedals cannot launch the car early; race additions hide while the pause drawer is open; the free-drive pause item «بازنشانی خودرو در محوطه» is retired in race (it would teleport to the grid pose mid-race) — restart (scene reload), settings, back-to-menu and quit stay functional.
- Validation: `tests/test_race_mode.gd` 51/51 (incl. HUD presence/binding, touch pads, gauge cluster, pause button, retired reset item, pause toggle); race soak seed 12345 PASS with the HUD present (all six finish 3 laps, 0 recoveries); full `qa/ci.sh` green (40 entrypoints, 24,341 checks, 0 failures). Evidence captures were re-taken with the integrated UI.

## [v0.3.5 — build 0.3.5.27 (Android code 27, metadata only)] — race mode on the surveyed Gauntlet loop

- Baseline: built on the delivered `source_0.3.4.23` tree (internal code 23; the prompt's expected 0.3.4.26/code 26 did not match the delivered archive — recorded at Gate 1, owner proceeded on the delivered tree). Version metadata synced to v0.3.5 / Windows 0.3.5.27 / Android 27 via `VersionInfo` + `tools/sync_version.py`; no APK or desktop binary was exported in this phase.
- Main menu: «انتخاب خودرو» and «شخصی‌سازی» are now separate entries; the coupled garage tabs and the customization shortcut inside vehicle selection are removed; Studio back returns to the opening origin (menu or selection). Per-car customization, paint and tuning are unchanged.
- Mode select: the LAN card is retired and replaced by a card labelled exactly «مسابقه». LAN lobby scene and session code remain in the tree (direct/debug entry via `start_lan_lobby()`); only the menu entry is gone.
- Race mode (`scenes/race/gauntlet_race.tscn`): player + 5 independent AI rivals (the other catalog cars, distinct paints), 3 laps, grid, countdown, live ranking, lap/best timing, Persian HUD, six-car minimap and results with «مسابقه مجدد». All six cars are the real Jolt `VehicleBody3D` rigs; AI drivers send steering/throttle/brake only via `set_control_inputs()`. A test-only AI player driver exists for headless soak and is never enabled in ordinary play. Marshal Recovery (surveyed centreline pose) is the only repositioning path and fires only on validated stuck detection.
- Track: Gauntlet GLB surveyed triangle-by-triangle (36 centreline samples, closed length 857.89 m). Collision is a banked ribbon following the measured channel (flat Y = 0.3008, shoulders 1.25 m, safety walls ±10.8 m, grid/lanes within ±2.6 m); only the three >400 m skybox shells are hidden. See `documentation/GAUNTLET_TRACK_SURVEY.md`.
- Validation (actual runs, Linux/Xvfb software rendering): `tests/test_race_mode.gd` 43/43; full `qa/ci.sh` green (40 entrypoints, 24,330 checks, 0 failures); race soak `qa/race_soak.gd` passed twice with different seeds (all six cars finished 3 laps both times; 1 Marshal Recovery total across 12 car-races; zero stalls). Screenshots are genuine runtime captures labelled SOFTWARE_RENDERED — not GPU or phone evidence.
- Known limits: track/car licences for public release still need the owner's written decision (`THIRD_PARTY_ASSETS.md` §10); the AI vehicle RAR inputs were not converted (no Blender in the sandbox, role vs catalog unresolved); MAP V3 known issues from v0.3.4 (heavy GLB, phantom boxes, wall gaps, wall-facing spawn) are unchanged by this build.

## [v0.3.4 stable — build 0.3.4.23 (code 23)] — V6 UI/UX & Persian typography redesign

- Evolved the Proving Ground UI to a dark graphite + restrained burnt-orange system (`PRIMARY #FF8A2A`, filled CTA `PRIMARY_CONTAINER #BC3E0A` with `5.18:1` warm off-white text and `5.48:1` white inset focus ring), replacing the danger-red `#D2291A` CTA. `UiTheme` remains the single style source.
- Added bundled OFL 1.1 **Sahel 3.4.0** (Regular/SemiBold: hints, setting descriptions, Help/credits, Mode Select & LAN prose) and **Shabnam 5.0.1** (Medium/Bold: chips, badges, overlines & metadata), with Vazirmatn Medium runtime fallback (covers Shabnam's missing U+2014 em dash). Estedad stays on display/controls; Changa stays on Latin instrument numerals.
- Added `UiTheme.isolate_ltr()` (`LRI…PDI`) for mixed RTL/LTR runs (IPv4 examples, `km/h`/`kg`/`N` specs, `.png` filenames), Persian stage digits, and RTL `TextLine` cluster tach caption.
- Fixed Help keycap clipping (2-column desktop grid + compact close), Studio title/subtitle collision (4 px separation), LAN 1280×720 bottom clip & empty own-IP strip, steering-wheel ring overflow & clipped «بچرخانید» caption (hit radius unchanged), Mode Select desktop drop shadow, low-contrast prompt chips over bright concrete (`GamepadHintPlate`), content-hugging HUD Quick Settings sheet, dark elevated `ToastPanel` cleared on pause, and honest copy («شبح بهترین ۱۵ ثانیه», «بازنشانی خودرو در محوطه»).
- Extended reduced motion: suppresses impact vignette, photo flash and camera impact shake, freezes LAN spinner, and snaps loading progress. Gameplay, physics, camera rig, map, save schema and LAN protocol are unchanged.
- Android `versionCode` advances `22 → 23` and Windows metadata to `0.3.4.23`; display label stays `v0.3.4 stable`. Added `tests/test_v6_motion_and_typography.gd` (64 checks) and export-excluded capture/specimen tools; strengthened `test_vehicle_rail` dissolve check to assert both token and live panel bg. Full `qa/ci.sh --gates` green (42 entrypoints, 0 failures); no physical-device or binary-export testing performed in the Linux sandbox.

## [v0.3.4 stable] — source-only Studio camera correction

- Continued from the v0.3.5 card-based source; the requested v0.3.4 stable name is a display/version label, not a rollback to the older v0.3.4 release.
- Removed periodic framing changes and the drag-release refit. The Studio fits a conservative all-angle envelope of the visible car once for a layout/vehicle change, leaving the camera projection steady while the car rotates. The envelope also reserves room for all ride-height presets.
- Kept auto-turn, manual drag, reduced-motion behavior, the safe garage camera volume, customization and v0.3.5 UI fixes. Added camera projection, drag, framing and version regression coverage.
- Reserved Android versionCode 22 to stay above prior code 21; Windows metadata 0.3.4.22. No Android/desktop build or production signing was performed for this source-only release. See `documentation/TESTING.md` for actual test results and device limitations.

## [v0.3.5] — card-based focus and responsive spacing

- Kept the card gallery, individual editors, RTL navigation, per-car saves and confirmed reset. Focus is now drawn inside its control instead of being clipped outside a parent.
- Localized choice groups reflow into multiple rows with measured text/target sizes and rendered-pixel spacing; focus-aware editor scrolling corrects late clipping after resizing, and directional navigation follows wrapped rows.
- Version metadata is v0.3.5, Android code 21 and Windows 0.3.5.21. The source preset contains no release signing credentials. The separate ARM64 APK is test-signed, not signed with the owner's production identity.
- Isolated CI passed 20,449 checks across 40 entrypoints, with documented shutdown exclusions; 17 Python release-tool tests passed. Linux/Xvfb and Windows/Wine startup tests plus APK signature/CRC checks were performed, not physical device or native Windows testing. See `QUALITY_REPORT_v0.3.5_FA.md` and `CHANGELOG_v0.3.5_FA.md`.

## [Historical v0.3.4 refinement, before cards] — project-aware menu UI refinement

- Continued from the corrected v0.3.4 six-car source; **Godot 4.7.2-stable, game version, scene destinations, save schema and full-width Studio are unchanged**. This is a separate refinement, not a replacement for the v0.3.4 archive.
- Kept the Proving Ground graphite/vermilion identity, but simplified the mode selector's nested surfaces and corrected its retired racing/track claims. Solo still opens the depot free-drive scene; LAN still opens the existing lobby.
- Reused bundled OFL Vazirmatn Medium for descriptive Persian body/captions, with Estedad Medium fallback. Estedad remains for headings and buttons; Changa remains for Latin instrument numerals. License and copyright notices are retained.
- On short rendered windows, prioritize mode descriptions and the real actions over optional details, enlarge essential copy/targets within bounded limits, and shed decorative badges on extremely short windows. The layout returns to its desktop state after a resize.
- Opening, cancelling or rapidly reopening menu overlays now cancels the preceding entrance tween, resets visual offsets and preserves immediate focus. Reduced motion has no translation; button micro-interactions keep the existing reduced-motion handling.
- Fixed the accessibility settings scale **readout** above 100% (previously clamped visually even though the preference was correctly applied). No save format or range changed.
- Widened and adapted the existing main-menu settings modal on short rendered windows, with larger controls and scrolling. Below 300 rendered pixels, secondary headings and descriptions are hidden; control accessibility descriptions remain, but physical screen-reader/touch verification is outstanding. Pause settings keeps its existing layout. The original row geometry is restored on resize.
- Added direct regression suites for typography, mode geometry, rapid input, focus, scale, compact settings and the real solo/menu/LAN scene roundtrip. The isolated final gate passed **18,937 checks across 38 entrypoints**, with documented shutdown-error exclusions; 17 release-tool tests and version check also passed. See the accompanying `UI_QA_REPORT.md` for exact evidence and untested device/export limitations.

## [v0.3.4] — core integration and boundary hardening

- Continued from the corrected v0.3.3 six-car source, including the full-width Studio and its button/layout fix. Godot remains **4.7.2-stable**; Android versionCode increases from 19 to **20**, and Windows metadata is **0.3.4.20**.
- Added a shared `ValueSanitizer` for persisted settings and LAN customization: unexpected types and non-finite values fall back per field, without discarding valid neighboring settings. Numeric legacy values, clamping and per-vehicle saves remain supported.
- Hardened LAN transform intake: reject non-finite, singular, reflected or extreme orientation matrices before orthonormalization. Valid rotations still normalize, and the two-packet stall/outlier recovery is retained. The LAN test harness's documented custom port now actually reaches host, client and discovery metadata; shipping port remains 42424.
- Prevent synthetic pedal or analog-steering input received during a blocked state from activating or latching after unblocking. Added direct tests for replay/ghost, controls, modal focus, gauge telemetry, icons and the real vehicle visual/tuning rig.
- Corrected false-green release gates: non-excluded engine errors, import failures, timeouts, empty suites and unmatched filters now fail CI. The legacy test runner delegates to the same gate. Cold font-cache messages require a clean retry; toolkit exclusions are limited to their self-test. Regression tests also check version drift and audit behavior.
- Version synchronization checks current documentation, Android and Windows fields without altering historical changelog entries. The static audit now recognizes intentionally absent resources in negative tests without ignoring positive loads, and reports direct-coverage gaps honestly.
- The two-process `qa/lan_game_e2e.sh` runs the real autoload/loading/LAN-game flow, different vehicles and customizations, actual movement, malformed customization RPC, and disconnect-to-lobby. Loopback is not a physical Wi-Fi/Android test. No Android or Windows binary is included; see `documentation/TESTING.md` for actual results and limits.
- Final gated CI: **35 entrypoints / 18,556 checks**, zero failures, script errors or counted engine errors (31 suites plus four gates; documented exclusions apply). The two new suites passed 140/140 and 44/44; **17 Python release-tool regressions** passed. Static audit: 0 defects, 27 existing path-only scene-UID warnings.



## [v0.3.3] — Studio button and label overlap fix — 2026-12-01

- Edited the existing Studio rather than rebuilding it. Buttons now size to their Persian text, icon, separation and the largest normal/hover/pressed/disabled style padding; reset and header-back use the same rule. Extra scaled gaps keep neighboring buttons and focus borders distinct.
- Reserve actual navigation-row height, keep the dock below the header, and use the existing scroll containers for full access in short windows. When reset opens over a scrolled editor in an especially short window, show a brief per-car reset explanation instead of partial background buttons; cancel restores the editor, scroll and settings.
- Kept the original palette, six-car customization, per-car persistence and guarded reset. The customization core `scripts/vehicle/vehicle_customization.gd` was not modified.
- New button layout regression: **7,962/7,962** checks across 15 simulated size/scale rows (including repeat resize); strengthened responsive suite **7,381/7,381** and workbench **1,605/1,605**. The strengthened responsive test had 38 failures before the correction.
- Gated CI: **33 entrypoints / 18,371 checks**, zero failures, script errors and counted engine errors (29 suites / 18,306 checks plus 65 gate checks; documented exclusions apply). Ten fresh source-rendered screenshots cover normal, animated hover, scroll and reset; they simulate windows, not physical devices. No APK or EXE was built.


## [v0.3.3] — original-palette responsive Studio refinement (previous pass) — 2026-12-01

- Restored the original `UiTheme` graphite/blue-black surfaces, ice-white type, vermilion signal and semantic information colours. Paint and rim presets remain unchanged. Installed four pinned MIT AntiSlop guidance skills in both mirrored skill trees; see `third_party/antislop/`.
- Kept the full-width bottom dock, six-car live preview and per-car save/reset. Navigation splits into two rows, swatches wrap and editor columns stack/scroll when space is tight; explicit RTL focus routes follow the reflow. Exercised controls meet approximately 44 rendered pixels in the tested matrix; this is not a physical-size guarantee.
- Fit the preview to actual mesh bounds and reserve header/dock space. Use a shifted perspective frustum in the Studio so lens framing does not translate the camera eye through the garage floor. Effective-eye and actual rendered-pixel regressions cover the formerly blank compact preview.
- Final gated CI: **32 entrypoints, 9,552 checks, 0 failures, 0 script errors, 0 counted engine errors** (28 suites / 9,487 checks plus 65 gate checks; documented exclusions apply). Responsive suite 6,524/6,524, workbench 1,605/1,605; 21 fresh source-rendered screenshots with capture checks passing. No Android or Windows export was made. Physical-device input, safe areas and GPU performance remain unverified.


## [v0.3.3] — fundamental Custom Studio revision (previous pass) — 2026-12-01

- Replaced the previous right-hand sidebar with a bottom-spanning Studio dock, centred 3D vehicle and dedicated header/navigation; the version label is sourced from `VersionInfo`.
- Built an RTL single-row mode/category rail, circular paint/rim samples, horizontal material/tuning editors, contextual performance ratios and a guarded, full-row reset confirmation.
- Preserved per-car live edits and saving. Linked keyboard focus to the active category and its editor; adapted touch targets and text to rendered-pixel scale and kept editor scrolling.
- Extended the source-rendered capture harness with pointer events at 844×390 / 120% scale and expanded the workbench regression suite to 1,605 checks. Full gated CI passed 3,028 checks over 31 entrypoints with zero failures, script errors or counted engine errors (documented exclusions apply). No APK or EXE was built for this revision.
- Version stays v0.3.3 / Android code 19; later six-car, landscape, rail, map and LAN work remains intact. See `documentation/TESTING.md` and `documentation/CUSTOMIZATION_REDESIGN.md` for current evidence and device-test limitations.

## [v0.3.3] — previous customization workbench (superseded) — 2026-12-01

The owner clarified that the game stays **v0.3.3**. This is the current six-car source with all later rail, landscape, depot and LAN changes preserved. The v0.4.x headings below record past delivery labels and are retained as history rather than used as the current game version. Android versionCode remains 19 to avoid decreasing it.

- Rebalanced the showroom: the physical right-hand workbench no longer covers the live vehicle, and camera framing accounts for safe insets.
- Rebuilt the RTL appearance/tuning workbench with larger, named colour swatches, grouped choices, stock-relative tuning indicators, live speed/force and vehicle-specific automatic saving.
- Added a guarded factory reset with an explicit confirmation and Escape/back cancellation. Compact/high-scale editor content scrolls; navigation and reset stay pinned. Interactive targets adapt to rendered pixel scale; the exercised phone-sized window has roughly 40 px or larger targets, without claiming physical-device validation.
- Adapted two MIT components (`StatefulButton`, `IconValueDisplay`) to K2's existing theme; kept the project's native segmented control. Source attribution and licence: `third_party/godot-reusable-ui-components/`.
- Construct the workbench lazily on first open, so hidden editors do not inflate the normal showroom.
- Added `tests/test_customization_workbench.gd` and a reproducible, isolated-user source capture harness `qa/capture_customization.gd`. No Android or Windows export was requested or produced for this pass.
- Final gated CI: 31 entrypoints, 2,184 checks, 0 failures, 0 script errors, 0 counted engine errors; CI exclusions are documented in `documentation/TESTING.md`. The existing performance baseline was retained.


## [v0.4.1] — six-vehicle landscape refresh — 2026-12-01 (round 7)

Version **v0.4.1**, Android `versionCode` **19**. Refreshes the v0.4.0 baseline without changing the depot/LAN scope: the shipped fleet is six vehicles, the Android UI is landscape-only, and rail movement is separate from vehicle selection.

### Changed
- **The vehicle rail no longer selects by scrolling.** Touch drag, mouse wheel, and arrow keys move the visual strip only. A deliberate card tap or focused-card activation changes the chosen vehicle. Edge-clamped stepping is based on the card nearest the rail midpoint so the first step works at the start edge and still advances one position.
- **Android is locked to landscape.** `project.godot` declares the handheld orientation, and `MainMenu.compute_layout_mode()` always returns `LANDSCAPE`; square and portrait ratios do not switch the menu into alternate compositions.
- **The showroom camera is constrained to the measured garage clear volume.** Camera position is clamped to the radial/room limits and floor/ceiling range while retaining the wider garage framing.
- **Release metadata is synchronized.** Android name/code are `v0.4.1` / `19`; Windows file and product versions are `0.4.1.19`.

### Removed
- Removed the retired seventh vehicle and its concrete rig/controller, physics/showcase/visual scenes, carpack/audio/loading/card/thumb assets, custom atlas-rim tint path, preview slot, and dedicated integration test. The catalog, vehicle scene set, previews, QA IDs, and engine audio arrays now agree on six vehicles.

### Verification
- Import completed: Godot 4.7.2, exit 0, no import errors.
- `bash qa/ci.sh --gates --json=reports/ci_summary_v0.4.1.json`: **30 entrypoints / 1,421 checks / 0 failures / 0 script errors / 0 counted engine errors** (26 suites / 1,356 checks plus 65 gate checks; see the exclusions below).
- `test_vehicle_rail.gd` 68/68; `test_layout_modes.gd` 16/16; `test_showroom_camera_bounds.gd` 194/194; `test_vehicle_catalog_integrity.gd` 50/50.
- `qa/vehicle_rig_audit.gd -- --all`: six vehicles, zero findings, zero captured engine errors.
- `qa/drive_feel_probe.gd -- --all`: six vehicles, zero captured engine errors.
- `python3 tools/sync_version.py --check`: OK.
- A fresh extraction of the source bundle passed version synchronization and the 50-check catalog test. Its cold first import exited 0 but logged four missing-cache messages for `Estedad-Medium.ttf`; a second import exited 0 with no raw error lines.

### Release artifacts and remaining blockers

- Android test build `k2-v0.4.1-arm64-debug.apk`: **113,760,895 bytes**; SHA-256 `ff36a2ea3308241e992e4cc67033d97fde6784283eb19b7acec18e10da22de0d`. Package `org.saipa.drivingtemplate`, `v0.4.1` / code 19, arm64-v8a, min/target API 24/36. The APK is **debuggable and signed with an Android debug key**; APK v2 and v3 signatures and ZIP alignment verify. This is **not** a release-signed APK. A release build remains blocked until the owner configures the appropriate release keystore and credentials. Installing over an existing app signed with a different key will fail.
- Windows x64 `kilometer2_windows_x64_v0.4.1.zip`: **115,715,534 bytes**; SHA-256 `ae2ec6bfce7bbfafae38a1436107c2cfeb72ebe6d842c0dadbd46967205c4dea`. ZIP integrity and hashes of the EXE/PCK pair were checked; the executable is PE32+ x86-64, with file/product version `0.4.1.19`, and is **not digitally signed**. A Linux headless launch of the exported PCK exited successfully; the Windows executable was not run on a Windows machine.
- Both platform exports were rebuilt after removal of the retired Shahin carpack and loading plates; neither APK entry names nor the Windows PCK export file list contains `shahin`. The six-card screenshot sheet was refreshed. Historical reports/videos may still show the retired car, and are marked as historical.
- The project preset no longer contains the build machine's absolute debug-keystore path; developers configure their own debug or release signing locally. The independently packaged source ZIP and its SHA-256 are listed in the external delivery `SHA256SUMS.txt` rather than embedded in the ZIP itself.
- The v0.4.1 landscape screenshots and 5.3-second rail clip were recaptured under Xvfb; the capture environment logged missing ALSA audio/dummy fallback, and the screenshot script reported ObjectDB/resources-in-use shutdown messages. CI's engine-error count excludes the known shutdown messages and the toolkit's intentional harness errors. Physical Android and Windows runtime tests remain outstanding.


## [v0.4.0] — vehicle picker rebuilt from scratch — 2026-12-01 (round 6)

### Fixed — the three defects the owner reported on a real phone
- **A finger drag never scrolled the strip; every swipe counted as a click.** The old picker was a
  `ScrollContainer` holding `Button` cards, and a `Button` stops pointer events
  (`MOUSE_FILTER_STOP`), so the drag never reached the scroll container and the release was read as
  `pressed`. Scrolling now lives in a dedicated `VehicleCarousel` control that owns the pointer; the
  cards are pictures (`MOUSE_FILTER_IGNORE`). A 16 px deadzone keeps a slightly-moving tap a tap, and
  a real drag glides with the flick velocity and settles on the nearest car — swipe-to-choose.
- **Cards vanished abruptly near the edges.** The per-card alpha ramp (`ui_rail_fade.gdshaderinc`,
  `fade_w = 40`) was recomputed on every scroll and selection change, so a card crossing the boundary
  jumped to zero opacity. Card alpha is now never touched: two overlays
  (`ui_edge_fade.gdshader`) dissolve the strip into the colour of the slab it stands on. Both files of
  the old mask shader are deleted.
- **The two corner arrow buttons are gone** (`_make_rail_arrow`, `_rail_prev`, `_rail_next`,
  `RAIL_ARROW_W`, the `‹`/`›` glyphs and the 80 px of strip width they ate). Wheel, arrow keys and
  gamepad step the selection instead, and a segmented `VehicleRailProgress` bar shows how many cars
  there are and where the player is.

### Added
- `scripts/ui/vehicle_carousel.gd` — the strip: touch/mouse/wheel/keyboard input, deadzone, momentum,
  exponential settle (no tween per frame, so a resize can never fight an animation), RTL geometry in
  one place, `card_tapped` / `card_centered` / `step_requested` / `card_hovered` signals, and a
  `feed_event()` entry point so the tests and the video capture drive it with real `ScreenTouch` /
  `ScreenDrag` events.
- `scripts/ui/vehicle_rail_progress.gd` — one segment per car, the selected one vermilion.
- `assets/shaders/ui_edge_fade.gdshader` — panel-coloured edge dissolve (`flip` for the far side).
- `docs/RAIL_REDESIGN_FA.md` — Persian root-cause analysis, the new architecture and the test matrix.

### Changed
- The picker stands on its own rounded slab (`VehicleRailPanel`, `#141B25`) instead of floating over
  the dock, which is what makes the edge dissolve possible at all.
- Short-screen typography now uses rendered-pixel scale (`window_height / logical_viewport_height`),
  not logical canvas height alone. On 844×390, the 1558×720 logical canvas used to leave a ~6 px spec
  line; it is now hidden and the car name keeps a readable 12 px band. The adjacent stats panel still
  shows the numbers.
- Cards still select on activation from the accessibility layer or from code (`pressed`), so screen
  readers and keyboard players keep the old behaviour.
- `tests/test_vehicle_rail.gd`: 33 → 61 checks, including rendered-pixel scale regressions for 844×390;
  `test_layout_modes.gd` moved to `_carousel`; `qa/capture_videos.gd` records a finger drag instead of an arrow click.
- Version bumped to **`v0.4.0`, Android `versionCode` 18** (`tools/sync_version.py`).

### Verified
- `bash qa/ci.sh --gates --json=reports/ci_summary_run_2026-12-01i.json` — 29 entrypoints (25 suites + perf/soak/LAN/smoke), **1,293 checks, 0 failures**.
- `test_vehicle_rail.gd` 61/61; `test_layout_modes.gd` 18/18.
- `qa/capture_rail.gd` re-rendered at 1280×720, 1600×900, 844×390 and 720×1280 (rest + scrolled); at 844×390 the spec line is hidden by rendered-pixel scaling.
- `qa/capture_uiux.gd` captured the menu at desktop, landscape-phone and portrait sizes; the rail motion clip contains 106 frames (`reports/videos/01_garage_rail.mp4`).

### Release artifacts
- Android arm64 APK `k2-v0.4.0-arm64-release.apk` — 116,414,339 bytes, versionCode 18, signed and verified with APK v2/v3.
- Windows x64 ZIP `kilometer2_windows_x64_v0.4.0.zip` — 120,113,378 bytes; PE32+ GUI executable + PCK + Persian run instructions.
- Source ZIP `kilometer2_source_v0.4.0_2026-12-01.zip` — generated caches and binary exports excluded.

## [Unreleased] — Windows build added to the delivery package — 2026-12-01 (round 6)

### Added
- **`windows/kilometer2_windows_x64_v0.3.3.zip`** (120,105,681 bytes,
  SHA-256 `a86f886dc5005d294913a85483cce668ebe0b8c258fc696dd28c498c99ec0ca9`) containing
  `Kilometer2.exe` (PE32+ GUI x86-64, 105 MB) + `Kilometer2.pck` (86 MB) + a Persian `README_FA.txt`.
  Exported with the stock Godot 4.7.2 `windows_release_x86_64` template from the unchanged
  "Windows Desktop" preset (`embed_pck=false`, Compatibility renderer), so it ships as the standard
  exe + pck pair.
- **`DOWNLOAD_LINKS_FA.md`** in the delivery package: direct Drive links for the APK, the Windows zip,
  the source zip and the round-4 report — the heavy binaries live in Drive, the folder keeps only
  small, durable files plus this index.

### Notes
- Windows icon/version metadata is not embedded in the exe: `application/modify_resources` needs
  `rcedit`, which is a Windows-only helper. Re-export once on Windows, or point the editor setting
  `export/windows/rcedit` at a working rcedit, to get the custom icon.
- The round-5 Android APK and source zip are retained here as historical records; they are superseded by the v0.4.0 release artifacts listed above.

## [Unreleased] — Android build added to the delivery folder — 2026-12-01 (round 5)

### Added
- **`android/k2-v0.3.3-arm64-release.apk`** in the delivery package — `org.saipa.drivingtemplate`,
  versionName `v0.3.3`, versionCode `17`, arm64-v8a only, minSdk 24 / targetSdk 36, 116,405,883 bytes,
  SHA-256 `485564100531a161b54b97c13c92e8e4b3753a4f5fae9820f90e98787a084f40`. It is exported with the
  stock Godot 4.7.2 release template (`gradle_build/use_gradle_build=false`), zipaligned and signed
  with the standard debug key so it installs straight on a phone; publishing to Google Play still needs
  the owner's own release keystore (the preset's `keystore/release` stays empty, the project file is
  unchanged) and an AAB.
- **Build recipe written down** (`README_FA.md` → خروجی اندروید): Godot 4.7.2 + matching export
  templates, Android SDK build-tools 34.0.0 / platform android-34, JDK 21, the three editor settings
  (Android SDK path, Java SDK path, debug keystore) and the two export commands.

### Verified
- `qa/smoke_boot.gd` on the re-imported project: `driving_scene_boots_cleanly`, `vehicle_spawned`,
  `track_present`, `hud_bound` — all pass.
- Inside the APK: `assets/assets/shaders/ui_card_art.gdshader`, `ui_rail_fade.gdshader{inc}` and
  `scripts/ui/main_menu.gdc`, so the shipped build contains the round-4 rail design.

## [Unreleased] — Rail cards rebuilt as full-bleed art — 2026-12-01 (round 4)

Owner feedback on the car rail: the black strip between the card picture and the caption looked
bad, the square corners were ugly, and the cards were being sliced off at the ends of the rail.
The card is now one piece of art instead of "photo + text band".

### Changed
- **The card is the picture (`scripts/ui/main_menu.gd`, `assets/shaders/ui_card_art.gdshader`)** —
  the art fills the whole card and the name and the spec line are printed on its darkened lower
  third, so there is no caption strip and no seam to see. The old `ThumbScrim` node and the
  `RAIL_TEXT_BAND` constant are gone.
- **Rounded corners are drawn, not clipped** — the card shape comes from an anti-aliased rounded-rect
  SDF in the art shader (`CARD_RADIUS = 18`), because `clip_contents` can only ever cut a rectangle.
  One `CardFrame` panel draws the single outline for all four states (idle hairline, hover, keyboard
  focus, selected vermilion + glow), so the four can never disagree again.
- **Card art is cover-fitted in the shader** — the 800×500 render is cropped to the card's aspect
  (`art_zoom`, `art_offset`) instead of being stretched by the `TextureRect`, and the render is
  nudged up 5 % so the caption sits under the car and not on it. The art node is a `ColorRect` with a
  `sampler2D` uniform: its `UV` is guaranteed 0..1, which the old `TextureRect` + `STRETCH_KEEP_ASPECT_COVERED`
  combination did not give us (that combination is what silently produced an empty card).
- **Soft fade at both ends of the rail (`assets/shaders/ui_rail_fade.gdshader{,inc}`)** — the rail's
  canvas-space limits are pushed into every card; art, outline, pills and labels dissolve over
  `RAIL_FADE_W = 40 px` where the card leaves the rail instead of ending on a hard cut. Only the side
  a card actually sticks out of is faded, so the first card (flush with the right end) keeps its crisp
  rounded edge. Note for future work: in this project's Compatibility renderer the fragment stage
  hands `VERTEX` over in **canvas** space, not node-local space — position work must use `VERTEX`
  directly, shape work must use `UV * rect_size`.
- **Cards scale their type with the card** — caption 17/19 px and spec 12 px on a desktop card, down to
  12/14 and 9 px on a 390 px tall screen, with the label boxes solved from the card height, so the
  caption no longer spills out of small cards. The number and "انتخاب‌شده" pills are placed absolutely
  from the card width (anchored offsets are mirrored in this RTL tree and could push a pill half
  outside a narrow card).
- **Geometry** — `RAIL_VISIBLE_CARDS = 3.7`, card width 148/164…268 px, height 0.72 × width (104 px
  floor), so the card's aspect is close to the render's instead of a 4:3 box under a 8:5 photo.

### Verified
- `tests/test_vehicle_rail.gd` → **33 checks, 0 failed** (4 new: rounded corners on every card,
  clipped cards fade, cards inside the rail stay crisp, captions/pills/outline use the same fade).
- `qa/capture_rail.gd` re-captured at 1280×720, 1600×900, 844×390 and 720×1280 (straight and scrolled).

## [Unreleased] — Shahin clean-up, in-engine rail cards, art-derived map colliders — 2026-12-01

Reacting to three owner reports: the Shahin "drives badly and is not clean", the car picker
"must not be a grid and must be a horizontal rail — and the pictures must not be sourced
photos, they must be renders made by the game itself", and the map "has walls where it
shouldn't and none where it should".

### Fixed
- **Shahin wheels disappeared beyond 12 m (`scripts/vehicle/shahin_visual_model.gd`)** — the LOD
  implementation keyed on the node *name* (`begins_with("body")`) and therefore distance-culled
  the **wheels** at tier 0 while the enclosed cabin it meant to cull could not be culled at all
  (one `MeshInstance3D`, ten surfaces, per-node culling). The body is now split by surface role at
  load into `Body` (six exterior surfaces) and `Interior` (four enclosed surfaces), and only the
  interior is culled (12 m tier 0 / 22 m tier 1 / never tier 2). The shell and all four wheels are
  always drawn, and shadow casting is decided per role instead of "everything casts".
- **LAN replicas posed every car with the carpack's left-wheel flip (`scripts/multiplayer/lan_game.gd`)**
  — the replica path hard-coded `Basis(UP, PI)` for left wheels, which is correct for the shared
  carpack wheel GLB and *wrong* for the Shahin, whose per-corner orientation is baked into the art;
  on the other screen its left wheels turned inwards. Wheel posing now has exactly one
  implementation, `SaipaVehicleController.pose_visual_wheel()` + `VehicleVisualModel.wheel_mirror_left()`,
  used by both the local physics path and the LAN path.
- **Two implementations of the same wheel-pose code (`scripts/vehicle/saipa_vehicle_controller.gd`)** —
  `wheels_in_visual_rig` no longer branches the pose code: the rig answers `wheel_pivots()` and the
  controller falls back to `VisualWheels/VisWheel<slot>`; the flag became derived state for tooling.
  The two magic suspension clamps (`0.0932` / `0.0868`, tuned on the Saipa rig and applied to every
  car) are exported per-vehicle settings. Missing pivots now report an error instead of `assert`-ing
  the game down. Dead code removed (`ShahinVisualModel.set_wheel_pose`/`advance`/`_mounts_rest`/
  `_spin_angle`), and `update_cockpit_Telemetry` → `update_cockpit_telemetry`.
- **The map was drawn twice (`scripts/map/depot_map.gd`)** — `depot_map.tscn` already instances the
  merged GLB as `MapModel/DepotArt`, and `_load_map()` instantiated it *again* as
  `MapModel/DepotMapArt`: 510,612 triangles and 122 draw calls instead of 255,306 and 61, with
  z-fighting on every coplanar surface and the shadow-pruning pass only reaching the invisible
  copy. The scene's instance is now reused (255,306 tris, 61 draw calls, shadows pruned).
- **Map collision was a flat 4 m wall over a hand survey (`assets/map/obstacles.json` → `obstacles_v2.json`,
  `tools/map_survey.gd`)** — every one of the 832 footprints was extruded to a constant 4 m, so a
  20 cm kerb became an invisible wall, footprints with nothing above the yard (overhead pipes, roof
  edges) became invisible walls in open space, and anything the survey missed was drive-through.
  Measured: 37,261 m² of collider area against 17,392 m² of actual wall-like art — **more than half
  the map's collision was invisible wall**. Collision is now derived from the art's vertical triangles
  in 1 m cells (highest point per cell, overhead geometry ignored), merged into 3,687 maximal
  rectangles with **per-box heights** (44,244 tris in one `ConcavePolygonShape3D`), with the legacy
  survey kept only as a fallback.

### Changed
- **Garage car picker is now a horizontal rail of card art (`scripts/ui/main_menu.gd`)** — the
  6-column grid (3×2 in portrait) is gone. One `ScrollContainer` + `HBoxContainer` strip of cards,
  each showing an **in-engine render of that car in the menu’s own showroom**
  (`assets/ui/vehicle_cards/card_<slug>.webp`, 800×500, baked by `tools/capture_vehicle_cards.gd`)
  with the Persian name and its real top speed / mass, an order badge, a "انتخابشده" pill on the
  active card and an accent border. The rail pans with the mouse wheel, a touch drag, the flanking
  arrows (RTL: left arrow = next car) and keyboard focus; the selected card is scrolled into view and
  the card height follows the space the screen can spare (verified at 1600×900, 1280×720, 844×390 and
  720×1280).
- **Rail card art is rendered in Blender, from the game's own meshes (`tools/render_car_cards.sh`)** —
  the seven sourced photographs that briefly shipped in `assets/ui/vehicle_photos/` are deleted along
  with the photo-credit line in the «درباره» panel. The cards are now Cycles studio renders of each
  car's real GLB (body, wheels, glass and interior assembled by the vehicle's own `*_showcase.tscn`):
  four soft area lights plus a ceiling strip, a gradient environment for paint reflections, an 85 mm
  lens and a 3/4 front view, rendered at 1600×1000 and downscaled to the 800×500 card as lossy WebP
  (q90, ~60 KB/card, 424 KB for all seven) so the set fits inside the APK. The pipeline is four
  replaceable steps — Godot GLB export (`tools/export_car_glb.gd`), stripping the `KHR_node_visibility`
  extension Blender 4.3 refuses (`tools/blender/strip_glb_ext.py`), the render itself
  (`tools/blender/render_car_cards.py`), and the downscale — with the earlier in-engine capture
  (`tools/capture_vehicle_cards.gd`) kept as the no-Blender fallback. `CardArt` keeps the baked
  `vehicle_thumbs` crop as a last resort for ids added without a render.
- **Audit/QA tooling** — new `qa/vehicle_rig_audit.gd` (9-point rig audit, 7 cars), `qa/drive_feel_probe.gd`
  (0-100, vmax, braking, steering, rollover per car), `qa/map_collider_audit.gd`, `tools/map_survey.gd`,
  `qa/capture_rail.gd`, `qa/capture_map.gd`, `qa/capture_collider_overlay.gd`, and `tests/test_vehicle_rail.gd`
  (29 checks). `docs/DEV_TOOLING.md` §12 documents all of them, including the two audit-design
  mistakes worth remembering (absolute wheel yaw is meaningless; Z is the wheel's spin axis, not its
  steering axis).

### Testing
- **29 entrypoints / 1,256 checks / 0 failures / 0 engine errors** (`bash qa/ci.sh --gates`);
  Shahin suite 93 → 102 checks, map suite 41 → 45, new rail suite 29. `--import` 0 errors,
  `perf_gate` green, `qa/vehicle_rig_audit.gd --all` 7 cars 0 failures.

## [v0.3.3] — 7th Car (Saipa Shahin) & «MAP V3» Depot Map — 2026-11-30

Version **v0.3.3**, Android versionCode **17**. Adds the seventh vehicle **Saipa Shahin** to the catalog with its own visual rig and engine-audio slot, wholesale-replaces the retired desert circuit with the **«MAP V3» industrial depot** free-drive map, and hardens the LAN loading-screen teardown path (built on the v0.3.2 base; v0.4 was never released as an APK, so code 17 is used here).

### Added
- **Saipa Shahin (`veh_06_shahin`)** — 2022 sedan: catalog entry (1,100 kg, 2.7646 m wheelbase, 0.3173 m wheel radius, 180 km/h, 3,100 N default force), `veh_06_shahin_{vehicle,showcase,visual}.tscn`, `shahin_visual_model.gd` (clearcoat body, steered/spinning wheel pivots on the shared `VehicleVisualModel` base), `shahin_vehicle_controller.gd` (visual-wheel binding + hull-footprint contact shadow), 7th `engine_shahin.ogg` slot with per-slot pitch/sub-gain, loading plates `plate_shahin{,_portrait}.png`, and `documentation/VEHICLE_VEH_06_SHAHIN.md`. `test_shahin_integration` (93 checks).
- **«MAP V3» industrial depot (`scenes/map/depot_map.tscn`, `scripts/map/depot_map.gd`)** — 446 × 398 m walled yard (hangars, oil tanks, containers, pipes) imported as one merged mobile GLB (61 draw calls, 255,306 tris, 19.0 MB) with 832 offline-surveyed collision boxes baked into a single concave shape and spawn/ground from `tools/map_survey/`. Free driving: lap clock, sector gates and start-lights countdown are retired with the circuit. `test_depot_map` (41 checks) + `test_depot_drive` (10).
- **QA toolkit** — `qa/ci.sh`, `qa/doctor.sh`, `qa/lan_debug.sh`, `qa/{smoke_boot,soak,perf_gate,lan_probe}.gd`, `tests/test_qa_toolkit.gd`, `.github/workflows/k2-gate.yml`, `docs/DEV_TOOLING.md` and the `kilometer2-debugging-and-dev-tooling` skill (both mirrors).
- **Map loading plate** — new `tools/capture_map_plate.gd` regenerates `assets/ui/loading/plate_map.png` as an in-engine depot aerial with baked dark headroom for the white KILOMETER logotype (the v0.3.2 plate depicted the now-retired desert circuit).

### Changed
- **Bottom car-selector strip shows the car, not just text (`scripts/ui/main_menu.gd`)** — every `VehicleThumb` tile now previews the vehicle with a baked crop of its loading plate (`assets/ui/vehicle_thumbs/thumb_<slug>.png`, edge-detected from `assets/ui/loading/plate_<slug>.png`) above the Persian caption, instead of a text-only chip; missing images degrade to an empty tile, and the adaptive caption fit (full name → short name → index) is kept.
- **Driving scenes** — `main_driving_template.tscn` and `lan_game.tscn` instance `depot_map.tscn` instead of `test_track.tscn`; `lan_game.gd` binds `DepotMap`; HUD/menu/telemetry copy updated for free driving (no lap chip, no start lights, no per-tick map telemetry).
- **Version** — `scripts/ui/version_info.gd` BASE `v0.3.3` / CODE `17` (single source of truth; `python3 tools/sync_version.py` synced into `export_presets.cfg`, file/product version `0.3.3.17`).

### Fixed
- **Shahin visual wheels sat ~1.6 m off the body (`scripts/vehicle/saipa_vehicle_controller.gd`)** — `_sync_visual_wheels()` assigned the body-space wheel target straight to `Spin_<slot>`, whose parent `Steer_<slot>` already carries the GLB-authored mount, so the mount offset was counted twice. The target is now converted into the pivot's parent space, and the shared-GLB left-side `PI` flip is skipped for in-rig wheels (Shahin bakes each corner's orientation into the mesh — FR/RR carry a 180° Y). Measured worst-case wheel error **1.608 m → 0.004 m** on the depot map; regression-checked by `visual_wheels_sit_on_glb_mounts`.
- **Shahin rim presets were a silent no-op** — tyre, alloy and caliper share one atlas (`Wheel_Alloy_Rubber_Brakes`), so a material-level recolour would paint the rubber too. New atlas tint path (`VehicleCustomization._apply_atlas_rim_preset`) duplicates the wheel material once per instance and multiplies **only the atlas's bright alloy pixels** (luma > 105; rubber ≈ 22, alloy ≈ 177) in a private copy of the texture — the imported atlas is never mutated, and the factory preset restores it. `has_tunable_rims("veh_06_shahin")` now reports true, while the garage hides the rim section for cars that genuinely cannot be recoloured instead of showing dead controls.
- **LAN teardown during scene load (`scripts/multiplayer/lan_game.gd`)** — `_ready()` early-returns when the session is not active (peer already closed while the loading screen was still mounting the scene), and `_is_partner()` ignores sender `0`/a null peer; previously that window raised `get_unique_id() on a null object` engine errors on both v0.3.2 and v0.4. `qa/lan_probe.gd` now drains `SceneTransition.is_busy()` before quitting, eliminating the flaky exit-124 while a threaded load is in flight.

### Removed
- Desert circuit, wholesale: `assets/track/`, `scenes/track/`, `scripts/track/desert_circuit.gd`, `tools/track_survey/`, `tests/test_desert_circuit.gd`, `tests/test_track_drive.gd`, `documentation/DESERT_CIRCUIT.md`, and the dead `tools/capture_map.gd` (all superseded by the depot map).

### Testing
- **24 suites / 1,146 checks / 0 failures** (`bash qa/run_tests.sh`), CI gates 28 entrypoints / 1,211 checks / 0 failures (`bash qa/ci.sh --gates`, incl. perf/soak/smoke/lan_probe), `--import` 0 errors, `qa/lan_debug.sh --mode=enet` green, `sync_version.py --check` OK.

## [v0.3.2] — Blender Cycles Loading Plates & LAN Reliability — 2026-11-28

Version **v0.3.2**, Android versionCode **16**. Replaces all 15 loading screen plates with freshly rendered Blender Cycles studio & desert-circuit artwork and resolves LAN ENet connectivity and disconnect stability issues:

### New Blender Cycles Loading-Screen Renders
- Re-rendered all **15 loading screen plates** in `assets/ui/loading/` (`plate_intro`, `plate_intro_portrait`, `plate_map`, plus landscape & portrait variants for all 6 vehicles) in Blender 4.3.2 Cycles with new, distinct camera angles, studio clearcoat reflections, vermilion brand rim lighting, and clean dark headroom for the white `KILOMETER` logotype.
- Imported every vehicle body and all 4 wheels using exact Godot-to-Blender `*_showcase.tscn` transforms (`(x, -z, y)` with `180°` Z rotation on left wheels) and visually verified every plate for zero detached parts, zero fender clipping, and flush tire-to-floor contact (fixing the Pride front-wheel misalignment and lamp cover transparency on Quick & Pride 132).
- Replaced the flat top-down map plate with a cinematic golden-hour oblique aerial render of the desert circuit with seamless black asphalt PBR, red/white kerbs, Start/Finish gantry, and two racing cars.

### LAN Multiplayer Stability & Connectivity Fixes
- **Eliminated Godot 4.7 ENet C++ `SIGSEGV` crash on disconnect (`scripts/multiplayer/lan_session.gd`):** Deferred peer teardown (`_close_deferred_safe()` + `_release_peer_deferred()`) when triggered from ENet callbacks (`_on_server_disconnected`, `_on_peer_disconnected`, `_on_connection_failed`).
- **Prevented Android scene-load ENet timeouts (`scripts/multiplayer/lan_session.gd`):** Raised ENet peer timeout (`15s` min / `30s` max) immediately on connect (`_relax_enet_timeouts()`) and bumped `CONNECT_TIMEOUT_SEC` to `15.0s`.
- **Eliminated async `LanGame` RPC flood (`scripts/multiplayer/lan_game.gd`):** Gated 30 Hz `_sync_state` streaming on `_partner_acked or _remote_car != null`.
- **Hardened Wi-Fi / Android Hotspot discovery & IP selection (`scripts/multiplayer/lan_session.gd`):** Filtered Wi-Fi Direct `p2p`, `vbox`, `vmware`, `wsl`, `hyper-v`, `tailscale`, `br-`, `epdg`, and `ims` adapters; merged `IP.get_local_addresses()` private IPv4s for Android 12+ hotspots; added `0.0.0.0` → `*` dual-stack server bind fallback; stripped `http://` & `:42424` in `normalize_ip()`; included `.1` in `/24` sweep; ignored delayed self-announcements after cancel.
- Expanded `tests/test_lan_discovery.gd` to **25/25** checks and verified full 2-process live ENet `LanLobby → LanGame → sync → disconnect → LanLobby` roundtrip.

## [v0.3.1] — Garage Customization, Mode Selection, Asphalt Road & Performance — 2026-11-28

Version **v0.3.1**, Android versionCode **15**. Major feature, visual-fidelity, performance, and repository-efficiency release: adds the Unified Garage & per-vehicle customization/tuning system (with LAN sync), redesigns the Play Mode Selection flow (Solo / LAN), upgrades the main desert road with a seamless black asphalt PBR material and zero-FPS-drop shadows/reflections, cuts source size by **42.6%** without removing any files or features, and adds an AI-agent repository index + 4 Godot 4.7 optimization skills.

### Added
- **Repository Optimization & AI-Agent Ergonomics (`PROJECT_INDEX.md`, `AGENTS.md`, `assets/`):**
  - Reduced repository size from **91.04 MB → 52.24 MB (-42.6%, -38.80 MB)** with **zero file deletions** by re-encoding opaque embedded GLB diffuse images (-15.39 MB across 13 GLBs; geometry, UVs, normals, and materials untouched) and high-quality optimizing 127 standalone PNGs (-23.40 MB; normal/roughness maps kept lossless).
  - Added [`PROJECT_INDEX.md`](PROJECT_INDEX.md) and refreshed [`AGENTS.md`](AGENTS.md) with a fast AI-agent lookup map of every autoload, scene, script, public API, signal, invariant, skill (30 total), and test suite.
- **Godot 4.7 Optimization Skills (`.agents/skills/`):** Added four project-tailored performance skills: `godot-gl-compatibility-optimization`, `godot-shadows-and-reflections-budget`, `godot-gdscript-hotpath-optimization`, and `godot-road-and-environment-materials`.
- **Seamless Black Asphalt Main Road (`assets/track/textures/road_asphalt_*.{jpg,png}`, `scripts/track/desert_circuit.gd`):** Processed the uploaded road texture into a seamlessly tileable `1024²` VRAM-compressed albedo + `512²` normal & roughness maps with mipmaps and anisotropic filtering, mapped via load-time planar world-scale XZ UVs (`3.8 m` tile, single texture tap per pixel).
- **Zero-FPS-Drop Shadows, Reflections & Performance (`scenes/track/test_track.tscn`, `scripts/track/desert_circuit.gd`, `scripts/vehicle/saipa_visual_model.gd`, `scripts/vehicle/saipa_vehicle_controller.gd`):**
  - Baked-once Sky IBL reflections (`Sky.RADIANCE_SIZE_128`, `AMBIENT_SOURCE_SKY`, `REFLECTION_SOURCE_SKY`) and automotive `clearcoat` on glossy/metallic vehicle paint (automatically off on matte finishes).
  - 2-triangle statically-cached underbody `ContactShadow` under every drivable vehicle (grounds cars even on Tier 0 Mobile Fast when directional shadows are off).
  - Pruned `cast_shadow` on the `24,200`-tri desert floor and `2,136`-tri road deck (~95% fewer directional shadow-pass triangles per frame + zero self-shadow acne), and tightened directional sun angle + shadow bias/split tuning.
  - Optimized `DesertCircuit.update_telemetry()` with SoA `PackedFloat32Array` caches and spatial-coherence window search (~`5.3 µs/tick`, eliminating 3× per-tick Dictionary full-track scans).
- **Play Mode Selection Overlay (`scripts/ui/main_menu.gd`):** Removed the standalone LAN button from the main menu dock and added a motorsport two-card **«انتخاب حالت بازی»** modal (side-by-side on landscape/desktop, stacked on portrait) triggered by «شروع رانندگی» offering **«رانندگی تک‌نفره»** (vermilion accent card → loading screen → solo driving) and **«چندنفره شبکه‌ای (LAN)»** (cyan accent card → LAN multiplayer lobby), complete with an active vehicle status pill, mode feature highlights, and interactive focus/hover card borders.
- **Unified Garage Submenu (`scripts/ui/main_menu.gd`):** Decluttered the main menu bottom dock by moving the 6-vehicle selector strip out of the main screen into a dedicated **«گاراژ و خودروها»** submenu (`GarageButton`) over the live 3D showroom turntable, with two tabs: **«انتخاب خودرو»** (6 vehicles + quick customize/confirm actions) and **«شخصی‌سازی»** (live appearance & performance tuning).
- **Per-Vehicle Customization System (`scripts/vehicle/vehicle_customization.gd`, `scripts/ui/vehicle_customization_panel.gd`):**
  - Appearance: 12 body paint presets (factory + 11 colors), 4 finishes (gloss, metallic, matte, chrome), 5 window tint levels across all 6 vehicles, 8 wheel rim colors (targeted cleanly per vehicle rim mesh without tinting tires), and 4 ride-height/stance levels (slammed to off-road).
  - Performance tuning: engine stage (up to +30% force / +18% top speed), brakes, suspension stiffness/damping/anti-roll, and tire grip — live-updating showroom spec bars and Jolt vehicle physics in driving.
  - Reset-to-factory button and live «شخصی‌سازی‌شده» badge on the main-menu hero card.
- **Persistence & LAN Sync (`scripts/ui/settings_manager.gd`, `scripts/main/main_driving_template.gd`, `scripts/multiplayer/lan_game.gd`):**
  - Saved per vehicle ID under `[vehicle_customization]` in `user://kilometer2_settings.cfg`.
  - Applied automatically in showroom, solo driving (visual + Jolt physics), and LAN multiplayer (reliable `_announce_customization` / `_ack_customization` RPC with strict sanitization, visual-only on kinematic remote replicas).
- **Automated Tests (`tests/test_garage_customization.gd`):** 38 new headless checks covering main-menu decluttering, Garage submenu navigation/focus/Esc handling, live 3D material & stance updates across all 6 vehicles, performance tuning physics application, per-car persistence, responsive landscape/portrait bounds, and LAN RPC hardening.

### Changed
- `scripts/vehicle/saipa_visual_model.gd`: separated cabin window glass from headlight, foglight, and taillight lens glass across all 6 vehicles (including triangle-level splitting of mixed `Body` glass surfaces on IKCO Tara and SAIPA Quick, and crystal-clear polycarbonate lamp covers on Megan, Pride 132, Tara, and Quick), added `apply_customization_appearance()`, and synced secondary trim color/finish with body paint.

### Fixed
- **Samand EF7 & Tara Engine Audio (`assets/audio/engine/engine_samand.ogg`, `engine_tara.ogg`):** Remastered `engine_samand.ogg` (previously 97.7% sub-80 Hz / -53.5 dB above 180 Hz, making Samand EF7 effectively silent on phone and desktop speakers) into a rich 1.7L EF7 16V DOHC 4-cylinder loop (+31.9 dB phone-speaker recovery), and gently EQ-balanced `engine_tara.ogg` so all 6 vehicles match within ±1.2 dB perceived loudness.
- **Pride 132 Rear Taillight Material / UVs (`assets/vehicle/carpack/veh_03_pride_132/veh_03_pride_132_body.glb`):** Repaired 72 corrupted `-9,216,138` vertex UVs on `3D_L` (plus `3D_R.2`, `boot_ok`, and stray corrupted UVs on `veh_05_samand_ef7_body.glb` and `saipa_pride_body.glb`) that had blown up Godot's 16-bit UV quantization on import and caused Pride 132's left rear taillight to render flat dark-grey. Also corrected rear bulb material classification on Pride 132's `3D_L`/`3D_R` so both rear bulbs glow red symmetrically.
- **Window Tint Bleeding Into Headlights/Taillights (All 6 Vehicles):** Fixed window tint customization darkening headlight, foglight, and taillight covers on IKCO Tara, Renault Megan, Pride 132, and SAIPA Quick.

## [v0.3-b2-android-lan] — Android LAN multiplayer fixes (Build 2) — 2026-11-27

Version **v0.3-b2-android-lan**, Android versionCode **14**. Addresses remaining Android LAN discovery, connection, and in-game sync failures reported after build 1.

### Fixed
- `export_presets.cfg`: added Godot 4's built-in boolean permission keys (`permissions/access_network_state=true`, `permissions/access_wifi_state=true`, `permissions/change_wifi_multicast_state=true`) alongside `custom_permissions` so non-Gradle template exports (`gradle_build/use_gradle_build=false`) actually inject those permissions into `AndroidManifest.xml`.
- `scripts/multiplayer/lan_game.gd`:
  - Fixed a scene-load race deadlock where a faster-loading peer spawned the slower peer's car (`_remote_car != null`) and immediately stopped re-sending `_announce_vehicle`, leaving the slower peer with `_remote_car == null` and skipping `_sync_state` indefinitely. Added a reliable `_ack_vehicle` confirmation and decoupled `_sync_state` streaming from `_remote_car != null`.
  - Orthonormalized streamed and interpolated `Transform3D` values to prevent Jolt `Basis` scale drift errors during interpolation.
- `scripts/multiplayer/lan_session.gd`:
  - Added `en.set_bind_ip("0.0.0.0")` in `host_room()` so ENet explicitly binds IPv4 `0.0.0.0:42424` instead of an IPv6 `::` wildcard socket on Android hotspot/tethering interfaces.
  - Increased `MAX_CLIENTS` from `1` to `4` with single-partner lock (`_partner_peer_id` + `refuse_new_connections = true` once paired) so lingering half-open ENet peer slots never block reconnects; raised `CONNECT_TIMEOUT_SEC` to `12.0 s`.
  - Added a batched unicast `/24` subnet sweep (`_begin_sweep` / `_step_sweep`, 32 hosts per `0.1 s`) when no host has been discovered yet, bypassing Android Wi-Fi drivers and routers that drop UDP broadcast packets.
  - Fixed `"lo"` / `"sit"` substring false-positives in `_interface_score()`, added `"*"` bind fallback in `_bind_udp()`, scanned `IP.get_local_addresses()` for private IPv4 targets, and stopped discovery/advertising sockets cleanly in `_open_game()`.
- `scripts/multiplayer/lan_lobby.gd`: added a 2-second IP refresh timer so turning on Wi-Fi or Hotspot while already in the lobby updates `OwnIpLabel` automatically.
- `tests/test_lan_discovery.gd`: added unit check for `_interface_score()` avoiding `"lo"` substring false-positives.

## [v0.3-b1-android-lan] — Android LAN multiplayer fixes — 2026-11-27

Version **v0.3-b1-android-lan**, Android versionCode **13**. Fixes the local LAN multiplayer flow on Android devices (Wi-Fi and mobile hotspot) and aligns project documentation/version metadata with `v0.3`.

### Changed & Synced
- `scripts/ui/version_info.gd`, `export_presets.cfg`, `README.md`, `AGENTS.md`, `documentation/ARCHITECTURE.md`, `tests/test_desert_circuit.gd`, `tests/test_ui_v3_design_system.gd`: bumped version to `v0.3-b1-android-lan` (versionCode `13`) via `tools/sync_version.py` and updated documentation to reflect LAN multiplayer and the current 20 test suites.

### Fixed
- `export_presets.cfg`: added Android `ACCESS_NETWORK_STATE`, `ACCESS_WIFI_STATE`, and `CHANGE_WIFI_MULTICAST_STATE` permissions required for LAN/Wi-Fi discovery and socket reception on Android devices.
- `scripts/multiplayer/lan_session.gd`:
  - `get_local_ip()` / `get_local_ips()` now inspect `IP.get_local_interfaces()` and prioritize Wi-Fi / Hotspot (`wlan`, `ap`, `swlan`) and RFC1918 subnets over cellular (`rmnet`) and VPN (`tun`) interfaces.
  - Resolved UDP port `42425` collision when `host_room()` is called from `lan_lobby.gd` while `start_discovery()` already holds the listener socket; `_advertise` now uses an ephemeral sender port when `_listen` is active while `_listen` answers incoming beacons every `0.1 s`.
  - Added periodic host announcements (`1.0 s`), periodic listener beacons (`1.5 s`), explicit IPv4 `"0.0.0.0"` UDP binds, directed `/24` subnet broadcasts, and `.1` hotspot-gateway unicast probes so discovery works reliably on Android hotspots and keeps hosts from expiring after `4 s`.
  - Added `normalize_ip()` for Persian/Arabic numerals and decimal separators.
- `scripts/ui/scene_transition.gd`: queued scene transitions requested while the 3-second loading dwell is active instead of silently dropping `_open_game()` or disconnect fallbacks.
- `scripts/multiplayer/lan_lobby.gd`: switched `IpField` virtual keyboard from `NUMBER_DECIMAL` to `DEFAULT` (allowing multi-dot IP entry on Android IMEs), normalized Persian digits, refreshed local IP dynamically, and handled Android's `NOTIFICATION_WM_GO_BACK_REQUEST`.
- `scripts/multiplayer/lan_game.gd`: prevented permanent remote-car sync freeze after scene-load timing skew or Wi-Fi packet stalls, switched the remote replica to `FREEZE_MODE_KINEMATIC`, centered spawn slots symmetrically on the 12 m track, and piped track telemetry in LAN mode.

## [v0.2-b2] — map + collision rework, playable — 2026-11-27

The v0.2-b1 drive was rejected on play: invisible walls, a road that pinched to zero width, a
flat floor under a 7 m overpass, and a loading screen that flashed past. v0.2-b2 rebuilds the
drivable surface from the artwork itself and proves it by driving the whole lap with an
autopilot. Version **v0.2-b2**, versionCode 7. Regression: **19 suites / 900 checks /
0 failures** (new suite `tests/test_track_drive.gd`, 16 checks).

### Root causes found (all proven from data, not guessed)
- `centerline.json` carried **30 samples with `half_w = 0`** (34 under 2 m). The width came from
  a distance transform of the *whole* asphalt mask, so wherever the bridge deck or the infield
  tarmac touched the line the ribbon collapsed. That is the invisible wall the player hit.
- The deck was a **single flat plane** at y≈0.36 m while the art carries an overpass at 7.4 m,
  so the ramp was a wall of air and the lane under it a ceiling.
- Collision was **one shape per prism face** (12,360 static shapes) in the first cut of this
  rework, which swamped the broadphase; it is now 42 chunked concave shapes.
- `get_longest_straight_transform()` accepted a 24 m-radius corner as "straight" (it summed
  |Δyaw| over the span), so the camera-lag and RPM suites were staging on the inside of a bend.

### Changed — the map
- `assets/track/surface.json` — re-surveyed lane: elevation tracked sample by sample through the
  overpass (0.36 → 6.76 m, max grade **22 %**, vertical curves at the knees), width clamped to
  the surveyed asphalt (4.1–5.0 m half-width, **zero samples under 4 m**).
- `assets/track/collision.json` — new barrier-aware plan: 973 lane samples, **974 barrier
  prisms** along both edges whose inner face is the ribbon edge, and a 56-segment guard ring at
  the outer sand edge. Prism positions are measured from the art's own kerb/wall triangles at
  0.25 m precision, so the ribbon edge sits 0.45 m inside what the player sees.
- `scripts/track/desert_circuit.gd` — collision and visuals are built from the same plan:
  the ribbon (`DryTrackStaticBody`), the barrier prisms (`CircuitBoundary`, 42 chunked concave
  shapes, two-sided) and a **continuous visible 1 m kerb mesh** (`CircuitBarriers`, ~12k tris).
  Every barrier the car can hit is drawn. `has_collision_plan()`, `barrier_count()` and
  `lane_half_width()` added for tests and tools.
- `get_longest_straight_transform()` rewritten: 10 m steps, rejects any span whose heading
  wanders >3° or whose elevation moves >0.8 m. It now returns the 100 m flat run at s=939.
- `tools/capture_map.gd` — new `ramp` and `bridge` still modes (car staged on the overpass,
  fixed three-quarter camera; `look_at` after `add_child`).

### Changed — loading screen
- **3-second dwell, simulated**: `SceneTransition.DWELL_SECONDS = 3.0` holds the screen for the
  full three seconds regardless of how fast the next scene loads, stepping the progress rule
  (0.45 → 0.82 → 0.94 → 1.0). `LoadingScreen.MIN_SHOW` raised 0.65 → 3.0 s so the module keeps
  the contract when presented directly.
- The 5-lamp countdown no longer runs behind the loading screen (it used to hand the player a
  lap already 1.4 s old). `main_driving_template.gd` exposes `race_ready()`, called once the
  screen is gone; `test_desert_circuit.gd` asserts the contract.

### Changed — tests (expectations updated with comments, never deleted)
- `tests/test_desert_circuit.gd` 30 → 33 checks: 3 s dwell edge test, countdown-after-loading,
  chip assertion now prints the live countdown. Version gate → v0.2-b2 / code 7.
- `tests/test_track_drive.gd` (new, 16 checks): plan sanity (no zero width, ribbon on the
  painted road, real elevation), barrier visibility, and a **full lap driven by a pure-pursuit
  autopilot**: reaches s=967/973 in 55 s, never stopped, never leaves the ribbon (worst 0.00 m),
  climbs to 7.18 m, never sinks through the deck (worst 0.67 m, suspension compression on the
  22 % ramp).
- `tests/support/test_runway.gd` (new): a synthetic 900 m slab 120 m above the circuit. The
  camera-lag, RPM and touch suites need 90–95 km/h and the circuit's longest flat straight is
  100 m, so they stage their own runway. **Their gates are unchanged** (this is the reason the
  runway exists rather than a lowered threshold).

### Fixed
- Barriers could be driven through from one side (one-sided concave shape).
- GDScript `Array` literal indexing crash in the prism builder.
- Repaint of the HUD chip during the loading dwell.

## [v0.2-b1] — desert circuit map + identity-v2 loading screen — 2026-11-26

The procedural proving ground is gone. The playable map is now the commissioned desert
circuit, optimised for mobile, with real collision and a lap/telemetry layer. The
identity-v2 loading screen is mounted for every scene change. Version **v0.2-b1**,
versionCode 6. Regression: **18 suites / 881 checks / 0 failures**. Regression suite
`tests/test_desert_circuit.gd` (30 checks) covers the new map and the loading-screen mount.

### Added
- `assets/track/desert_circuit_opt.glb` — the desert circuit, optimised on import:
  **117,612 → 56,815 triangles (−51.7 %)**, **241,223 → 121,362 vertices (−49.7 %)**,
  terrain photo 2048² → 1024². The asphalt deck is protected by a vertex group so only the
  props (kerbs, catch fencing, gantry, light towers) are collapse-decimated; the shipped
  colour is a UV palette, so it stays byte-lossless while the photo goes JPEG.
- `assets/track/centerline.json` — the circuit surveyed from the mesh itself: the asphalt
  palette swatches are rasterised, skeletonised and walked into a **closed 973 m loop with
  973 samples at 1 m** (position, heading, half-width, elevation) and 12 sector gates.
  Regenerable with `tools/track_survey/rasterize.py` + `final_centerline.py`.
- `scripts/track/desert_circuit.gd` (`class_name DesertCircuit`) — replaces
  `engineered_test_track.gd`. Superset of the old public API (`get_spawn_transform`,
  `set_shadow_quality`) plus `get_track_length`, `get_progress`, `lateral_offset`,
  `get_lap_state`, `update_telemetry`, signals for lap/checkpoint/countdown/wrong-way/
  off-track.
- Interaction layer: 5-lamp start gantry countdown, 12 ordered sector checkpoints, lap
  clock with best/last, wrong-way detection (forward vector vs racing-line heading) and
  off-track telemetry with 0.6 m hysteresis.
- Collision: the asphalt deck is a `ConcavePolygonShape3D` ribbon (24 m chunks, 41 chunks)
  on `DryTrackStaticBody` (`surface_grip` 1.0), a `SandStaticBody` floor at grip 0.5, and
  `CircuitBoundary` walls at the terrain edge.
- `assets/ui/loading/plate_map.png` re-shot from the actual circuit (runtime top-down capture
  `tools/capture_map.gd`, instead of the studio car plate).
- Loading screen: `SceneTransition` now mounts `scenes/ui/loading_screen.tscn` instead of
  drawing a caption veil. Logotype-only, geometry-only progress, no numerals — enforced in
  the autoload so no call site can reintroduce text.

### Changed
- `scenes/track/test_track.tscn` re-authored for the desert map (desert sky/fog/sun tuned
  for the sand albedo; the node is still named `EngineeredTestTrack` so the main scene, the
  LAN scene and the camera rig keep their paths).
- `main_driving_template.gd`, `vehicle_hud.gd`, `lan_game.gd`: typed references moved from
  `EngineeredTestTrack` to `DesertCircuit`; the driving scene starts the countdown and pipes
  `track.update_telemetry(vehicle)` each physics tick.
- `lan_lobby.gd` owns its loading spinner (the veil's `Spinner` class went away with the
  veil).

### Removed
- `scripts/track/engineered_test_track.gd` and its procedural proving-ground geometry (curved ribbons, skidpad, slalom cones,
  (curved ribbons, skidpad, slalom cones, grandstand, floodlight masts, cypress trees) — the
  map it modelled is replaced. The survey scripts that produced the new map ship in
  `tools/track_survey/`; the method is documented in `documentation/DESERT_CIRCUIT.md`.

## [v0.1-b5] — lighter garage asset — 2026-11-26

The desert-garage diorama is optimised for mobile and re-delivered as the project's current
build in the `game pro` Drive folder. No gameplay/UI change.

### Changed
- `assets/environment/garage/garage_desert_lite.glb` is now the shipped stage:
  **6.0 MB → 1.4 MB (−75 %, 4.0× lighter)**, 10 315 → 5 458 triangles, texture memory
  19.8 MB → 6.3 MB (every texture capped at 512 px, UVs untouched). The roof volume the orbit
  camera can never see (deck, parapet, wire trim, roof sign) and sub-25 cm bench clutter are
  culled offline; the 49 objects are joined, welded and collapse-decimated (ratio 0.55).
  File-level report: `assets/environment/garage/OPTIMIZATION_VERIFICATION.md`.
- `main_menu.gd` falls back to the full-resolution `garage_desert.glb` (kept in the repo for
  marketing renders) if the lite file is ever missing.
- The display surface is measured over the car's own footprint (2.8 m radius) so the decimated
  mesh still seats the wheels exactly on the turntable: wheel bottoms == measured surface
  (0.188 m) — `test_garage_stage › wheels_rest_on_turntable_disc`.
- Version **v0.1-b5**, versionCode 5. Regression: **17 suites / 842 checks / 0 failures**.

## [v0.1-b4] — desert-garage showroom stage — 2026-11-26

The main-menu showroom is now staged inside the delivered **"Car Garage | Desert Garage
Environment"** diorama (DevPoly3D, CC BY-NC 4.0) instead of the procedural graphite hangar.
UI, gameplay, physics, audio, save data and input bindings are untouched.

### Added
- `assets/environment/garage/garage_desert.glb` — glTF 2.0 conversion of the delivered
  `Mobile_Optimized_Model_001.fbx` (FBX was re-imported in a clean Blender 4.3.2 scene and
  re-exported with textures embedded; no geometry, pivot or scale change), plus the verbatim
  source licence and the import notes.
- `_build_garage_stage()` in `scripts/ui/main_menu.gd`: instantiates the diorama, culls the
  roof/parapet slabs above 6.3 m so the orbit camera stays inside the workshop, merges all 49
  meshes into one `ArrayMesh` (16 surfaces, one per material) to keep draw calls low on
  Android, grades every surface to the graphite night-studio palette, re-seats the model on
  y = 0 and adds a night ceiling, three emissive light bars, a soft overhead pool light and a
  key/fill pair tuned for brick + steel.
- `--hangar-stage` runtime flag: stages the v0.1-b3 procedural hangar instead (comparison
  captures, or if the diorama has to be removed for a commercial release). `--no-shadows`
  disables the diorama's shadow casting for mobile profiling.
- `tests/test_garage_stage.gd` — 25 checks guarding the stage, its draw-call budget, the
  turntable seating and the licence attribution.
- In-game licence credit for the diorama (Help → «دربارهٔ بازی و مجوزها»), plus
  `LICENSES.md` §6, `THIRD_PARTY_ASSETS.md` §6, `documentation/ASSET_CATALOG.md` §1b and a
  README attribution block — CC BY-NC 4.0 requires attribution.
- `documentation/MAINTENANCE.md`: how to switch the stage back off before a commercial release.

### Fixed
- **Wheels sank into / floated above the turntable.** The first seating pass placed the car on
  the model's raised wooden rim (a 0.18 m drum) instead of the flat disc inside it, which left
  the wheels 0.26 m in the air while the rim visually cut across them at low camera angles.
  The disc surface is now measured from the mesh itself (`_garage_turntable_surface_y()` scans
  the vertices inside the central 2 m radius → 0.144 m in the delivered model) and the wheels
  sit on it with a 4 mm epsilon: `ShowroomCar.y = 0.148`, wheel bottoms at 0.148.
  Guarded by `test_garage_stage › wheels_rest_on_turntable_disc`.

### Changed
- `ShowroomCar` sits on the diorama's turntable disc (y = 0.03 → 0.148) and the camera look
  target rises to 0.95 m when the diorama is the stage; the v0.1-b3 framing math is unchanged.
- The stage environment (filmic tonemap, exposure 0.94, exponential fog, graphite ambient) is
  shared by both stages through `_make_stage_environment()`.
- Version **v0.1-b4**, versionCode 4 (`tools/sync_version.py` synced the export preset and the
  docs). Regression: **17 suites / 838 checks / 0 failures**.

### Known limitations
- The diorama is **CC BY-NC 4.0**: free builds only; a paid or ad-monetised release needs a
  commercial licence or `--hangar-stage`.
- The delivered model has no rig, no animations and 16 separate materials; it is merged at
  runtime (one-time cost at menu load) rather than atlas-merged offline.
- The roof sign ("GARAGE") sits above the culled roof line and is therefore not visible from
  the in-workshop camera.

## [v0.1-b3] — "Proving Ground" UI/UX redesign — 2026-11-26

Complete UI/UX redesign of every existing screen on a new design system, built on the
stable v0.1-b1 codebase. Gameplay, physics, audio, save data and input bindings are
unchanged. Full detail: `documentation/DESIGN_SYSTEM.md`, `documentation/UX_ARCHITECTURE.md`
and the session reports. Regression: **16 suites, 813 checks, 0 failures**.

*Note on numbering:* v0.1-b2 was an earlier redesign branch whose working copy was lost with
its sandbox (checkpoints remain in Drive); b3 was rebuilt from the verified v0.1-b1 baseline
and uses versionCode 3 so Android installs stay monotonic.

### Fixed (audit IDs in the session audit report)
- **A-01** Settings/Help modals did not trap focus — Enter/A inside settings started a
  driving session through the hidden «شروع رانندگی» button. All overlays now run on
  `UiModalStack` (Godot 4.5+ `focus_behavior_recursive` / `mouse_behavior_recursive`), move
  focus in on open and return it on close; Esc/B closes the top overlay.
- **A-02** Quick-settings band clipped its last row off-screen and had no close control →
  sized, scrollable side sheet with a close button.
- **A-03** LAN lobby had no focus and no back key → focus on «ساخت اتاق», Esc/B back.
- **A-04** Bidi: Persian labels starting with a Latin word rendered scrambled → every Persian
  label forces an RTL paragraph; Latin runs (IP, version, keys) get their own LTR label.
- **A-05** Quit (menu and pause) exited immediately → confirmation dialogs (focus on «ماندن»/«انصراف»).
- **A-07** Cluster printed «MPH» on a km/h dial, a 9 000 rpm redline for 6 300 rpm engines,
  and drew rpm as norm × 7000 → vector cluster with km/h scale, real rpm (idle 950 → redline
  6 300), red zone at the real redline, digital speed, automatic gear number.
- **A-08/A-09** Throttle and brake shared one red; three vermilion "primary" elements
  competed; white on `#FF3D2E` was 3.5:1 → semantic telemetry colours (throttle green, brake
  red, handbrake amber), one filled CTA per screen, CTA fill `#D2291A` (5.2:1).
- **A-10** RTL anchors mirrored the showroom card and pause drawer to the wrong side →
  anchored containers stay LTR; both now sit on the start (right) side as intended.
- **A-11** Fake «گاراژ» tab removed. **A-12** duplicate speed, raw grip value and «خودرو:»
  prefix removed. **A-13** every slider tick wrote the config and re-applied graphics →
  domain-only apply + 350 ms debounced save with a «ذخیره شد» chip. **A-14** prompts follow
  the active device (keyboard letters on pads only for keyboard; timed gamepad strip incl.
  brake/reverse). **A-15** numerals consistent (Persian in prose, Latin in instruments).
  **A-16** honest showroom specs (top speed, engine force, weight). **A-17** structured help
  with credits. **A-18** toasts on an inverse-surface backplate. **A-21** settings no longer
  rebuild on reflow (UI sounds stay wired). **A-23** scene transition with a loading caption.
- **A-24** Android keystore user/password removed from `export_presets.cfg` (supply them via
  the editor's export credentials or `GODOT_ANDROID_KEYSTORE_RELEASE_USER/PASSWORD`).
- **A-25** `qa/*` dev scripts excluded from exports.
- Input-device tracking: a mode change is now broadcast to every tracker (only the first
  tracker used to emit).

### Added
- `scripts/ui/ui_theme.gd` rewritten: colour roles, type scale, spacing/shape/elevation,
  motion tokens, reduced-motion helpers, Persian digit helpers, RTL label factories, one shared
  `Theme` with variations (PrimaryButton, SecondaryButton, GhostButton, DangerButton,
  IconButton, TabButton, ChipButton, Display/Headline/Title/Section/Body/Caption labels,
  Glass/Card/Sheet/Dialog/Hud/Toast panels…). Legacy API kept as thin shims.
- `scripts/ui/ui_icon.gd` (46 vector icons), `scripts/ui/input_prompts.gd` (device prompts),
  `scripts/ui/ui_modal_stack.gd` (focus model), `scripts/ui/scene_transition.gd` (autoload
  `SceneTransition`).
- Settings: 5th tab «دسترسی» — **UI scale** 85–150 % (handheld default 120 %) and **reduced
  motion**; reset to defaults; descriptions; segmented controls; values with units.
- Showroom: start-side hero card, spec bars from real physics values (catalog
  `top_speed_kmh` / `engine_force_n`, drift-checked against the vehicle scenes), RTL-correct
  car paging (← / LB / Q = next car on the left), selection follows focus.
- HUD: tools action sheet, contextual status chips (surface, damage, ghost, FPS), photo-mode
  prompt bar and gamepad capture (A), toasts with icons, pause drawer list with
  «خروج از بازی» (confirmed).
- Input actions `ui_page_left` / `ui_page_right` (Q/E, LB/RB).
- `tests/test_ui_v3_design_system.gd` (101 checks); `qa/capture_uiux.gd` (before/after matrix)
  and `qa/probe_focus.gd` (focus/bidi probe); 4 vetted agent skills (`skills-lock.json`).

### Changed (tests kept, assertions moved to the new structure)
- `test_layout_modes.gd` asserts real geometry instead of literal anchors (the old 0.72 anchor
  passed while the card rendered on the wrong side); `test_b9_ui_responsive.gd` reflow checks
  now measure a visible page (the old check passed vacuously on zero-size rects);
  `test_phase9_full_integration.gd` reads the digital speed and its unit from the cluster.

## [v0.1-b1] — renamed release of the stable B9.1 build — 2026-11-25

This is the **stable B9.1 codebase** (15 suites / 701 checks / 0 failures) re-released
under the new product name and version scheme. No gameplay, physics, audio or UI
behaviour was changed in this release; the B10 UI-kit experiment was reverted and
removed.

- Version: `4.2.0-b9-1` (versionCode 10) → **`v0.1-b1` (versionCode 1)**.
- `scripts/ui/version_info.gd`: `BASE="v0.1"`, `TRACK="b1"`, `CODE=1`;
  the menu pill now shows `K2 · v0.1-b1`.
- `export_presets.cfg`: `version/name="v0.1-b1"`, `version/code=1`,
  `export_path="export/android/k2-v0.1-b1.apk"`.
- Project folder renamed to `K2_v0.1_b1_source`.
- `tools/sync_version.py --check` → `OK: everything reports v0.1-b1`.

## [4.2.0-b9-1] — HUD balance pass — 2026-11-24

Follow-up to b9 on user feedback («the cluster got too small, remove the boxy
border and size it properly; the buttons got too big»).

- **Cluster**: the carbon-glass plate (background + 1 px border + 20 px radius +
  drop shadow) and the centre scrim disc are gone — the dials, needles, gear
  badge and status lamps now sit borderless on the scene. Size is allocated
  from the canvas instead of "whatever was left": 36% of the width in landscape
  (~432x203 at 1280x720, was squeezed to 240x168), 62% in portrait, capped at
  560 px, height = 0.47 x width (the kit art's own aspect, i.e. the B8 scale).
- **Touch controls**: base scale 26% → 16% of canvas height (clamped 48..96 px);
  steering pads are square and bottom-aligned again (filling the zone had turned
  them into tall rectangles); handbrake/brake/throttle re-proportioned. In
  portrait the steering zone is sized from the canvas *width* (26%) so it stays
  thumb-friendly.
- `VersionInfo.CODE` is now an explicit, monotonically increasing versionCode.
- `tests/test_b9_ui_responsive.gd`: 3 new guards (cluster width ratio, no box
  plate, controls never taller than 28% of the canvas). Suite total: 701 checks
  in 15 suites, 0 failures.

## [4.2.0-b9] — UI responsiveness, touch ergonomics, steering-wheel redesign — 2026-11-24

Full detail: `documentation/B9_UI_FIX_REPORT.md`. Test suite: 15 suites, 692 checks, 0 failures.

### Fixed
- **Menu settings card was clipped outside the screen.** The card lived in a
  `CenterContainer` and forced a hard 600x480 minimum, so on short or portrait
  viewports its lower half (and its drawer content) fell off-screen. The card
  now sits in a `MarginContainer` with a pixel-exact size per layout mode
  (`max 620x640`, always inside the screen) and the panel adapts internally.
- **Pause-drawer settings were cut in half.** A 360 px panel with a 600 px
  minimum inside a 410 px drawer overflowed to the left. The drawer width is
  now `min(410, 92% of the viewport)`, the panel fills it, and the slide-in
  tween lands on the computed rest offset instead of a hardcoded -410.
- **Touch controls were too small on phones.** Every pedal/pad had a fixed
  1280x720-era pixel size. `VehicleHud._apply_responsive_control_sizes()`
  derives all sizes from the canvas (≈26% of height, clamped 64..168 px) and
  re-applies them on every resize; the gauge cluster shrinks first so the
  three bottom islands can never overlap.
- Wrapped section labels inside `HBox` collapsed to a 1 px minimum and blew
  rows up to 400+ px tall; page rebuilds stacked two page sets (`queue_free`
  left children attached for the rest of the frame) and lost the widget sync,
  so sliders came back empty after a WIDE↔COMPACT reflow.
- Version string had drifted across three places (preset + menu pill said
  `4.2.0-b7`, the README said `4.0.0`).

### Changed
- `scripts/ui/settings_panel.gd` rebuilt as a host-driven responsive panel:
  single-line rows when wide, stacked rows + 2x2 tab grid when narrow, a
  scrollable body per tab, 46/54 px tabs, TTF-free layout constants.
- Pause-settings close button is graphite (UI-CLEAN rule 2: the only
  vermilion CTA is «شروع رانندگی»).

### Added
- `scripts/ui/version_info.gd` — single source of truth for the build version;
  the menu pill reads `VersionInfo.DISPLAY`.
- `tools/sync_version.py` — pushes the version into `export_presets.cfg` and
  the docs; `--check` mode fails CI when something drifts.
- `tests/test_b9_ui_responsive.gd` — 97 checks: card fits, tabs tappable, rows
  fit, no clipping, touch targets >= 64 px inside the screen at six aspect
  ratios, bottom islands never overlap, wheel grab area, pause drawer/panel
  geometry, version single-source.
- `qa/run_tests.sh` (summary runner), `qa/capture_quick.gd` and
  `qa/capture_audit.gd` (dev-only before/after capture harnesses).
- `.claude/skills/` + `skills-lock.json` — 9 code-review/analysis skills
  (excluded from exported builds) and a project-specific audit playbook.

### Redesigned
- **غربیلک فرمان (`touch_steering_wheel.gd`)**: full sport wheel drawn from the
  widget size — leather rim with white nine-and-three grips and stitching,
  three machined spokes, red 12-o'clock marker, bolted hub with the K2 mark,
  live torque arc, live steer percentage, whole-widget grab area, fade-out
  «بچرخانید» hint. Public API unchanged (`steer_value`, `input_blocked`,
  `set_simulated_steer`, `max_wheel_deg`, `recenter_rate`).

## [4.0.0] — Kilometer 2: full audit, cleanup & documentation — 2026-10-30

### Renamed
- Project officially renamed from the working title "saipa beta 3" to
  **Kilometer 2**: `application/config/name`, Android package display name,
  APK filename (`Kilometer_2.apk`), version 4.0.0 (code 4), and the
  project-name test assertion. The Android application id
  (`org.saipa.drivingtemplate`) is intentionally unchanged (install
  identity). Note: the `user://` data directory follows the project name,
  so settings saved under the old name start fresh once.

### Removed (verified unused/obsolete; see documentation/CLEANUP_REPORT.md)
- Dev artifacts from the source tree: `previews/` (13 pass-1 renders),
  `previews_pass3/` (12 renders; regenerated as reports/screenshots/),
  `verification/` (3.1.1 evidence, superseded), 5 phase-era reports.
- Four superseded capture scripts and two one-off Python converters from
  `scripts/tests/`; replaced by one maintained tool (`tools/`).
- Six unreferenced asset-pipeline manifest JSONs (data folded into
  documentation/ASSET_CATALOG.md).
- Seven exact-duplicate texture files (~2.0 MB), verified safe by cold
  import + 165 model/integration tests (GLBs embed their textures).
- Dead code: driving-preset system in SaipaVehicleController
  (`apply_driving_preset` and friends, zero callers), unused hood/cabin
  camera exports (+ their lines in 6 vehicle scenes), write-only
  `VehicleHud.main_scene_ref`, unreferenced
  `main_driving_template.get_active_vehicle_index`.

### Changed
- `scripts/main_driving_template.gd` moved to `scripts/main/` so scripts/
  mirrors scenes/; scene reference updated, UID preserved.
- `scripts/tests/capture_pass3_previews.gd` moved to
  `tools/capture_previews.gd`; now writes 15 screenshots (all six
  showroom vehicles) to `reports/screenshots/`.
- Export preset exclude filter pruned of stale paths; now excludes
  `tests/*, tools/*, reports/*, export/*`.
- Header comments updated from the old working title to Kilometer 2.

### Added
- `tests/test_project_integrity.gd`: 136-check suite validating every
  scene, script, catalog entry, input action and core resource.
  Total automated checks: 402, all passing.
- Complete English documentation package in `documentation/`
  (ARCHITECTURE, DEVELOPMENT, CLEANUP_REPORT, TESTING, ASSET_CATALOG,
  MAINTENANCE) and a rewritten README.
- 16 genuine screenshots in `reports/screenshots/` (15 in-game via the
  capture tool + 1 Godot editor capture).

### Fixed
- Nothing functional: gameplay, physics, UI and graphics behavior are
  byte-identical in behavior to 3.1.1; this release is structural.


## [3.1.1] — Showroom wheels fix — 2026-10-30
### چرخ‌های نمایشگاه برگشتند
- **Bug**: the main-menu showroom loaded the catalog `visual_scene` (body-only rig; its wheels are spawned at runtime by the driving vehicle controller, which never runs in the menu) — so every car floated wheel-less on the showroom platform.
- **Fix**: `MainMenu._show_vehicle()` now instantiates the catalog `showcase_scene` (body + 4 `WheelMount*` wheel meshes), the same scene the asset-integration preview already used.
- **Regression guards**: `tests/test_pass3_ui_camera.gd` now asserts ≥4 wheel meshes under the showroom mounts for the initial car and after switching (`showroom_vehicle_has_wheels`, `showroom_switched_vehicle_has_wheels`). Suite 34/34; project total **266 passed / 0 failed**.

---

## [3.1.0] — Pass 3: Unified UI Redesign — 2026-10-30
### رابط کاربری یکپارچه، انتخاب خودرو در نمایشگاه، دوربین تک‌حالته
- **Unified visual language (`UiTheme`)**: every screen (main menu, HUD, pause, settings, dialogs) rebuilt from scratch on one dark-sport theme — glass panels, single orange accent, Vazirmatn typography. The old stacked-patch HUD (top action bar + settings modal with car/gfx/drive/paint rows) is deleted.
- **Showroom vehicle selection (locked)**: the main menu is a live 3D showroom (rotating catalog visual, prev/next, specs). The choice persists in `SettingsManager.selected_vehicle_index`, the driving scene spawns exactly that vehicle, and there is NO in-game switching (no `cycle_vehicle` action, no HUD vehicle button, no runtime switch API).
- **Graphics independence fix**: previously every vehicle switch re-ran `bind_systems()` → graphics tier + per-vehicle LOD were re-applied, visibly changing graphics. Now graphics are owned only by `SettingsManager`, applied once at scene start and on explicit Settings changes (menu or pause); spawning a vehicle never touches tier/viewport/track state. Regression-checked by `tests/test_pass3_ui_camera.gd`.
- **Single free-follow camera**: `VehicleCameraRig` reduced to one smooth follow behavior (physics-tick smoothing + SpringArm). Hood/cabin/diagnostic modes, lock toggle, orbit drag, look-back and reverse flip removed; `cycle_camera` action removed.
- **Tests**: new pass-3 suite 32/32; inherited suites updated to the new spec — total 264 passed / 0 failed (32 + 27 + 14 + 24 + 124 + 43).

---

## [3.0.0-beta3] — `saipa beta 3` — 2026-10-25
### بهینه‌سازی عمیق، دوربین فیکس و سیستم رابط کاربری فارسی پیشرفته
- **Project & APK Branding (`saipa beta 3`)**:
  - Updated `project.godot` (`application/config/name = "saipa beta 3"`) and `export_presets.cfg` (`package/name = "saipa beta 3"`, `version/code = 3`, `version/name = "3.0.0-beta3"`, output `export/android/saipa_beta_3.apk`).
  - Pruned duplicate staged source assets from APK packaging, reducing signed APK size from `96 MB` to **`62 MB` (`64,505,401` bytes)**.
- **Rendering, GPU Batching & Jolt Physics Optimization**:
  - Re-architected `EngineeredTestTrack` (`scripts/track/engineered_test_track.gd`) to batch repeated road dashes, 20 m distance gates, FIA red/white kerbs, guardrails, and perimeter posts via `MultiMeshInstance3D` (`7` GPU multimeshes) and consolidated `24` `StaticBody3D` nodes into **`2` shared `StaticBody3D` bodies** (dry grip `1.00`, wet skidpad grip `0.28`).
  - Removed duplicate directional light forward pass in `test_track.tscn` (`gl_compatibility`), tuned sky hemisphere ambient lighting (`0.88`), and configured 2-split directional shadows (`2048` desktop / `1024` mobile).
  - Added runtime static material-surface batching + HLOD distance culling + interior shadow-caster pruning in `SaipaVisualModel` and shared wheel materials across all 4 wheels in `SaipaVehicleController`.
  - Verified in Godot `4.7.2` (`1280×720` OpenGL3): Draw calls reduced from **`441` -> `230` (`-47.8%`)** in Balanced mode and **`198` (`-55.1%`)** in Mobile Fast mode; shadow casters reduced from **`55` -> `9` / `4`**.
- **Fixed Camera System (`VehicleCameraRig`)**:
  - Implemented post-Jolt pre-render synchronization (`process_priority = 100`) eliminating 1-tick physics-vs-render camera jitter (`0.00000 m` pivot lag at `51.46 km/h`).
  - Default `CHASE_FOLLOW` with `camera_locked = true` locks pivot, horizon, yaw heading (`0.00000 rad` unwanted stationary steer sway), and constant `55.0°` FOV, plus `HOOD_FIXED` (`نمای کاپوت`), `Look Back` (`آینه عقب`), and optional unlocked 360° touch orbit.
- **Advanced Persian/Farsi RTL UI (`VehicleHud`)**:
  - Bundled `Vazirmatn` v`33.003` (`OFL-1.1`) in `assets/fonts/`.
  - Added vector circular tachometer & digital speedometer (`PersianGaugeCluster`), interactive rotary touch steering wheel (`TouchSteeringWheel`), cached zero-allocation multi-touch pedals (`TouchPedalButton`), toggleable `SpotLight3D` headlights, and a collapsible RTL Persian Settings & Car Tuning modal (3 graphics tiers, 3 driving physics presets, camera distance slider, 5 live body paint colors, FPS/DC toggle).
  - Expanded automated verification to **`78/78` passing assertions (`0 failed`)** and `13` rendered visual previews.

---

## [1.1.0] — 2026-10-25
- Swapped vehicle asset to Google Drive `sport_pride.zip` (`12WpIbCYEXizSI5hXNgRenHnaEH6ZEn_1`), normalized `saipa_pride_body.glb` + `saipa_pride_wheel.glb`, recalibrated widebody Jolt suspension/brakes (`53/53 PASS`), and exported `saipa_vehicle_template_debug.apk`.

## [1.0.0] — 2026-10-25
- Initial Godot `4.7.2` + Jolt 3D vehicle physics template, proving ground, multi-touch HUD, and Android debug APK export.
