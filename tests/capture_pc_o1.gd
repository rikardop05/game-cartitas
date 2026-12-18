extends SceneTree

## PC capture target for the O1 typography round: the real 1920x1080 window (and 1080x1920 for
## portrait), the measured content scale, no oversample override, PT and EN. Only the two open
## items: the free-slot icon of the Level progress strip and the Collection page indicator.
## Usage: godot --path . --script tests/capture_pc_o1.gd -- <out_dir_absolute> [after]

const SAVE := "user://capture_pc_o1_save.json"
const VIEWS := [
	{"tag": "landscape_1920x1080", "orientation": "landscape", "window": Vector2i(1920, 1080)},
	{"tag": "portrait_1080x1920", "orientation": "portrait", "window": Vector2i(1080, 1920)},
]
const LOCALES := ["pt", "en"]

var _game: Node
var _out := ""
var _stage := "after"
var _items: PackedStringArray = PackedStringArray(["indicator", "strip", "icon", "back", "typo"])

func _init() -> void:
	call_deferred("_run")

func _frames(count: int) -> void:
	for _i in count:
		await process_frame

func _wait_scene(scene_name: String, child_name: String = "") -> Node:
	for _i in 900:
		await process_frame
		var scene := current_scene
		if scene != null and scene.name == scene_name:
			if child_name.is_empty() or scene.find_child(child_name, true, false) != null:
				return scene
	return null

func _shot(path: String) -> Image:
	await _frames(2)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(path)
	return image

## Image pixels per design pixel, read from the real window (no oversample override anywhere).
func _image_scale(image: Image) -> Vector2:
	var design := root.get_visible_rect().size
	if design.x <= 0.0 or design.y <= 0.0:
		return Vector2.ONE
	return Vector2(float(image.get_width()), float(image.get_height())) / design

func _save_crop(image: Image, control: Control, file_name: String, pad: float = 2.0) -> void:
	if control == null:
		print("CROP MISSING ", file_name)
		return
	var scale := _image_scale(image)
	var rect := control.get_global_rect().grow(pad)
	var region := Rect2i(
		Vector2i(roundi(rect.position.x * scale.x), roundi(rect.position.y * scale.y)),
		Vector2i(roundi(rect.size.x * scale.x), roundi(rect.size.y * scale.y)))
	region = region.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if region.size.x <= 0 or region.size.y <= 0:
		print("CROP EMPTY ", file_name)
		return
	image.get_region(region).save_png("%s/%s.png" % [_out, file_name])
	print("CROP %s %s %dx%d" % [file_name, str(control.get_global_rect()), region.size.x, region.size.y])

func _view_tag(view: Dictionary, locale: String) -> String:
	return "%s_%s" % [locale, view["tag"]]

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "res://docs/qa/pc-o1/after"
	_stage = args[1] if args.size() > 1 else "after"
	if args.size() > 2:
		_items = args[2].split(",", false)
	DirAccess.make_dir_recursive_absolute(_out)
	_game = root.get_node("Game")
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	var saved_settings: Dictionary = _game.settings.duplicate(true)
	_game.save_path = SAVE
	_game.progress = ProgressManager.new()
	for level in [1, 3, 5]:
		_game.progress.record_victory(str(level), 3, [])
		_game.progress.grant_hero_card(str(level), 3, LevelLoader.hero_card_for_level(str(level)))
	for view in VIEWS:
		_game.settings["orientation"] = view["orientation"]
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		_game.sync_content_scale()
		await _frames(6)
		var measured := root.get_final_transform().get_scale()
		print("VIEW %s window=%s design=%s measured_scale=%s" % [
			view["tag"], str(DisplayServer.window_get_size()), str(root.get_visible_rect().size), str(measured)])
		for locale in LOCALES:
			if _items.has("indicator"):
				await _capture_collection_indicator(view, locale)
			if _items.has("strip") or _items.has("icon"):
				await _capture_level_strip(view, locale)
			if _items.has("typo"):
				await _capture_typo(view, locale)
		if _items.has("back"):
			await _capture_back(view)
	_game.save_path = saved_path
	_game.progress = saved_progress
	_game.settings = saved_settings
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("CAPTURE PC O1 DONE ", _stage)
	quit(0)

func _capture_collection_indicator(view: Dictionary, locale: String) -> void:
	_game.set_locale(locale)
	_game.open_collection("", "menu")
	var screen := await _wait_scene("CollectionScreen", "CollectionGrid")
	if screen == null:
		print("COLLECTION FAIL ", locale, " ", view["tag"])
		return
	await _frames(30)
	var tag := _view_tag(view, locale)
	var image := await _shot("%s/%s_full_collection_%s.png" % [_out, _stage, tag])
	var indicator := screen.find_child("PageIndicator", true, false) as Label
	if indicator != null:
		print("INDICATOR %s font=%s size=%d text=%s" % [tag,
			indicator.get_theme_font("font").resource_path,
			indicator.get_theme_font_size("font_size"), indicator.text])
	_save_crop(image, indicator, "%s_collection_page_indicator_%s" % [_stage, tag], 4.0)

## The Options panel title plate in the menu and in the Level overlay (the two places
## smoke_typography checks).
func _capture_typo(view: Dictionary, locale: String) -> void:
	_game.set_locale(locale)
	var tag := _view_tag(view, locale)
	change_scene_to_file("res://scenes/main.tscn")
	var menu := await _wait_scene("MainMenu", "OptionsButton")
	if menu == null:
		print("TYPO MENU FAIL ", tag)
		return
	await _frames(20)
	menu.call("_on_options")
	await _frames(20)
	var image := await _shot("%s/full_options_menu_%s.png" % [_out, tag])
	_save_crop(image, menu.find_child("OptionsTitle", true, false) as Control,
		"options_title_%s" % tag, 3.0)
	_game.endless_run = null
	_game.current_level_id = "1"
	_game.tutorial_active = false
	change_scene_to_file("res://scenes/level.tscn")
	var level := await _wait_scene("LevelScreen", "LevelProgressHint")
	if level == null:
		print("TYPO LEVEL FAIL ", tag)
		return
	await _frames(40)
	if level.has_method("_on_settings"):
		level.call("_on_settings")
		await _frames(24)
		image = await _shot("%s/full_options_level_%s.png" % [_out, tag])
		_save_crop(image, level.find_child("SettingsTitle", true, false) as Control,
			"settings_title_%s" % tag, 3.0)

func _capture_back(view: Dictionary) -> void:
	_game.set_locale("pt")
	_game.endless_run = null
	_game.current_level_id = "1"
	_game.tutorial_active = false
	change_scene_to_file("res://scenes/level.tscn")
	var level := await _wait_scene("LevelScreen", "BackButton")
	if level == null:
		print("BACK FAIL ", view["tag"])
		return
	await _frames(40)
	await create_timer(1.2).timeout
	var image := await _shot("%s/full_level_%s.png" % [_out, view["tag"]])
	_save_crop(image, level.find_child("BackButton", true, false) as Control,
		"back_button_%s" % view["tag"], 4.0)

func _capture_level_strip(view: Dictionary, locale: String) -> void:
	_game.set_locale(locale)
	_game.endless_run = null
	_game.current_level_id = "1"
	_game.tutorial_active = false
	change_scene_to_file("res://scenes/level.tscn")
	var level := await _wait_scene("LevelScreen", "LevelProgressHint")
	if level == null:
		print("LEVEL FAIL ", locale, " ", view["tag"])
		return
	await _frames(40)
	await create_timer(1.2).timeout
	var tag := _view_tag(view, locale)
	var image := await _shot("%s/%s_full_level_%s.png" % [_out, _stage, tag])
	if _items.has("strip"):
		_save_crop(image, level.find_child("LevelProgressStrip", true, false) as Control,
			"%s_level_progress_strip_%s" % [_stage, tag], 3.0)
	if _items.has("icon"):
		_save_crop(image, level.find_child("LevelProgressSlotsIcon", true, false) as Control,
			"%s_level_slot_icon_%s" % [_stage, tag], 6.0)
