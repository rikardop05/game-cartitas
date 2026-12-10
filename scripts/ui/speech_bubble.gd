class_name SpeechBubble
extends Control

# The painted speech plate (assets/ui/speech/speech_bubble.png, 2172x724): parchment in a gold frame
# with leaves at the corners and a ruby on each side. It stretches ONLY horizontally: the height
# picks one scale k (source px -> design px) for the whole art, the left and right caps (rubies)
# are drawn at that scale and only the middle slice grows with the text. Stretching it vertically
# deforms the rubies, so a longer text wraps to (at most) MAX_LINES lines and the type shrinks.
# No tail (the user found it disconnected): just the plate. assets/ui/speech/speech_bubble_tail.png stays unused.

const ART := "res://assets/ui/speech/speech_bubble.png"
const SRC := Vector2(2172.0, 724.0)
const CAP_SRC := 400.0                     # left/right cap width (source px), never stretched
const VISIBLE_TOP_SRC := 165.0             # the plate's alpha bounds (the rest is transparent)
const VISIBLE_BOTTOM_SRC := 579.0
const TEXT_X_SRC := 200.0                  # parchment, clear of the rubies, on each side
const TEXT_TOP_SRC := 268.0
const TEXT_BOTTOM_SRC := 502.0
const MAX_LINES := 2
const TEXT_PAD := 10.0                     # extra air (design px, both sides together) between text and rubies
const INK := Color("#3a2410")

var font_size := 10
# true when the last set_text could not fit the text in MAX_LINES even at the minimum type: callers
# must give that plate more width (or another place) instead of letting the text spill over the frame.
var overflow := false
var _texture: Texture2D
var _label: Label
var _k := 0.1

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The 2172 px art is drawn ~10x smaller: sample its mipmaps, like the other big pack pieces.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_texture = UiHelpers.hires_texture(ART)
	_label = Label.new()
	_label.name = "BubbleText"
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_color_override("font_color", INK)
	add_child(_label)
	_label.resized.connect(_recenter_label)

static func art_available() -> bool:
	return ResourceLoader.exists(ART)

# Lays the text out for at most `max_width` design px of plate. Sets this control's size: the whole
# art box (transparent margins included); visible_rect() is the plate itself.
func set_text(text: String, max_width: float, preferred_font: int = 10, min_font: int = 8, prefer_one_line: bool = false) -> void:
	_label.text = text
	# The font the Label really draws with (its theme chain), not the engine default: once in a tree the two differ.
	var font := _label.get_theme_font("font")
	var size_px := preferred_font
	var lines := 1
	var text_w := 0.0
	overflow = false
	while true:
		var line_h := font.get_height(size_px)
		# Plate scale for this line count, then the text width that scale leaves inside the parchment.
		var k_try := (line_h * 1.0 + 4.0) / (TEXT_BOTTOM_SRC - TEXT_TOP_SRC)
		var one_line := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
		var room := max_width - 2.0 * TEXT_X_SRC * k_try - TEXT_PAD
		if one_line <= room:
			lines = 1
			text_w = one_line
			break
		if prefer_one_line and size_px > min_font:
			size_px -= 1   # a short, wide strip: shrink the type before taking a second line
			continue
		k_try = (line_h * float(MAX_LINES) + 4.0) / (TEXT_BOTTOM_SRC - TEXT_TOP_SRC)
		room = max_width - 2.0 * TEXT_X_SRC * k_try - TEXT_PAD
		var wrapped := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, room, size_px)
		if wrapped.y <= line_h * float(MAX_LINES) + 1.0 or size_px <= min_font:
			lines = MAX_LINES
			overflow = wrapped.y > line_h * float(MAX_LINES) + 1.0   # even the smallest type needs more than 2 lines
			text_w = minf(room, wrapped.x)
			break
		size_px -= 1
	font_size = size_px
	var line_height := font.get_height(size_px)
	_k = (line_height * float(lines) + 4.0) / (TEXT_BOTTOM_SRC - TEXT_TOP_SRC)
	var width := maxf(minf(text_w + 2.0 * TEXT_X_SRC * _k + TEXT_PAD + 2.0, max_width), 2.0 * CAP_SRC * _k + 4.0)
	# The minimum size goes first: set after `size`, a previous (longer) text's minimum would clamp a
	# shorter plate back to the old width and height while the label lays out for the new one.
	custom_minimum_size = Vector2(width, SRC.y * _k)
	size = custom_minimum_size
	_label.add_theme_font_size_override("font_size", size_px)
	_label.position = Vector2(TEXT_X_SRC * _k, TEXT_TOP_SRC * _k)
	# The text was assigned while the label still had its previous (or a tiny) width, so its wrapped
	# minimum height may be several lines: forget that size first, or the box stays taller than the
	# parchment line and the text sits low on the gold rim.
	_label.custom_minimum_size = Vector2.ZERO
	var label_w := width - 2.0 * TEXT_X_SRC * _k
	_label.size = Vector2(label_w, 0.0)  # settles the wrapped minimum height at the FINAL width...
	_label.size = Vector2(label_w, (TEXT_BOTTOM_SRC - TEXT_TOP_SRC) * _k)  # ...then the parchment line
	_recenter_label()
	queue_redraw()

# The Label may end up taller than the parchment line (its wrapped minimum height can outlive the
# size we set), and a tall box centres the text low, onto the gold rim. Keep the box centred on
# the parchment line whatever its height turns out to be.
func _recenter_label() -> void:
	var center_y := (TEXT_TOP_SRC + TEXT_BOTTOM_SRC) * 0.5 * _k
	_label.position.y = center_y - _label.size.y * 0.5

func text() -> String:
	return _label.text

# The painted plate inside this control (local coordinates).
func visible_rect() -> Rect2:
	return Rect2(Vector2(0.0, VISIBLE_TOP_SRC * _k), Vector2(size.x, (VISIBLE_BOTTOM_SRC - VISIBLE_TOP_SRC) * _k))

# Global position that puts the visible plate's top-left at `plate_top_left` (global).
func place_plate_at(plate_top_left: Vector2) -> void:
	global_position = plate_top_left - Vector2(0.0, VISIBLE_TOP_SRC * _k)

func plate_global_rect() -> Rect2:
	var r := visible_rect()
	return Rect2(global_position + r.position, r.size)

func _draw() -> void:
	if _texture == null:
		return
	var tex_size := _texture.get_size()
	var sx := tex_size.x / SRC.x  # hires_texture may hand back a scaled copy
	var sy := tex_size.y / SRC.y
	var cap := CAP_SRC * _k
	var h := size.y
	var middle := maxf(0.0, size.x - 2.0 * cap)
	draw_texture_rect_region(_texture, Rect2(0, 0, cap, h), Rect2(0, 0, CAP_SRC * sx, SRC.y * sy))
	if middle > 0.0:
		draw_texture_rect_region(_texture, Rect2(cap, 0, middle, h),
			Rect2(CAP_SRC * sx, 0, (SRC.x - 2.0 * CAP_SRC) * sx, SRC.y * sy))
	draw_texture_rect_region(_texture, Rect2(cap + middle, 0, cap, h),
		Rect2((SRC.x - CAP_SRC) * sx, 0, CAP_SRC * sx, SRC.y * sy))
