extends SceneTree

# Final art entry in the Collection (data/rewards.json): locked shows "Medalhas N/15" (PT/EN) and does nothing;
# unlocked (progress.final_art_unlocked holds the id) opens the picture full screen; tap / Esc / the close button
# leave it. Landscape and portrait. With a user arg (out dir) and a window, also saves captures.
#   godot --path . --script res://tests/smoke_collection_final_art.gd [-- <out_dir>]

const VIEWS := [
	{"tag": "740x360", "orientation": "landscape", "window": Vector2i(1480, 720)},
	{"tag": "360x800", "orientation": "portrait", "window": Vector2i(450, 1000)},
]

var _fails := 0
var _out := ""

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL: ", what)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(name: String) -> void:
	if _out == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])

func _open(game) -> Node:
	game.collection_highlight = ""
	game.collection_return = "menu"
	change_scene_to_file("res://scenes/collection.tscn")
	for i in 300:
		await process_frame
		if current_scene != null and current_scene.name == "Collection" or (current_scene != null and current_scene.find_child("CollectionGrid", true, false) != null):
			break
	await _frames(15)
	return current_scene

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else ""
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	var game = root.get_node("Game")
	var saved_progress = game.progress
	var saved_path: String = game.save_path
	game.save_path = "user://smoke_final_art_save.json"
	var rule: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rewards.json"))["final_art"]
	var art_id := str(rule["id"])
	for lang in ["pt", "en"]:
		game.set_locale(lang)
		for view in VIEWS:
			var tag := "%s_%s" % [view["tag"], lang]
			game.settings["orientation"] = view["orientation"]
			game.apply_orientation()
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(view["window"])
			root.size = view["window"]
			await _frames(4)
			# --- locked, 7 medals -----------------------------------------------------
			game.progress = ProgressManager.new()
			for lv in ["1", "2", "3", "4", "5", "6", "7"]:
				game.progress.record_victory(lv, 3, [])
				game.progress.grant_hero_card(lv, 3, LevelLoader.hero_card_for_level(lv))
				game.progress.grant_medal(lv, 3, LevelLoader.hero_card_for_level(lv))
			var scene = await _open(game)
			var entry := scene.find_child("FinalArtEntry", true, false) as Button
			_check(entry != null, tag + ": entry exists")
			if entry == null:
				continue
			_check(str(entry.get_meta("state")) == "locked", tag + ": locked state")
			var progress := entry.find_child("FinalArtProgress", true, false) as Label
			var expect: String = Localizer.t("final_art_progress") % [game.progress.medal_count(), int(rule["medals_required"])]
			_check(progress != null and str(progress.get_meta("text_one_line", "")) == expect, tag + ": progress text '%s'" % expect)
			_check(progress != null and progress.get_minimum_size().x <= progress.size.x and progress.get_minimum_size().y <= progress.size.y - 2.0, tag + ": the two text lines fit inside the tile (min %s in %s)" % [str(progress.get_minimum_size()) if progress else "-", str(progress.size) if progress else "-"])
			_check(entry.find_child("FinalArtVeil", true, false) != null and (entry.find_child("FinalArtThumb", true, false) as Control).modulate == Color.WHITE, tag + ": locked thumbnail darkened by a flat veil, not by modulate")
			var counter := scene.find_child("CollectionCount", true, false) as Control
			_check(counter != null and not counter.visible, tag + ": no second N/15 beside the entry (the card carries the progress)")
			_check(entry.get_global_rect().end.x <= get_root_size().x, tag + ": entry inside the screen")
			_check(entry.get_global_rect().end.x <= get_root_size().x and entry.get_global_rect().position.x >= 0.0, tag + ": entry inside the screen")
			entry.pressed.emit()
			await _frames(3)
			_check(scene.find_child("FinalArtView", true, false) == null, tag + ": locked entry does not open")
			await _shot("collection_%s_locked" % tag)
			scene.queue_free()
			await _frames(2)
			# --- unlocked ------------------------------------------------------------
			game.progress.mark_final_art_shown(art_id)
			scene = await _open(game)
			entry = scene.find_child("FinalArtEntry", true, false) as Button
			_check(entry != null and str(entry.get_meta("state")) == "unlocked", tag + ": unlocked state")
			_check(entry.find_child("FinalArtProgress", true, false) == null, tag + ": no progress text when unlocked")
			var shown := scene.find_child("CollectionCount", true, false) as Control
			_check(shown != null and not shown.visible, tag + ": no 7/15 counter contradicting the unlock")
			var thumb_rect := entry.find_child("FinalArtThumb", true, false) as TextureRect
			_check(thumb_rect != null and thumb_rect.texture is AtlasTexture, tag + ": unlocked thumbnail is a centred crop")
			await _shot("collection_%s_unlocked" % tag)
			entry.pressed.emit()
			await _frames(4)
			_check(scene.find_child("FinalArtView", true, false) != null, tag + ": opens full screen")
			await _shot("collection_%s_open" % tag)
			# close by tap
			var view_node := scene.find_child("FinalArtView", true, false) as Control
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			view_node.gui_input.emit(click)
			await _frames(3)
			_check(scene.find_child("FinalArtView", true, false) == null, tag + ": tap closes")
			# close by Esc (call the handler like the other Esc smoke tests: Input.parse_input_event
			# is timing-sensitive under headless empty user data)
			entry.pressed.emit()
			await _frames(3)
			var esc := InputEventAction.new()
			esc.action = "ui_cancel"
			esc.pressed = true
			scene._unhandled_input(esc)
			await _frames(4)
			_check(scene.find_child("FinalArtView", true, false) == null, tag + ": Esc closes")
			_check(current_scene == scene, tag + ": Esc closed the view only, not the Collection")
			# close by the red X
			entry.pressed.emit()
			await _frames(3)
			var close := scene.find_child("FinalArtView", true, false).find_child("CloseButton", true, false) as BaseButton
			if close == null:
				for b in scene.find_child("FinalArtView", true, false).get_children():
					if b is BaseButton:
						close = b
			_check(close != null, tag + ": close button")
			if close != null:
				close.pressed.emit()
				await _frames(3)
			_check(scene.find_child("FinalArtView", true, false) == null, tag + ": X closes")
			scene.queue_free()
			await _frames(2)
	game.progress = saved_progress
	game.save_path = saved_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://smoke_final_art_save.json"))
	if _fails == 0:
		print("SMOKE COLLECTION FINAL ART OK")
	quit(_fails)

func get_root_size() -> Vector2:
	return Vector2(root.size)
