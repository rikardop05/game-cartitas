class_name SettingsUi
extends RefCounted

# Fantasy Settings UI pack (assets/ui/settings): ONE place that skins both Settings panels (the main
# menu's Options and the in-Level gear panel) so they cannot drift apart. No autoload is named here:
# the headless test runner loads this script without them.
#
#   rows       option_normal / option_variant_2 (idle), option_highlight (hover / focus / pressed),
#              reset_progress (the destructive action) - 9-sliced so the gem ends keep their shape
#   title      settings_header (the gear is painted in): ends fixed, plain stone stretches, text is a Label
#   volume     minus / plus / slider_track / slider_knob (see VolumeRow), music_on / music_off for the glyph
#
# Slice sizes come from the pack README (source px): option L/R ~95, T/B ~24; reset L/R ~105, T/B ~35;
# header L/R ~120, T/B ~38.

const DIR := "res://assets/ui/settings/"
const OPTION_ART := DIR + "option_normal.png"
const OPTION_VARIANT_ART := DIR + "option_variant_2.png"
const HIGHLIGHT_ART := DIR + "option_highlight.png"
const RESET_ART := DIR + "reset_progress.png"
const HEADER_ART := DIR + "settings_header.png"
const MINUS_ART := DIR + "minus.png"
const PLUS_ART := DIR + "plus.png"
const TRACK_ART := DIR + "slider_track.png"
const KNOB_ART := DIR + "slider_knob.png"
const GEAR_ART := DIR + "gear_medallion.png"
const MUSIC_ON_ART := DIR + "music_on.png"
const MUSIC_OFF_ART := DIR + "music_off.png"
const FONT_PATH := DIR + "font/settings_glyphs.fnt"

# Slice margins as fractions of the VISIBLE art (alpha-cropped): option 970x120 -> 95/24, reset 920x194 -> 105/35.
const OPTION_MARGINS := Rect2(0.098, 0.2, 0.098, 0.2)
const RESET_MARGINS := Rect2(0.114, 0.18, 0.114, 0.18)
# Header (655x218, 649x182 visible): fixed [0,200] (left gem block, gear, leaf) and [500,655] (leaf, right
# gem block); only the stone between them stretches.
const HEADER_SLICES := [[0, 200, true], [200, 500, false], [500, 655, true]]
const HEADER_LEFT_SRC := 200.0
const HEADER_RIGHT_SRC := 155.0
const HEADER_VISIBLE_HEIGHT := 182.0

# Text sits this far in from the gem ends of a row.
const ROW_TEXT_MARGIN := 22

enum Kind { OPTION, VARIANT, RESET }

static func texture(path: String) -> Texture2D:
	return UiHelpers.hires_texture(path)

# The pack's bitmap font (glyph colours are painted in: keep font_color white, no outline).
static func font() -> Font:
	if ResourceLoader.exists(FONT_PATH):
		return load(FONT_PATH) as Font
	return null

# Panel text in the pack font (when present).
static func apply_font(node: Control, size: int) -> void:
	var f := font()
	if f != null:
		node.add_theme_font_override("font", f)
		node.add_theme_color_override("font_color", Color.WHITE)
		node.add_theme_color_override("font_hover_color", Color.WHITE)
		node.add_theme_color_override("font_pressed_color", Color.WHITE)
		node.add_theme_color_override("font_focus_color", Color.WHITE)
		node.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0))
		node.add_theme_constant_override("outline_size", 0)
	node.add_theme_font_size_override("font_size", size)

static func art_path(kind: Kind) -> String:
	match kind:
		Kind.VARIANT:
			return OPTION_VARIANT_ART
		Kind.RESET:
			return RESET_ART
	return OPTION_ART

# One state of a row: the art 9-sliced at the displayed row height (ends in native scale).
static func row_style(path: String, row_height: int, tint: Color = Color.WHITE) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	var tex := texture(path)
	if tex != null:
		var margins_ratio := RESET_MARGINS if path == RESET_ART else OPTION_MARGINS
		var aspect := float(tex.get_width()) / float(maxi(1, tex.get_height()))
		var target := Vector2(float(row_height) * aspect, float(row_height))
		var sliced := UiHelpers.trimmed_nine_patch(tex, target, margins_ratio, "settings_ui_row:%s:%d" % [path, row_height])
		style.texture = sliced.get("texture", tex)
		var margins: Rect2i = sliced.get("margins", Rect2i())
		style.texture_margin_left = margins.position.x
		style.texture_margin_top = margins.position.y
		style.texture_margin_right = margins.size.x
		style.texture_margin_bottom = margins.size.y
	style.draw_center = true
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.set_meta("source_path", path)
	style.content_margin_left = ROW_TEXT_MARGIN
	style.content_margin_right = ROW_TEXT_MARGIN
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	style.modulate_color = tint
	return style

# All states of a row button: idle art, the highlight art for hover / focus / pressed.
static func apply_row(btn: Button, kind: Kind, row_height: int, font_color: Color) -> void:
	var idle := art_path(kind)
	var lit := HIGHLIGHT_ART if kind != Kind.RESET else RESET_ART
	btn.add_theme_stylebox_override("normal", row_style(idle, row_height))
	btn.add_theme_stylebox_override("hover", row_style(lit, row_height, Color.WHITE if kind != Kind.RESET else Color(1.12, 1.12, 1.12)))
	btn.add_theme_stylebox_override("focus", row_style(lit, row_height, Color.WHITE if kind != Kind.RESET else Color(1.12, 1.12, 1.12)))
	btn.add_theme_stylebox_override("pressed", row_style(lit, row_height, Color(0.85, 0.85, 0.85)))
	btn.add_theme_stylebox_override("disabled", row_style(idle, row_height, Color(0.65, 0.65, 0.65, 0.85)))
	btn.add_theme_color_override("font_color", font_color)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color.WHITE)

# Which of the two idle plates a row uses (alternating keeps the stack from looking copy-pasted).
static func kind_for_index(index: int) -> Kind:
	return Kind.VARIANT if index % 2 == 1 else Kind.OPTION

# The localized title plate: the header art (gear included) drawn sliced at `height`, with the text
# (already localized by the caller) centred on its stone. The plate is as wide as its text needs.
static func title_plate(node_name: String, text: String, height: float, font_size: int, font_color: Color) -> Control:
	var tex := texture(HEADER_ART)
	var scale := height / HEADER_VISIBLE_HEIGHT
	var holder := Control.new()
	holder.name = node_name
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.set_meta("label", text)
	holder.tooltip_text = text
	var label := Label.new()
	label.name = "TitleText"
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", font_color)
	apply_font(label, font_size)
	var face := label.get_theme_font("font")
	var text_width := 0.0
	if face != null:
		text_width = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var left := HEADER_LEFT_SRC * scale
	var right := HEADER_RIGHT_SRC * scale
	var width := maxf(floorf(649.0 * scale), ceilf(left + right + text_width + 18.0))
	holder.custom_minimum_size = Vector2(width, height)
	holder.size = Vector2(width, height)
	if tex != null:
		var art := UiHelpers.sliced_bar(tex, Vector2(width, height), HEADER_SLICES, "settings_ui_header")
		art.name = "TitleArt"
		art.set_meta("source_path", HEADER_ART)
		holder.add_child(art)
	label.position = Vector2(left, 0.0)
	label.size = Vector2(maxf(8.0, width - left - right), height)
	holder.add_child(label)
	return holder
