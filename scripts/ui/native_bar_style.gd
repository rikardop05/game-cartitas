class_name NativeBarStyle
extends StyleBox

# A StyleBox that draws ONE texture whole, at its native aspect, centred in the rect it is given (never
# stretched, never 9-sliced). It scales down uniformly when the rect is smaller than the art. Used for
# the Settings UI pack's bars so the gem ends keep their shape and the full-resolution texture is
# sampled directly (linear + mipmaps from the owner's texture filter), with no baked copy to upscale.
#
# `reference_size` lets several states of one control share ONE scale (the highlight art is a few
# pixels larger than the idle art: drawing both at the idle art's scale keeps the bar from jumping).

var texture: Texture2D
var tint := Color.WHITE
var reference_size := Vector2.ZERO

func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if texture == null:
		return
	var rect_to_draw := drawn_rect(rect)
	if rect_to_draw.size.x <= 0.0 or rect_to_draw.size.y <= 0.0:
		return
	RenderingServer.canvas_item_add_texture_rect(to_canvas_item, rect_to_draw, texture.get_rid(), false, tint)

# Where the art lands inside `rect` (also what the headless tests measure).
func drawn_rect(rect: Rect2) -> Rect2:
	if texture == null:
		return Rect2()
	var art := texture.get_size()
	var basis := reference_size if reference_size.x > 0.0 and reference_size.y > 0.0 else art
	var factor := minf(rect.size.x / basis.x, rect.size.y / basis.y)
	var size := art * factor
	return Rect2(rect.position + (rect.size - size) * 0.5, size)
