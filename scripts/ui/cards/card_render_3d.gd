extends Node

# CardRender3D (autoload): renders the real 3D card (Card3D) off screen.
#  - static_texture(face): one rest render per face at 512 px, copied into an ImageTexture with
#    mipmaps and cached; while it is not ready (or with no renderer) the flattened PNG is returned.
#  - acquire_live / release_live: pooled live viewports (UPDATE_ALWAYS) for animated cards.
#  - shared_live: one live viewport per face, for the gyroscope (every card tilts the same).
# The API is fixed by docs/spec-card-3d-layers.md.
#
# The script is registered as the CardRender3D autoload (no class_name: an autoload and a global
# class with the same name would collide; the singleton name is the fixed API).

signal static_ready(face: String)

const CARD_SCENE := preload("res://scenes/cards/card_3d.tscn")
const PAPER_MASK_FRAME_TEXTURE := preload("res://assets/cards/3d/moldura_3d.png")
const VIEW_SIZE := 512
const POOL_LIMIT := 12
const BUCKET := 64
const MIN_VIEW_SIZE := 256
const MAX_VIEW_SIZE := 512
const LIVE_PREWARM_SIZES: Array[Vector2i] = [Vector2i(256, 256), Vector2i(512, 512)]
const LIVE_PREWARM_COPIES := 2
const FACES: Array[String] = [
	"boar", "cat", "cat_mage", "duck", "frog", "gem", "heart", "joker", "leaf", "mouse",
	"owl", "rhino", "sacer", "whale", "wolf", "back",
]
const FLAT_DIR := "res://assets/cards/"
const BAKED_PAPER_MASK_DIR := "res://assets/cards/3d/paper_mask/"

# Rest framing and light, tuned so the 3D rest render matches the flattened card_<face>.png.
# Camera: perspective looking down -Z, centred on the origin, framed so the z = 0.1 m plane
# covers exactly the card art (-0.957..0.957 m in x and y): FOV 30 => distance 0.1 + 0.957 /
# tan(15 deg) = 3.6716 m. The planes are parallax-compensated by Card3D for this distance.
const CAMERA_FOV := 30.0
const CAMERA_DISTANCE := 3.6716
const CAMERA_HEIGHT := 0.0
# The card art's half extent in metres (1914 px at 1 m = 1000 px) and the plane the framing is
# exact on (the middle of the card's depth).
const CARD_HALF := 0.957
const FOCUS_Z := 0.1
const LIGHT_ROTATION := Vector3(-22.0, -25.0, 0.0)
const LIGHT_ENERGY := 0.42
const FILL_ROTATION := Vector3(25.0, 30.0, 0.0)
const FILL_ENERGY := 0.15
const AMBIENT_ENERGY := 0.22
const SKY_SCALE := 0.6
const PAPER_MASK_DIR := "res://assets/cards/layers/"
# The UI's hover pop (level_screen JUICE_HOVER_SCALE): a live view is rendered that much bigger
# so the pop never upscales it.
const HOVER_SCALE := 1.06

@export_range(0.0, 16.0, 0.1) var character_forward_tilt_degrees: float = 12.0:
	set(value):
		character_forward_tilt_degrees = clampf(value, 0.0, 16.0)
		_sync_character_forward_tilt()

var _static_cache: Dictionary = {}
var _paper_mask_cache: Dictionary = {}
var _static_queue: Array[String] = []
var _static_running := false
var _static_view: SubViewport
var _static_card: Card3D
var _pool: Array[CardLiveView] = []
var _shared: Dictionary = {}
var _forward_tilt_geometry_prewarmed := false

# True only when a real renderer exists: headless tests keep the flattened PNG fallback.
func can_render() -> bool:
	return DisplayServer.get_name() != "headless"

func _sync_character_forward_tilt() -> void:
	if _static_card != null and is_instance_valid(_static_card):
		_static_card.set_character_forward_tilt(character_forward_tilt_degrees)
	for view in _pool:
		if view != null:
			view.set_character_forward_tilt(character_forward_tilt_degrees)
	for view in _shared.values():
		if view != null:
			view.set_character_forward_tilt(character_forward_tilt_degrees)

func _flat_texture(face: String) -> Texture2D:
	return UiHelpers.hires_texture(FLAT_DIR + "card_%s.png" % face)

func static_texture(face: String) -> Texture2D:
	if _static_cache.has(face):
		return _static_cache[face]
	if can_render() and not _static_queue.has(face):
		_static_queue.append(face)
		if not _static_running:
			_drain_static()
	return _flat_texture(face)

# A face-aligned mask for the background paper only. It is built beside the static render and
# reused by the 2D Zone shader; no live viewport is involved in the effect.
func paper_mask_texture(face: String) -> Texture2D:
	if _paper_mask_cache.has(face):
		return _paper_mask_cache[face] as Texture2D
	var mask := _load_baked_paper_mask(face)
	if mask == null:
		mask = _build_paper_mask(face)
	if mask != null:
		_paper_mask_cache[face] = mask
	return mask

func _load_baked_paper_mask(face: String) -> Texture2D:
	var path := BAKED_PAPER_MASK_DIR + "card_%s_mask.png" % face
	if not ResourceLoader.exists(path):
		return null
	var texture := ResourceLoader.load(path) as Texture2D
	if texture != null:
		texture.set_meta("card_face", face)
		texture.set_meta("paper_only_mask", true)
	return texture

# Renders every face once and returns when they are cached. Awaited by the loading screen.
func prewarm_all() -> void:
	if not can_render():
		await get_tree().process_frame
		return
	prewarm_start()
	while not prewarm_done():
		await get_tree().process_frame
	await prewarm_live_pool()

# Non-blocking pair for the loading screen (which polls between frames): start the 16 renders,
# then wait until done. Headless is always done (the flattened PNG is the fallback).
func prewarm_start() -> void:
	if not can_render():
		return
	for face in FACES:
		static_texture(face)

func prewarm_done() -> bool:
	return not can_render() or _static_cache.size() >= FACES.size()

# Hover, flip and reveal animations may briefly need one or two live cards. Build those
# viewports while the loading screen is up so the first input never constructs a World3D.
func prewarm_live_pool() -> void:
	if not can_render():
		return
	for size in LIVE_PREWARM_SIZES:
		var available := 0
		for candidate in _pool:
			if not candidate.shared and not candidate.in_use and candidate.px == size:
				available += 1
		while available < LIVE_PREWARM_COPIES and _pool.size() < POOL_LIMIT:
			var view := _create_live_view(size, false)
			_pool.append(view)
			view.set_character_forward_tilt(character_forward_tilt_degrees)
			view.set_face("cat")
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			if view.viewport != null and is_instance_valid(view.viewport):
				view.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
			view.in_use = false
			available += 1
		if not _forward_tilt_geometry_prewarmed:
			for candidate in _pool:
				if candidate == null or candidate.in_use or candidate.card == null:
					continue
				if candidate.card.has_method("prewarm_character_forward_tilt"):
					candidate.card.set_face("cat")
					candidate.card.call("prewarm_character_forward_tilt")
					_forward_tilt_geometry_prewarmed = true
					break

func _drain_static() -> void:
	_static_running = true
	while not _static_queue.is_empty():
		var face: String = _static_queue.pop_front()
		if _static_cache.has(face):
			continue
		var texture := await _render_static(face)
		if texture != null:
			_static_cache[face] = texture
			static_ready.emit(face)
	_static_running = false

func _render_static(face: String) -> Texture2D:
	var built := _ensure_static_view()
	var viewport: SubViewport = built["viewport"]
	var card: Card3D = built["card"]
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	card.reset_fx()
	card.set_face(face)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if image == null or image.is_empty():
		return null
	# Keep the alpha the 3D card was drawn with: RGBA8, transparent margin included.
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	texture.set_meta("card_face", face)
	var paper_mask := paper_mask_texture(face)
	if paper_mask != null:
		_paper_mask_cache[face] = paper_mask
	return texture

func _build_paper_mask(face: String) -> Texture2D:
	var bg_texture := UiHelpers.hires_texture(PAPER_MASK_DIR + "card_%s_bg.png" % face)
	var char_texture := UiHelpers.hires_texture(PAPER_MASK_DIR + "card_%s_char.png" % face)
	if bg_texture == null or char_texture == null or PAPER_MASK_FRAME_TEXTURE == null:
		return null
	var bg_image := _mask_source_image(bg_texture)
	var char_image := _mask_source_image(char_texture)
	var frame_image := _mask_source_image(PAPER_MASK_FRAME_TEXTURE)
	if bg_image == null or char_image == null or frame_image == null:
		return null
	bg_image.resize(VIEW_SIZE, VIEW_SIZE, Image.INTERPOLATE_BILINEAR)
	char_image.resize(VIEW_SIZE, VIEW_SIZE, Image.INTERPOLATE_BILINEAR)
	frame_image.resize(VIEW_SIZE, VIEW_SIZE, Image.INTERPOLATE_BILINEAR)
	var pixel_count := VIEW_SIZE * VIEW_SIZE
	var raw_alpha := PackedFloat32Array()
	raw_alpha.resize(pixel_count)
	for y in VIEW_SIZE:
		for x in VIEW_SIZE:
			var index := y * VIEW_SIZE + x
			var paper := bg_image.get_pixel(x, y).a
			var character_and_baked_frame := char_image.get_pixel(x, y).a
			var frame := frame_image.get_pixel(x, y).a
			raw_alpha[index] = paper * (1.0 - character_and_baked_frame) * (1.0 - frame)
	var bytes := PackedByteArray()
	bytes.resize(pixel_count * 4)
	for y in VIEW_SIZE:
		for x in VIEW_SIZE:
			var index := y * VIEW_SIZE + x
			var neighbor_sum := 0.0
			var weight_sum := 0.0
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var sx := x + dx
					var sy := y + dy
					if sx < 0 or sx >= VIEW_SIZE or sy < 0 or sy >= VIEW_SIZE:
						continue
					var weight := 4.0 if dx == 0 and dy == 0 else 2.0 if dx == 0 or dy == 0 else 1.0
					neighbor_sum += raw_alpha[sy * VIEW_SIZE + sx] * weight
					weight_sum += weight
			# Feather inward by about one source pixel, keeping the mask strictly inside paper.
			var alpha := raw_alpha[index] * neighbor_sum / maxf(1.0, weight_sum)
			var offset := index * 4
			bytes[offset] = 255
			bytes[offset + 1] = 255
			bytes[offset + 2] = 255
			bytes[offset + 3] = int(round(alpha * 255.0))
	var image := Image.create_from_data(VIEW_SIZE, VIEW_SIZE, false, Image.FORMAT_RGBA8, bytes)
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	texture.set_meta("card_face", face)
	texture.set_meta("paper_only_mask", true)
	return texture

func _mask_source_image(texture: Texture2D) -> Image:
	var image := texture.get_image()
	if image == null or image.is_empty():
		return null
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	return image

func _ensure_static_view() -> Dictionary:
	if _static_view != null and is_instance_valid(_static_view) and _static_card != null and is_instance_valid(_static_card):
		return {"viewport": _static_view, "card": _static_card}
	var built := _build_view(Vector2i(VIEW_SIZE, VIEW_SIZE))
	_static_view = built["viewport"]
	_static_card = built["card"]
	return built

# --- Live views ------------------------------------------------------------------------------

# The caller passes the card's LOGICAL size. The viewport is sized in PHYSICAL pixels: the
# canvas scale of the window (stretch canvas_items) times the hover pop, rounded up to 64,
# minimum 256 (a small card still wants detail), maximum 512 (the pooled ceiling).
func _physical_px(px: Vector2i) -> Vector2i:
	var scale := UiHelpers.ui_oversample() * HOVER_SCALE
	return Vector2i(
		maxi(1, int(ceil(float(px.x) * scale))),
		maxi(1, int(ceil(float(px.y) * scale))))

func _bucket(px: Vector2i) -> Vector2i:
	return Vector2i(
		clampi(int(ceil(float(maxi(1, px.x)) / BUCKET)) * BUCKET, MIN_VIEW_SIZE, MAX_VIEW_SIZE),
		clampi(int(ceil(float(maxi(1, px.y)) / BUCKET)) * BUCKET, MIN_VIEW_SIZE, MAX_VIEW_SIZE))

func acquire_live(face: String, px: Vector2i) -> CardLiveView:
	var size := _bucket(_physical_px(px))
	var view: CardLiveView = null
	for candidate in _pool:
		if not candidate.in_use and candidate.px == size:
			view = candidate
			break
	if view == null:
		for candidate in _pool:
			if not candidate.in_use:
				view = candidate
				_resize_view(view, size)
				break
	if view == null and _pool.size() < POOL_LIMIT:
		view = _create_live_view(size, false)
		_pool.append(view)
	if view == null:
		# Pool at its ceiling: steal the least recently used view (documented pool rule).
		var oldest := INF
		for candidate in _pool:
			if candidate.shared:
				continue
			if float(candidate.last_used) < oldest:
				oldest = float(candidate.last_used)
				view = candidate
		if view == null:
			view = _pool[0]
	view.in_use = true
	view.last_used = Time.get_ticks_msec()
	# A pooled view may carry the previous card's foil / tilt / sway: start every acquire clean.
	view.reset_fx()
	view.set_character_forward_tilt(character_forward_tilt_degrees)
	view.set_face(face)
	view.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	return view

func release_live(view: CardLiveView) -> void:
	if view == null or view.shared:
		return
	# Never leave fx state on a view that goes back to the pool.
	view.reset_fx()
	view.in_use = false
	if view.viewport != null and is_instance_valid(view.viewport):
		view.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	while _pool.size() > POOL_LIMIT:
		var extra: CardLiveView = _pool.pop_back()
		_free_view(extra)

func shared_live(face: String, px: Vector2i) -> CardLiveView:
	if _shared.has(face):
		var existing: CardLiveView = _shared[face]
		existing.set_face(face)
		existing.last_used = Time.get_ticks_msec()
		return existing
	var view := _create_live_view(_bucket(px), true)
	_shared[face] = view
	view.set_face(face)
	return view

func _create_live_view(size: Vector2i, is_shared: bool) -> CardLiveView:
	var built := _build_view(size)
	var view := CardLiveView.new()
	view.viewport = built["viewport"]
	view.card = built["card"]
	view.px = size
	view.shared = is_shared
	view.in_use = is_shared
	view.last_used = Time.get_ticks_msec()
	view.texture = view.viewport.get_texture()
	return view

func _resize_view(view: CardLiveView, size: Vector2i) -> void:
	if view.px == size or view.viewport == null or not is_instance_valid(view.viewport):
		return
	view.viewport.size = size
	view.px = size

func _free_view(view: CardLiveView) -> void:
	if view == null:
		return
	if view.viewport != null and is_instance_valid(view.viewport):
		view.viewport.queue_free()
	view.viewport = null
	view.card = null

# --- Viewport construction -------------------------------------------------------------------

func _build_view(size: Vector2i) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	var world := WorldEnvironment.new()
	world.environment = _make_environment()
	viewport.add_child(world)

	# Two lights like the approved Blender setup: a strong key from the top left and a weaker
	# fill from the bottom right. Frame shadow is now drawn softly on the paper from its mask.
	var key := DirectionalLight3D.new()
	key.name = "KeyLight"
	key.rotation_degrees = LIGHT_ROTATION
	key.light_energy = LIGHT_ENERGY
	key.shadow_enabled = false
	viewport.add_child(key)

	var fill := DirectionalLight3D.new()
	fill.name = "FillLight"
	fill.rotation_degrees = FILL_ROTATION
	fill.light_energy = FILL_ENERGY
	fill.shadow_enabled = false
	viewport.add_child(fill)

	var camera := Camera3D.new()
	camera.fov = CAMERA_FOV
	camera.position = Vector3(0.0, CAMERA_HEIGHT, CAMERA_DISTANCE)
	camera.near = 0.05
	camera.far = 20.0
	viewport.add_child(camera)
	camera.make_current()

	var card := CARD_SCENE.instantiate() as Card3D
	viewport.add_child(card)
	# The planes are parallax-compensated for this exact camera distance, so the rest render
	# lands on the flattened art's pixels.
	card.setup_camera(CAMERA_DISTANCE, FOCUS_Z)
	card.set_key_light_rotation(LIGHT_ROTATION)
	card.set_character_forward_tilt(character_forward_tilt_degrees)
	return {"viewport": viewport, "card": card, "camera": camera, "light": key}

func _make_environment() -> Environment:
	var env := Environment.new()
	# Clear only: no background quad, so the viewport keeps the transparent clear and the
	# rendered card keeps its alpha (the static texture is RGBA with a transparent margin).
	env.background_mode = Environment.BG_CLEAR_COLOR
	# A neutral warm studio sky only feeds the reflections (the metallic frame needs something
	# to reflect) and the ambient; it is never drawn as the background.
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	# Neutral warm studio, scaled by SKY_SCALE: the frame is metallic, so this sky is what its
	# rivets and corners reflect.
	sky_mat.sky_top_color = Color(0.62, 0.60, 0.56) * SKY_SCALE
	sky_mat.sky_horizon_color = Color(0.78, 0.74, 0.68) * SKY_SCALE
	sky_mat.ground_horizon_color = Color(0.62, 0.58, 0.52) * SKY_SCALE
	sky_mat.ground_bottom_color = Color(0.35, 0.33, 0.30) * SKY_SCALE
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_energy = AMBIENT_ENERGY
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	return env
