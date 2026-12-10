extends SceneTree

## W4.3: the mascot's hint bubble (the painted SpeechBubble plate, no tail) on the Level screen: a short and a
## long hint per view, PT and EN. Usage:
##   godot --path . --script res://tests/capture_mascot_hints.gd -- <out_dir> <prefix> [view e.g. 640x360_pt]

const VIEWS := [
	{"tag": "640x360", "orientation": "landscape", "window": Vector2i(1280, 720)},
	{"tag": "740x360", "orientation": "landscape", "window": Vector2i(1480, 720)},
	{"tag": "360x640", "orientation": "portrait", "window": Vector2i(450, 800)},
	{"tag": "360x800", "orientation": "portrait", "window": Vector2i(450, 1000)},
]
const HINTS := ["instruction", "mascot_tip_1", "hint_covered", "mascot_tip_9"]

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/hints"
	var prefix: String = args[1] if args.size() > 1 else "hint"
	var only: String = args[2] if args.size() > 2 else ""
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	var saved_progress = game.progress
	game.progress = ProgressManager.new()
	game.progress.tutorial_done = true
	game.save_path = "user://capture_hints_save.json"
	for lang in ["pt", "en"]:
		game.set_locale(lang)
		for view in VIEWS:
			var tag := "%s_%s" % [view["tag"], lang]
			if only != "" and only != tag:
				continue
			game.settings["orientation"] = view["orientation"]
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(view["window"])
			root.size = view["window"]
			game.sync_content_scale()
			await _frames(4)
			game.current_level_id = args[3] if args.size() > 3 else "1"
			game.endless_run = null
			var level := (load("res://scenes/level.tscn") as PackedScene).instantiate()
			root.add_child(level)
			for i in 600:
				await process_frame
				if level.find_child("IntroOverlay", true, false) == null and not level.call("is_dealing") and i > 30:
					break
			await _frames(20)
			var mascot = level.get("mascot")
			var n := 0
			for key in HINTS:
				mascot.hide_bubble(true)
				mascot.say_text(Localizer.t(key), 0.0, "")
				await _frames(12)
				await _shot("%s/%s_%s_%d_%s.png" % [out, prefix, tag, n, key])
				n += 1
			level.queue_free()
			await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_hints_save.json"))
	game.progress = saved_progress
	quit(0)
