class_name GauntletTrackData
extends RefCounted

## Surveyed Gauntlet centreline + collision profile.
##
## Source: triangles of res://assets/race/gauntlet.glb (see
## documentation/GAUNTLET_TRACK_SURVEY.md). 36 angular bins around the flat-
## bottom centroid; each point is the radial midpoint of the flat bottom
## (Y 0.20..0.40) in its bin. Closed-loop length 857.89 m at survey scale
## (design expectation ~845 m), scaled by TRACK_SCALE at runtime (below). Godot world coords verified identical to the
## glTF world AABBs at import (no axis flip).
##
## Direction: increasing arc length along the loop AS AUTHORED BELOW.
## The survey bins listed in _XYZ originally ran counter to the art:
## top-down audits of the GLB (chevron apexes, start-line triangles,
## ramp faces) proved the intended travel direction is DECREASING bin
## index, so the point order below is reversed (first point kept) and
## the cross-section profile is mirrored to match the flipped right
## vector. +s now follows the painted direction of the circuit; all
## (s, lateral) data in GauntletPropData/GauntletSpineData use these
## coordinates. "Right" is tangent.cross(UP); positive lateral offsets
## are on the driver's right. AI lanes and the grid stay within
## +/-LANE_LIMIT on the flat bottom; safety walls sit at +/-WALL_OFFSET.
##
## TRACK_SCALE: the whole surveyed track (centreline points, profile
## offsets/heights and the GLB visual node in race_mode) is scaled by this
## factor so the catalog cars keep their true-to-life size on a larger
## circuit (owner correction: enlarge the map, do not shrink the cars).
## 1.18 = inverse of the width shrink that was tried on the car visuals.

const SAMPLE_COUNT := 36
const SUBDIV := 6
## Baked scale: all survey values below are pre-multiplied by 1.20
## (raw GLB units -> runtime metres); no runtime scaling is applied.
const TRACK_SCALE := 1.20

const FLAT_Y := 0.425933
const SHOULDER_Y := 1.77
const WALL_OFFSET := 12.1776
const WALL_TOP_Y := 4.5312
const LANE_LIMIT := 3.6816
const SURVEY_CENTRE_XZ := Vector2(8.53992, 12.15636)
const EXPECTED_LENGTH_M := 1014.0

## Cross-section polyline (offset from centreline, absolute Y), measured:
## flat bottom at FLAT_Y, banked shoulders rising to the 1.22 ledge,
## then sloping safety walls (asymmetric, re-measured from the GLB
## cross-sections; earlier symmetric +/-10.8 m walls sat ~2.5 m
## behind the visible walls, which read as dead colliders).
const PROFILE_OFFSETS: Array[float] = [-12.8148, -12.3192, -11.5404, -9.2040, -8.4960, -7.4340, -6.3720, -5.7348, 4.9560, 5.6640, 6.7260, 7.7880, 8.4960, 10.5492, 11.1864, 11.6820]
const PROFILE_Y: Array[float] = [4.6728, 2.8320, 1.7275, 1.7275, 1.5576, 1.0620, 0.5381, 0.4259, 0.4259, 0.5664, 1.1045, 1.5576, 1.7275, 1.7275, 2.8320, 4.6728]

const _XYZ: Array[float] = [-155.7383, 0.3610, -3.9559, -155.7337, 0.3610, 24.5606, -155.7371, 0.3610, 53.9713, -143.9256, 0.3610, 80.7908, -123.1890, 0.3610, 101.6278, -103.2928, 0.3610, 120.8322, -83.8897, 0.3610, 140.4450, -59.3396, 0.3610, 153.0764, -30.9582, 0.3610, 152.8488, -5.4085, 0.3610, 154.8413, 19.7755, 0.3610, 153.6196, 45.7097, 0.3610, 153.8849, 72.2614, 0.3610, 149.7478, 92.7925, 0.3610, 132.4885, 111.0668, 0.3610, 114.1324, 129.4255, 0.3610, 95.8600, 149.0681, 0.3610, 76.4395, 163.3699, 0.3610, 52.1382, 164.0417, 0.3610, 24.0212, 164.1672, 0.3610, -3.4271, 164.4646, 0.3610, -31.8265, 161.7634, 0.3610, -61.7543, 144.7135, 0.3610, -85.9596, 124.0042, 0.3610, -106.4647, 103.5968, 0.3610, -127.3136, 81.4691, 0.3610, -148.8889, 52.7030, 0.3610, -159.3791, 22.1006, 0.3610, -159.5898, -7.5667, 0.3610, -158.9035, -37.7252, 0.3610, -157.4987, -66.8628, 0.3610, -148.6050, -88.8058, 0.3610, -126.8606, -109.0920, 0.3610, -106.0264, -129.6956, 0.3610, -85.5786, -150.1442, 0.3610, -63.0854, -156.0335, 0.3610, -33.4457]

static var _dense: PackedVector3Array = PackedVector3Array()
static var _dense_cum: Array[float] = []
static var _seg_tangent: Array[Vector3] = []
static var _seg_right: Array[Vector3] = []
static var _seg_len: Array[float] = []
static var _point_curvature: Array[float] = []
static var _length := 0.0

static func _ensure() -> void:
	if not _dense.is_empty():
		return
	var raw: Array[Vector3] = []
	for i in range(SAMPLE_COUNT):
		raw.append(Vector3(_XYZ[i * 3], _XYZ[i * 3 + 1], _XYZ[i * 3 + 2]))
	# Catmull-Rom spline through the survey samples: linear chords cut
	# hairpin corners by metres and misaligned the ribbon with the art.
	# Wall-ray audits against the GLB confirmed the spline centreline
	# matches the visual road within ~0.3 m at every station.
	var dense: Array[Vector3] = []
	for i in range(SAMPLE_COUNT):
		var p0: Vector3 = raw[(i - 1 + SAMPLE_COUNT) % SAMPLE_COUNT]
		var p1: Vector3 = raw[i]
		var p2: Vector3 = raw[(i + 1) % SAMPLE_COUNT]
		var p3: Vector3 = raw[(i + 2) % SAMPLE_COUNT]
		for k in range(SUBDIV):
			var t: float = float(k) / float(SUBDIV)
			var t2: float = t * t
			var t3: float = t2 * t
			dense.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	_dense = PackedVector3Array(dense)
	var n := _dense.size()
	_dense_cum.assign(PackedFloat32Array([0.0]))
	_seg_tangent.clear()
	_seg_right.clear()
	_seg_len.clear()
	var total := 0.0
	for i in range(n):
		var a := _dense[i]
		var b := _dense[(i + 1) % n]
		var d := b - a
		d.y = 0.0
		var l := d.length()
		total += l
		_seg_len.append(l)
		_dense_cum.append(total)
		var t := d / maxf(l, 0.0001)
		_seg_tangent.append(t)
		_seg_right.append(t.cross(Vector3.UP).normalized())
	_length = total
	_point_curvature.clear()
	for i in range(n):
		var t0 := _seg_tangent[(i - 1 + n) % n]
		var t1 := _seg_tangent[i]
		var ang := acos(clampf(t0.dot(t1), -1.0, 1.0))
		var avg_len := maxf((_seg_len[(i - 1 + n) % n] + _seg_len[i]) * 0.5, 0.001)
		_point_curvature.append(ang / avg_len)

static func centreline_points() -> PackedVector3Array:
	_ensure()
	var out := PackedVector3Array()
	for i in range(SAMPLE_COUNT):
		out.append(_dense[i * SUBDIV])
	return out

static func dense_points() -> PackedVector3Array:
	_ensure()
	return _dense

static func dense_rights() -> Array[Vector3]:
	_ensure()
	return _seg_right

static func track_length() -> float:
	_ensure()
	return _length

static func wrap_progress(p: float) -> float:
	_ensure()
	if _length <= 0.0:
		return 0.0
	var w := fmod(p, _length)
	return w + _length if w < 0.0 else w

## Signed shortest delta from a to b along the loop, in (-L/2, L/2].
static func progress_delta(from_p: float, to_p: float) -> float:
	var d := wrap_progress(to_p - from_p)
	if d > _length * 0.5:
		d -= _length
	return d

static func _segment_at(p: float) -> int:
	var w := wrap_progress(p)
	var lo := 0
	var hi := _dense_cum.size() - 2
	while lo < hi:
		var mid := (lo + hi + 1) / 2
		if _dense_cum[mid] <= w:
			lo = mid
		else:
			hi = mid - 1
	return lo

## Point/tangent/right at arc-length progress (metres along the loop).
static func point_at(progress: float) -> Dictionary:
	_ensure()
	var w := wrap_progress(progress)
	var i := _segment_at(w)
	var seg_len := maxf(_seg_len[i], 0.0001)
	var t := clampf((w - _dense_cum[i]) / seg_len, 0.0, 1.0)
	var a := _dense[i]
	var b := _dense[(i + 1) % _dense.size()]
	var point := a.lerp(b, t)
	point.y = FLAT_Y
	return {"point": point, "tangent": _seg_tangent[i], "right": _seg_right[i], "segment": i, "seg_t": t}

## Nearest point on the (dense) centreline to a world position.
## Returns progress (unwrapped relative to hint when given), lateral offset
## (positive = driver right), closest point, tangent/right and 3D distance.
static func nearest_on_track(pos: Vector3, hint_progress: float = NAN) -> Dictionary:
	_ensure()
	var n := _dense.size()
	var best_i := 0
	var best_t := 0.0
	var best_d2 := INF
	for i in range(n):
		var a := _dense[i]
		var b := _dense[(i + 1) % n]
		var ab := b - a
		ab.y = 0.0
		var denom := maxf(ab.length_squared(), 0.0001)
		var tt := clampf((pos - a).dot(ab) / denom, 0.0, 1.0)
		var c := a.lerp(b, tt)
		var d := pos - c
		d.y = 0.0
		var d2 := d.length_squared()
		if d2 < best_d2:
			best_d2 = d2
			best_i = i
			best_t = tt
	var prog := _dense_cum[best_i] + best_t * _seg_len[best_i]
	if not is_nan(hint_progress):
		prog = hint_progress + progress_delta(hint_progress, prog)
	var a2 := _dense[best_i]
	var b2 := _dense[(best_i + 1) % n]
	var closest := a2.lerp(b2, best_t)
	closest.y = FLAT_Y
	var right := _seg_right[best_i]
	var lateral := (pos - closest).dot(right)
	return {"progress": prog, "lateral": lateral, "point": closest, "tangent": _seg_tangent[best_i], "right": right, "distance": sqrt(best_d2), "segment": best_i}

## Grid/recovery pose at a progress + lateral offset, facing along the track.
## Vehicle forward is +Z (VehicleBody3D convention used by the controller);
## local +X is the vehicle's left.
static func pose_at(progress: float, lateral: float) -> Transform3D:
	var d := point_at(progress)
	var origin: Vector3 = d["point"] + (d["right"] as Vector3) * lateral
	origin.y = FLAT_Y + deck_lift_at(progress) + 0.65
	var forward: Vector3 = d["tangent"]
	var left := Vector3.UP.cross(forward).normalized()
	var basis := Basis(left, Vector3.UP, forward)
	return Transform3D(basis.orthonormalized(), origin)

## Raised deck slab under bridge b1 (baked metres): the deck art span
## 685.7..699.3 raw x 1.20. Cars drive on the slab top inside the b1
## tunnel, 0.86 m above the channel ribbon.
const DECK_B1: Array[float] = [823.0, 839.2, 0.86]

## Phase 7 tunnel-aware camera (§9.1): the three tunnel/underpass spans
## projected onto the centreline, portal face to portal face, derived
## from the raw GLB during the Phase 6 clearance probes — the soffit
## (mesh Object_9) measured at y = FLAT_Y + 3.535 over the flat road at
## s330 / s475 / s831, and the b1 deck (DECK_B1 +0.86) lifts its road
## under the SAME absolute soffit. Camera roof math uses TUNNEL_ROOF_Y.
const TUNNEL_SPANS: Array = [
	[318.0, 343.0],  # b3 underpass: portal faces s318 / s343
	[462.0, 487.0],  # b2 underpass: portal faces s462 / s487
	[818.0, 840.0],  # b1 bridge deck: ramp entry s818 / deck end s840
]
const TUNNEL_ROOF_Y: float = 3.961  # absolute soffit (FLAT_Y + 3.535)

static func deck_lift_at(progress: float) -> float:
	var w := wrap_progress(progress)
	var up := smoothstep(DECK_B1[0] - 4.0, DECK_B1[0] + 4.0, w)
	var down := 1.0 - smoothstep(DECK_B1[1] - 4.0, DECK_B1[1] + 4.0, w)
	return DECK_B1[2] * minf(up, down)

## Absolute drive-surface height at (progress, lateral): cross-section
## profile (flat bottom / shoulders / walls) plus the b1 deck lift.
static func profile_y_at(progress: float, lateral: float) -> float:
	var base := FLAT_Y
	var m := PROFILE_OFFSETS.size()
	if lateral <= PROFILE_OFFSETS[0]:
		base = PROFILE_Y[0]
	elif lateral >= PROFILE_OFFSETS[m - 1]:
		base = PROFILE_Y[m - 1]
	else:
		for k in range(m - 1):
			if lateral >= PROFILE_OFFSETS[k] and lateral <= PROFILE_OFFSETS[k + 1]:
				var t := (lateral - PROFILE_OFFSETS[k]) / maxf(PROFILE_OFFSETS[k + 1] - PROFILE_OFFSETS[k], 0.0001)
				base = lerpf(PROFILE_Y[k], PROFILE_Y[k + 1], t)
				break
	return base + deck_lift_at(progress)

static func curvature_at(progress: float) -> float:
	_ensure()
	var i := _segment_at(progress)
	return _point_curvature[i]

## Braking-aware target speed: the minimum speed allowed by curvature ahead,
## relaxed by braking distance. Floor keeps parade/grid speeds sane.
static func target_speed_at(progress: float, v_max: float, lateral_accel: float = 9.0) -> float:
	_ensure()
	var best := v_max
	var dist := 0.0
	var i := _segment_at(progress)
	for k in range(24):
		var idx := (i + k) % _dense.size()
		var curv := maxf(_point_curvature[idx], 0.0001)
		var v_curve := minf(v_max, sqrt(lateral_accel / curv))
		var cand := sqrt(v_curve * v_curve + 2.0 * 5.5 * dist)
		best = minf(best, cand)
		dist += _seg_len[idx]
		if dist > 80.0:
			break
	return clampf(best, 6.5, v_max)
