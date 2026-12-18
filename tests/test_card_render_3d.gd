extends RefCounted

# Card 3D contract (docs/spec-card-3d-layers.md): every face has its three sources, the model and
# frame textures import the way the renderer samples them, the headless fallback returns the
# flattened PNG, the Card3D scene exposes the fixed API and the FX shader loads with real code.
# Card3D/CardRender3D belong to Granito: the tests that need them fail with a clear message until
# his scripts land, instead of silently passing.

const FACES := [
	"boar", "cat", "cat_mage", "duck", "frog", "gem", "heart", "joker",
	"leaf", "mouse", "owl", "rhino", "sacer", "whale", "wolf", "back",
]
const CARD_3D_SCENE := "res://scenes/cards/card_3d.tscn"
const CARD_RENDER_3D_SCRIPT := preload("res://scripts/ui/cards/card_render_3d.gd")
const FX_SHADER := "res://scripts/ui/cards/card_3d_fx.gdshader"
const ZONE_SHADER := "res://scripts/ui/card_juice.gdshader"
const CARD_API := ["set_face", "set_tilt", "set_character_forward_tilt", "set_shine", "set_holo", "set_sway", "flip_to"]
var _fallback_renderer: Node

func _renderer() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		var renderer := tree.root.get_node_or_null("CardRender3D")
		if renderer != null:
			return renderer
	if _fallback_renderer == null:
		_fallback_renderer = CARD_RENDER_3D_SCRIPT.new()
	return _fallback_renderer

func test_every_face_has_bg_char_and_flattened() -> void:
	for face in FACES:
		Assert.is_true(FileAccess.file_exists("res://assets/cards/card_%s.png" % face),
			"%s has the flattened PNG" % face)
		Assert.is_true(FileAccess.file_exists("res://assets/cards/layers/card_%s_bg.png" % face),
			"%s has the window background" % face)
		Assert.is_true(FileAccess.file_exists("res://assets/cards/layers/card_%s_char.png" % face),
			"%s has the character" % face)

func test_card_3d_model_imports_with_the_expected_nodes() -> void:
	var packed := load("res://assets/cards/3d/card_3d.glb") as PackedScene
	Assert.is_true(packed != null, "card_3d.glb imports as a PackedScene")
	if packed == null:
		return
	var model := packed.instantiate()
	for node_name in ["Frame", "Paper", "CharBack", "CharFront"]:
		Assert.is_true(model.find_child(node_name, true, false) != null,
			"card_3d.glb has the %s node" % node_name)
	model.free()

func test_frame_textures_import_for_3d() -> void:
	for texture_name in ["frame_albedo", "frame_normal", "frame_orm"]:
		var text := FileAccess.get_file_as_string("res://assets/cards/3d/%s.png.import" % texture_name)
		Assert.is_true(text.contains("compress/mode=2"), "%s is VRAM compressed" % texture_name)
		Assert.is_true(text.contains("mipmaps/generate=true"), "%s imports with mipmaps" % texture_name)
		Assert.is_true(text.contains("\"vram_texture\": true"), "%s really imports as a VRAM texture" % texture_name)
	var normal := FileAccess.get_file_as_string("res://assets/cards/3d/frame_normal.png.import")
	Assert.is_true(normal.contains("compress/normal_map=1"), "frame_normal is flagged as a normal map")

func test_frame_alpha_texture_import_is_lossless_and_unmipped() -> void:
	var import_path := "res://assets/cards/3d/moldura_3d.png.import"
	var text := FileAccess.get_file_as_string(import_path)
	Assert.is_true(not text.is_empty(), "the frame alpha mask has an imported resource")
	Assert.is_true(text.contains("source_file=\"res://assets/cards/3d/moldura_3d.png\""),
		"the frame alpha import points to the packaged asset")
	Assert.is_true(text.contains("compress/mode=0"), "the frame alpha import uses lossless compression")
	Assert.is_true(text.contains("mipmaps/generate=false"), "the frame alpha import does not generate mipmaps")

func test_layer_textures_import_for_3d() -> void:
	for face in FACES:
		for kind in ["bg", "char"]:
			var path := "res://assets/cards/layers/card_%s_%s.png.import" % [face, kind]
			var text := FileAccess.get_file_as_string(path)
			Assert.is_true(text.contains("mipmaps/generate=true"), "%s imports with mipmaps" % path)
			Assert.is_true(text.contains("process/size_limit=512"), "%s is capped at 512" % path)

func test_headless_fallback_returns_the_flattened_png() -> void:
	var renderer := _renderer()
	Assert.is_true(renderer != null, "CardRender3D is available to the suite")
	if renderer == null:
		return
	Assert.is_true(is_equal_approx(renderer.character_forward_tilt_degrees, 12.0),
		"the global character forward tilt defaults to the selected 12 degrees")
	Assert.is_true(renderer.has_method("static_texture"), "CardRender3D exposes static_texture")
	if not renderer.has_method("static_texture"):
		return
	if DisplayServer.get_name() != "headless":
		return
	var rendered: Texture2D = renderer.call("static_texture", "cat")
	var flattened := load("res://assets/cards/card_cat.png") as Texture2D
	Assert.is_true(rendered != null, "static_texture returns a texture")
	Assert.is_true(rendered != null and flattened != null and rendered.resource_path == flattened.resource_path,
		"headless static_texture falls back to the flattened PNG")

func test_paper_mask_texture_is_cached_and_face_aligned() -> void:
	var renderer := _renderer()
	Assert.is_true(renderer != null and renderer.has_method("paper_mask_texture"),
		"CardRender3D exposes its cached per-face paper mask")
	if renderer == null or not renderer.has_method("paper_mask_texture"):
		return
	for face in ["cat", "back"]:
		var mask := renderer.call("paper_mask_texture", face) as Texture2D
		Assert.is_true(mask != null, "%s has a paper mask" % face)
		if mask == null:
			continue
		var image := mask.get_image()
		Assert.is_true(image.get_size() == Vector2i(512, 512), "%s mask matches the static render size" % face)
		Assert.is_true(image.get_pixel(0, 0).a < 0.01, "%s mask stays transparent outside the card" % face)
		Assert.is_true(renderer.call("paper_mask_texture", face) == mask, "%s paper mask is cached" % face)

func test_card_3d_scene_exposes_the_api() -> void:
	Assert.is_true(ResourceLoader.exists(CARD_3D_SCENE), "card_3d.tscn exists")
	if not ResourceLoader.exists(CARD_3D_SCENE):
		return
	var packed := load(CARD_3D_SCENE) as PackedScene
	Assert.is_true(packed != null, "card_3d.tscn loads")
	if packed == null:
		return
	var card := packed.instantiate()
	Assert.is_true(card is Node3D, "Card3D is a Node3D")
	for method in CARD_API:
		Assert.is_true(card.has_method(method), "Card3D exposes %s" % method)
	Assert.is_true(is_equal_approx(card.character_forward_tilt_degrees, 12.0),
		"character forward tilt defaults to the selected 12 degrees")
	card.set_character_forward_tilt(8.0)
	Assert.is_true(is_equal_approx(card.character_forward_tilt_degrees, 8.0),
		"character forward tilt can be selected per card")
	card.set_character_forward_tilt(0.0)
	card.free()

func test_fx_shader_loads_with_code() -> void:
	Assert.is_true(FileAccess.file_exists(FX_SHADER), "card_3d_fx.gdshader exists")
	var shader := load(FX_SHADER) as Shader
	Assert.is_true(shader != null, "card_3d_fx.gdshader loads as a Shader")
	if shader != null:
		Assert.is_true(not shader.code.strip_edges().is_empty(), "the FX shader has code")
	var zone_shader := load(ZONE_SHADER) as Shader
	Assert.is_true(zone_shader != null, "card_juice.gdshader loads with paper-only holo support")
	if zone_shader != null:
		Assert.is_true(zone_shader.code.contains("paper_mask_tex"), "the Zone shader samples a paper mask")
