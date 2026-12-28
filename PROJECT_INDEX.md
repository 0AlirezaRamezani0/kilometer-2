# Kilometer 2 — AI Agent Project Index (`v0.3.5.3` / code `30`)

> **Purpose:** Single-file rapid-orientation index for AI coding agents. Read this before searching the repo to locate the exact script, scene, autoload, public API, invariant, skill, or test suite in seconds.

---

## 1. Runtime Entrypoints & Autoloads

| Role | Path | Class / Node | Notes |
|---|---|---|---|
| Main Scene | `res://scenes/ui/main_menu.tscn` | `MainMenu` (`scripts/ui/main_menu.gd`) | 3D showroom, Garage submenu, Mode Selection modal |
| Solo Driving | `res://scenes/main/main_driving_template.tscn` | `main_driving_template.gd` | Track + spawned vehicle + chase cam + HUD + replay |
| LAN Lobby | `res://scenes/multiplayer/lan_lobby.tscn` | `lan_lobby.gd` | UDP host discovery, `/24` sweep, manual IP entry |
| LAN Driving | `res://scenes/multiplayer/lan_game.tscn` | `lan_game.gd` | 2-player 30 Hz kinematic sync + customization RPC |
| Autoload 1 | `res://scripts/multiplayer/lan_session.gd` | `/root/LanSession` | ENet host/client + UDP discovery (`port 42425`) |
| Autoload 2 | `res://scripts/audio/audio_manager.gd` | `/root/AudioManager` | Dynamic music, bus volumes, pause muffling, UI SFX |
| Autoload 3 | `res://scripts/ui/scene_transition.gd` | `/root/SceneTransition` (`SceneTransitionLayer`) | Loading-screen scene switches (`go(tree, path, caption)`) |

---

## 2. "Where Do I Edit X?" Quick Lookup

| Task | Primary File(s) | Key Symbols |
|---|---|---|
| Bump build version | `scripts/ui/version_info.gd` → run `python3 tools/sync_version.py` | `VersionInfo.BASE`, `TRACK`, `CODE`, `BUILD` |
| Main menu, Garage UI, Mode Select modal | `scripts/ui/main_menu.gd` | `open_garage()`, `open_mode_select()`, `start_solo_drive()`, `start_lan_lobby()` |
| Vehicle picker / gesture rail | `scripts/ui/vehicle_carousel.gd`, `scripts/ui/vehicle_rail_progress.gd`, `assets/shaders/ui_edge_fade.gdshader` | `feed_event()`, `scroll_to_index()`, `current_index`, `max_scroll`; 16 px drag deadzone, inertia, explicit card activation (rail scrolling does not select) |
| Vehicle catalog (6 cars & specs) | `scripts/vehicle/vehicle_catalog.gd` | `VEHICLES`, `get_count()`, `get_entry()`, `find_index_by_id()` |
| Per-car appearance & Jolt tuning | `scripts/vehicle/vehicle_customization.gd`, `scripts/ui/vehicle_customization_panel.gd` | `PAINT_PRESETS`, `FINISH_PRESETS`, `TINT_PRESETS`, `RIM_PRESETS`, `RIM_MATERIAL_MAP`, `apply_to_vehicle_controller()` |
| Car materials, clearcoat, cabin vs lamp glass | `scripts/vehicle/saipa_visual_model.gd` | `CABIN_WINDOW_SPLIT_Y`, `_classify_and_polish_material()`, `_apply_material_tuning()` |
| Car physics, wheels, contact shadow | `scripts/vehicle/saipa_vehicle_controller.gd` | `apply_tuning_parameters()`, `set_graphics_quality_tier()`, `_setup_contact_shadow()` |
| Engine audio loops & RPM pitch | `scripts/vehicle/engine_audio.gd`, `assets/audio/engine/*.ogg` | `configure()`, `get_stream_path()` |
| «MAP V3» depot map, spawn/ground survey, shadow tiers | `scripts/map/depot_map.gd`, `scenes/map/depot_map.tscn` | `get_spawn_transform()`, `get_track_length()`, `set_shadow_quality()`, `apply_graphics_quality()`, `obstacle_count()`, `map_surface_count()` |
| Persistent settings & viewport scaling | `scripts/ui/settings_manager.gd`, `scripts/ui/settings_panel.gd` | `load_settings()`, `save_settings()`, `apply_viewport_graphics()`, `get_vehicle_customization()` |
| Design tokens, RTL helpers, icons | `scripts/ui/ui_theme.gd`, `scripts/ui/ui_icon.gd`, `scripts/ui/ui_modal_stack.gd` | `UiTheme.COLOR_*`, `make_button()`, `UiIcon.make()`, `UiModalStack` |
| Driving HUD, gauges, touch controls | `scripts/ui/vehicle_hud.gd`, `scripts/ui/persian_gauge_cluster.gd`, `scripts/ui/touch_*.gd` | `bind_systems()`, `apply_graphics_quality()` |
| Follow camera | `scripts/camera/vehicle_camera_rig.gd` | `bind_vehicle()`, `snap_immediately()` |
| Replay & ghost car | `scripts/main/replay_recorder.gd` | `start_replay()`, `toggle_ghost()` |

---

## 3. Complete Production Script Inventory (39 scripts)

### Core & Map (`scripts/core/`, `scripts/main/`, `scripts/map/`, `scripts/camera/`, `scripts/audio/`)
- `scripts/core/value_sanitizer.gd` (`ValueSanitizer`) — shared finite/type/range validation at settings and LAN-customization boundaries.
- `scripts/main/main_driving_template.gd` (`131L`) — Solo driving scene bootstrap & `spawn_vehicle()`.
- `scripts/main/replay_recorder.gd` (`193L`, `ReplayRecorder`) — 15 s rolling replay & ghost car.
- `scripts/map/depot_map.gd` (`389L`, `DepotMap`) — «MAP V3» yard: one merged GLB (61 draw calls), 832-box concave collision, surveyed spawn/ground, shadow tiers + per-tier graphics quality; free driving (no lap/sectors/countdown).
- `scripts/camera/vehicle_camera_rig.gd` (`368L`, `VehicleCameraRig`) — Single `SpringArm3D` free-follow chase camera.
- `scripts/audio/audio_manager.gd` (`412L`) — Music playlists, bus mixer, dynamic ducking, pause filter.

### Vehicles (`scripts/vehicle/`)
- `scripts/vehicle/vehicle_catalog.gd` (`122L`, `VehicleCatalog`) — Authoritative six-car catalog (`sport_pride`, `veh_01_ikco_tara`, `veh_02_megan`, `veh_03_pride_132`, `veh_04_quick`, `veh_05_samand_ef7`).
- `scripts/vehicle/vehicle_customization.gd` (`342L`, `VehicleCustomization`) — Per-car paint/finish/tint/rim/stance + Jolt tuning presets & LAN serialization.
- `scripts/vehicle/saipa_vehicle_controller.gd` (`645L`, `SaipaVehicleController`) — Jolt `VehicleBody3D` controller + 2-triangle `ContactShadow`.
- `scripts/vehicle/saipa_visual_model.gd` (`627L`, `SaipaVisualModel`) — Static mesh batching, clearcoat paint, cabin-vs-lamp glass separation, brake/headlight emitters, LOD tiers.
- `scripts/vehicle/vehicle_visual_model.gd` (`96L`, `VehicleVisualModel`) — Shared appearance base class (paint/finish/tint/stance state) for every car rig.
- `scripts/vehicle/engine_audio.gd` (`315L`, `EngineAudio`) — Per-vehicle RPM pitch/load audio driver.
- `scripts/vehicle/vehicle_input_map.gd` (`169L`, `VehicleInputMap`) — Keyboard + gamepad action ensuring & analog curves.

### UI & Menus (`scripts/ui/`)
- `scripts/ui/main_menu.gd` (`MainMenu`) — 3D desert-garage showroom, 2-button dock, Unified Garage submenu, two-card Solo/LAN Mode Selection modal.
- `scripts/ui/vehicle_hud.gd` (`1818L`, `VehicleHud`) — Driving HUD, pause/settings bridge, touch/gamepad overlays, lap chip.
- `scripts/ui/ui_theme.gd` (`971L`, `UiTheme`) — M3 Proving Ground tokens, typography, RTL utilities, button/card factories.
- `scripts/ui/settings_panel.gd` (`824L`, `SettingsPanel`) — Shared menu + pause settings panel.
- `scripts/ui/vehicle_customization_panel.gd` (`VehicleCustomizationPanel`) — Responsive full-width bottom Studio dock; RTL editors, wrapped swatches, live preview/data and guarded reset.
- `scripts/ui/components/k2_stateful_button.gd`, `k2_icon_value_display.gd` — MIT-attributed adaptations for selection state and live formatted values; see `third_party/godot-reusable-ui-components/`.
- `scripts/ui/persian_gauge_cluster.gd` (`350L`, `PersianGaugeCluster`) — Custom-drawn RPM/speed/gear instrument cluster.
- `scripts/ui/settings_manager.gd` (`323L`, `SettingsManager`) — Static `ConfigFile` store (`user://kilometer2_settings.cfg`) + viewport MSAA/scale owner.
- `scripts/ui/touch_steering_wheel.gd` (`239L`), `touch_pedal_button.gd` (`179L`), `touch_analog_steer_bar.gd` (`140L`) — Android multi-touch controls.
- `scripts/ui/loading_screen.gd` (`226L`, `LoadingScreen`) — Identity-v2 geometry-only loading screen (no text nodes allowed).
- `scripts/ui/scene_transition.gd` (`175L`, `SceneTransitionLayer`) — Async scene transitions with loading dwell.
- `scripts/ui/input_prompts.gd` (`162L`, `InputPrompts`), `input_device_manager.gd` (`118L`, `InputDeviceManager`) — Dynamic keyboard/gamepad/touch prompts.
- `scripts/ui/ui_modal_stack.gd` (`131L`, `UiModalStack`) — Focus-trapping modal stack with Esc/Back unwind.
- `scripts/ui/ui_icon.gd` (`126L`, `UiIcon`) — Procedural SVG icon registry.
- `scripts/ui/version_info.gd` (`45L`, `VersionInfo`) — Single source of truth for `BUILD` / `CODE`.

### Multiplayer & Preview (`scripts/multiplayer/`, `scripts/preview/`)
- `scripts/multiplayer/lan_session.gd` (`666L`) — ENet IPv4 server/client + UDP discovery + `/24` sweep.
- `scripts/multiplayer/lan_lobby.gd` (`488L`) — Persian RTL LAN room creation/joining UI.
- `scripts/multiplayer/lan_game.gd` (`286L`) — 2-player race scene with reliable vehicle & customization handshake.
- `scripts/preview/asset_integration_preview.gd` (`154L`, `AssetIntegrationPreview`) — Carpack studio audit scene.

---

## 4. Test Suites (`tests/` — 31 Godot suites plus Python release-tool regressions)

Run all suites: `bash qa/run_tests.sh` · Run one suite: `godot --headless --path . --script res://tests/<suite>.gd`

| Domain | Suites |
|---|---|
| Integrity & Version | `test_project_integrity.gd`, `test_kilometer2_regression.gd`, `test_qa_toolkit.gd`, `test_core_hardening.gd`, `test_component_integration.gd`, `test_release_tools.py` |
| UI, Theme, Responsive, Garage | `test_garage_customization.gd`, `test_customization_workbench.gd`, `test_customization_responsive.gd`, `test_customization_button_layout.gd`, `test_ui_v3_design_system.gd`, `test_b9_ui_responsive.gd`, `test_layout_modes.gd`, `test_garage_stage.gd`, `test_pass3_ui_camera.gd`, `test_vehicle_rail.gd`, `test_showroom_camera_bounds.gd` |
| Map, Physics & Driving | `test_depot_map.gd`, `test_depot_drive.gd`, `test_phase5_vehicle_physics.gd`, `test_phase9_full_integration.gd`, `test_camera_lag.gd`, `test_loading_scene_flow.gd` |
| Vehicles & Audio | `test_phase3_model_audit.gd`, `test_carpack_integration.gd`, `test_vehicle_catalog_integrity.gd`, `test_engine_audio.gd`, `test_engine_rpm_model.gd`, `test_audio_system.gd` |
| Input & LAN | `test_gamepad_mapping.gd`, `test_touch_gamepad_coexist.gd`, `test_lan_discovery.gd` |

---

## 5. Project Skills (`.agents/skills/` & `.claude/skills/` — 43 Skills)

Godot performance & rendering skills tailored specifically to Kilometer 2:
- `godot-gl-compatibility-optimization` — Shadow-caster pruning, draw-call batching, VRAM ETC2/ASTC & mipmap budgets.
- `godot-shadows-and-reflections-budget` — Baked-once Sky IBL, automotive clearcoat, 2-tri contact shadows, directional split tuning.
- `godot-gdscript-hotpath-optimization` — `PackedFloat32Array` SoA caches, spatial-coherence windowed lookups, zero per-tick allocations.
- `godot-road-and-environment-materials` — Seamless asphalt texture synthesis, Sobel normal/roughness derivation, load-time planar XZ UVs.

AntiSlop development guidance: `antislop`, `antislop-ui`, `antislop-human`, and `antislop-layoutmobile`; pinned upstream and licence information is recorded in `third_party/antislop/`.
