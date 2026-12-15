class_name UiTypography
extends RefCounted

## Shared UI font roles, sizing, safe-area fitting and optical glyph metrics.
## SettingsGlyphs is painted bitmap artwork; the body roles use Godot's bundled fallback font.

const UiHelpers := preload("res://scripts/ui/ui_helpers.gd")
const GAME_FONT_DIR := "res://assets/ui/settings/font/"
const GAME_FONT_SIZES: Array[int] = [24, 32, 48, 80]

enum Role { TITLE, ACTION, SECONDARY, BODY, BUBBLE, HUD_LABEL, HUD_NUMBER, META, RIM_HINT }

const ROLE_PREFERRED := {
	Role.TITLE: 24,
	Role.ACTION: 16,
	Role.SECONDARY: 14,
	Role.BODY: 14,
	Role.BUBBLE: 14,
	Role.HUD_LABEL: 14,
	Role.HUD_NUMBER: 18,
	Role.META: 10,
	Role.RIM_HINT: 11,
}
const ROLE_FLOOR := {
	Role.TITLE: 18,
	Role.ACTION: 14,
	Role.SECONDARY: 12,
	Role.BODY: 12,
	Role.BUBBLE: 11,
	Role.HUD_LABEL: 11,
	Role.HUD_NUMBER: 14,
	Role.META: 10,
	Role.RIM_HINT: 9,
}
const GAME_ROLES := [Role.TITLE, Role.ACTION, Role.SECONDARY, Role.HUD_LABEL, Role.HUD_NUMBER, Role.RIM_HINT]

static var mipmaps_enabled := false
static var _font_cache: Dictionary = {}
static var _font_paths: Dictionary = {}
static var _bmfont_metrics_cache: Dictionary = {}

static func role_floor(role: int) -> int:
	return int(ROLE_FLOOR.get(role, ROLE_FLOOR[Role.BODY]))

static func role_preferred(role: int) -> int:
	return int(ROLE_PREFERRED.get(role, ROLE_PREFERRED[Role.BODY]))

static func role_uses_game_font(role: int) -> bool:
	return GAME_ROLES.has(role)

static func role_for_control(control: Control) -> int:
	return int(control.get_meta("typography_role", -1)) if control != null else -1

static func canvas_scale(control: Control = null) -> float:
	# Font variants are selected by actual rendered pixels, not the artwork oversample's
	# half-step cache factor. With canvas_items + expand, the device transform is the true
	# design-to-screen scale (e.g. 3x on the 1080px Note9); the artwork baker may round that
	# up separately without making the text itself larger on screen.
	var viewport := control.get_viewport() if control != null else null
	if viewport == null:
		var tree := Engine.get_main_loop() as SceneTree
		viewport = tree.root if tree != null else null
	if viewport != null:
		var scale := viewport.get_final_transform().get_scale()
		var rendered_scale := maxf(absf(scale.x), absf(scale.y))
		if rendered_scale > 0.01:
			return rendered_scale
	return UiHelpers.ui_oversample()

static func choose_game_font_size(display_size: int, scale: float = -1.0) -> int:
	var effective_scale := canvas_scale() if scale <= 0.0 else scale
	var physical_size := float(display_size) * effective_scale
	for variant_size in GAME_FONT_SIZES:
		if float(variant_size) + 0.01 >= physical_size:
			return variant_size
	return GAME_FONT_SIZES[GAME_FONT_SIZES.size() - 1]

static func game_font(display_size: int, scale: float = -1.0) -> Font:
	var variant_size := choose_game_font_size(display_size, scale)
	if _font_cache.has(variant_size):
		return _font_cache[variant_size] as Font
	var path := GAME_FONT_DIR + "settings_glyphs_%d.fnt" % variant_size
	if not ResourceLoader.exists(path):
		# Safe fallback during import or when an older build only has the original atlas.
		path = GAME_FONT_DIR + "settings_glyphs.fnt"
	var loaded := load(path) as FontFile
	if loaded == null:
		return ThemeDB.fallback_font
	loaded.generate_mipmaps = mipmaps_enabled
	_font_cache[variant_size] = loaded
	_font_paths[loaded.get_instance_id()] = path
	return loaded

static func font_for_role(role: int, display_size: int, scale: float = -1.0) -> Font:
	if role_uses_game_font(role):
		return game_font(display_size, scale)
	return ThemeDB.fallback_font

static func is_game_font(font: Font) -> bool:
	if font == null:
		return false
	var path := str(_font_paths.get(font.get_instance_id(), font.resource_path))
	return path.contains("settings_glyphs_") or path.ends_with("settings_glyphs.fnt")

static func set_mipmaps_enabled(enabled: bool) -> void:
	# A/B capture hook: this is local to the bitmap font resources and never changes the project filter.
	mipmaps_enabled = enabled
	for value in _font_cache.values():
		var font := value as FontFile
		if font != null:
			font.generate_mipmaps = enabled

static func clear_cache() -> void:
	_font_cache.clear()
	_font_paths.clear()
	_bmfont_metrics_cache.clear()

# `floor_size` is the minimum this control accepts; it defaults to the role floor. fit_control
# passes the floor it fitted against, so a decorative plate that had to go under the role floor
# keeps the size it chose instead of being clamped back up here.
static func apply_role(control: Control, role: int, size_override: int = -1, floor_size: int = -1) -> void:
	if control == null:
		return
	var floor := floor_size if floor_size > 0 else role_floor(role)
	var size := maxi(floor, size_override if size_override > 0 else role_preferred(role))
	var font := font_for_role(role, size)
	control.add_theme_font_override("font", font)
	control.add_theme_font_size_override("font_size", size)
	control.set_meta("typography_role", role)
	control.set_meta("typography_font_size", size)
	if role_uses_game_font(role):
		var filter := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if mipmaps_enabled \
			else CanvasItem.TEXTURE_FILTER_LINEAR
		if control is Button:
			_ensure_button_text_layer(control as Button, font, size, role, filter)
		else:
			control.texture_filter = filter
	elif control is Button:
		_ensure_button_text_layer(control as Button, font, size, role, CanvasItem.TEXTURE_FILTER_LINEAR)
	else:
		control.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

static func _ensure_button_text_layer(button: Button, font: Font, size: int, role: int, filter: int) -> void:
	var base_color := Color.WHITE
	if button.has_meta("typography_native_font_color"):
		base_color = button.get_meta("typography_native_font_color")
	else:
		base_color = button.get_theme_color("font_color")
		button.set_meta("typography_native_font_color", base_color)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(state, Color(base_color.r, base_color.g, base_color.b, 0.0))
	var label := button.get_node_or_null("TypographyText") as Label
	if label == null:
		label = Label.new()
		label.name = "TypographyText"
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(label)
	label.text = button.text
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", base_color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.texture_filter = filter
	label.set_meta("typography_role", role)
	label.set_meta("typography_font_size", size)
	if not button.has_meta("typography_resize_connected"):
		button.resized.connect(func(): UiTypography._layout_button_text(button))
		button.set_meta("typography_resize_connected", true)
	_layout_button_text(button)

static func _layout_button_text(button: Button) -> void:
	if button == null or not is_instance_valid(button):
		return
	var label := button.get_node_or_null("TypographyText") as Label
	if label == null:
		return
	var safe := text_safe_rect(button)
	if safe.size.x <= 0.0 or safe.size.y <= 0.0:
		safe = Rect2(Vector2.ZERO, button.size)
	center_label(label, safe)

static func text_safe_rect(control: Control) -> Rect2:
	if control == null:
		return Rect2()
	if control.has_meta("typography_safe_insets_fraction"):
		var fractions: Vector4 = control.get_meta("typography_safe_insets_fraction")
		var extent: Vector2 = control.size if control.size.x > 0.0 and control.size.y > 0.0 \
			else control.get_meta("typography_container_size", control.size)
		var left := extent.x * fractions.x
		var right := extent.x * fractions.y
		var top := extent.y * fractions.z
		var bottom := extent.y * fractions.w
		return Rect2(Vector2(left, top), Vector2(maxf(0.0, extent.x - left - right),
			maxf(0.0, extent.y - top - bottom)))
	var raw: Variant = control.get_meta("typography_safe_rect", Rect2(Vector2.ZERO, control.size))
	return raw as Rect2 if raw is Rect2 else Rect2(Vector2.ZERO, control.size)

static func set_button_safe_area(button: Button, safe_rect: Rect2, reference_size: Vector2) -> void:
	if button == null:
		return
	var extent := Vector2(maxf(reference_size.x, 1.0), maxf(reference_size.y, 1.0))
	var left_fraction := clampf(safe_rect.position.x / extent.x, 0.0, 0.49)
	var right_fraction := clampf((extent.x - safe_rect.end.x) / extent.x, 0.0, 0.49)
	var top_fraction := clampf(safe_rect.position.y / extent.y, 0.0, 0.49)
	var bottom_fraction := clampf((extent.y - safe_rect.end.y) / extent.y, 0.0, 0.49)
	button.set_meta("typography_safe_insets_fraction", Vector4(left_fraction, right_fraction, top_fraction, bottom_fraction))
	button.set_meta("typography_container_size", extent)
	button.set_meta("typography_safe_rect", safe_rect)
	_layout_button_text(button)

static func role_minimum(role: int) -> int:
	return role_floor(role)

static func fit_control(control: Control, safe_size: Vector2, role: int, preferred: int = -1, floor_size: int = -1) -> int:
	if control == null:
		return 0
	var text := _control_text(control)
	# An explicit floor wins over the role's: a decorative plate (a title on a narrow stone band)
	# may need to go under the role floor to keep the painted frame clear. Every caller that
	# passes the role floor itself (or nothing) keeps the old behaviour.
	var floor := floor_size if floor_size > 0 else role_floor(role)
	var top := maxi(floor, preferred if preferred > 0 else role_preferred(role))
	var chosen := floor
	var fits := false
	for candidate in range(top, floor - 1, -1):
		var font := font_for_role(role, candidate)
		var ink := visual_bounds(font, text, candidate)
		var outline := _outline_size(control)
		if ink.size.x + outline * 2.0 <= safe_size.x + 0.5 and ink.size.y + outline * 2.0 <= safe_size.y + 0.5:
			chosen = candidate
			fits = true
			break
	apply_role(control, role, chosen, floor)
	control.set_meta("typography_fit_failed", not fits)
	return chosen

static func fit_label(label: Label, safe_rect: Rect2, role: int, preferred: int = -1, floor_size: int = -1) -> int:
	if label == null:
		return 0
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	var chosen := fit_control(label, safe_rect.size, role, preferred, floor_size)
	center_label(label, safe_rect)
	return chosen

static func fit_button(button: Button, safe_rect: Rect2, role: int, preferred: int = -1, floor_size: int = -1) -> int:
	if button == null:
		return 0
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.set_meta("typography_safe_rect", safe_rect)
	var chosen := fit_control(button, safe_rect.size, role, preferred, floor_size)
	center_button_ink(button, safe_rect)
	return chosen

static func center_label(label: Label, safe_rect: Rect2) -> void:
	if label == null:
		return
	# A label that previously used PRESET_FULL_RECT must become a concrete text box before
	# writing pixel offsets; otherwise the parent anchors overwrite the optical correction.
	label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = safe_rect.position
	label.size = safe_rect.size
	# Offset the Label box by the actual painted-glyph bounds; do not center the BMFont's asymmetric line box.
	var ink := visual_text_rect(label)
	var delta := safe_rect.get_center() - (label.position + ink.get_center())
	label.position += delta
	label.set_meta("typography_safe_rect", Rect2(safe_rect.position - label.position, safe_rect.size))

static func center_button_ink(button: Button, safe_rect: Rect2) -> void:
	if button == null:
		return
	button.set_meta("typography_safe_rect", safe_rect)
	var label := button.get_node_or_null("TypographyText") as Label
	if label != null:
		center_label(label, safe_rect)

static func visual_text_rect(control: Control) -> Rect2:
	if control == null:
		return Rect2()
	var font := control.get_theme_font("font")
	var size := control.get_theme_font_size("font_size")
	var text := _control_text(control)
	if font == null or text.is_empty():
		return Rect2()
	if control is Button:
		var overlay := (control as Button).get_node_or_null("TypographyText") as Label
		if overlay != null:
			var overlay_ink := visual_text_rect(overlay)
			return Rect2(overlay.position + overlay_ink.position, overlay_ink.size)
	var content := Rect2(Vector2.ZERO, control.size)
	var horizontal := HORIZONTAL_ALIGNMENT_LEFT
	var vertical := VERTICAL_ALIGNMENT_TOP
	if control is Button:
		var button := control as Button
		var style := button.get_theme_stylebox("normal")
		horizontal = button.alignment
		if style != null:
			content.position = Vector2(style.content_margin_left, style.content_margin_top)
			content.size -= Vector2(style.content_margin_left + style.content_margin_right,
				style.content_margin_top + style.content_margin_bottom)
		vertical = VERTICAL_ALIGNMENT_CENTER
	elif control is Label:
		var label := control as Label
		horizontal = label.horizontal_alignment
		vertical = label.vertical_alignment
	var metrics := visual_bounds(font, text, size)
	if not metrics.has_area():
		return Rect2(content.position, Vector2.ZERO)
	var text_width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var text_height := _line_height(font, size)
	var x := content.position.x
	if horizontal == HORIZONTAL_ALIGNMENT_CENTER:
		x += (content.size.x - text_width) * 0.5
	elif horizontal == HORIZONTAL_ALIGNMENT_RIGHT:
		x += content.size.x - text_width
	var y := content.position.y
	if vertical == VERTICAL_ALIGNMENT_CENTER:
		y += (content.size.y - text_height) * 0.5
	elif vertical == VERTICAL_ALIGNMENT_BOTTOM:
		y += content.size.y - text_height
	return Rect2(Vector2(x, y) + metrics.position, metrics.size)

static func visual_bounds(font: Font, text: String, size: int) -> Rect2:
	if font == null or text.is_empty():
		return Rect2()
	var path := str(_font_paths.get(font.get_instance_id(), font.resource_path))
	if not path.ends_with(".fnt"):
		var advance := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var ascent := font.get_ascent(size)
		var descent := font.get_descent(size)
		var height := maxf(1.0, ascent + descent)
		return Rect2(Vector2.ZERO, Vector2(maxf(0.0, advance), height))
	var metrics := _bmfont_metrics(path)
	if metrics.is_empty():
		return Rect2(Vector2.ZERO, Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x, font.get_height(size)))
	var scale := float(size) / maxf(1.0, float(metrics["size"]))
	var line_height := float(metrics["line_height"]) * scale
	var glyphs: Dictionary = metrics["glyphs"]
	var pen_x := 0.0
	var line_index := 0
	var min_x := INF
	var min_y := INF
	var max_x := -INF
	var max_y := -INF
	for i in text.length():
		var codepoint := text.unicode_at(i)
		if codepoint == 10:
			pen_x = 0.0
			line_index += 1
			continue
		var glyph: Dictionary = glyphs.get(codepoint, {})
		if not glyph.is_empty():
			var width := float(glyph["width"]) * scale
			var height := float(glyph["height"]) * scale
			if width > 0.0 and height > 0.0:
				var left := pen_x + float(glyph["xoffset"]) * scale
				var top := float(line_index) * line_height + float(glyph["yoffset"]) * scale
				min_x = minf(min_x, left)
				min_y = minf(min_y, top)
				max_x = maxf(max_x, left + width)
				max_y = maxf(max_y, top + height)
			pen_x += float(glyph["xadvance"]) * scale
		else:
			pen_x += font.get_string_size(String.chr(codepoint), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if min_x == INF:
		return Rect2(Vector2.ZERO, Vector2(maxf(0.0, pen_x), line_height))
	return Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y))

static func _bmfont_metrics(path: String) -> Dictionary:
	if _bmfont_metrics_cache.has(path):
		return _bmfont_metrics_cache[path]
	if not FileAccess.file_exists(path):
		return {}
	var size := 0
	var line_height := 0
	var glyphs: Dictionary = {}
	for line in FileAccess.get_file_as_string(path).split("\n"):
		var clean := str(line).strip_edges()
		if clean.begins_with("info "):
			var info := _key_values(clean.substr(5))
			size = int(info.get("size", 0))
		elif clean.begins_with("common "):
			line_height = int(_key_values(clean.substr(7)).get("lineHeight", 0))
		elif clean.begins_with("char "):
			var values := _key_values(clean.substr(5))
			var codepoint := int(values.get("id", -1))
			if codepoint >= 0:
				glyphs[codepoint] = {
					"width": int(values.get("width", 0)), "height": int(values.get("height", 0)),
					"xoffset": int(values.get("xoffset", 0)), "yoffset": int(values.get("yoffset", 0)),
					"xadvance": int(values.get("xadvance", 0)),
				}
	var result := {"size": size, "line_height": line_height, "glyphs": glyphs}
	_bmfont_metrics_cache[path] = result
	return result

static func _key_values(text: String) -> Dictionary:
	var result := {}
	for token in text.split(" ", false):
		var pair := token.split("=", false, 1)
		if pair.size() == 2:
			result[pair[0]] = pair[1].trim_prefix("\"").trim_suffix("\"")
	return result

static func _line_height(font: Font, size: int) -> float:
	var path := str(_font_paths.get(font.get_instance_id(), font.resource_path)) if font != null else ""
	if path.ends_with(".fnt"):
		var metrics := _bmfont_metrics(path)
		if not metrics.is_empty():
			return float(metrics["line_height"]) * float(size) / maxf(1.0, float(metrics["size"]))
	return font.get_height(size) if font != null else 0.0

static func _outline_size(control: Control) -> float:
	if control == null:
		return 0.0
	if control.has_theme_constant_override("outline_size"):
		return float(control.get_theme_constant("outline_size"))
	return 0.0

static func _control_text(control: Control) -> String:
	if control is Button:
		return (control as Button).text
	if control is Label:
		return (control as Label).text
	return ""
