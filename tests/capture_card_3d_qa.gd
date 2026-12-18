extends SceneTree

## Card-3D QA captures (Onix's part): Memory table / card turning / back, the Collection and the
## Hero Card reveal, in the real 1920x1080 and 1080x1920 windows, no oversample override.
## Usage: godot --path . --script tests/capture_card_3d_qa.gd -- <out_dir_absolute> [locale]

const SAVE := "user://capture_card_3d_qa_save.json"
const VIEWS := [
	{"tag": "landscape_1920x1080", "orientation": "landscape", "window": Vector2i(1920, 1080)},
	{"tag": "portrait_1080x1920", "orientation": "portrait", "window": Vector2i(1080, 1920)},
]
const CAPTURE_SEED := 20261214
const FLIP_SHOT_DELAY := 0.05  # s after the press: the card is caught mid-turn

var _game: Node
var _out := ""
var _locale := "pt"
var _screens: PackedStringArray = PackedStringArray(["memory", "collection", "reveal"])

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

func _shot(file_name: String) -> Image:
	await _frames(2)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png("%s/%s.png" % [_out, file_name])
	print("SHOT %s %dx%d" % [file_name, image.get_width(), image.get_height()])
	return image

func _image_scale(image: Image) -> Vector2:
	var design := root.get_visible_rect().size
	return Vector2(float(image.get_width()), float(image.get_height())) / design if design.x > 0.0 else Vector2.ONE

func _save_crop(image: Image, control: Control, file_name: String, pad: float = 3.0, zoom: int = 1) -> void:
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
	var crop := image.get_region(region)
	if zoom > 1:
		crop.resize(crop.get_width() * zoom, crop.get_height() * zoom, Image.INTERPOLATE_NEAREST)
	crop.save_png("%s/%s.png" % [_out, file_name])
	print("CROP %s %s %dx%d zoom=%d" % [file_name, str(control.get_global_rect()), region.size.x, region.size.y, zoom])

## A black square behind the card would paint the control's corners: compare a corner of the
## card box with the table just outside it. Reports the RGB so the run shows the result.
func _check_card_transparency(image: Image, control: Control, tag: String) -> void:
	if control == null:
		print("TRANSPARENCY %s: missing card" % tag)
		return
	var scale := _image_scale(image)
	var rect := control.get_global_rect()
	var corner := Vector2i(
		clampi(roundi((rect.position.x + 3.0) * scale.x), 0, image.get_width() - 1),
		clampi(roundi((rect.position.y + 3.0) * scale.y), 0, image.get_height() - 1))
	var outside := Vector2i(
		clampi(roundi((rect.position.x - 4.0) * scale.x), 0, image.get_width() - 1),
		clampi(roundi((rect.position.y + rect.size.y * 0.5) * scale.y), 0, image.get_height() - 1))
	var c := image.get_pixelv(corner)
	var bg := image.get_pixelv(outside)
	var dark_square := c.r < 0.08 and c.g < 0.08 and c.b < 0.08 and (bg.r + bg.g + bg.b) > 0.15
	print("TRANSPARENCY %s corner=(%.2f,%.2f,%.2f) outside=(%.2f,%.2f,%.2f) black_square=%s" % [
		tag, c.r, c.g, c.b, bg.r, bg.g, bg.b, str(dark_square)])

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "res://docs/qa/card-3d"
	if args.size() > 1:
		_locale = args[1]
	if args.size() > 2:
		_screens = args[2].split(",", false)
	DirAccess.make_dir_recursive_absolute(_out)
	LoadingScreen._test_minimum_seconds = 0.1
	LevelLoader.deterministic = true
	_game = root.get_node("Game")
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	var saved_settings: Dictionary = _game.settings.duplicate(true)
	_game.save_path = SAVE
	_game.set_locale(_locale)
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
		if _screens.has("memory"):
			await _capture_memory(view)
		if _screens.has("collection"):
			await _capture_collection(view)
		if _screens.has("reveal"):
			await _capture_hero_reveal(view)
	LevelLoader.deterministic = false
	_game.save_path = saved_path
	_game.progress = saved_progress
	_game.settings = saved_settings
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("CAPTURE CARD 3D QA DONE")
	quit(0)

func _capture_memory(view: Dictionary) -> void:
	if current_scene != null and is_instance_valid(current_scene):
		current_scene.queue_free()
		await process_frame
	var screen := (load("res://scenes/memory.tscn") as PackedScene).instantiate()
	root.add_child(screen)
	await _frames(5)
	screen.call("start_table", 1, CAPTURE_SEED)
	await _frames(20)
	var mascot: Node = screen.find_child("Mascot", true, false)
	if mascot != null and mascot.has_method("hide_bubble"):
		mascot.call("hide_bubble", true)
	await _frames(2)
	var table_image := await _shot("memory_table_%s" % view["tag"])
	# Back of a card (verso): a face-down card crop from the table just shown, 3x for inspection.
	var first := screen.find_child("Card_0", true, false) as Control
	_save_crop(table_image, first, "memory_back_%s" % view["tag"], 3.0, 3)
	_check_card_transparency(table_image, first, "back_%s" % view["tag"])
	if first != null:
		var face_art := first.find_child("FaceArt", true, false) as TextureRect
		if face_art != null and face_art.texture != null:
			print("MEMORY FACE meta=%s path=%s" % [
				str(face_art.texture.get_meta("card_face", "")), face_art.texture.resource_path])
	# Mid-flip: press one card and catch the turn before it lands.
	var card := screen.find_child("Card_0", true, false) as Button
	if card != null:
		card.pressed.emit()
		await create_timer(FLIP_SHOT_DELAY).timeout
		var flipping := card.find_child("FaceArt", true, false) as TextureRect
		if flipping != null and flipping.texture != null:
			print("MEMORY FLIP texture=%s is_viewport=%s" % [
				flipping.texture.resource_path, str(flipping.texture is ViewportTexture)])
		var flip_image := await _shot("memory_flip_%s" % view["tag"])
		_save_crop(flip_image, card, "memory_flip_crop_%s" % view["tag"], 3.0, 3)
		_check_card_transparency(flip_image, card, "flip_%s" % view["tag"])
		await _frames(40)
	screen.queue_free()
	await process_frame

func _capture_collection(view: Dictionary) -> void:
	_game.progress = ProgressManager.new()
	for level in [1, 3, 5]:
		_game.progress.record_victory(str(level), 3, [])
		_game.progress.grant_hero_card(str(level), 3, LevelLoader.hero_card_for_level(str(level)))
	_game.open_collection("", "menu")
	var screen := await _wait_scene("CollectionScreen", "CollectionGrid")
	if screen == null:
		print("COLLECTION FAIL ", view["tag"])
		return
	await _frames(40)
	await _shot("collection_%s" % view["tag"])
	var slot := screen.find_child("Slot_l01_cat", true, false) as BaseButton
	if slot != null:
		slot.pressed.emit()
		await _frames(20)
		await _shot("collection_reveal_%s" % view["tag"])

# The reveal overlay on its own, so the capture does not depend on the Level screen (the same
# HeroCardReveal the victory composition mounts, with the same setup arguments).
func _capture_hero_reveal(view: Dictionary) -> void:
	if current_scene != null and is_instance_valid(current_scene):
		current_scene.queue_free()
		await process_frame
	_game.progress = ProgressManager.new()
	var card := LevelLoader.hero_card_for_level("1")
	if card.is_empty():
		print("REVEAL CARD FAIL ", view["tag"])
		return
	# Loaded at run time (not as a compile dependency) so the autoloads are registered first.
	var reveal: Node = (load("res://scripts/ui/hero_card_reveal.gd") as GDScript).new()
	root.add_child(reveal)
	reveal.call("setup", card, view["orientation"] == "landscape", root.get_visible_rect().size)
	reveal.call("play")
	await create_timer(1.0).timeout
	await _shot("hero_card_reveal_%s" % view["tag"])
	reveal.call("skip")
	await _frames(4)
	await _shot("hero_card_reveal_final_%s" % view["tag"])
	reveal.queue_free()
	await process_frame
