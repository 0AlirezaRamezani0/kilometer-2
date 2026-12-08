class_name VehicleVisualModel
extends Node3D

## Interface every car's visual body rig implements, so the garage, customization
## and preview code can stay car-agnostic.
##
## Vehicle rigs may place wheels in the vehicle root or inside the body scene.
## They expose the same appearance contract (paint, finish, tint, headlights,
## graphics tier, cockpit telemetry). `VehicleCustomization` and the showroom talk
## to this base class and never to a concrete rig, keeping the UI car-agnostic.

@export var body_paint_color: Color = Color(0.95, 0.95, 0.96, 1.0):
	set(value):
		body_paint_color = value
		if is_inside_tree():
			_apply_material_tuning()

@export var secondary_trim_color: Color = Color(0.95, 0.95, 0.96, 1.0):
	set(value):
		secondary_trim_color = value
		if is_inside_tree():
			_apply_material_tuning()

@export_range(0.0, 1.0, 0.01) var paint_roughness: float = 0.20
@export_range(0.0, 1.0, 0.01) var paint_metallic: float = 0.25
@export_range(0.15, 0.96, 0.01) var window_glass_opacity: float = 0.56

@export var headlights_enabled: bool = false:
	set(value):
		headlights_enabled = value
		_update_headlights()


## Applies the garage's appearance bundle. Subclasses must override.
func apply_customization_appearance(_paint_color: Color, _roughness: float, _metallic: float, _glass_opacity: float) -> void:
	pass


## Live cockpit + brake-light telemetry. Subclasses must override.
func update_cockpit_telemetry(_steer_ratio: float, _speed_kmh: float, _rpm_norm: float, _braking: bool) -> void:
	pass


## Graphics quality tier (0 = mobile/low … 2 = high). Subclasses must override.
func set_vehicle_lod_tier(_tier: int) -> void:
	pass


## The rig's own visual wheel pivots, in FL/FR/RL/RR order, or an empty array when the
## wheels live outside the rig (the carpack layout instances them under
## `VisualWheels/VisWheel<slot>` on the vehicle root). The controller asks; the rig
## answers. Nothing outside a rig should know which layout a car uses.
func wheel_pivots() -> Array[Node3D]:
	return []


## True when the shared wheel GLB is authored facing one side, so the left slots must be
## flipped 180° about Y. Rigs that author each side correctly return false.
func wheel_mirror_left() -> bool:
	return false


## Collapses static sub-meshes into batched draw calls. Only rigs that are built
## from many separate sub-meshes need this; the base is a no-op.
func enable_runtime_static_batching() -> void:
	pass


## True when the rig exposes body-paint materials the garage can recolour. Each concrete rig
## keeps its material list private, so this answer is queried instead of reaching into
## a subclass field from outside the rig.
func has_tunable_paint() -> bool:
	return false


## True when the rig exposes cabin-window materials the tint control can reach (same story as
## `has_tunable_paint()`: the glass material list is private to each concrete rig.
func has_cabin_window_materials() -> bool:
	return false


## True when `mat` is one of the rig's cabin-window materials (i.e. the tint control may darken
## it). Rigs that do not override this answer false, which is the safe side of the check.
func is_cabin_window_material(_mat: StandardMaterial3D) -> bool:
	return false


## True when the rig can lift its body over the wheels by itself. Rigs that author
## body and wheels inside ONE model (the imported GLB replacement cars) must answer
## true: the shared fallback moves the whole rig node, which would sink the wheels
## into the ground together with the body. The garage asks before the fallback.
func handles_body_lift() -> bool:
	return false


## Body-only vertical offset in metres (negative lowers the body, wheels stay
## grounded). Only rigs that report `handles_body_lift()` are asked.
func set_body_lift(_lift_m: float) -> void:
	pass


## Bounds of one mesh surface in the rig's local space: `{min_y, max_y, size}`. Used by the QA
## suites that must prove which glass is a window and which is a lamp lens.
func measure_surface_bounds(_mesh: Mesh, _surf_idx: int, _rel_tf: Transform3D) -> Dictionary:
	return {}


## Re-applies the current paint/finish/tint. Subclasses must override.
func _apply_material_tuning() -> void:
	pass


## Applies the current headlight state. Subclasses must override.
func _update_headlights() -> void:
	pass
