extends SceneTree

## Renders the garage card images for the vehicle rail **with the game's own showroom**.
##
##   xvfb-run -a godot --path . --script res://tools/capture_vehicle_cards.gd
##   → assets/ui/vehicle_cards/card_<slug>.webp  (800x500, 6 cars, ~60 KB each)
##   → then (once, so the engine has .import files):  godot --headless --import
##
## Cards are lossy WebP: a 800x500 PNG of a lit 3D render is ~500 KB, WebP q0.88 is ~60 KB,
## and the whole set has to ship inside the APK. Godot 4 imports .webp natively.
##
## The cards used to be photographs sourced from car media; they are now offscreen
## renders of `main_menu.tscn`'s showroom (garage diorama, graded materials, key/fill/rim
## lighting) so the picker shows exactly what the player is about to drive. The UI is
## hidden, a dedicated product camera frames the car from a front three-quarter angle and
## the resulting frame is written at 1000x625 then downsized to the 800x500 card size.

const CATALOG := preload("res://scripts/vehicle/vehicle_catalog.gd")
const SLUGS: Dictionary = {
	"sport_pride": "pride",
	"veh_01_ikco_tara": "tara",
	"veh_02_megan": "megan",
	"veh_03_pride_132": "pride132",
	"veh_04_quick": "quick",
	"veh_05_samand_ef7": "samand",
}
const OUT_DIR := "res://assets/ui/vehicle_cards/"
const SHOT := Vector2i(1600, 1000)
const CARD := Vector2i(800, 500)
const CARD_WEBP_QUALITY := 0.88
## Framing of the card camera: a 3/4 front view, far enough to stay inside the garage, with the
## distance derived from the car's own bounding sphere so every card is framed the same way.
## The menu keeps re-fitting its showroom camera every frame, so the card camera is a *separate*
## Camera3D that simply becomes current.
const CARD_FOV := 55.0
const CARD_YAW_DEG := -38.0
const CARD_PITCH_DEG := 12.0
## Distance = bounding-sphere radius / sin(fov/2), i.e. "just fits", scaled by this.
const CARD_FILL := 0.74
const CARD_AIM_HEIGHT := 0.13


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	SettingsManager.load_settings()
	SettingsManager.graphics_tier = 2
	DisplayServer.window_set_size(SHOT)
	root.size = SHOT

	var menu := (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	await process_frame
	await process_frame
	# The menu UI lives in a CanvasLayer: hide the whole layer, keep the 3D showroom.
	var layer := menu.get_node_or_null("MenuLayer") as CanvasLayer
	if layer != null:
		layer.visible = false
	# The showroom's own lights, room and materials, with a product camera of our own.
	var cam := Camera3D.new()
	cam.name = "CardCam"
	cam.fov = CARD_FOV
	cam.near = 0.05
	cam.far = 300.0
	root.add_child(cam)
	cam.current = true

	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--veh="):
			only = a.substr(6)

	for i in range(CATALOG.get_count()):
		var entry: Dictionary = CATALOG.get_entry(i)
		var vid := str(entry["id"])
		if only != "" and vid != only:
			continue
		var slug := str(SLUGS.get(vid, vid))
		SettingsManager.set_selected_vehicle(i)
		menu.call("_show_vehicle", i, false)
		for _f in range(16):
			await process_frame
		var holder := menu.get_node_or_null("ShowroomCar") as Node3D
		# The previous car is released with queue_free(), so the node name collides and Godot
		# renames the fresh instance; find the car by what it *is*, not by its name.
		var car := _find_car(holder) if holder != null else null
		if car == null:
			push_error("capture_vehicle_cards: no showroom car for %s" % vid)
			continue
		var aabb := _world_aabb(car)
		var center := aabb.get_center()
		var radius := maxf(aabb.size.length() * 0.5, 0.5)
		var yaw := deg_to_rad(CARD_YAW_DEG)
		var pitch := deg_to_rad(CARD_PITCH_DEG)
		var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
		var dist := radius / sin(deg_to_rad(CARD_FOV * 0.5)) * CARD_FILL
		cam.global_position = center + dir * dist
		cam.look_at(center + Vector3(0.0, aabb.size.y * CARD_AIM_HEIGHT, 0.0), Vector3.UP)
		for _f in range(4):
			await process_frame
		RenderingServer.viewport_set_update_mode(root.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_ALWAYS)
		await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.resize(CARD.x, CARD.y, Image.INTERPOLATE_LANCZOS)
		var path := "%scard_%s.webp" % [OUT_DIR, slug]
		var err := img.save_webp(ProjectSettings.globalize_path(path), true, CARD_WEBP_QUALITY)
		print("card %-18s -> %s (err=%d) aabb=%s" % [vid, path, err, str(aabb.size.snapped(Vector3.ONE * 0.01))])
	print("== done — run `godot --headless --import` so the new cards get .import files")
	quit(0)


## First descendant of the turntable holder that carries meshes (the showroom car).
func _find_car(holder: Node3D) -> Node3D:
	for ch in holder.get_children():
		if ch is Node3D and not (ch as Node3D).find_children("*", "MeshInstance3D", true, false).is_empty():
			return ch as Node3D
	return null


func _world_aabb(root_node: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var mi := n as MeshInstance3D
			var box: AABB = mi.global_transform * mi.get_aabb()
			out = box if first else out.merge(box)
			first = false
		for ch in n.get_children():
			stack.append(ch)
	return out
