class_name LoadingScreen
extends Control

const MINIMUM_SECONDS := 4.0
const FADE_SECONDS := 0.18
const FROG_SHEET_PATH := "res://assets/ui/loading/frog_sheet.png"
const FROG_COLUMNS := 4
const FROG_ROWS := 2
const LOADING_BACKGROUNDS: Array[String] = [
	"res://assets/ui/loading/loading_bg_tavern.png",
	"res://assets/ui/loading/loading_bg_council.png",
]

var chosen_background_path := ""
var frog_frame_index := 0
var target_ready := false
var prewarm_finished := false
var preview_only := false
var load_duration_seconds := 0.0
var prewarm_duration_seconds := 0.0
static var _test_minimum_seconds := -1.0

var _background: TextureRect
var _frog_shadow: TextureRect
var _frog: TextureRect
var _prewarmed_scene: Control
var frog_frame_size := Vector2i.ZERO
var _frame_textures: Array[Texture2D] = []
var _elapsed := 0.0
var _frame_elapsed := 0.0
var _shown_at_msec := 0
var _frog_base_y := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shown_at_msec = Time.get_ticks_msec()
	_build_background()
	_build_frog()
	resized.connect(_layout_frog)
	_layout_frog()
	if not preview_only:
		call_deferred("_load_target")

func _process(delta: float) -> void:
	_elapsed += delta
	_frame_elapsed += delta
	if not _frame_textures.is_empty() and _frame_elapsed >= 1.0 / 9.0:
		_frame_elapsed = fmod(_frame_elapsed, 1.0 / 9.0)
		frog_frame_index = (frog_frame_index + 1) % (FROG_COLUMNS * FROG_ROWS)
		_frog.texture = _frame_textures[frog_frame_index]
		_frog_shadow.texture = _frame_textures[frog_frame_index]
	if _frog != null:
		_frog.position.y = _frog_base_y + sin(_elapsed * 2.4) * minf(size.y, size.x) * 0.006
		_frog_shadow.position = _shadow_position()

func _build_background() -> void:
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

func _build_frog() -> void:
	var sheet := load(FROG_SHEET_PATH) as Texture2D
	var source := sheet.get_image() if sheet != null else null
	if source == null:
		push_error("Loading frog sprite sheet missing: %s" % FROG_SHEET_PATH)
		return
	var boxes := _detect_frog_frame_boxes(source)
	if boxes.size() != FROG_COLUMNS * FROG_ROWS:
		push_error("Expected 8 alpha-bounded frog frames, detected %d" % boxes.size())
		return
	frog_frame_size = Vector2i.ZERO
	for box in boxes:
		frog_frame_size.x = maxi(frog_frame_size.x, box.size.x)
		frog_frame_size.y = maxi(frog_frame_size.y, box.size.y)
	for box in boxes:
		var frame_image := Image.create_empty(
			frog_frame_size.x, frog_frame_size.y, false, Image.FORMAT_RGBA8)
		frame_image.fill(Color.TRANSPARENT)
		var aligned := Vector2i(
			(frog_frame_size.x - box.size.x) / 2,
			frog_frame_size.y - box.size.y)
		frame_image.blit_rect(source, box, aligned)
		frame_image.generate_mipmaps()
		_frame_textures.append(ImageTexture.create_from_image(frame_image))
	_frog_shadow = TextureRect.new()
	_frog_shadow.name = "LoadingFrogShadow"
	_frog_shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_frog_shadow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_frog_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_frog_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frog_shadow.texture = _frame_textures[0]
	_frog_shadow.material = _build_shadow_material()
	add_child(_frog_shadow)
	_frog = TextureRect.new()
	_frog.name = "LoadingFrog"
	_frog.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_frog.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_frog.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_frog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frog.texture = _frame_textures[0]
	add_child(_frog)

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

func _detect_frog_frame_boxes(source: Image) -> Array[Rect2i]:
	var alpha_by_x := PackedInt32Array()
	var alpha_by_y := PackedInt32Array()
	alpha_by_x.resize(source.get_width())
	alpha_by_y.resize(source.get_height())
	for y in range(source.get_height()):
		for x in range(source.get_width()):
			if source.get_pixel(x, y).a > 0.03:
				alpha_by_x[x] += 1
				alpha_by_y[y] += 1
	var columns := _visible_alpha_spans(alpha_by_x)
	var rows := _visible_alpha_spans(alpha_by_y)
	var boxes: Array[Rect2i] = []
	if columns.size() != FROG_COLUMNS or rows.size() != FROG_ROWS:
		return boxes
	for row in rows:
		for column in columns:
			boxes.append(Rect2i(column.x, row.x, column.y - column.x, row.y - row.x))
	return boxes

func _visible_alpha_spans(projection: PackedInt32Array) -> Array[Vector2i]:
	var spans: Array[Vector2i] = []
	var start := -1
	for index in range(projection.size()):
		if projection[index] > 1 and start < 0:
			start = index
		elif projection[index] <= 1 and start >= 0:
			spans.append(Vector2i(start, index))
			start = -1
	if start >= 0:
		spans.append(Vector2i(start, projection.size()))
	return spans

func _layout_frog() -> void:
	if _frog == null:
		return
	var short_side := minf(size.x, size.y)
	var side := short_side * 0.2
	var margin := short_side * 0.055
	_frog.size = Vector2(side, side)
	_frog.position = Vector2(size.x - side - margin, size.y - side - margin)
	var shadow_size := side * 1.04
	_frog_shadow.size = Vector2(shadow_size, shadow_size)
	_frog_base_y = _frog.position.y
	_frog_shadow.position = _shadow_position()

func _shadow_position() -> Vector2:
	var side := minf(size.x, size.y) * 0.2
	var offset := Vector2(minf(size.x, size.y) * 0.009, minf(size.x, size.y) * 0.012)
	return _frog.position - Vector2.ONE * side * 0.02 + offset

func _load_target() -> void:
	await get_tree().process_frame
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
