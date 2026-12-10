extends RefCounted

# W2.5 Safe area / notch. The Android export is immersive, so the game draws under the camera cutout
# (top in portrait, a side in landscape). Backgrounds stay full-bleed; every screen lays its
# interactive content inside `rect(viewport)`, the unobscured part of the viewport in design units.
#
# Source: DisplayServer.get_display_safe_area() (screen pixels), only on mobile: desktop windows have
# no cutout and their "safe area" is just the work area. Tests (and captures) simulate a cutout with
# `simulated_insets` (window pixels: left, top, right, bottom), on any platform.
#
# No class_name: users preload this file (const SafeArea := preload("res://scripts/ui/safe_area.gd")).

# Window-pixel insets forced by tests: Rect2(left, top, right, bottom) packed as position = (left, top)
# and size = (right, bottom). Zero = use the real display.
static var simulated_insets := Rect2()

static func _window_insets() -> Rect2:
	if simulated_insets != Rect2():
		return simulated_insets
	if not OS.has_feature("mobile"):
		return Rect2()
	var safe := DisplayServer.get_display_safe_area()
	var window_pos := DisplayServer.window_get_position()
	var window_size := DisplayServer.window_get_size()
	if safe.size.x <= 0 or safe.size.y <= 0 or window_size.x <= 0 or window_size.y <= 0:
		return Rect2()
	var left := maxf(0.0, float(safe.position.x - window_pos.x))
	var top := maxf(0.0, float(safe.position.y - window_pos.y))
	var right := maxf(0.0, float(window_pos.x + window_size.x - safe.end.x))
	var bottom := maxf(0.0, float(window_pos.y + window_size.y - safe.end.y))
	return Rect2(left, top, right, bottom)

# Insets in the viewport's design units (left, top, right, bottom packed like _window_insets).
static func insets(viewport: Viewport) -> Rect2:
	var px := _window_insets()
	if px == Rect2() or viewport == null:
		return Rect2()
	var window_size := Vector2(DisplayServer.window_get_size())
	if simulated_insets != Rect2() or window_size.x <= 0.0:
		window_size = Vector2(viewport.get_window().size) if viewport.get_window() != null else Vector2.ZERO
	var visible := viewport.get_visible_rect().size
	if window_size.x <= 0.0 or window_size.y <= 0.0:
		return Rect2()
	var scale := Vector2(visible.x / window_size.x, visible.y / window_size.y)
	return Rect2(px.position.x * scale.x, px.position.y * scale.y, px.size.x * scale.x, px.size.y * scale.y)

# The unobscured part of the viewport, in the viewport's design coordinates.
static func rect(viewport: Viewport) -> Rect2:
	if viewport == null:
		return Rect2()
	var full := viewport.get_visible_rect()
	var i := insets(viewport)
	return Rect2(full.position + i.position, full.size - i.position - i.size)

# Shifts every Rect2 / Vector2 point of a layout dictionary computed for the safe size into the
# viewport (nested dictionaries included). Sizes, scales and counts are left alone.
static func offset_layout(layout: Dictionary, offset: Vector2, point_keys: Array = []) -> Dictionary:
	if offset == Vector2.ZERO:
		return layout
	var out := {}
	for key in layout:
		var value = layout[key]
		if value is Rect2:
			out[key] = Rect2(value.position + offset, value.size)
		elif value is Dictionary:
			out[key] = offset_layout(value, offset, point_keys)
		elif value is Vector2 and point_keys.has(key):
			out[key] = value + offset
		else:
			out[key] = value
	return out
