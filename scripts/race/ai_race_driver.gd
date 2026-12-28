class_name AiRaceDriver
extends Node

## Independent AI driver for one Jolt vehicle (SaipaVehicleController).
## Computes steering/throttle/brake only; the VehicleBody3D physics in the
## vehicle controller produces all motion. The same set_control_inputs()
## interface is used for rivals and for the test-only player-slot driver.
##
## Steering sign convention (verified against the controller):
## set_control_inputs(..., steer_right_positive): +1 = right, -1 = left.
## In vehicle-local space (+Z forward, +X left) a target to the left has
## local.x > 0, so steer_right_positive = -atan2(local.x, local.z) * gain.

enum State { GRID, COUNTDOWN, RACING, AVOIDING, RECOVERING, FINISHED_PARADE }
enum Phase { GRID, COUNTDOWN, RACING, RESULTS }

## Track data class used for the centreline/profile/speed limit (set by the
## race scene). Defaults to the Gauntlet track so the existing race stays
## unchanged.
static var track_data = GauntletTrackData

@export var base_lane: float = 0.0
@export var speed_scale: float = 0.97
@export var max_lateral_accel: float = 10.5

var state: int = State.GRID
var state_time := 0.0
var target_speed := 0.0
var target_lateral := 0.0
var lookahead_point := Vector3.ZERO
var heading_error_deg := 0.0
var steer_out := 0.0
var throttle_out := 0.0
var brake_out := 0.0
var hazard_rel := -1.0
var _prop_latch_lane := NAN
var _prop_latch_s1 := 0.0
var stuck_timer := 0.0
## Progress-based stall detection: speed alone false-fires on the new map's
## climbs (a car doing 30 km/h uphill is not stuck), so the fuse only runs while
## the car is BOTH slow and not gaining arc length.
var _stall_ref_progress := NAN
const STALL_PROGRESS_M := 2.0
var avoid_hold := 0.0
var recovery_count := 0
var recover_cooldown := 0.0
var transition_log: Array[String] = []

## K2 0.3.5 F anticipatory braking (see the speed-control block in _drive_once).
const BRAKE_PREVIEW_BASE_M := 10.0
const BRAKE_PREVIEW_PER_MS := 0.9
const BRAKE_PREVIEW_MAX_M := 55.0
const BRAKE_DECEL_MPS2 := 6.0

const LOOKAHEAD_MIN := 9.0
const LOOKAHEAD_MAX := 30.0
const AVOID_ENTER_M := 14.0
const AVOID_EXIT_M := 18.0
const STUCK_TIME_SEC := 4.0
const PARADE_SPEED := 9.0


static func steer_right_for_local_target(local_target: Vector3) -> float:
	return clampf(-atan2(local_target.x, local_target.z) * 1.9, -1.0, 1.0)


## Lane that steers AWAY from a car ahead: opposite side of the hazard.
static func avoidance_lane(other_lateral: float, my_lateral: float, my_base_lane: float) -> float:
	var diff := other_lateral - my_lateral
	var side := 1.0
	if absf(diff) > 0.3:
		side = -signf(diff)
	else:
		side = 1.0 if my_base_lane >= other_lateral else -1.0
	return clampf(other_lateral + side * 3.4, -track_data.LANE_LIMIT, track_data.LANE_LIMIT)


## Solid on-road props on the racing line (progress s0..s1, lateral
## lat0..lat1), measured from the GLB art (GauntletPropData): every crate
## stack and every ramp. Their faces are near-vertical, so the AI must
## steer around them — with real colliders now fitted it can no longer
## ride through. The crowned spines are deliberately absent (smooth,
## drivable bumps with matching heightfield colliders).
## Derived once from GauntletPropData (crates + both ramp kinds) so the
## avoidance table can never drift from the measured prop data again.
static var _prop_obstacles_cache: Array[Vector4] = []


static func _prop_obstacles() -> Array[Vector4]:
	if not _prop_obstacles_cache.is_empty():
		return _prop_obstacles_cache
	var out: Array[Vector4] = []
	if track_data == GauntletTrackData:
		for row_v in GauntletPropData.CRATES:
			var r: Array = row_v
			out.append(Vector4(float(r[0]), float(r[1]), float(r[2]), float(r[3])))
		for row_v in GauntletPropData.RAMPS_DESC:
			var r: Array = row_v
			out.append(Vector4(float(r[0]), float(r[1]), float(r[2]), float(r[3])))
		for row_v in GauntletPropData.RAMPS_ASC:
			var r: Array = row_v
			out.append(Vector4(float(r[0]), float(r[1]), float(r[2]), float(r[3])))
	out.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.x < b.x)
	_prop_obstacles_cache = out
	return out
const PROP_AVOID_MARGIN := 1.6
const PROP_AVOID_LIMIT := 5.9
const PROP_AVOID_RANGE_M := 65.0


## Lane that steers around the nearest solid prop ahead, or NAN when the
## current target lane is already clear of every prop in range. Candidate
## lanes come from ALL props overlapping the conflict window and are
## validated jointly, so sequential traps (crate stack then ramp face a
## few metres later) resolve to the one lane that clears both.
static func prop_avoidance_lane(my_progress: float, my_lateral: float, current_target: float) -> float:
	return prop_avoidance_info(my_progress, my_lateral, current_target).x


## Like prop_avoidance_lane but also returns the conflict obstacle's end
## progress (z), so the caller can latch the lane until past the prop.
static func prop_avoidance_info(my_progress: float, my_lateral: float, current_target: float) -> Vector3:
	var best_rel := PROP_AVOID_RANGE_M
	var conflict := Vector4.ZERO
	var conflict_rel0 := 0.0
	var conflict_rel1 := 0.0
	var found := false
	for ob_v in _prop_obstacles():
		var ob: Vector4 = ob_v
		var rel0: float = track_data.progress_delta(my_progress, ob.x)
		var rel1: float = track_data.progress_delta(my_progress, ob.y)
		var rel := rel0
		if rel0 < 0.0 and rel1 > 0.0:
			rel = 0.0
		if rel < -2.0 or rel > best_rel:
			continue
		var lo: float = ob.z - PROP_AVOID_MARGIN
		var hi: float = ob.w + PROP_AVOID_MARGIN
		if current_target < lo or current_target > hi:
			continue
		conflict = ob
		conflict_rel0 = rel0
		conflict_rel1 = rel1
		best_rel = rel
		found = true
	if not found:
		return Vector3(NAN, 0.0, 0.0)
	var win_lo: float = conflict_rel0 - 6.0
	var win_hi: float = conflict_rel1 + 16.0
	# Tier 1 lanes stay off the walls (|lane| <= 5.2: car edge clears the
	# wall base); tier 2 allows full escape lanes when no tier-1 lane
	# clears the whole corridor.
	for tier_limit in [5.2, PROP_AVOID_LIMIT]:
		var cands: Array[float] = []
		for ob_v in _prop_obstacles():
			var ob: Vector4 = ob_v
			var rz0: float = track_data.progress_delta(my_progress, ob.x)
			var rz1: float = track_data.progress_delta(my_progress, ob.y)
			if rz1 < win_lo or rz0 > win_hi:
				continue
			var zlo: float = ob.z - PROP_AVOID_MARGIN
			var zhi: float = ob.w + PROP_AVOID_MARGIN
			if zlo >= -tier_limit:
				cands.append(zlo)
			if zhi <= tier_limit:
				cands.append(zhi)
		cands.sort_custom(func(a: float, b: float) -> bool: return absf(a - my_lateral) < absf(b - my_lateral))
		for cand_v in cands:
			var cand: float = cand_v
			if _lane_clear_near(my_progress, win_lo, win_hi, cand):
				return Vector3(cand, conflict.x, conflict.y)
	# No jointly-clear lane: fall back to the conflict's nearer edge.
	var left_edge: float = clampf(conflict.z - PROP_AVOID_MARGIN, -PROP_AVOID_LIMIT, PROP_AVOID_LIMIT)
	var right_edge: float = clampf(conflict.w + PROP_AVOID_MARGIN, -PROP_AVOID_LIMIT, PROP_AVOID_LIMIT)
	var fallback: float = left_edge if absf(left_edge - my_lateral) <= absf(right_edge - my_lateral) else right_edge
	return Vector3(fallback, conflict.x, conflict.y)


## Relative progress of the nearest prop ahead (0 when inside one).
static func _nearest_prop_rel(my_progress: float) -> float:
	var best := 1e9
	for ob_v in _prop_obstacles():
		var ob: Vector4 = ob_v
		var rel0: float = track_data.progress_delta(my_progress, ob.x)
		var rel1: float = track_data.progress_delta(my_progress, ob.y)
		var rel := rel0
		if rel0 < 0.0 and rel1 > 0.0:
			rel = 0.0
		if rel >= -2.0:
			best = minf(best, rel)
	return best


## True when `lane` stays outside every prop band whose s-interval (in
## relative progress) overlaps [rel_lo, rel_hi]. Boundary lanes count as
## clear (they sit exactly PROP_AVOID_MARGIN from the prop edge).
static func _lane_clear_near(my_progress: float, rel_lo: float, rel_hi: float, lane: float) -> bool:
	for ob_v in _prop_obstacles():
		var ob: Vector4 = ob_v
		var rz0: float = track_data.progress_delta(my_progress, ob.x)
		var rz1: float = track_data.progress_delta(my_progress, ob.y)
		if rz1 < rel_lo or rz0 > rel_hi:
			continue
		if lane > ob.z - PROP_AVOID_MARGIN and lane < ob.w + PROP_AVOID_MARGIN:
			return false
	return true


func _set_state(new_state: int, reason: String) -> void:
	if new_state == state:
		return
	transition_log.append("t=%.2f %s->%s (%s)" % [state_time, _state_name(state), _state_name(new_state), reason])
	if transition_log.size() > 64:
		transition_log.remove_at(0)
	state = new_state
	state_time = 0.0


func _state_name(s: int) -> String:
	return ["GRID", "COUNTDOWN", "RACING", "AVOIDING", "RECOVERING", "FINISHED_PARADE"][s]


func state_name() -> String:
	return _state_name(state)


func reset_driver_state(clear_recoveries: bool = true) -> void:
	state = State.GRID
	state_time = 0.0
	stuck_timer = 0.0
	_stall_ref_progress = NAN
	_prop_latch_lane = NAN
	_prop_latch_s1 = 0.0
	avoid_hold = 0.0
	recover_cooldown = 0.0
	steer_out = 0.0
	throttle_out = 0.0
	brake_out = 0.0
	hazard_rel = -1.0
	if clear_recoveries:
		recovery_count = 0
	transition_log.clear()


## One control step. `others` entries: {progress, lateral, speed, finished}.
## `my_progress` is the racer's unwrapped arc-length progress in metres.
func update_driver(delta: float, vehicle: SaipaVehicleController, others: Array, race_phase: int, my_progress: float, my_lateral: float, finished_flag: bool) -> Dictionary:
	state_time += delta
	recover_cooldown = maxf(0.0, recover_cooldown - delta)
	if race_phase == Phase.GRID:
		_set_state(State.GRID, "race phase grid")
		_apply(vehicle, 0.0, 0.0, 0.0, true)
		return _telemetry()
	if race_phase == Phase.COUNTDOWN:
		_set_state(State.COUNTDOWN, "race phase countdown")
		_apply(vehicle, 0.0, 0.0, 0.0, true)
		return _telemetry()

	var speed_mag := Vector3(vehicle.linear_velocity.x, 0.0, vehicle.linear_velocity.z).length()
	var fwd_speed := vehicle.forward_speed_mps
	var v_max := minf(float(vehicle.max_forward_speed_kmh) / 3.6, 46.0) * speed_scale
	var desired_v: float = track_data.target_speed_at(my_progress, v_max, max_lateral_accel)
	# --- K2 0.3.5 F: anticipatory corner braking -------------------------
	# The base controller only sees the speed limit at the car's own progress,
	# so a fast car reaches a tight bend already above the safe speed and has
	# to brake late (or overshoot). Preview the limit one braking distance
	# ahead and cap the current speed to what can still be shed in time:
	#     v_allow = sqrt(v_ahead^2 + 2 * a_brake * d_preview)
	# This is AI-only: it changes the requested input, never the vehicle.
	var preview_d := clampf(BRAKE_PREVIEW_BASE_M + fwd_speed * BRAKE_PREVIEW_PER_MS, BRAKE_PREVIEW_BASE_M, BRAKE_PREVIEW_MAX_M)
	var v_ahead: float = track_data.target_speed_at(my_progress + preview_d, v_max, max_lateral_accel)
	var v_allow := sqrt(maxf(v_ahead * v_ahead + 2.0 * BRAKE_DECEL_MPS2 * preview_d, 0.0))
	desired_v = minf(desired_v, v_allow)

	# --- car ahead: closest rival in the same corridor ahead of me ---
	hazard_rel = -1.0
	var hazard_speed := 0.0
	var hazard_lat := 0.0
	var hazard_found := false
	for o in others:
		var rel: float = track_data.progress_delta(my_progress, float(o["progress"]))
		if rel <= 0.0 or rel > 26.0:
			continue
		var lat_diff := absf(float(o["lateral"]) - my_lateral)
		if lat_diff > 2.4:
			continue
		if not hazard_found or rel < hazard_rel:
			hazard_found = true
			hazard_rel = rel
			hazard_speed = float(o["speed"])
			hazard_lat = float(o["lateral"])

	target_lateral = clampf(base_lane, -track_data.LANE_LIMIT, track_data.LANE_LIMIT)
	var can_avoid := false
	if hazard_found:
		# Brake proportionally when closing on a slower vehicle.
		if finished_flag:
			desired_v = minf(desired_v, PARADE_SPEED)
		else:
			desired_v = minf(desired_v, hazard_speed + maxf(0.0, hazard_rel - 3.5) * 0.55)
			if hazard_rel < 7.0 and speed_mag > hazard_speed + 1.0:
				desired_v = minf(desired_v, hazard_speed)
		var away := avoidance_lane(hazard_lat, my_lateral, base_lane)
		if absf(away - hazard_lat) >= 1.6:
			can_avoid = true
			target_lateral = away

	# Prop avoidance latches: hold the escape lane until past the prop,
	# otherwise the target falls back to base lane inside the band and
	# the car oscillates into the prop corner. Slow down while avoiding.
	var info_target: float = _prop_latch_lane if is_finite(_prop_latch_lane) else target_lateral
	var prop_info := prop_avoidance_info(my_progress, my_lateral, info_target)
	if not is_nan(prop_info.x):
		_prop_latch_lane = prop_info.x
		_prop_latch_s1 = prop_info.z
	if is_finite(_prop_latch_lane):
		if track_data.progress_delta(my_progress, _prop_latch_s1) < -8.0:
			_prop_latch_lane = NAN
		else:
			target_lateral = _prop_latch_lane
			desired_v = minf(desired_v, 15.0)
	if _nearest_prop_rel(my_progress) < 40.0:
		desired_v = minf(desired_v, 16.0)

	if finished_flag:
		desired_v = minf(desired_v, PARADE_SPEED)
		target_lateral = clampf(target_lateral, -1.0, 1.0)
		if state != State.RECOVERING:
			_set_state(State.FINISHED_PARADE, "finished, parade speed")
	elif state != State.RECOVERING:
		if can_avoid and hazard_rel >= 0.0 and hazard_rel < AVOID_ENTER_M:
			avoid_hold = 0.6
			_set_state(State.AVOIDING, "hazard %.1f m ahead" % hazard_rel)
		elif state == State.AVOIDING:
			avoid_hold -= delta
			if (not hazard_found or hazard_rel > AVOID_EXIT_M) and avoid_hold <= 0.0:
				_set_state(State.RACING, "hazard cleared")
			else:
				target_lateral = clampf(target_lateral, -track_data.LANE_LIMIT, track_data.LANE_LIMIT)
		else:
			_set_state(State.RACING, "racing")

	if absf(my_lateral) > 7.5:
		desired_v = minf(desired_v, 10.0)
	target_speed = desired_v

	# --- pure pursuit on the surveyed centreline ---
	var ld := clampf(7.0 + speed_mag * 0.42, LOOKAHEAD_MIN, LOOKAHEAD_MAX)
	if state == State.AVOIDING:
		ld *= 0.8
	if is_finite(_prop_latch_lane):
		# Tighter pursuit while holding an escape lane: cuts the ~0.4 m
		# lateral tracking error that clipped prop corners.
		ld *= 0.55
	var at: Dictionary = track_data.point_at(my_progress + ld)
	var right: Vector3 = at["right"]
	lookahead_point = (at["point"] as Vector3) + right * target_lateral
	# The active map has real elevation: keep the pursuit target on the road
	# surface it actually drives on instead of a scalar flat reference.
	lookahead_point.y = float((at["point"] as Vector3).y)
	var local := vehicle.to_local(lookahead_point)
	heading_error_deg = rad_to_deg(atan2(local.x, local.z))
	var desired_steer := steer_right_for_local_target(local)
	# Rate-limit steering change (no spikes / oscillation).
	var max_step := 3.2 * delta
	steer_out = clampf(desired_steer, steer_out - max_step, steer_out + max_step)
	steer_out = clampf(steer_out, -1.0, 1.0)

	# --- speed control ---
	var err := desired_v - fwd_speed
	throttle_out = clampf(err * 0.24, 0.0, 1.0) if err > 0.0 else 0.0
	if err < -0.4:
		brake_out = clampf(-err * 0.32, 0.0, 1.0)
	else:
		brake_out = 0.0
	if err < -7.0:
		brake_out = 1.0

	# --- stuck detection (longer fuse while blocked by a car ahead, so a
	# jam against a prop face still recovers instead of freezing forever) ---
	var blocked := hazard_found and hazard_rel < 8.0
	if is_nan(_stall_ref_progress):
		_stall_ref_progress = my_progress
	var gained := track_data.progress_delta(_stall_ref_progress, my_progress)
	if gained >= STALL_PROGRESS_M or gained < -STALL_PROGRESS_M:
		_stall_ref_progress = my_progress
		gained = 0.0
	var slow_and_pinned := speed_mag < 1.2 and gained < STALL_PROGRESS_M and throttle_out > 0.15
	if slow_and_pinned and state != State.RECOVERING:
		stuck_timer += delta
	else:
		stuck_timer = maxf(0.0, stuck_timer - delta * 2.0)
	var stuck_limit := 25.0 if blocked else STUCK_TIME_SEC
	if stuck_timer >= stuck_limit and recover_cooldown <= 0.0:
		_recover(vehicle, my_progress, my_lateral)
		stuck_timer = 0.0
		recover_cooldown = 3.0
		_apply(vehicle, 0.0, 0.0, 0.0, true)
		return _telemetry()

	_apply(vehicle, throttle_out, brake_out, steer_out, false)
	return _telemetry()


func _apply(vehicle: SaipaVehicleController, throttle: float, brake: float, steer_right: float, handbrake: bool) -> void:
	throttle_out = throttle
	brake_out = brake
	steer_out = steer_right
	vehicle.set_control_inputs(throttle, brake, steer_right, handbrake)


## True when track point (s, lat) falls inside a solid prop band (expanded
## by `pad`). Used to keep recovery teleports out of crates/ramps.
static func _point_in_prop(s: float, lat: float, pad: float = 1.7) -> bool:
	for ob_v in _prop_obstacles():
		var ob: Vector4 = ob_v
		if lat < ob.z - pad or lat > ob.w + pad:
			continue
		if track_data.progress_delta(ob.x, s) > -pad and track_data.progress_delta(s, ob.y) > -pad:
			return true
	return false


## Marshal Recovery: the ONLY place a racing vehicle is repositioned.
## Places it on the surveyed centreline a few metres ahead of where it
## stuck, at the first nearby point clear of every prop — recovering in
## place would just nose it straight back into the same face.
func _recover(vehicle: SaipaVehicleController, my_progress: float, my_lateral: float) -> void:
	recovery_count += 1
	_set_state(State.RECOVERING, "stuck %.1fs at progress %.1f" % [stuck_timer, my_progress])
	var lat := clampf(my_lateral, -2.0, 2.0) if absf(my_lateral) < 7.0 else clampf(base_lane, -2.0, 2.0)
	var chosen_s: float = my_progress + 16.0
	var chosen_lat: float = lat
	for step in range(22):
		var probe: float = my_progress + 16.0 + float(step) * 2.0
		if _point_in_prop(probe, lat):
			continue
		var land_lat: float = lat
		var info := prop_avoidance_info(probe, lat, lat)
		if not is_nan(info.x):
			land_lat = clampf(info.x, -PROP_AVOID_LIMIT, PROP_AVOID_LIMIT)
			if _point_in_prop(probe, land_lat):
				continue
			var rel0: float = track_data.progress_delta(probe, info.y)
			if rel0 < 28.0 and absf(lat - land_lat) > 0.3:
				continue
		chosen_s = probe
		chosen_lat = land_lat
		break
	_prop_latch_lane = chosen_lat
	_prop_latch_s1 = chosen_s
	# Round 4: recovery drops the car ON the road (raycast), not 0.62 m above it.
	# Only RioTrackData exposes grounded_pose(); the Gauntlet data (used by its
	# own test scene) is a flat profile and returns the surveyed pose.
	var pose: Transform3D = _recovery_pose(vehicle, chosen_s, chosen_lat)
	vehicle.reset_vehicle(pose)
	_set_state(State.RACING if absf(my_lateral) < 10.0 else State.AVOIDING, "recovered to surveyed pose")

## Recovery pose for the active track data class. RioTrackData raycasts onto
## the real road; the Gauntlet data (its own test scene) is a flat profile and
## returns the surveyed pose.
static func _recovery_pose(vehicle: Node3D, progress: float, lateral: float) -> Transform3D:
	if track_data == RioTrackData:
		return RioTrackData.grounded_pose(vehicle.get_world_3d(), progress, lateral, [vehicle])
	return track_data.pose_at(progress, lateral)

func _telemetry() -> Dictionary:
	return {
		"state": state_name(),
		"target_speed": target_speed,
		"target_lateral": target_lateral,
		"steer": steer_out,
		"throttle": throttle_out,
		"brake": brake_out,
		"lookahead_point": lookahead_point,
		"heading_error_deg": heading_error_deg,
		"hazard_rel": hazard_rel,
		"stuck_timer": stuck_timer,
		"recoveries": recovery_count,
	}
