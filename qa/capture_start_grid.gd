extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var race_packed := load("res://scenes/race/gauntlet_race.tscn") as PackedScene
	var race := race_packed.instantiate() as GauntletRace
	race.test_mode = true
	root.add_child(race)
	while not race.built:
		await process_frame
	for _i in range(90):
		await physics_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var err := img.save_png("res://reports/start_grid_fullsize.png")
	print("SHOT start_grid err=", err)
	quit(0)
