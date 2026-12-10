extends SceneTree

## W4.2: windowed capture of the Help from the main menu (tabs + "Replay tutorial") and inside a Level
## (tabs only): the Rules tab and the five How to play vignettes, caught mid-animation.
## Usage: godot --path . --script res://tests/capture_how_to_play.gd -- <out_dir> <prefix> [view e.g. 640x360_pt]

const VIEWS := [
	{"tag": "640x360", "orientation": "landscape", "window": Vector2i(1280, 720)},
	{"tag": "740x360", "orientation": "landscape", "window": Vector2i(1480, 720)},
	{"tag": "360x640", "orientation": "portrait", "window": Vector2i(450, 800)},
	{"tag": "360x800", "orientation": "portrait", "window": Vector2i(450, 1000)},
]
# Seconds into each vignette's loop that show the interesting moment.
const MOMENTS := [1.0, 1.9, 2.0, 1.0, 1.6]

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
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/how"
	var prefix: String = args[1] if args.size() > 1 else "how"
	var only: String = args[2] if args.size() > 2 else ""
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	var saved_progress = game.progress
	game.progress = ProgressManager.new()
	game.save_path = "user://capture_how_save.json"
	for lang in ["pt", "en"]:
		game.set_locale(lang)
		for view in VIEWS:
			if only != "" and only != "%s_%s" % [view["tag"], lang]:
				continue
			game.settings["orientation"] = view["orientation"]
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(view["window"])
			root.size = view["window"]
			game.sync_content_scale()
			await _frames(4)
			var tag := "%s_%s" % [view["tag"], lang]
			var menu := (load("res://scenes/main.tscn") as PackedScene).instantiate()
			root.add_child(menu)
			await _frames(12)
			menu.call("_on_help")
			await _frames(20)
			await _shot("%s/%s_%s_0_rules.png" % [out, prefix, tag])
			var help := menu.find_child("HelpPanel", true, false)
			(help.find_child("HelpTabHow", true, false) as Button).pressed.emit()
			var how := help.find_child("HowToPlay", true, false)
			for p in HowToPlay.PAGES:
				how.call("show_page", p)
				(how.get("_timer") as Timer).start()  # keep the auto page turn out of the shot
				await create_timer(MOMENTS[p]).timeout
				await _shot("%s/%s_%s_%d_how.png" % [out, prefix, tag, p + 1])
			menu.queue_free()
			await process_frame
			if lang == "pt":
				game.current_level_id = "1"
				game.endless_run = null
				var level := (load("res://scenes/level.tscn") as PackedScene).instantiate()
				root.add_child(level)
				await _frames(40)
				level.call("_on_help")
				await _frames(20)
				var lhelp := level.get_node("HelpOverlay")
				(lhelp.find_child("HelpTabHow", true, false) as Button).pressed.emit()
				await create_timer(1.0).timeout
				await _shot("%s/%s_%s_level_how.png" % [out, prefix, tag])
				level.queue_free()
				await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_how_save.json"))
	game.progress = saved_progress
	quit(0)
