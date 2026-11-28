---
name: godot-gdscript-hotpath-optimization
description: Eliminates CPU spikes and per-tick allocations in Godot 4 GDScript hot paths (_physics_process, _process, telemetry, spline queries). Covers PackedFloat32Array SoA caches, spatial-coherence window searches, and duplicate-query elimination.
---

# GDScript Hot-Path Optimization

## Golden Rules for 60 Hz Physics & Frame Loops

1. **Zero `Dictionary` lookups in inner loops:** `float(dict["x"])` boxes/unboxes `Variant` on every iteration. Pre-unpack static track/spline arrays into `PackedFloat32Array`s once at `_ready()`.
2. **Exploit temporal/spatial coherence:** A moving vehicle moves < 2 meters per physics tick (`60 Hz`). Search a local window (`±16` samples) around the last known index `_chase_index` first; fall back to a full scan only if the closest sample in the window is farther than `25 m` (e.g., after teleport/reset).
3. **Never recompute the same query multiple times per tick:** Compute `nearest_index(pos)` **once** in `update_telemetry()` and reuse that index for `off_track_depth`, `wrong_way`, and `checkpoint` checks instead of calling helper functions that re-scan the entire track.
4. **Avoid per-frame `Vector2`/`Array`/`String` churn:** Compute squared XZ distances directly with scalars (`dx * dx + dz * dz`) and compare against `threshold * threshold` to skip `sqrt()` inside loops.
5. **Throttle non-critical visual polls:** Decorative animations (gantry idle glow, HUD secondary readouts) should skip redundant property writes when the delta is negligible.

## Example Pattern: Track Centreline SoA Cache
```gdscript
var _sx := PackedFloat32Array()
var _sz := PackedFloat32Array()
var _shw := PackedFloat32Array()
var _syaw := PackedFloat32Array()

func nearest_index_near(pos: Vector3, hint: int) -> int:
	var n := _sx.size()
	if n == 0:
		return 0
	var best := posmod(hint, n)
	var best_d := INF
	for off in range(-16, 17):
		var i := posmod(hint + off, n)
		var dx := _sx[i] - pos.x
		var dz := _sz[i] - pos.z
		var d := dx * dx + dz * dz
		if d < best_d:
			best_d = d
			best = i
	if best_d <= 625.0: # within 25 m -> exact local match
		return best
	return nearest_index(pos) # teleport/reset fallback
```

## Profiling Verification
Always benchmark before and after using `Time.get_ticks_usec()` over 10,000 iterations in a headless Godot script so CPU wins are measured in microseconds, not guessed.
