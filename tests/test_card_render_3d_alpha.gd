extends RefCounted

# Card 3D transparency and live-view sizing (docs/spec-card-3d-layers.md): the render viewport
# clears transparent, the static texture keeps its alpha, and live views are sized in physical
# pixels (canvas scale times hover), rounded to 64 within 256..512, with 4x MSAA.
# The pixel check of the rendered texture needs a real renderer; headless keeps the flattened
# fallback, whose corner is transparent too, so the contract still fails loudly on a regression.

const CARD_RENDER_3D_SCRIPT := preload("res://scripts/ui/cards/card_render_3d.gd")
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

func test_static_texture_keeps_transparency() -> void:
	var renderer := _renderer()
	Assert.is_true(renderer != null, "CardRender3D is available to the suite")
	if renderer == null or not renderer.has_method("static_texture"):
		return
	var texture = renderer.call("static_texture", "cat")
	Assert.is_true(texture is Texture2D, "static_texture returns a texture")
	if not (texture is Texture2D):
		return
	var image: Image = texture.get_image()
	Assert.is_true(image != null, "the static texture has an image")
	if image == null:
		return
	if image.is_compressed():
		image.decompress()
	Assert.is_true(image.get_pixel(0, 0).a < 0.01, "static corner pixel has alpha 0")
	Assert.is_true(image.get_pixel(image.get_width() - 1, image.get_height() - 1).a < 0.01,
		"static bottom-right pixel has alpha 0")
	if bool(renderer.call("can_render")) and texture is ImageTexture:
		Assert.is_true(image.get_format() == Image.FORMAT_RGBA8, "the rendered static texture is RGBA8")

func test_live_view_is_sized_in_physical_pixels() -> void:
	var renderer := _renderer()
	if renderer == null or not bool(renderer.call("can_render")) or not renderer.has_method("acquire_live"):
		return
	var view = renderer.call("acquire_live", "cat", Vector2i(46, 46))
	Assert.is_true(view != null, "acquire_live returns a view")
	if view == null or view.viewport == null:
		return
	var size: Vector2i = view.viewport.size
	Assert.is_true(size.x % 64 == 0 and size.y % 64 == 0, "live viewport is rounded to 64 (%s)" % str(size))
	Assert.is_true(size.x >= 256 and size.y >= 256, "live viewport is at least 256 (%s)" % str(size))
	Assert.is_true(size.x <= 512 and size.y <= 512, "live viewport is at most 512 (%s)" % str(size))
	Assert.is_true(view.viewport.msaa_3d == Viewport.MSAA_4X, "live viewport has 4x MSAA")
	Assert.is_true(view.viewport.transparent_bg, "live viewport is transparent")
	for child in view.viewport.get_children():
		if child is WorldEnvironment and child.environment != null:
			Assert.is_true(child.environment.background_mode == Environment.BG_CLEAR_COLOR,
				"the render environment only clears (alpha preserved)")
	renderer.call("release_live", view)

# The Clearing Zone foil must never leak onto a board card through a reused pooled view.
func test_pooled_view_comes_back_without_fx() -> void:
	var renderer := _renderer()
	if renderer == null or not bool(renderer.call("can_render")) or not renderer.has_method("acquire_live"):
		return
	var view = renderer.call("acquire_live", "cat", Vector2i(46, 46))
	Assert.is_true(view != null, "a view is acquired")
	if view == null:
		return
	view.set_holo(0.6, 1.0)
	view.set_shine(0.8)
	view.set_tilt(10.0, 10.0)
	renderer.call("release_live", view)
	var again = renderer.call("acquire_live", "cat", Vector2i(46, 46))
	Assert.is_true(again != null, "the pooled view is acquired again")
	if again == null:
		return
	var state: Dictionary = again.fx_state()
	Assert.is_true(float(state.get("holo", -1.0)) == 0.0, "holo is reset when a pooled view is acquired")
	Assert.is_true(float(state.get("shine", -1.0)) == 0.0, "shine is reset when a pooled view is acquired")
	Assert.is_true((state.get("tilt", Vector2.ONE) as Vector2) == Vector2.ZERO, "tilt is reset when a pooled view is acquired")
	renderer.call("release_live", again)

# Layered transparent pass: the character planes share one depth (no seam) and the priorities
# order them around the frame.
func test_character_planes_share_one_depth() -> void:
	var scene := load("res://scenes/cards/card_3d.tscn") as PackedScene
	Assert.is_true(scene != null, "card_3d.tscn loads")
	if scene == null:
		return
	var card := scene.instantiate()
	var model := card.get_node("Model")
	card.set("_frame", model.get_node("Frame"))
	card.set("_paper", model.get_node("Paper"))
	card.set("_char_back", model.get_node("CharBack"))
	card.set("_char_front", model.get_node("CharFront"))
	# run_tests calls suites before its SceneTree root exists. Initialize the card's runtime
	# materials on the detached instance so these structural/material assertions stay active there.
	card.call("_ready")
	var back := card.get_node("Model/CharBack") as MeshInstance3D
	var front := card.get_node("Model/CharFront") as MeshInstance3D
	var frame := card.get_node("Model/Frame") as MeshInstance3D
	Assert.is_true(back != null and front != null and frame != null, "the card has its four meshes")
	if back != null and front != null:
		var back_z: float = back.position.z + back.mesh.get_aabb().get_center().z
		var front_z: float = front.position.z + front.mesh.get_aabb().get_center().z
		Assert.is_true(absf(back_z - front_z) < 0.0001,
			"CharBack and CharFront share one depth (%f vs %f)" % [back_z, front_z])
		var back_mat := back.material_override as StandardMaterial3D
		var front_mat := front.material_override as StandardMaterial3D
		Assert.is_true(back_mat != null and front_mat != null, "each plane has its own material")
		Assert.is_true(back_mat != front_mat, "the planes do not share a material")
		if back_mat != null and front_mat != null:
			Assert.is_true(back_mat.render_priority < 0 and front_mat.render_priority > 0,
				"priorities order the planes (%d / %d)" % [back_mat.render_priority, front_mat.render_priority])
			Assert.is_true(back_mat.no_depth_test and front_mat.no_depth_test, "the planes ignore depth")
			Assert.is_true(back_mat.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_DISABLED
				and front_mat.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_DISABLED, "the planes write no depth")
	if frame != null:
		var frame_mat := frame.material_override as ShaderMaterial
		Assert.is_true(frame_mat != null, "the frame has its shader material")
		if frame_mat != null:
			Assert.is_true(frame_mat.shader != null, "the frame shader loads")
			if frame_mat.shader != null:
				Assert.is_true(frame_mat.shader.code.contains("depth_draw_always"),
					"the frame always writes depth")
				Assert.is_true(frame_mat.shader.code.contains("blend_mix"),
					"the frame draws in the transparent pass")
			Assert.is_true(frame_mat.render_priority == 0, "the frame sits between the planes")
			Assert.is_true(frame_mat.get_shader_parameter("albedo_tex") != null,
				"the frame uses the baked lit colour")
			Assert.is_true(frame_mat.get_shader_parameter("normal_tex") != null,
				"the frame keeps the normal map for the tilt response")
		Assert.is_true(not card.has_node("Model/FrameShadow"), "frame shadow uses the paper mask, without a shadow-only mesh")
		Assert.is_true(card.has_node("Model/PaperSoftShadow"), "paper has the soft frame-shadow overlay")
		var paper_shadow := card.get_node_or_null("Model/PaperSoftShadow") as MeshInstance3D
		var paper_shadow_mat := paper_shadow.material_override as ShaderMaterial if paper_shadow != null else null
		Assert.is_true(paper_shadow_mat != null and paper_shadow_mat.shader != null,
			"paper shadow overlay has its spatial shader")
		if paper_shadow_mat != null and paper_shadow_mat.shader != null:
			Assert.is_true(paper_shadow_mat.shader.code.contains("frame_shadow_mask_tex"),
				"paper shadow uses the feathered frame edge mask")
	card.free()
