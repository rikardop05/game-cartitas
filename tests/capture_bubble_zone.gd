extends SceneTree

## Mascot bubble vs. Clearing Zone cards (Note9 report): with 0/2/4/6 cards in the Zone the bubble (and its tail)
## must be hidden instead of covering them. 1480x720 = the Note9's 2960x1440 at half scale. Prints one line per
## case ("bubble visible/hidden") and saves captures. Usage:
##   godot --path . --script res://tests/capture_bubble_zone.gd -- <out_dir> [view e.g. 1480x720]

const VIEWS := [
	{"tag": "1480x720", "orientation": "landscape", "window": Vector2i(1480, 720)},
	{"tag": "640x360", "orientation": "landscape", "window": Vector2i(1280, 720)},
	{"tag": "360x640", "orientation": "portrait", "window": Vector2i(450, 800)},
]
const COUNTS := [0, 2, 4, 6]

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
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/bubble_zone"
	var only: String = args[1] if args.size() > 1 else ""
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	var saved_progress = game.progress
	game.progress = ProgressManager.new()
	game.progress.tutorial_done = true
	game.save_path = "user://capture_bubble_zone_save.json"
	LevelLoader.deterministic = true
	var failures := 0
	game.set_locale("pt")
	for view in VIEWS:
		if only != "" and only != view["tag"]:
			continue
		game.settings["orientation"] = view["orientation"]
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		game.sync_content_scale()
		await _frames(4)
		for count in COUNTS:
			game.current_level_id = "6"
			game.endless_run = null
			var level := (load("res://scenes/level.tscn") as PackedScene).instantiate()
			root.add_child(level)
			for i in 600:
				await process_frame
				if level.find_child("IntroOverlay", true, false) == null and not level.call("is_dealing") and i > 30:
					break
			await _frames(20)
			var controller = level.controller
			var mascot = level.get("mascot")
			mascot.hide_bubble(true)
			var picked := 0
			var guard := 0
			while picked < count and guard < 40:
				guard += 1
				for action in controller.get_legal_actions():
					if action["action"] == "select_card":
						controller.select_card(str(action["card_id"]))
						picked += 1
						break
			level.render()
			await _frames(30)
			mascot.say_text(Localizer.t("mascot_tip_1"), 0.0, "")
			await _frames(14)
			var zone_n: int = controller.zone.cards.size()
			var shown: bool = mascot.bubble_global_rect().has_area()
			var slots: Rect2 = level.call("_rect", "zone_cards")
			slots.position += level.get_global_rect().position
			var covers: bool = shown and mascot.bubble_global_rect().intersects(slots)
			print("%s zone=%d bubble=%s covers_zone=%s" % [view["tag"], zone_n, "shown" if shown else "hidden", str(covers)])
			if zone_n > 0 and (shown or covers):
				failures += 1
			await _shot("%s/%s_zone%d.png" % [out, view["tag"], zone_n])
			level.queue_free()
			await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_bubble_zone_save.json"))
	game.progress = saved_progress
	print("BUBBLE ZONE %s" % ("OK" if failures == 0 else "FAIL %d" % failures))
	quit(1 if failures > 0 else 0)
