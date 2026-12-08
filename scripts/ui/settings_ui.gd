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
#
# The bar is NOT stretched or 9-sliced: NativeBarStyle draws the whole full-resolution texture at its
# native aspect, centred in the row (scaled down uniformly when the row is smaller). `row_height` is
# kept for callers' sake; the row's own rect decides the size.
static func row_style(path: String, _row_height: int = 0, tint: Color = Color.WHITE, text_margin: int = ROW_TEXT_MARGIN) -> StyleBox:
	var style := NativeBarStyle.new()
	var tex := texture(path)
	style.texture = tex
	# Idle and lit states of a row share the idle art's scale so the bar does not jump on hover.
	if path == HIGHLIGHT_ART or path == OPTION_VARIANT_ART:
		var base_tex := texture(OPTION_ART)
		if base_tex != null:
			style.reference_size = base_tex.get_size()
	style.set_meta("source_path", path)
	style.content_margin_left = text_margin
	style.content_margin_right = text_margin
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	style.tint = tint
	return style

# Shrinks a row's type until its text sits between the gem ends with air to spare (long translations).
# `max_bar_width` is the widest the bar can be drawn (the panel body); the bar is native-aspect, so its
# real width is min(that, row_height * aspect).
static func fit_text(btn: Button, kind: Kind, row_height: int, size: int, max_bar_width: float) -> void:
	var face := font()
	if face == null:
		return
	var tex := texture(RESET_ART if kind == Kind.RESET else OPTION_ART)
	if tex == null:
		return
	var aspect := float(tex.get_width()) / float(tex.get_height())
	var bar_w := minf(max_bar_width, float(row_height) * aspect)
	var gem := (RESET_MARGINS.position.x if kind == Kind.RESET else OPTION_MARGINS.position.x) * bar_w
	var inner := bar_w - 2.0 * gem - 14.0
	while size > 9 and face.get_string_size(btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > inner:
		size -= 1
	btn.add_theme_font_size_override("font_size", size)

# Visual width of an option bar drawn at `row_height` (native aspect).
static func option_bar_width(row_height: int) -> float:
	var tex := texture(OPTION_ART)
	if tex == null:
		return float(row_height) * 7.75
	return float(row_height) * float(tex.get_width()) / float(tex.get_height())

# Height the reset plate needs to be as WIDE as the option bars of `row_height`, at its native aspect.
static func reset_row_height(row_height: int, max_bar_width: float = 0.0, share: float = 1.0) -> int:
	var tex := texture(RESET_ART)
	if tex == null:
		return row_height
	# The option bars are width-limited by the panel body when it is narrower than their native width.
	var width := option_bar_width(row_height)
	if max_bar_width > 0.0:
		width = minf(width, max_bar_width)
	return int(ceil(width * share * float(tex.get_height()) / float(tex.get_width())))

# One type size for every row of a panel: the smallest any row needed (a long translation shrinks them
# all, so the stack never mixes sizes). Rows are the buttons apply_row marked.
static func unify_fonts(root: Node) -> void:
	var smallest := 0
	var rows: Array[Button] = []
	for node in root.find_children("*", "Button", true, false):
		var btn := node as Button
		if btn != null and btn.has_meta("settings_row"):
			rows.append(btn)
			var size := btn.get_theme_font_size("font_size")
			smallest = size if smallest == 0 else mini(smallest, size)
	for btn in rows:
		btn.add_theme_font_size_override("font_size", smallest)

# All states of a row button: idle art, the highlight art for hover / focus / pressed.
static func apply_row(btn: Button, kind: Kind, row_height: int, font_color: Color) -> void:
	var idle := art_path(kind)
	var lit := HIGHLIGHT_ART if kind != Kind.RESET else RESET_ART
	var margin := ROW_TEXT_MARGIN
	btn.set_meta("settings_row", true)
	if kind == Kind.RESET:
		# The button is exactly as wide as its plate, so the text sits between the gem ends with air.
		var tex := texture(RESET_ART)
		if tex != null:
			var bar_w := float(row_height) * float(tex.get_width()) / float(tex.get_height())
			btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			btn.custom_minimum_size.x = floorf(bar_w)
			margin = int(ceil(bar_w * RESET_MARGINS.position.x)) + 10
	btn.add_theme_stylebox_override("normal", row_style(idle, row_height, Color.WHITE, margin))
	btn.add_theme_stylebox_override("hover", row_style(lit, row_height, Color.WHITE if kind != Kind.RESET else Color(1.12, 1.12, 1.12), margin))
	btn.add_theme_stylebox_override("focus", row_style(lit, row_height, Color.WHITE if kind != Kind.RESET else Color(1.12, 1.12, 1.12), margin))
	btn.add_theme_stylebox_override("pressed", row_style(lit, row_height, Color(0.85, 0.85, 0.85), margin))
	btn.add_theme_stylebox_override("disabled", row_style(idle, row_height, Color(0.65, 0.65, 0.65, 0.85), margin))
	btn.add_theme_color_override("font_color", font_color)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color.WHITE)

# Which of the two idle plates a row uses (alternating keeps the stack from looking copy-pasted).
static func kind_for_index(index: int) -> Kind:
	return Kind.VARIANT if index % 2 == 1 else Kind.OPTION

# The localized title plate: the header art (gear included) drawn sliced at `height`, with the text
# (already localized by the caller) centred on its stone. The plate is as wide as its text needs.
static func title_plate(node_name: String, text: String, height: float, font_size: int, font_color: Color, max_width: float = 0.0) -> Control:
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
	var left := HEADER_LEFT_SRC * scale
	var right := HEADER_RIGHT_SRC * scale
	var text_width := 0.0
	if face != null:
		text_width = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		# A long translation shrinks its type instead of widening the plate past the panel's body.
		while max_width > 0.0 and font_size > 9 and left + right + text_width + 18.0 > max_width:
			font_size -= 1
			text_width = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		label.add_theme_font_size_override("font_size", font_size)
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
