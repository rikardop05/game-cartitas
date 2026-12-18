extends SceneTree

# Victory panel composition (reference: docs/visual-reference/end_screens/reference_victory_panel.png):
# a big title plaque wider than the frame, three big stars under it overlapping the frame's top
# arch, the buttons inside the window below the stars. Portrait 360x640 / 360x800, landscape 640x360,
# 1/2/3 stars, pt and en.

const THROWAWAY_SAVE := "user://smoke_victory_panel_save.json"
const VIEWS := [
	{"tag": "portrait640", "orientation": "portrait", "window": Vector2i(360, 640)},
	{"tag": "portrait800", "orientation": "portrait", "window": Vector2i(360, 800)},
	{"tag": "landscape", "orientation": "landscape", "window": Vector2i(640, 360)},
]

var _errors: Array[String] = []
var _checked := 0

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _check(cond: bool, msg: String) -> void:
	_checked += 1
	if not cond:
		_errors.append(msg)

func _wait_level():
	for i in 200:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
			await _frames(5)
			return current_scene
	return null

func _run() -> void:
	var game = root.get_node_or_null("Game")
	if game == null:
		printerr("SMOKE VICTORY PANEL FAIL: Game autoload missing")
		quit(1)
		return
	game.save_path = THROWAWAY_SAVE
	LevelLoader.deterministic = true
	for view in VIEWS:
		for stars in [1, 2, 3]:
			await _run_case(game, view, stars, "pt" if stars != 2 else "en")
	if FileAccess.file_exists(THROWAWAY_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(THROWAWAY_SAVE))
	if _errors.is_empty():
		print("SMOKE VICTORY PANEL OK: %d checks" % _checked)
		quit(0)
		return
	for error in _errors.slice(0, 30):
		printerr("SMOKE VICTORY PANEL FAIL: " + error)
	quit(1)

func _run_case(game, view: Dictionary, stars: int, locale: String) -> void:
	game.endless_run = null
	game.current_level_id = "1"
	game.settings["orientation"] = str(view["orientation"])
	game.settings["mascot"] = true
	game.apply_orientation()
	root.size = view["window"]
	game.set_locale(locale)
	await _frames(3)
	change_scene_to_file("res://scenes/level.tscn")
	var scene = await _wait_level()
	var tag := "%s %d-star %s" % [view["tag"], stars, locale]
	if scene == null:
		_errors.append("%s: no LevelScreen" % tag)
		return
	scene.controller.stars = stars
	scene.call("_show_end", true)
	# The stars plaque pops in (scale 0.3 -> 1 over 0.35 s) before it is measured.
	await create_timer(0.7).timeout
	var screen: Rect2 = scene.get_viewport_rect()
	var panel := scene.find_child("VictoryPanel", true, false) as Control
	var board := scene.find_child("VictoryBoard", true, false) as Control
	var title := scene.find_child("VictoryTitle", true, false) as Control
	var plaque := scene.find_child("VictoryStars", true, false) as Control
	if panel == null or board == null or title == null or plaque == null:
		_errors.append("%s: victory nodes missing (panel/board/title/stars)" % tag)
		return
	var board_rect := board.get_global_rect()
	var title_rect := title.get_global_rect()
	var stars_rect := plaque.get_global_rect()
	_check(screen.grow(1.0).encloses(title_rect), "%s: title %s on screen" % [tag, str(title_rect)])
	_check(screen.grow(1.0).encloses(stars_rect), "%s: stars %s on screen" % [tag, str(stars_rect)])
	_check(screen.grow(1.0).encloses(board_rect), "%s: panel %s on screen" % [tag, str(board_rect)])
	# Big title (wider than the frame) and big stars (>= 60% of the panel width), centred.
	_check(title_rect.size.x >= board_rect.size.x * 1.05, "%s: the title plaque is wider than the panel (%.0f vs %.0f)" % [tag, title_rect.size.x, board_rect.size.x])
	_check(stars_rect.size.x >= board_rect.size.x * 0.6, "%s: the stars are big (%.0f of %.0f)" % [tag, stars_rect.size.x, board_rect.size.x])
	_check(absf(stars_rect.get_center().x - board_rect.get_center().x) <= 1.0, "%s: the stars are centred on the panel" % tag)
	# The visible ink is what reads as centred: the title PNG has a wider transparent margin on the
	# left, so its raw rect is not its visual centre. Portrait keeps the old rect placement.
	var title_center_x := title_rect.get_center().x
	var title_texture := (title as TextureRect).texture if title is TextureRect else null
	if title_texture != null:
		var ink: Rect2 = scene.call("_fx_optical_rect", title_texture)
		title_center_x = title_rect.position.x + title_rect.size.x \
			* (ink.position.x + ink.size.x * 0.5) / maxf(1.0, float(title_texture.get_width()))
	if str(view["orientation"]) == "landscape":
		_check(absf(title_center_x - board_rect.get_center().x) <= 1.0 or title_rect.position.x <= 3.0 or title_rect.end.x >= screen.size.x - 3.0,
			"%s: the visible title is centred on the panel (%.1f vs %.1f)" % [tag, title_center_x, board_rect.get_center().x])
	else:
		_check(absf(title_rect.get_center().x - board_rect.get_center().x) <= 1.0 or title_rect.position.x <= 3.0 or title_rect.end.x >= screen.size.x - 3.0,
			"%s: the title rect keeps its portrait placement" % tag)
	# The stars sit in the top part of the panel, right under the title plaque (overlapping the arch).
	_check(stars_rect.get_center().y > board_rect.position.y and stars_rect.get_center().y < board_rect.position.y + board_rect.size.y * 0.3,
		"%s: the stars hang from the panel's top arch (%s / %s)" % [tag, str(stars_rect), str(board_rect)])
	_check(title_rect.end.y <= stars_rect.get_center().y, "%s: the title ends above the stars' centre" % tag)
	# Buttons: inside the panel, below the stars, not overlapping each other, good touch area.
	var buttons: Array[Control] = []
	for node_name in ["VictoryContinue", "VictoryRetry", "VictoryQuit"]:
		var button := scene.find_child(node_name, true, false) as Control
		if button != null:
			buttons.append(button)
	_check(buttons.size() >= 2, "%s: Retry and Quit (and Continue) buttons exist" % tag)
	for i in buttons.size():
		var rect := buttons[i].get_global_rect()
		_check(board_rect.encloses(rect), "%s: %s %s is inside the panel %s" % [tag, buttons[i].name, str(rect), str(board_rect)])
		_check(rect.position.y >= stars_rect.end.y - 1.0, "%s: %s does not overlap the stars" % [tag, buttons[i].name])
		_check(not rect.intersects(title_rect), "%s: %s does not touch the title" % [tag, buttons[i].name])
		_check(rect.size.y >= (44.0 if view["orientation"] == "portrait" else 30.0), "%s: %s is tall enough to tap (%.0f px)" % [tag, buttons[i].name, rect.size.y])
		for j in range(i + 1, buttons.size()):
			_check(not rect.intersects(buttons[j].get_global_rect()), "%s: %s and %s overlap" % [tag, buttons[i].name, buttons[j].name])
