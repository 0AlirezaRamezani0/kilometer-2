---
name: kilometer2-code-review-and-audit
description: >
  Kilometer 2 (K2) specific code-review and audit playbook for this Godot 4.7.2 project.
  Use when asked to review the project, hunt bugs, judge a release, or verify a patch before it
  ships: runs a five-pass sweep (static structure, engine-verified behaviour, LAN/network
  hardening, RTL/Persian UX and accessibility, release/export hygiene), knows which defects the
  24 headless suites cannot see, and produces a severity-ranked finding register plus a
  reproducible evidence trail. Pairs with qa/ci.sh, tools/audit_project.py,
  tools/skills_sync.py, tools/dev/bootstrap_toolchain.sh and tools/sync_version.py.
version: 1.0.0
---

# Kilometer 2 — Code Review & Audit Playbook

Use this skill whenever the job is **"review this project / find the bugs"** rather than
"add a feature". The repo already has an excellent *behavioural* gate (24 headless suites,
1,141 checks, CI, smoke boot, soak, perf gate, LAN probe). A review must therefore spend its
budget on what the gate structurally cannot see:

| The gate cannot see | Where this playbook catches it |
|---|---|
| Broken/renamed resource paths, orphan scripts, missing `.uid` sidecars | Pass 1 — `tools/audit_project.py` |
| Docs that promise something the preset/scene does not do | Pass 1 + Pass 5 |
| Supply-chain drift in the two skill trees and `skills-lock.json` | Pass 1 — `tools/skills_sync.py check` |
| Third-peer / re-entrancy behaviour in LAN code (tests are 2-player) | Pass 3 |
| Persian text direction, digit systems, focus order, motion settings | Pass 4 |
| Android permission/keystore/ABI/version drift | Pass 5 |
| Dead wiring: signals emitted into the void, unused constants | Pass 1 heuristics |

## 0. Bootstrap (once per machine)

```bash
bash tools/dev/bootstrap_toolchain.sh     # Godot 4.7.2 + gdtoolkit + shellcheck + jq
export GODOT_BIN="$HOME/.local/bin/godot"
cd <repo> && bash qa/doctor.sh --fix      # import cache, skill trees, version single-source
```

Never install the engine inside the repo; `tools/`, `qa/`, `tests/`, `reports/` are excluded
from every export preset, `$HOME/.local` keeps the tree clean and snapshot-small.

## 1. Pass 1 — static structure (2 minutes, no engine)

```bash
python3 tools/audit_project.py --json reports/static_audit.json
python3 tools/skills_sync.py check
python3 tools/sync_version.py --check
gdlint $(find . -name '*.gd' -not -path './.godot/*') | tail -3
shellcheck -S warning qa/*.sh tools/dev/*.sh
python3 -m pyflakes tools/*.py tools/*/*.py
```

Read the audit output **by kind**, not by count:

- `missing-resource` → **defect**, always. A path that does not resolve is a runtime `null`.
- `missing-uid` on `.gd` → defect; on `.tscn`/`.tres` → warning (path-only references).
- `orphan-script` → either dead code or a scene that lost its script; prove which.
- `skills` / `skills-lock` → provenance drift; fix with `python3 tools/skills_sync.py lock`
  after reviewing, never silently.
- `node-path` → `$Path` in a script that the owning scene does not define: runtime `null`
  dereference the moment that branch runs.

Two extra greps that have historically paid off here:

```bash
grep -rn "^\s*print(" --include="*.gd" scripts          # production stdout must be silent
grep -rn "TODO\|FIXME\|HACK" --include="*.gd" scripts   # expect none; a new one is a smell
```

Dead-wiring sweep (signals declared, never emitted, or emitted but never connected):

```bash
python3 - <<'EOF'
import re,glob
t={p:open(p,encoding='utf-8').read() for p in glob.glob('**/*.gd',recursive=True)
   if not p.startswith(('.godot','.agents','.claude'))}
a="\n".join(t.values())
for p,s in t.items():
    for m in re.finditer(r'^signal\s+(\w+)',s,re.M):
        n=m.group(1)
        if not re.search(rf'\b{n}\.emit\(|emit_signal\("{n}"',a) or \
           not re.search(rf'\b{n}\.connect\(|connect\("{n}"',a):
            print(p,n)
EOF
```

## 2. Pass 2 — engine-verified behaviour (the real gate)

```bash
bash qa/ci.sh --gates --json=reports/ci_summary_run_<date>.json   # ~12–20 min headless
bash qa/lan_debug.sh --mode=enet                                   # two real processes
godot --headless --path . --script res://qa/soak.gd -- --seconds=60 --scenario=drive
xvfb-run -a godot --path . --rendering-driver opengl3 \
  --script res://qa/perf_gate.gd -- --rendered                     # when a GPU is available
```

Rules that keep this pass honest:

1. **Read the engine log, not only `[FAIL]`.** `qa/support/k2_log_capture.gd` exists for this;
   `grep -c '^ERROR' /tmp/k2_ci_*.log` on any suite you touch.
2. **A cold `.godot/` always prints 4 font `ERROR:` lines on the first import** (documented
   transient). A *second* import must be silent — verify, do not assume.
3. **Check-count delta matters.** A suite that lost half its checks still prints "ok".
4. Never "fix" a red suite by widening a threshold or `--update-baseline`; find the cause.

## 3. Pass 3 — LAN / network hardening (the riskiest subsystem)

`scripts/multiplayer/lan_session.gd` (autoload), `lan_lobby.gd`, `lan_game.gd`.
The suites only ever run **two** peers, so check by reading:

- `MAX_CLIENTS` vs the two-player design: a third peer must be refused, not assigned a slot.
  Slots are derived from `peer_id == 1 → 0 else 1`, so a third peer silently collides.
- Every `@rpc("any_peer", ...)` must validate `multiplayer.get_remote_sender_id()`; K2 does
  this via `_is_partner()`. A new RPC without it is a defect.
- Any `Dictionary`/`Array` arriving from the wire goes through
  `VehicleCustomization.sanitize()` before it reaches a material or the physics tuning.
- `multiplayer.multiplayer_peer` must never be read when it can be null
  (`is_instance_valid` / `LanSession.is_in_game()` guard); this exact class caused two
  historical engine errors.
- Teardown from inside an ENet signal handler must be deferred
  (`_close_deferred_safe()`); touching the peer synchronously in a C++ callback is the
  documented SIGSEGV.
- Bounded loops only: `while get_available_packet_count() > 0` with no cap is a frame-stall
  DoS on a hostile LAN.
- Discovery is unauthenticated by design (no password, no encryption). Say so in the report;
  do not call it a bug, call it a design limit if the target audience is a public hotspot.

## 4. Pass 4 — Persian (RTL) UX & accessibility

- Persian digits in prose, Latin digits in instruments (`UiTheme.fa_*` helpers). Any
  hand-formatted `str(value)` shown to the player is a defect.
- Every user-visible string is Persian and wrapped in an explicit RTL paragraph; mixed
  Latin/Persian needs `LTR` isolation or the bidi algorithm reorders it.
- `ui_scale` 85–150 %, `reduce_motion`, focus-trapped overlays (`UiModalStack`), Esc/Back
  unwind, 48 px touch targets, `accessibility_name` on custom controls.
- Contrast: text on the dark-sport surfaces must stay ≥ 4.5:1; check every new token in
  `UiTheme` rather than eyeballing a screenshot.
- `window/handheld/orientation` vs the portrait code paths: if the app is landscape-locked,
  portrait plates/layouts are desktop-only — flag the mismatch instead of "testing" it.

## 5. Pass 5 — release & export hygiene

- `python3 tools/sync_version.py --check` — `VersionInfo`, `export_presets.cfg`, docs agree.
- Android: `permissions/internet` **and** Wi-Fi/multicast permissions are mandatory for LAN;
  a release without them ships a lobby that silently cannot discover peers.
- ABI list vs the README claim (`armeabi-v7a` vs arm64-only has drifted before).
- No absolute keystore paths (they are machine-specific and break every other builder), no
  plaintext release password, no debug keystore in a release preset.
- `exclude_filter` must keep `qa/ tests/ tools/ reports/ .agents/ .claude/ *.md` out of the
  shipped binary; `tools/` now also contains `dev/`.
- Assets: licences in `LICENSES.md` / `THIRD_PARTY_ASSETS.md` must cover every new GLB/texture.

## 6. Severity rubric used in every K2 report

| Level | Definition | Example |
|---|---|---|
| **S1 Blocker** | Crash, data loss, unplayable feature, release impossible | null `multiplayer_peer`, missing internet permission, stale keystore path |
| **S2 Major** | Wrong behaviour in a supported scenario, silent corruption | third peer accepted, settings lost right after a scene change |
| **S3 Minor** | Cosmetic, dead code, doc drift, style | dead signal, `pass` after a comment block, line > 100 |
| **S4 Note** | Observation / question for the owner | landscape lock vs portrait plates |

Every finding needs: `file:line`, why it is wrong, how to reproduce or prove it, blast
radius, and the smallest correct fix. No finding without evidence.

## 7. Deliverables

- `reports/review_<date>_fa.html` — owner-facing Persian report (RTL, severity-ranked,
  evidence per finding, "what I verified" section).
- `reports/findings_<date>.md` — machine/agent-readable register (id, level, file:line,
  status, fix sketch).
- `reports/static_audit.json`, `reports/ci_summary_run_<date>.json`, `reports/soak_*.json`,
  `reports/lan_probe_*.json` — the evidence trail; never delete them mid-review.
- If you touched code: re-run the narrowest suite that covers it **plus** `qa/smoke_boot.gd`,
  and record the before/after check counts.

## 8. Discipline

- Review first, patch second, and never both in the same file without re-running the gate.
- One authoritative implementation per system: if two places compute the same thing, that is
  the finding — not "which one is faster".
- Do not "fix" the transient cold-import font error, the `ObjectDB instances were leaked`
  line at `quit()` in `--script` tools, or `qa/`-only lint noise.
- Record what you did **not** verify (GPU rendering, real Android devices, two physical
  phones on a hotspot). An honest scope beats a green claim.
