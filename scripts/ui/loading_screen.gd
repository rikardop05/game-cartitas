class_name LoadingScreen
extends Control

const MINIMUM_SECONDS := 4.0
const FADE_SECONDS := 0.18
# Two animations (priestess cat, knight rabbit), each a horizontal strip of equal frames (source
# GIFs, 10 fps = 0.1 s each). Loading screens alternate between them, one per display.
const SHEET_PATHS: Array[String] = [
	"res://assets/ui/loading/loading_sheet.png",
	"res://assets/ui/loading/loading_sheet2.png",
]
const FRAME_COUNT := 6
const FRAME_SECONDS := 0.1
# "Loading..." / "Carregando..." (Localizer.current): white blackletter with a soft dark shadow,
# matching the old baked loading_text.png, which only existed in English. Pirata One (OFL, see
# OFL.txt) reads at a glance: straight L, plain C, separate dots, every pt accent.
const TEXT_FONT_PATH := "res://assets/ui/loading/font/PirataOne-Regular.ttf"
const TEXT_KEY := "loading_text"
const TEXT_COLOR := Color.WHITE
# Thin dark edge on the letters, so they hold on the light paintings without a hard second copy.
const TEXT_EDGE_COLOR := Color(0.025, 0.018, 0.035, 0.55)
const TEXT_EDGE := 0.025  # x font size
# Soft shadow: stacked copies of the word in the shadow colour, each with a wider outline, so the
# alpha builds up in the middle and fades at the rim (a cheap blur; Label shadows are hard-edged).
# Peak alpha 1 - (1 - a)^layers ~ 0.74, the old shadow's.
const TEXT_SHADOW_COLOR := Color(0.025, 0.018, 0.035, 0.74)
const TEXT_SHADOW_LAYERS := 6
const TEXT_SHADOW_SPREAD := 0.022  # outline growth per layer, x font size
# Letter size is set so that the English "Loading..." spans the composition's text_w (the width the
# old image had); longer languages keep the letter size and grow, shrinking only if out of room.
const TEXT_REFERENCE := "Loading..."
const TEXT_MAX_WIDTH := 0.92
const LOADING_BACKGROUNDS: Array[String] = [
	"res://assets/ui/loading/loading_bg_tavern.png",
	"res://assets/ui/loading/loading_bg_council.png",
]
# The painted backgrounds (loading_bg_*) rotate as before; the animated character and the
# "Loading..." text sit on top. Set false for the flat dark background of the layout references.
const USE_PAINTED_BACKGROUND := true
const SOLID_BACKGROUND := Color("#1b1b1b")

# Compositions from the user's reference (fractions of the SHORT side of the screen):
#   sheet     0 priestess cat, 1 knight rabbit
#   corner    true: character bottom-right, "Loading..." on its left sharing the bottom line;
#             false: character centred with the lettering centred just below
#   char_h    character height;  text_w  lettering width
# Each display takes the next composition of the current orientation (never the same twice in a row).
const LANDSCAPE_COMPOSITIONS: Array[Dictionary] = [
	{"sheet": 0, "corner": true, "char_h": 0.38, "text_w": 0.38},
	{"sheet": 0, "corner": false, "char_h": 0.585, "text_w": 0.57},
	{"sheet": 1, "corner": true, "char_h": 0.77, "text_w": 0.38},
]
const PORTRAIT_COMPOSITIONS: Array[Dictionary] = [
	{"sheet": 0, "corner": false, "char_h": 0.64, "text_w": 0.60},
	{"sheet": 1, "corner": false, "char_h": 0.955, "text_w": 0.60},
]
const CORNER_MARGIN_X := 0.056
const CORNER_MARGIN_Y := 0.05
const CORNER_TEXT_GAP := 0.008
const CENTER_TEXT_GAP := 0.045
const CENTER_BLOCK_Y := 0.47

# Next composition per orientation; tests pin one with `_test_composition` (-1 = rotate).
static var _next_landscape := 0
static var _next_portrait := 0
static var _test_composition := -1
var composition: Dictionary = {}
var composition_index := 0
var chosen_background_path := ""
var frame_index := 0
var target_ready := false
var prewarm_finished := false
var preview_only := false
var load_duration_seconds := 0.0
var prewarm_duration_seconds := 0.0
static var _test_minimum_seconds := -1.0

var _background: TextureRect
var _solid_background: ColorRect
var _composition_landscape := true
var _text_target := Rect2()
var _shadow: TextureRect
var _character: TextureRect
var _text: Label
var _text_settings: LabelSettings
var _text_shadows: Array[Label] = []
var _prewarmed_scene: Control
var frame_size := Vector2i.ZERO
var _frame_textures: Array[Texture2D] = []
var _elapsed := 0.0
var _shown_at_msec := 0
var _character_base_y := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shown_at_msec = Time.get_ticks_msec()
	_build_background()
	_build_character()
	_build_text()
	resized.connect(_layout_block)
	_layout_block()
	if not preview_only:
		call_deferred("_load_target")

func _process(delta: float) -> void:
	_elapsed += delta
	# The frame comes from the elapsed time, not from counting rendered frames: the loading work
	# runs on the main thread, so after a stall the animation resumes on the frame it should be
	# on instead of dropping what it missed. Same 10 fps and same look when nothing stalls;
	# _elapsed also drives the idle bob below.
	if not _frame_textures.is_empty():
		var next_frame := int(_elapsed / FRAME_SECONDS) % _frame_textures.size()
		if next_frame != frame_index:
			frame_index = next_frame
			_character.texture = _frame_textures[frame_index]
			_shadow.texture = _frame_textures[frame_index]
	if _character != null:
		_character.position.y = _character_base_y + sin(_elapsed * 2.4) * minf(size.y, size.x) * 0.006
		_shadow.position = _shadow_position()

func _build_background() -> void:
	if not USE_PAINTED_BACKGROUND:
		_solid_background = ColorRect.new()
		_solid_background.name = "LoadingBackground"
		_solid_background.color = SOLID_BACKGROUND
		_solid_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_solid_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_solid_background)
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	chosen_background_path = LOADING_BACKGROUNDS[rng.randi_range(0, LOADING_BACKGROUNDS.size() - 1)]
	_background = TextureRect.new()
	_background.name = "LoadingBackground"
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_background.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background.texture = load(chosen_background_path) as Texture2D
	_background.set_meta("source_path", chosen_background_path)
	add_child(_background)

func _is_landscape_view() -> bool:
	var view := get_viewport_rect().size if is_inside_tree() else size
	return view.x > view.y

# Takes the next composition of the current orientation (rotating, so never a repeat).
func _pick_composition() -> void:
	var landscape := _is_landscape_view()
	var list: Array[Dictionary] = LANDSCAPE_COMPOSITIONS if landscape else PORTRAIT_COMPOSITIONS
	if _test_composition >= 0:
		composition_index = _test_composition % list.size()
	elif landscape:
		composition_index = _next_landscape % list.size()
		_next_landscape = (_next_landscape + 1) % list.size()
	else:
		composition_index = _next_portrait % list.size()
		_next_portrait = (_next_portrait + 1) % list.size()
	composition = list[composition_index]
	_composition_landscape = landscape

# Slices the composition's sprite sheet into its frames.
func _load_frames() -> bool:
	var sheet_path: String = SHEET_PATHS[int(composition["sheet"])]
	var sheet := load(sheet_path) as Texture2D
	var source := sheet.get_image() if sheet != null else null
	if source == null:
		push_error("Loading sprite sheet missing: %s" % sheet_path)
		return false
	frame_size = Vector2i(source.get_width() / FRAME_COUNT, source.get_height())
	_frame_textures.clear()
	for index in FRAME_COUNT:
		var frame_image := source.get_region(Rect2i(index * frame_size.x, 0, frame_size.x, frame_size.y))
		frame_image.generate_mipmaps()
		_frame_textures.append(ImageTexture.create_from_image(frame_image))
	frame_index = 0
	return true

func _build_character() -> void:
	_pick_composition()
	if not _load_frames():
		return
	_shadow = TextureRect.new()
	_shadow.name = "LoadingCharacterShadow"
	_shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shadow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shadow.texture = _frame_textures[0]
	_shadow.material = _build_shadow_material()
	add_child(_shadow)
	_character = TextureRect.new()
	_character.name = "LoadingCharacter"
	_character.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_character.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_character.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_character.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_character.texture = _frame_textures[0]
	add_child(_character)

# The white "Loading..." lettering in the current language, over a soft dark shadow so it reads
# on both paintings.
func _build_text() -> void:
	var font := load(TEXT_FONT_PATH) as Font
	if font == null:
		push_error("Loading font missing: %s" % TEXT_FONT_PATH)
		font = ThemeDB.fallback_font
	var word := Localizer.t(TEXT_KEY)
	var layer_alpha := 1.0 - pow(1.0 - TEXT_SHADOW_COLOR.a, 1.0 / float(TEXT_SHADOW_LAYERS))
	_text_shadows.clear()
	for index in TEXT_SHADOW_LAYERS:
		var settings := LabelSettings.new()
		settings.font = font
		settings.font_color = Color(TEXT_SHADOW_COLOR, layer_alpha)
		settings.outline_color = Color(TEXT_SHADOW_COLOR, layer_alpha)
		var layer := _new_text_label("LoadingTextShadow%d" % index, word, settings)
		_text_shadows.append(layer)
		add_child(layer)
	_text_settings = LabelSettings.new()
	_text_settings.font = font
	_text_settings.font_color = TEXT_COLOR
	_text_settings.outline_color = TEXT_EDGE_COLOR
	_text = _new_text_label("LoadingText", word, _text_settings)
	add_child(_text)

func _new_text_label(node_name: String, word: String, settings: LabelSettings) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = word
	label.label_settings = settings
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.clip_text = false
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

# Font size and box of the lettering: the size that makes the reference word span text_w, reduced
# only if the localized word would not fit in max_width.
func _text_box(text_w: float, max_width: float) -> Vector2:
	var font := _text_settings.font
	var probe := 100
	var reference_w := maxf(1.0, font.get_string_size(TEXT_REFERENCE, HORIZONTAL_ALIGNMENT_LEFT, -1, probe).x)
	var word_w := maxf(1.0, font.get_string_size(_text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, probe).x)
	var font_size := float(probe) * text_w / reference_w
	font_size = minf(font_size, float(probe) * maxf(1.0, max_width) / word_w)
	_text_settings.font_size = maxi(1, int(font_size))
	var measured := font.get_string_size(_text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _text_settings.font_size)
	return Vector2(ceilf(measured.x), ceilf(font.get_height(_text_settings.font_size)))

func _build_shadow_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform vec4 shadow_color : source_color = vec4(0.025, 0.018, 0.035, 0.74);
uniform float blur_radius = 4.0;

void fragment() {
	vec2 blur = TEXTURE_PIXEL_SIZE * blur_radius;
	float alpha = texture(TEXTURE, UV).a * 0.25;
	alpha += texture(TEXTURE, UV + vec2(blur.x, 0.0)).a * 0.125;
	alpha += texture(TEXTURE, UV - vec2(blur.x, 0.0)).a * 0.125;
	alpha += texture(TEXTURE, UV + vec2(0.0, blur.y)).a * 0.125;
	alpha += texture(TEXTURE, UV - vec2(0.0, blur.y)).a * 0.125;
	alpha += texture(TEXTURE, UV + blur).a * 0.0625;
	alpha += texture(TEXTURE, UV - blur).a * 0.0625;
	alpha += texture(TEXTURE, UV + vec2(blur.x, -blur.y)).a * 0.0625;
	alpha += texture(TEXTURE, UV + vec2(-blur.x, blur.y)).a * 0.0625;
	COLOR = vec4(shadow_color.rgb, shadow_color.a * alpha);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material

# Places the character and the "Loading..." lettering as the composition says: corner (character
# bottom-right, lettering on its left, same bottom line) or centred (lettering just below).
func _layout_block() -> void:
	if _character == null:
		return
	if _is_landscape_view() != _composition_landscape:
		_pick_composition()  # the window changed orientation: switch to a composition of that shape
		if _load_frames():
			_character.texture = _frame_textures[0]
			_shadow.texture = _frame_textures[0]
	var short_side := minf(size.x, size.y)
	var aspect := float(frame_size.x) / float(maxi(1, frame_size.y))
	var char_h: float = short_side * float(composition["char_h"])
	var char_w := char_h * aspect
	var text_w: float = short_side * float(composition["text_w"])
	var text_h := text_w / 3.64
	if bool(composition["corner"]):
		var bottom := size.y - short_side * CORNER_MARGIN_Y
		_character.size = Vector2(char_w, char_h)
		_character.position = Vector2(size.x - short_side * CORNER_MARGIN_X - char_w, bottom - char_h)
		if _text != null:
			var box := _text_box(text_w, _character.position.x - short_side * (CORNER_TEXT_GAP + CORNER_MARGIN_X))
			text_w = box.x
			text_h = box.y
		_text_target = Rect2(
			Vector2(_character.position.x - short_side * CORNER_TEXT_GAP - text_w, bottom - text_h),
			Vector2(text_w, text_h))
	else:
		if _text != null:
			var box := _text_box(text_w, size.x * TEXT_MAX_WIDTH)
			text_w = box.x
			text_h = box.y
		var gap := short_side * CENTER_TEXT_GAP
		var top := size.y * CENTER_BLOCK_Y - (char_h + gap + text_h) * 0.5
		_character.size = Vector2(char_w, char_h)
		_character.position = Vector2((size.x - char_w) * 0.5, top)
		_text_target = Rect2(Vector2((size.x - text_w) * 0.5, top + char_h + gap), Vector2(text_w, text_h))
	_character_base_y = _character.position.y
	_shadow.size = _character.size * 1.03
	_shadow.position = _shadow_position()
	if _text != null:
		_text.size = _text_target.size
		_text.position = _text_target.position
		var font_size := _text_settings.font_size
		_text_settings.outline_size = maxi(1, int(round(font_size * TEXT_EDGE)))
		var offset := Vector2(short_side * 0.006, short_side * 0.008)
		for index in _text_shadows.size():
			var layer := _text_shadows[index]
			layer.label_settings.font_size = font_size
			layer.label_settings.outline_size = maxi(1, int(round(font_size * TEXT_SHADOW_SPREAD * float(index + 1))))
			layer.size = _text.size
			layer.position = _text.position + offset

func _shadow_position() -> Vector2:
	var short_side := minf(size.x, size.y)
	var offset := Vector2(short_side * 0.009, short_side * 0.012)
	return _character.position - _character.size * 0.015 + offset

func _load_target() -> void:
	await get_tree().process_frame
	# Runs after an await: the screen may already be detached, where "/root/Game" cannot resolve
	# (the autoload global is not usable here: tests load this script before the autoloads exist).
	if not is_inside_tree():
		return
	var game := get_node_or_null("/root/Game")
	if game == null:
		push_error("Game autoload is not available to the loading screen")
		return
	var target_path := str(game.get("pending_loading_scene"))
	var is_level := bool(game.get("pending_loading_is_level"))
	var load_started := Time.get_ticks_msec()
	var request_error := ResourceLoader.load_threaded_request(target_path, "PackedScene", true)
	var packed: PackedScene
	if request_error == OK:
		var progress: Array = []
		var status := ResourceLoader.load_threaded_get_status(target_path, progress)
		while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
			status = ResourceLoader.load_threaded_get_status(target_path, progress)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			packed = ResourceLoader.load_threaded_get(target_path) as PackedScene
		else:
			push_error("Threaded load failed for %s (status %d)" % [target_path, status])
	else:
		push_error("Could not request threaded load for %s (error %d)" % [target_path, request_error])
		packed = load(target_path) as PackedScene
	load_duration_seconds = float(Time.get_ticks_msec() - load_started) / 1000.0
	if packed == null:
		return
	target_ready = true
	var prewarm_started := Time.get_ticks_msec()
	# The 16 card faces are rendered once here (real 3D), so every screen that draws a card gets
	# its cached static texture instead of the flattened fallback. Faces come BEFORE the target
	# scene prewarm: the LevelScreen's shadow prewarm then keys its shadows on the very texture
	# instances the game draws later, instead of on the flattened PNG they replace.
	var card_renderer := get_node_or_null("/root/CardRender3D")
	if card_renderer != null and card_renderer.has_method("prewarm_start"):
		card_renderer.call("prewarm_start")
		var card_started := Time.get_ticks_msec()
		while not bool(card_renderer.call("prewarm_done")) and Time.get_ticks_msec() - card_started < 8000:
			await get_tree().process_frame
		if card_renderer.has_method("prewarm_live_pool"):
			await card_renderer.call("prewarm_live_pool")
	if is_level:
		await _prewarm_scene(packed, "LevelScreen")
	else:
		UiHelpers.warm_theme()
		await _prewarm_scene(packed, "MainMenu")
	prewarm_duration_seconds = float(Time.get_ticks_msec() - prewarm_started) / 1000.0
	prewarm_finished = true
	if _prewarmed_scene == null:
		push_error("Target scene prewarm did not complete: %s" % target_path)
		return
	var shown_seconds := float(Time.get_ticks_msec() - _shown_at_msec) / 1000.0
	var minimum_seconds := MINIMUM_SECONDS
	if OS.is_debug_build() and _test_minimum_seconds >= 0.0:
		minimum_seconds = minf(_test_minimum_seconds, MINIMUM_SECONDS)
	if shown_seconds < minimum_seconds:
		await get_tree().create_timer(minimum_seconds - shown_seconds).timeout
	game.set("last_loading_resource_seconds", load_duration_seconds)
	game.set("last_loading_prewarm_seconds", prewarm_duration_seconds)
	game.set("last_loading_total_seconds", float(Time.get_ticks_msec() - _shown_at_msec) / 1000.0)
	var next_scene := _prewarmed_scene
	var tree_root := get_tree().root
	remove_child(next_scene)
	next_scene.visible = false
	tree_root.add_child(next_scene)
	tree_root.move_child(next_scene, tree_root.get_children().find(self))
	next_scene.call("finish_prewarm")
	var scene_started := Time.get_ticks_msec()
	if is_level:
		while Time.get_ticks_msec() - scene_started < 20000:
			if next_scene.get("controller") != null and (
				bool(next_scene.get("deal_started")) or bool(next_scene.get("deal_complete"))):
				break
			await get_tree().process_frame
		if next_scene.get("controller") == null:
			push_error("Level scene did not finish building before the loading timeout")
			return
	else:
		await get_tree().process_frame
	next_scene.visible = true
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, FADE_SECONDS)
	await fade.finished
	get_tree().current_scene = next_scene
	queue_free()

func _prewarm_scene(packed: PackedScene, expected_scene_name: String) -> void:
	var instance := packed.instantiate() as Control
	if instance == null or instance.name != expected_scene_name:
		if instance != null:
			instance.free()
		return
	instance.set("prewarm_only", true)
	instance.visible = false
	add_child(instance)
	var wait_started := Time.get_ticks_msec()
	while not bool(instance.get("prewarm_complete")) and Time.get_ticks_msec() - wait_started < 20000:
		await get_tree().process_frame
	if not bool(instance.get("prewarm_complete")):
		push_warning("Timed out while prewarming %s" % expected_scene_name)
		remove_child(instance)
		instance.queue_free()
		await get_tree().process_frame
		return
	_prewarmed_scene = instance
