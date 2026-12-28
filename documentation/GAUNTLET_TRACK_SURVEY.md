# Gauntlet track survey (assets/race/gauntlet.glb)

Method: triangles parsed directly from the GLB binary chunk (no Blender, no
trimesh). glTF world transforms were composed per node; the resulting world
AABBs were verified identical in Godot 4.7.2 after import (e.g. node
`Object_9` global AABB matches to 1e-3 m), so surveyed coordinates are used
as Godot world coordinates without axis conversion.

## Classification

- 102 mesh primitives total. 87 loop-spanning primitives form the track and
  its scenery; 3 primitives are skybox shells and are hidden at runtime by
  global-AABB rule (>400 m wide): nodes `Object_208`, `Object_209`,
  `Object_210` (the last spans ±739 m, Y -106..443). No track surface is
  hidden by that rule.
- GLB metadata declares: title "rumble racing - the gauntlet", author
  `amogusstrikesback2`, licence `CC-BY-4.0`, generator `Sketchfab-0.28.0`.
  This is the declaration inside the file; redistribution/release still
  needs the owner's decision (see THIRD_PARTY_ASSETS.md).

## Centreline (36 measured samples)

Flat-bottom vertices (0.20 < Y < 0.40) across the road primitives:
25,982 vertices, median Y = 0.3008 m, centroid XZ = (6.031, 8.585).
Each of 36 angular bins (10°) contributes the radial midpoint between the
2nd and 98th radius percentiles of its flat-bottom vertices; Y is the bin
median. Stored in `scripts/race/gauntlet_track_data.gd` (regenerable from
the survey script output kept with the evidence logs).

- Closed length: **857.89 m** (expectation ~845 m, difference +12.89 m / +1.5%)
- Last-to-first sample spacing: 23.76 m (no seam jump; density is uniform)
- Flat-bottom radial width per bin: min 8.38 m, median 11.43 m, max 15.12 m
  (radial measure overestimates perpendicular width near corners)

## Cross-section profile (measured, lateral bins vs fitted centreline)

Median surface height by lateral offset (driver-right positive):

| lateral (m) | median Y (m) |
|---|---|
| -8 .. -6 | 1.25 |
| -6 .. -5 | 1.21 |
| -5 .. -4 | 0.80 |
| -4 .. +5 | 0.301 (flat bottom) |
| +5 .. +6 | 0.80 |
| +6 .. +9 | 1.25 |

Collision profile used (`GauntletTrackData.PROFILE_*`): flat bottom
Y = 0.3008 for |offset| <= 4.5 m, shoulders rising through (5.5 m, 0.80) to
Y = 1.25 at 8.0 m, plateau to vertical safety walls at +/-10.8 m up to
Y = 3.2 m. Grid and AI lanes stay within +/-2.6 m on the flat bottom.
The ribbon is densified x6 (216 segments) and emitted in both windings;
there is deliberately no flat road plate, no +/-13 m walls, and no
full-track triangle collider.

## Limitations

- Bin-midpoint fitting rounds the octagon corners slightly (samples straddle
  corners); lateral fitting error against individual triangles was not
  numerically certified beyond the profile table above.
- Radial widths at corner bins are not perpendicular widths.
- Direction of travel follows increasing atan2(z, x); the static model has
  no intrinsic direction, so this is a documented convention, applied
  consistently by grid, AI, laps and minimap.
