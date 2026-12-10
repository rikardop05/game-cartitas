extends SceneTree

## W4.5: the victory screen with the detail card (time, best combo, 3 seals, medal) in the 4 views, PT and EN.
## Cases: "first" (no medal, 1 seal), "medal" (medal earned now, 3 seals, new record), "owned" (medal already owned).
## Usage: godot --path . --script res://tests/capture_result_panel.gd -- <out_dir> <prefix> [view e.g. 640x360_pt]

const VIEWS := [
	{"tag": "640x360", "orientation": "landscape", "window": Vector2i(960, 540)},
	{"tag": "740x360", "orientation": "landscape", "window": Vector2i(1110, 540)},
	{"tag": "360x640", "orientation": "portrait", "window": Vector2i(450, 800)},
	{"tag": "360x800", "orientation": "portrait", "window": Vector2i(450, 1000)},
]
const CASES := {
	"first": {"seconds": 42.4, "combo": 1, "bonuses": ["first_try"], "new_record": false, "medal": false, "medal_owned": false, "medal_count": 3, "medal_total": 15},
	"medal": {"seconds": 71.0, "combo": 4, "bonuses": ["no_powers", "first_try", "zone_calm"], "new_record": true, "medal": true, "medal_owned": true, "medal_count": 4, "medal_total": 15},
	"owned": {"seconds": 95.0, "combo": 3, "bonuses": ["zone_calm"], "new_record": false, "medal": false, "medal_owned": true, "medal_count": 4, "medal_total": 15},
}

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/result"
	var prefix: String = args[1] if args.size() > 1 else "after"
	var only: String = args[2] if args.size() > 2 else ""
	DirAccess.make_dir_recursive_absolute(out)
	LoadingScreen._test_minimum_seconds = 0.1
	var game = root.get_node("Game")
	var saved_progress = game.progress
	var saved_path: String = game.save_path
	game.save_path = "user://capture_result_save.json"
	game.progress = ProgressManager.new()
	LevelLoader.deterministic = true
	for lang in ["pt", "en"]:
		Localizer.current = lang
		for view in VIEWS:
			var tag := "%s_%s" % [view["tag"], lang]
			if only != "" and only != tag:
				continue
			game.settings["orientation"] = view["orientation"]
			game.apply_orientation()
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(view["window"])
			root.size = view["window"]
			await _frames(4)
			for case_name in CASES:
				game.endless_run = null
				game.current_level_id = "1"
				change_scene_to_file("res://scenes/level.tscn")
				var scene = null
				for i in 600:
					await process_frame
					if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
						await _frames(30)
						scene = current_scene
						break
				if scene == null:
					print("LEVEL FAIL ", tag)
					continue
				scene.controller.stars = 3
				game.last_result = (CASES[case_name] as Dictionary).duplicate(true)
				game.last_hero_card = {}
				scene.set("_ended", true)
				scene.call("_show_victory_screen", false, {})
				await _frames(120)   # past the tally (~1.6 s)
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s/%s_%s_%s.png" % [out, prefix, tag, case_name])
	LevelLoader.deterministic = false
	game.progress = saved_progress
	game.save_path = saved_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_result_save.json"))
	print("CAPTURE RESULT PANEL DONE")
	quit(0)
