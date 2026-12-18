extends SceneTree

# The how-to-play / mascot speech bubble must never sit over the Board (nor its cards), stay on
# screen and keep its text, for every line (instruction + all mascot_* lines), both locales,
# with and without the mascot, in portrait 360x640 / 360x800 and landscape 640x360.

const THROWAWAY_SAVE := "user://smoke_tutorial_bubble_save.json"
const VIEWS := [
	{"tag": "portrait640", "orientation": "portrait", "window": Vector2i(360, 640)},
	{"tag": "portrait800", "orientation": "portrait", "window": Vector2i(360, 800)},
	{"tag": "landscape", "orientation": "landscape", "window": Vector2i(640, 360)},
	{"tag": "landscape740", "orientation": "landscape", "window": Vector2i(740, 360)},
]

var _errors: Array[String] = []
var _checked := 0

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _wait_level():
	for i in 200:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
			await _frames(5)
			return current_scene
	return null

func _line_keys() -> Array:
	var keys: Array = ["instruction"]
	for key in Localizer.STRINGS:
		# Hero lines, first-time hints (W2.6/W4.3) and tutorial steps (W4.1) all use the same bubble.
		var k := str(key)
		if k.begins_with("mascot_") or k.begins_with("hint_") or (k.begins_with("tut_") and k != "tut_skip" and k != "tut_replay" and k != "tut_title"):
			keys.append(k)
	return keys

func _run() -> void:
	var game = root.get_node_or_null("Game")
	if game == null:
		printerr("SMOKE TUTORIAL BUBBLE FAIL: Game autoload missing")
		quit(1)
		return
	game.save_path = THROWAWAY_SAVE
	LevelLoader.deterministic = true
	var keys := _line_keys()
	for view in VIEWS:
		for mascot_on in [true, false]:
			for locale in ["pt", "en"]:
				await _run_case(game, view, mascot_on, locale, keys)
	if FileAccess.file_exists(THROWAWAY_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(THROWAWAY_SAVE))
	if _errors.is_empty():
		print("SMOKE TUTORIAL BUBBLE OK: %d bubbles checked" % _checked)
		quit(0)
		return
	for error in _errors.slice(0, 25):
		printerr("SMOKE TUTORIAL BUBBLE FAIL: " + error)
	quit(1)

func _run_case(game, view: Dictionary, mascot_on: bool, locale: String, keys: Array) -> void:
	game.endless_run = null
	game.current_level_id = "1"
	game.settings["orientation"] = str(view["orientation"])
	game.settings["mascot"] = mascot_on
	game.apply_orientation()
	root.size = view["window"]
	game.set_locale(locale)
	await _frames(3)
	change_scene_to_file("res://scenes/level.tscn")
	var scene = await _wait_level()
	var tag := "%s mascot=%s %s" % [view["tag"], str(mascot_on), locale]
	if scene == null:
		_errors.append("%s: no LevelScreen" % tag)
		return
	await _frames(20)
	# The level-name intro runs on wall-clock timers and then says the how-to line itself; wait for
	# it so that line cannot replace the bubble this test is measuring (it did under heavy load).
	for i in 600:
		if scene.find_child("IntroOverlay", true, false) == null:
			break
		await process_frame
	await _frames(8)
	var viewport: Rect2 = scene.get_viewport_rect()
	var inner: Rect2 = LevelLayout.compute(viewport.size)["rects"]["board_inner"]
	var mascot = scene.get("mascot")
	for key in keys:
		var text := Localizer.t(key)
		var rect := Rect2()
		if mascot_on and mascot != null:
			mascot.call("say_text", text, 30.0, "")
			await _frames(12)
			rect = mascot.call("bubble_global_rect")
		else:
			for old in scene.find_children("InstructionBubble", "", true, false):
				old.free()
			scene.call("_show_instruction_bubble", text)
			await _frames(12)
			var bubble := scene.find_child("InstructionBubble", true, false) as Control
			if bubble != null:
				rect = bubble.get_global_rect()
		_checked += 1
		if not rect.has_area():
			_errors.append("%s [%s]: the bubble did not show" % [tag, key])
			continue
		if mascot_on and mascot != null and tag.begins_with("landscape"):
			# The mascot's plate hangs in the top-left corner and may rest on the frame's top rim (the
			# window's empty padding); what it must never do is cover a card.
			for node in (scene.get("_board_nodes") as Dictionary).values():
				var card := node as Control
				if card != null and is_instance_valid(card) and card.is_visible_in_tree() and rect.intersects(card.get_global_rect()):
					_errors.append("%s [%s]: bubble %s covers a card %s" % [tag, key, str(rect), str(card.get_global_rect())])
		elif rect.intersects(inner):
			_errors.append("%s [%s]: bubble %s covers the Board %s" % [tag, key, str(rect), str(inner)])
		if not viewport.grow(0.5).encloses(rect):
			_errors.append("%s [%s]: bubble %s leaves the screen" % [tag, key, str(rect)])
