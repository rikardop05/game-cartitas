class_name ComboBurstFx
extends RefCounted

# Shared combo burst flipbook (the explosion played when a trio or a Memory pair clears): the
# Level Clearing Zone and Memory mode both use it. The sheet's grid, frame count and peak span
# are read from combo_burst.json through UiHelpers.combo_burst_info(), so a re-cut sheet only
# needs its JSON updated. The node steps an AtlasTexture region through the grid and frees
# itself; nothing here depends on a screen.

const SECONDS := 0.80  # 24 frames at 30 fps
const ADDITIVE := false

# Peak width of the explosion over one card: the relation the Level's match burst uses (the
# footprint of the old burst + smoke, end scale ~1.12-1.28 of the FX side).
static func peak_width_for_card(card_side: float) -> float:
	return maxf(72.0, card_side * 2.0) * 0.5 * 1.28

# Spawns the flipbook over `center` (global coordinates) on `parent`; null when the sheet is
# missing, so the caller can fall back to older art.
static func spawn(parent: Node, center: Vector2, peak_width: float, sheet_path: String,
		seconds: float = SECONDS, additive: bool = ADDITIVE) -> TextureRect:
	if parent == null:
		return null
	var texture := UiHelpers.hires_texture(sheet_path)
	if texture == null:
		return null
	var info := UiHelpers.combo_burst_info()
	var grid := Vector2i(int(info["hframes"]), int(info["vframes"]))
	var frames := int(info["frame_count"])
	var cell := texture.get_size() / Vector2(grid)
	# The peak frame fills peak_span of its cell: scale the cell until that visible peak
	# covers `peak_width`.
	var drawn := Vector2.ONE * (peak_width / float(info["peak_span"]))
	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = Rect2(Vector2.ZERO, cell)
	var node := TextureRect.new()
	node.name = "ComboBurst"
	node.texture = atlas
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_SCALE
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.size = drawn
	if additive:
		var material := CanvasItemMaterial.new()
		material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		node.material = material
	parent.add_child(node)
	node.global_position = center - drawn * 0.5
	var step := func(t: float) -> void:
		var f := mini(frames - 1, int(t))
		atlas.region = Rect2(Vector2(f % grid.x, f / grid.x) * cell, cell)
	var tween := node.create_tween()
	tween.tween_method(step, 0.0, float(frames) - 0.001, seconds)
	tween.tween_callback(node.queue_free)
	return node
