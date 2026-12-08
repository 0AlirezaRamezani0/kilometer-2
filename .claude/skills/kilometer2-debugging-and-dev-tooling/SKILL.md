---
name: kilometer2-debugging-and-dev-tooling
description: >
  Kilometer 2 (K2) specific debugging and development workflow for this Godot 4.7.2 project.
  Use when a suite goes red, the game misbehaves on start, LAN play fails between two devices,
  a scene spams engine errors that the tests do not catch, or performance/leaks regress. Knows
  the project's own tooling (qa/ci.sh, qa/doctor.sh, qa/smoke_boot.gd, qa/lan_debug.sh,
  qa/soak.gd, qa/perf_gate.gd, qa/support/test_kit.gd, qa/support/k2_log_capture.gd), the
  "engine error with no failing test" class of bug, the two-process LAN reproduction, and the
  house rules for fixing without breaking the documented invariants. Pairs with the generic
  debugging-and-error-recovery skill: that one gives the method, this one gives the commands,
  file paths and known traps of THIS repository.
---

# Kilometer 2 — debugging & dev tooling

Read `AGENTS.md` (§3 run/test, §4 invariants) and `PROJECT_INDEX.md` first if you have not.
Everything below is specific to this repo and is verified against `Godot 4.7.2-stable`.

## 0. The 60-second triage

```bash
bash qa/doctor.sh                     # engine, import cache, skills, version, tooling, tree
GODOT_BIN=… bash qa/ci.sh -k <area>   # the suites that can be affected + boot smoke
```

`doctor.sh` catches the three environment problems that look like code bugs:

| Symptom | Real cause | Fix |
|---|---|---|
| `scene not found` / every headless run fails instantly | `.godot/` missing (git-ignored) | `godot --headless --path . --import` |
| scenes refuse to open in the editor | Godot binary ≠ `config/features` tag (`4.7`) | install 4.7.x, not 4.6/4.8 |
| one suite passes alone, fails in the full run | leftover `user://kilometer2_settings.cfg` or a leaked autoload | see §3 |

## 1. The failure classes in this project, in order of likelihood

1. **A green suite that is lying.** Every suite builds its own `check()` and only greps
   `[PASS]`/`[FAIL]`. The engine can be reporting `ERROR: Condition … is true` on every frame
   while all 1014 checks pass. `qa/smoke_boot.gd`, `qa/soak.gd` and the LAN probe fail on
   *engine errors*, not just on assertions — run them before believing a green suite.
2. **An early `return` in a suite.** A suite that bails out on a null scene stops counting
   checks and still exits 0. `qa/ci.sh` prints the check-count delta against the previous run
   (`checks vs previous run: -43`) exactly to catch this.
3. **Scene-construction order.** `_ready()` code that assumes a live multiplayer peer, a
   loaded `SettingsManager`, or an existing vehicle. This is the class the LAN probe found in
   `scripts/multiplayer/lan_game.gd` (reading `multiplayer.get_unique_id()` with no peer).
4. **A fix that only fixed one call site.** v0.3.2 deferred peer teardown, but other scripts
   still *read* `multiplayer.multiplayer_peer`, which raises when the peer is null. Use
   `LanSession.has_peer()`.
5. **Platform-only behaviour.** Android hotspots, touch input, safe areas and real ENet
   timing cannot be reproduced headless; be explicit that they were not verified (see
   `documentation/TESTING.md` "not covered").

## 2. The tooling (what each one is *for*)

| Tool | Question it answers | Command |
|---|---|---|
| `qa/doctor.sh` | "is this environment even able to run the project?" | `bash qa/doctor.sh [--fix]` |
| `qa/run_tests.sh` | "do the 22 suites pass?" (unchanged, the project's own runner) | `GODOT_BIN=… bash qa/run_tests.sh` |
| `qa/ci.sh` | same, plus timeouts, engine-error counts, check-count delta, JSON summary | `bash qa/ci.sh --gates` |
| `qa/smoke_boot.gd` | "does the real menu → garage → mode select → drive → pause flow boot clean?" | `godot --headless --path . --script res://qa/smoke_boot.gd` |
| `qa/lan_debug.sh` | "do two *processes* connect, sync and disconnect cleanly?" | `bash qa/lan_debug.sh --mode=enet\|ws\|discovery` |
| `qa/lan_probe.gd` | one-process LAN self test (both sessions, real beacon, ENet connect) | `godot --headless --path . --script res://qa/lan_probe.gd -- --selftest` |
| `qa/soak.gd` | "does 20 s of driving leak nodes/memory or raise errors?" | `godot --headless --path . --script res://qa/soak.gd -- --seconds=20` |
| `qa/perf_gate.gd` | "did this change make it slower?" (baseline in `qa/perf_baseline.json`) | `godot --headless --path . --script res://qa/perf_gate.gd` |
| `qa/support/k2_log_capture.gd` | capture engine errors **with the GDScript file:line that raised them** | `K2LogCapture.new().install()` |
| `qa/support/test_kit.gd` | assertions that also fail on engine errors (`check_no_engine_errors()`) | `TestKit.new("suite")` |
| `tests/test_qa_toolkit.gd` | proves the harness still captures (run it after touching qa/support) | `--script res://tests/test_qa_toolkit.gd` |
| `qa/perf_probe.gd`, `qa/capture_uiux.gd` | the older human-facing probes, still valid | see file headers |

All of `qa/` is excluded from every export preset (`export_presets.cfg → exclude_filter`), so
nothing here ships in the APK. Keep it that way and keep the files dependency-free.

### Adding engine-error catching to an existing suite (3 lines, no rewrite)

```gdscript
const TestKit := preload("res://qa/support/test_kit.gd")
var kit: TestKit
func _run_suite() -> void:
    kit = TestKit.new("test_my_area"); kit.start()
    …existing checks…
    kit.check_no_engine_errors()          # turns engine noise into a red test
```

## 3. Headless traps in this codebase

- **`--script` runs do load the autoloads** (`LanSession`, `AudioManager`,
  `SceneTransition` are in `/root` even in a `SceneTree` script). A test that instantiates a
  scene and never frees it leaves the autoloads alive → `ObjectDB instances were leaked` at
  exit. That message is *expected* for one-shot probes; `qa/support` tools ignore it. Do not
  "fix" it by calling `quit()` earlier.
- **Two sessions in one process need two MultiplayerAPI islands**:
  `set_multiplayer(SceneMultiplayer.new(), island.get_path())` on the SceneTree, one island
  per session. Without it the second `host_room()` overwrites the first peer and nothing
  connects. RPCs still cannot roundtrip in one process (paths differ) — use `qa/lan_debug.sh`.
- **The HUD owns the input path.** Holding `car.set_control_inputs(1,0,0)` does nothing while
  `VehicleHud` is bound: it pushes its own touch state every tick. Drive through
  `hud.btn_throttle.set_simulated_press(true)` (that is what `qa/perf_probe.gd` does).
- **`multiplayer.multiplayer_peer` is a trap when null.** Reading it logs
  `ERROR: Condition "multiplayer_peer.is_null()" is true` at the call site. Use
  `multiplayer.has_multiplayer_peer()` / `LanSession.has_peer()`.
- **Ports are shared on one machine.** `PORT=42424` (game) and `DISCOVERY_PORT=42425` (beacon)
  are fixed; override discovery with the `K2_LAN_DISCOVERY_PORT` env var. Force the WebSocket
  transport with `K2_LAN_TRANSPORT=ws` when a sandbox blocks UDP.
- **`project.godot` input actions set `device: 16`** on keyboard events. Runtime code calls
  `VehicleInputMap.ensure_actions()`; if keyboard input looks dead in a headless probe, that is
  why — do not "fix" the deadzone or keycodes in `project.godot` directly.

## 4. Two-process LAN debugging recipe

```bash
# 1. reproduce: does the disconnect raise anything?
GODOT_BIN=… bash qa/lan_debug.sh --mode=enet --keep-logs
#    → "── CLIENT (exit 1)" + the engine error with file:line

# 2. narrow to transport: is it ENet or the session logic?
GODOT_BIN=… bash qa/lan_debug.sh --mode=ws
#    green on ws + red on enet ⇒ UDP/ENet path; red on both ⇒ session/state machine

# 3. narrow to discovery: does the beacon work across processes at all?
GODOT_BIN=… bash qa/lan_debug.sh --mode=discovery
#    → `reply='K2LAN1!K2 · <device>'`

# 4. after the fix: same three commands + the one-process self test
godot --headless --path . --script res://qa/lan_probe.gd -- --selftest
```

Per-side JSON lands in `reports/lan_probe_host.json` / `lan_probe_client.json` with every
engine error and its file:line, so a failure can be diffed between two builds.

## 5. Performance / leak gate recipe

```bash
godot --headless --path . --script res://qa/perf_gate.gd              # compare to baseline
godot --headless --path . --script res://qa/perf_gate.gd -- --update-baseline   # only on purpose
godot --headless --path . --script res://qa/soak.gd -- --seconds=30 --scenario=drive
```

Rules that came out of calibrating it on this project:

- Compare **`process_min_ms`** (best frame), never the mean: on a shared runner the same binary
  reported 0.98 and 2.75 ms for the paused scene.
- Physics tick and p95 frame time are **absolute ceilings** (`physics_ms ≤ 8 ms`,
  `process_p95_ms ≤ 16 ms`), not baseline ratios — they swing 3× run to run.
- `draw_calls` only means something with a real renderer
  (`xvfb-run -a godot --path . --rendering-driver opengl3 --script … -- --rendered`); headless
  reports 0 and the gate skips it.
- When an optimisation lands, update the baseline **in the same commit** that explains the win,
  so the next regression is measured against the new cost.

## 6. Fix discipline (non-negotiable in this repo)

1. Reproduce with a tool, not by reading: paste the tool output into the commit body.
2. Fix the root cause at the owner of the invariant (`ARCHITECTURE.md` §1). Null-safe access
   belongs in `LanSession`, not sprinkled at call sites.
3. Add a **regression guard that fails without the fix**: a `check()` in the relevant suite, or
   an `expect` in the probe that flipped from red to green. The LAN null-peer fix is guarded by
   `qa/lan_debug.sh` (client exit code) — keep it in `qa/ci.sh --gates`.
4. Run `bash qa/ci.sh` (all 22 suites + smoke) and report the totals.
5. `CHANGELOG.md` gets a user-visible line; `documentation/` gets the structural change;
   `docs/DEV_TOOLING.md` gets any new tool.
6. Never commit `.godot/`, `export/`, keystores, or `reports/*.json` run artifacts (they are
   git-ignored).

## 7. Where the bodies are buried (known traps, keep this list current)

| Trap | Where | What happens | Correct approach |
|---|---|---|---|
| Peer teardown inside an ENet callback | `lan_session.gd` `_close_deferred_safe()` | SIGSEGV in Godot 4.7 C++ | always defer, never `close()` from a callback |
| Release-blocking read of the peer | any script | `Condition "multiplayer_peer.is_null()"` | `LanSession.has_peer()` |
| Scene `_ready()` needing a session | `lan_game.gd` | `No multiplayer peer is assigned` when instantiated alone | guard with `multiplayer.has_multiplayer_peer()` |
| Graphics applied on spawn | `main_driving_template.gd` | historical "changing car changes graphics" bug | graphics only in `VehicleHud.apply_graphics_quality()` |
| Second camera view | `vehicle_camera_rig.gd` | invariant: exactly one follow camera | do not add look-back/switch modes |
| Vehicle switching in-game | `main_driving_template.gd` | invariant: locked for the session | selection lives in the showroom only |
| Version written by hand | `version_info.gd` + `tools/sync_version.py` | drift between APK, menu and docs | edit `BASE` only, then run the sync script |
| Two skill trees | `.agents/skills` ↔ `.claude/skills` | agents see different instructions | update both (doctor.sh compares them) |

## 8. Red flags in this repo

- "It's green" from `run_tests.sh` alone, with no `smoke_boot`/`ci.sh` run.
- A suite whose check count dropped and nobody asked why.
- A LAN change verified only with the one-process test.
- `--update-baseline` in a commit that does not explain the new cost.
- Ignoring entries appended to `DEFAULT_IGNORES` in `test_kit.gd` to make a run green.
- Any debug `print()` left in `scripts/` (production code has zero prints; use the capture
  harness instead).
