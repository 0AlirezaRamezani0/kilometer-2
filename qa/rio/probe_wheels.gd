extends SceneTree

## Verify the visual wheels: pivot pose, applied scale, resulting radius and
## whether the tyre bottom sits on the road surface.

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var race := (load("res://scenes/race/rio_race.tscn") as PackedScene).instantiate() as Node3D
	race.test_mode = true
	root.add_child(race)
	var w := 0
	while not race.built and w < 3000:
		await process_frame
		w += 1
	for _i in range(60):
		await physics_frame
	var racers: Array = race.get("racers")
	for i in range(racers.size()):
		var r: Dictionary = racers[i]
		var car := r["vehicle"] as Node3D
		var near := RioTrackData.nearest_on_track(car.global_position)
		var road_y: float = float(near["point"].y)
		print("WHEELS racer=%d variant=%s road_y=%.3f car_y=%.3f" % [i, str(car.get_meta("ai_variant", "-")), road_y, car.global_position.y])
		var ctrl := car as SaipaVehicleController
		var pivots: Array = []
		if ctrl != null:
			pivots = [ctrl.vis_wheel_fl, ctrl.vis_wheel_fr, ctrl.vis_wheel_rl, ctrl.vis_wheel_rr]
		for pi in range(pivots.size()):
			var pn: String = ["FL", "FR", "RL", "RR"][pi]
			var pivot := pivots[pi] as Node3D
			if pivot == null:
				print("   %s MISSING" % pn); continue
			print("   pivot %s path=%s" % [pn, str(car.get_path_to(pivot))])
			var node := pivot.get_node_or_null("AiVariantWheel") as Node3D
			if node == null:
				print("   %s pivot_y=%.3f NO WHEEL NODE" % [pn, pivot.position.y]); continue
			# world-space AABB of every mesh under the wheel node
			var lo := Vector3(1e9, 1e9, 1e9)
			var hi := Vector3(-1e9, -1e9, -1e9)
			var stack: Array = [node]
			var meshes := 0
			while not stack.is_empty():
				var n2: Node = stack.pop_back()
				for c in n2.get_children():
					stack.append(c)
				if n2 is MeshInstance3D and (n2 as MeshInstance3D).mesh != null:
					meshes += 1
					var aabb := (n2 as MeshInstance3D).global_transform * (n2 as MeshInstance3D).get_aabb()
					lo = lo.min(aabb.position)
					hi = hi.max(aabb.position + aabb.size)
			var dia := hi.y - lo.y
			print("   %s pivot_y=%.3f scale=%.3f meshes=%d tyre_dia=%.3f bottom_gap=%.3f" % [
				pn, pivot.position.y, node.scale.y, meshes, dia, lo.y - road_y])
	quit(0)
