extends SceneTree

## Exports each catalog car — body, wheels, glass, interior — as one glTF binary so an
## external renderer (Blender) can light it properly instead of shooting it in the game's
## own viewport. The assembly logic (wheel mounts, LOD split, paint) lives in the vehicle
## scenes, so this tool instances the *showcase* scene and lets it build itself.
##
##   xvfb-run -a godot --path . --script res://tools/export_car_glb.gd
##   → tools/_car_glb/<slug>.glb   (6 files, one per car)
##
## The GLBs are build artifacts: they are regenerated on demand and are not shipped.

const CATALOG := preload("res://scripts/vehicle/vehicle_catalog.gd")
const OUT_DIR := "res://tools/_car_glb/"
## Catalog id → showcase scene name (the Sport Pride's art predates the `veh_*` naming).
const SCENES: Dictionary = {
	"sport_pride": "saipa_pride",
}
const SLUGS: Dictionary = {
	"sport_pride": "pride",
	"veh_01_ikco_tara": "tara",
	"veh_02_megan": "megan",
	"veh_03_ikco_dena_plus": "dena_plus",
	"veh_04_ikco_peugeot_pars_tu5": "pars_tu5",
	"veh_05_peugeot_206_sd": "206_sd",
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--veh="):
			only = a.substr(6)
	for i in range(CATALOG.get_count()):
		var entry := CATALOG.get_entry(i)
		var vid := str(entry["id"])
		if only != "" and vid != only:
			continue
		var slug := str(SLUGS.get(vid, vid))
		var scene_path := "res://scenes/vehicle/%s_showcase.tscn" % str(SCENES.get(vid, vid))
		if not ResourceLoader.exists(scene_path):
			print("skip %s (no showcase scene)" % vid)
			continue
		var packed := load(scene_path) as PackedScene
		var node := packed.instantiate() as Node3D
		root.add_child(node)
		# `_ready()` assembles wheels/LOD/materials; give it a frame to finish.
		for _f in range(3):
			await process_frame
		var meshes := node.find_children("*", "MeshInstance3D", true, false)
		var tris := 0
		for m in meshes:
			var mi := m as MeshInstance3D
			if mi.mesh != null:
				tris += mi.mesh.get_faces().size() / 3
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		var err := doc.append_from_scene(node, state)
		var path := "%s%s.glb" % [OUT_DIR, slug]
		if err == OK:
			err = doc.write_to_filesystem(state, path)
		print("car %-18s -> %s (err=%d) meshes=%d tris=%d" % [vid, path, err, meshes.size(), tris])
		node.queue_free()
		await process_frame
	print("== done")
	quit(0)
