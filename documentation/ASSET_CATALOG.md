# Kilometer 2 — Asset Catalog

All 3D content ships as GLB (textures embedded) with the extracted PNG textures kept beside the GLBs as editable sources. Per-vehicle measurements below come from the original asset-pipeline manifests (folded into this document in 4.0.0 when the manifest files were retired).

## 1. Vehicles (playable & showroom)

Catalog source of truth at runtime: `scripts/vehicle/vehicle_catalog.gd`. Scenes per vehicle in `scenes/vehicle/`: `*_vehicle.tscn` (physics), `*_visual.tscn` (body rig), `*_showcase.tscn` (showroom: body + 4 wheels).

| # | Vehicle | Assets (`assets/vehicle/…`) | Body tris | In-game tris* | Size L×W×H (m) | Wheel r (m) | Mass (kg) |
|---|---|---|---|---|---|---|---|
| 0 | Sport Pride (Tuned) — default | `saipa_pride_body.glb`, `saipa_pride_wheel.glb` + 15 textures | — | — | — | 0.3032 | 950 |
| 1 | IKCO Tara | `carpack/veh_01_ikco_tara/` (body+wheel GLB, 8 textures) | 68,024 | 96,324 | 4.93×2.05×1.59 | 0.3364 | 1,220 |
| 2 | Renault Megan | `carpack/veh_02_megan/` (17 textures) | 120,335 | 152,335 | 4.66×2.05×1.70 | 0.3213 | 1,315 |
| 3 | Saipa Pride 132 | `carpack/veh_03_pride_132/` (8 textures) | 137,152 | 169,152 | 4.42×2.10×1.59 | 0.3303 | 935 |
| 4 | Saipa Quick | `carpack/veh_04_quick/` (3 textures) | 44,966 | 60,466 | 4.54×2.20×1.69 | 0.3173 | 1,065 |
| 5 | IKCO Samand EF7 | `carpack/veh_05_samand_ef7/` (8 textures) | 60,530 | 92,518 | 4.53×2.06×1.40 | 0.2931 | 1,240 |

\* body + 4 wheels as instanced at runtime.

**Provenance & licenses.** Sport Pride: provided by the project requester (`sport_pride.zip`, Drive file `12WpIbCYEXizSI5hXNgRenHnaEH6ZEn_1`, SHA-256 `e03c31d4…b763509`); embedded upstream credit "Pride Tuning M-T ;) @GTA_SA_MT"; **no explicit license in the source archive** — see the trademark/redistribution warning in `LICENSES.md` §3 before any commercial release. The 5-car pack was provided through the same project pipeline (FBX → optimized GLB); treat with the same caution. Real brand names/decals (Saipa, IKCO, Renault, Bride, Yokohama, etc.) remain their owners' trademarks.

## 1b. Showroom environment (v0.1-b4)

| File | Format | Size | Content | Licence |
|---|---|---|---|---|
| `assets/environment/garage/garage_desert.glb` (parity check: `assets/environment/garage/CONVERSION_VERIFICATION.md` — 49 meshes / 10 315 tris / 16 materials / identical bounds vs the delivered FBX) | glTF 2.0 (binary) | 6.0 MB | Desert garage diorama: 49 meshes / 16 materials / 10 315 tris / 12 base-colour textures; 16 x 16 m interior, turntable circle Ø 5.5 m centred at the origin, entrance canopy toward +Z, ~12 m tall with the `GARAGE` roof sign | CC BY-NC 4.0 (DevPoly3D) |

Runtime treatment (see `scripts/ui/main_menu.gd`): the roof/parapet slabs above 6.3 m are
dropped so the orbit camera stays inside the workshop, all meshes are merged into one `ArrayMesh`
with one surface per material (49 → ≤16 draw calls), the materials are graded to the graphite
night-studio palette, and the car sits on the raised turntable (y ≈ 0.19 m).

## 1c. Driving map — «MAP V3» industrial depot (v0.3.3)

| File | Format | Size | Content | Licence |
|---|---|---|---|---|
| `assets/map/depot_map_v3.glb` | glTF 2.0 (binary, textures embedded) | 29.5 MB on disk (~5.9 MB inside Godot after import) | 1 mesh / **61 primitives = 61 draw calls** / 255,306 tris / 55 textures; 446.0 × 397.9 m walled depot (7 hangar variants, oil tanks, cargo containers, pallets, pipes, generators, concrete fence, road ribbon) | supplied by the project owner, no licence statement — `LICENSES.md` §10 |
| `assets/map/asphalt_ground.jpg` | JPEG 1024² | 425 KB | the map's own seamless asphalt, re-used for the 1,200 m ground plate (8 m tile) | same as above |
| `assets/map/obstacles.json` | JSON | 46 KB | **832** axis-aligned collision boxes surveyed from the GLB (1 m occupancy raster + greedy cover) | generated — MIT (project code) |
| `assets/map/ground.json` | JSON | <1 KB | yard plane height (0.06 m), surveyed spawn (45.50, 0.06, −85.45, yaw 90°) and map bounds | generated — MIT |

Regenerate the two plans with `python3 tools/map_survey/survey.py` after any art change; the
runtime treatment (embedded import, shadow pruning, one ground plate) is documented in
`documentation/DEPOT_MAP.md`.

## 2. Fonts

| Files | Purpose | License |
|---|---|---|
| `assets/fonts/Estedad-Regular/Medium/Bold/Black.ttf` (Amin Abedi) | All Persian UI text; Medium is the project default font | SIL OFL-1.1 — `assets/fonts/OFL-Estedad.txt` |
| `assets/fonts/Changa-ExtraBold.ttf` | Latin instrument numerals only (speed, rpm, timer, IP) | SIL OFL-1.1 — `assets/fonts/OFL-Changa.txt` |
| `assets/fonts/Vazirmatn-Regular/Medium/Bold.ttf` (v33.003) | Kept, not referenced since B8 | SIL OFL-1.1 — `assets/fonts/OFL.txt` |

### UI art (v0.1-b3)
- Icons: 46 vector glyphs in `scripts/ui/ui_icon.gd` (inline SVG rendered at runtime) — MIT (project code).
- Instrument cluster, switches, slider knobs, focus rings: drawn in code from `UiTheme` tokens.
- Retained but unreferenced: `assets/ui/softline/` (Softline UI Kit) and `assets/ui/ville/` (Racing HUD/UI kits) — see `THIRD_PARTY_ASSETS.md`.

## 3. Procedural / code-generated content (no external files)

- Depot map ground plate, surveyed collision and spawn (`scripts/map/depot_map.gd`, `tools/map_survey/survey.py`, `assets/map/{obstacles,ground}.json`) — MIT (project code).
- «MAP V3» depot geometry (`assets/map/depot_map_v3.glb`) — supplied asset, see `THIRD_PARTY_ASSETS.md` §9 and `LICENSES.md` §10.
- Showroom stage, lighting and UI (built in code) — MIT.
- `icon.svg` — project icon.

## 4. Imagery & reports (not game assets)

- `reports/screenshots/` — 15 capture-tool renders + 1 editor capture for review/documentation; excluded from exports.
- `reports/physics_metrics.json`, `reports/integration_metrics.json` — regenerated by test suites on each full run.

## 5. Engine

Godot 4.7.2 + Jolt Physics ship inside exported builds under their MIT licenses (`LICENSES.md` §4).
