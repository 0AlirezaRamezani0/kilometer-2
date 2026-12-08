extends SceneTree

## End-to-end test for the dedicated LoadingScene async transition flow and
## custom KILOMETER boot splash configuration.
## Run headless:
##   godot --headless --path . --script res://tests/test_loading_scene_flow.gd

var passed: int = 0
var failed: int = 0


func _init() -> void:
	call_deferred("_run_all")


func check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		passed += 1
		print("  [PASS] %s %s" % [label, detail])
	else:
		failed += 1
		push_error("  [FAIL] %s %s" % [label, detail])


func frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _run_all() -> void:
	# ---- 1. Boot splash replaces Godot default with KILOMETER logotype -----------
	var splash_path := str(ProjectSettings.get_setting("application/boot_splash/image", ""))
	var splash_show := bool(ProjectSettings.get_setting("application/boot_splash/show_image", false))
	var splash_bg: Color = ProjectSettings.get_setting("application/boot_splash/bg_color", Color.WHITE)
	var bogus_old := ProjectSettings.has_setting("application/config/boot_splash/image")
	check(splash_path == "res://assets/ui/brand/boot_splash.png", "boot_splash_image_configured", splash_path)
	check(splash_show, "boot_splash_show_image_enabled")
	check(splash_bg.r < 0.05 and splash_bg.g < 0.05 and splash_bg.b < 0.05, "boot_splash_bg_is_brand_black", str(splash_bg))
	check(not bogus_old, "no_bogus_config_boot_splash_key")

	var splash_img := Image.new()
	var img_err := splash_img.load(ProjectSettings.globalize_path(splash_path))
	check(img_err == OK and splash_img.get_width() == 1920 and splash_img.get_height() == 1080,
		"boot_splash_png_is_1920x1080", "%dx%d" % [splash_img.get_width(), splash_img.get_height()])

	# ---- 2. Dedicated LoadingScene exists and mounts BEFORE target loads ---------
	var st := root.get_node_or_null("SceneTransition")
	check(st != null, "scene_transition_autoload_present")
	check(ResourceLoader.exists("res://scenes/ui/loading_scene.tscn"), "loading_scene_exists")

	# Pick vehicle index 0 (Saipa Pride) and trigger solo race transition
	SettingsManager.selected_vehicle_index = 3
	var finished_count := [0]
	st.connect("loading_finished", func() -> void: finished_count[0] += 1)

	SceneTransitionLayer.go(self, "res://scenes/main/main_driving_template.tscn", "در حال آماده‌سازی پیست — پراید")
	await frames(2)

	# Must IMMEDIATELY be inside LoadingScene (before the driving scene is mounted)
	check(current_scene != null and current_scene is LoadingScene,
		"immediately_enters_dedicated_loading_scene",
		str(current_scene.get_class() if current_scene != null else "null"))

	if current_scene is LoadingScene:
		var ls := current_scene as LoadingScene
		var plate := ls.find_child("HeroPlate", true, false) as TextureRect
		var scrim := ls.find_child("BottomScrim", true, false) as TextureRect
		var logo := ls.find_child("Logotype", true, false) as TextureRect
		var rule := ls.find_child("ProgressRule", true, false) as ColorRect
		check(plate != null and plate.texture != null, "loading_scene_shows_hero_plate",
			str(plate.texture.resource_path if plate != null and plate.texture != null else ""))
		check(plate != null and plate.texture != null and plate.texture.resource_path.contains("plate_dena_plus"),
			"solo_drive_uses_selected_vehicle_plate")
		check(scrim != null and scrim.texture != null, "loading_scene_bottom_scrim_has_texture")
		check(logo != null and logo.texture != null, "loading_scene_shows_kilometer_logotype")
		check(rule != null and rule.size.x > 1.0, "loading_scene_progress_rule_visible")

		# Brand compliance: zero text nodes inside LoadingScene
		var texts: Array[String] = []
		var stack: Array[Node] = [ls]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			stack.append_array(n.get_children())
			if n is Label or n is RichTextLabel:
				texts.append(str(n.name))
		check(texts.is_empty(), "loading_scene_has_no_text_nodes", str(texts))

	# Wait for threaded background load + minimum display floor to finish transitioning
	var t0 := Time.get_ticks_msec() / 1000.0
	while finished_count[0] == 0 and (Time.get_ticks_msec() / 1000.0 - t0) < 12.0:
		await frames(2)

	check(finished_count[0] == 1, "loading_finished_signal_emitted", "elapsed=%.2fs" % (Time.get_ticks_msec() / 1000.0 - t0))
	check(current_scene != null and current_scene.scene_file_path == "res://scenes/main/main_driving_template.tscn",
		"transitioned_to_driving_scene",
		str(current_scene.scene_file_path if current_scene != null else "null"))
	check(not st.call("is_busy"), "scene_transition_idle_after_load")

	# v0.3.3: the depot map has no countdown to arm, so what the flow must still guarantee is that
	# the map node exists and answers with idle race state.
	if current_scene != null and current_scene.has_node("EngineeredTestTrack"):
		var map_node = current_scene.get_node("EngineeredTestTrack")
		check(map_node is DepotMap, "depot_map_reached_after_loading", str(map_node.get_class()))
		var state: Dictionary = map_node.call("get_lap_state")
		check(int(state.get("sectors_total", -1)) == 0, "map_state_idle_after_loading",
			"sectors=%d" % int(state.get("sectors_total", -1)))

	# ---- 3. Return transition to Main Menu also routes through LoadingScene ------
	SceneTransitionLayer.go(self, "res://scenes/ui/main_menu.tscn", "بازگشت به نمایشگاه…")
	await frames(2)
	check(current_scene != null and current_scene is LoadingScene, "return_to_menu_enters_loading_scene")
	if current_scene is LoadingScene:
		var plate2 := current_scene.find_child("HeroPlate", true, false) as TextureRect
		check(plate2 != null and plate2.texture != null and plate2.texture.resource_path.contains("plate_intro"),
			"return_to_menu_uses_intro_plate",
			str(plate2.texture.resource_path if plate2 != null and plate2.texture != null else ""))

	t0 = Time.get_ticks_msec() / 1000.0
	while finished_count[0] < 2 and (Time.get_ticks_msec() / 1000.0 - t0) < 12.0:
		await frames(2)
	check(finished_count[0] == 2, "second_transition_completed")
	check(current_scene != null and current_scene.scene_file_path == "res://scenes/ui/main_menu.tscn",
		"returned_to_main_menu",
		str(current_scene.scene_file_path if current_scene != null else "null"))

	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
