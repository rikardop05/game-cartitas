class_name ResultPanel
extends Control

# W4.5 (docs/spec-combos-results.md §3, plan B): the detail card of the victory screen. A painted
# description_board (same stone and leafy corners as the Help board) with the clear time, the best
# combo, the three precision seals and, when the Level has one, its medal. It sits beside/above/below
# the victory window, never inside it, so the Continue / Retry / Quit plates keep their touch size.
# The tally plays once (~1.6 s): the time counts up, the combo shows, the seals tick one by one, the
# medal drops in. One tap skips to the end. `tally_finished` fires when it ends (or at once when skipped),
# and the Hero Card reveal waits for it. No Game / autoload is named here.

signal tally_finished

const ART_DIR := "res://assets/ui/collection/"
const BOARD_ART := ART_DIR + "description_board.png"  # 1538x884
const BOARD_SLICES := [[0, 340, true], [340, 640, false], [640, 890, true], [890, 1160, false], [1160, 1538, true]]
const FIXED_TOP := 200.0
const FIXED_BOTTOM := 175.0
const BOARD_SCALE := 0.11
const STAR_ON := ART_DIR + "star_filled.png"
const STAR_OFF := ART_DIR + "star_outline.png"
const MEDAL_ART := "res://assets/ui/rewards/medal.png"
const SIDE := 26.0           # stone between the border and the content, each side
const FONT := 13
const FONT_SMALL := 11
const LINE_H := 17.0
const MEDAL_PX := 64.0
const UNDONE_ALPHA := 0.85   # a seal not earned: dimmer than earned, still readable on the stone
const COUNT_S := 0.5
const SEAL_S := 0.15

var _summary: Dictionary = {}
var _time_label: Label
var _combo_label: Label
var _seal_stars: Array = []
var _seal_ids: Array = []
var _medal: Control
var _medal_caption: Label
var _tween: Tween
var _finished := false

# Measured height of the card for `width` (so the screen can place it before building).
static func card_size(summary: Dictionary, max_width: float) -> Vector2:
	var has_medal := bool(summary.get("medal", false)) or bool(summary.get("medal_owned", false))
	var rows := 1.0 + float(ResultSummary.BONUS_IDS.size()) + (1.0 if int(summary.get("combo", 1)) >= 2 else 0.0)
	var h := FIXED_TOP * BOARD_SCALE + FIXED_BOTTOM * BOARD_SCALE + 6.0 + rows * LINE_H
	if has_medal:
		h = maxf(h, FIXED_TOP * BOARD_SCALE + FIXED_BOTTOM * BOARD_SCALE + 8.0 + MEDAL_PX + 3.0 * 14.0 - 4.0)
	var w := minf(max_width, 330.0 if has_medal else 250.0)
	return Vector2(w, h)

# `summary`: Game.last_result ({seconds, combo, bonuses, new_record, medal, medal_owned, medal_count,
# medal_total}). `rect`: where the card goes (use card_size).
static func create(summary: Dictionary, rect: Rect2) -> ResultPanel:
	var p := ResultPanel.new()
	p.name = "ResultPanel"
	p.position = rect.position
	p.size = rect.size
	p.custom_minimum_size = rect.size
	p._summary = summary
	p.theme = UiHelpers.warm_theme()
	p._build()
	return p

func _label(text: String, size_px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.clip_text = true
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l

func _build() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var board := UiHelpers.sliced_panel(UiHelpers.hires_texture(BOARD_ART), size, BOARD_SLICES,
		FIXED_TOP, FIXED_BOTTOM, BOARD_SCALE, "result_board")
	board.name = "ResultBoard"
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(board)

	var has_medal := bool(_summary.get("medal", false)) or bool(_summary.get("medal_owned", false))
	var top := FIXED_TOP * BOARD_SCALE + 2.0
	var left := SIDE
	var right := size.x - SIDE
	var col_w := right - left - (MEDAL_PX + 8.0 if has_medal else 0.0)
	var y := top

	_time_label = _label(Localizer.t("result_time") % ResultSummary.format_time(0.0), FONT, UiHelpers.TEXT_PRIMARY)
	_time_label.position = Vector2(left, y)
	_time_label.size = Vector2(col_w, LINE_H)
	add_child(_time_label)
	y += LINE_H

	var combo := int(_summary.get("combo", 1))
	_combo_label = _label(Localizer.t("result_best_combo") % combo, FONT, UiHelpers.GOLD)
	_combo_label.position = Vector2(left, y)
	_combo_label.size = Vector2(col_w, LINE_H)
	_combo_label.modulate.a = 0.0
	_combo_label.visible = combo >= 2          # "Best combo x1" is noise (spec 3.1): no row at all then
	add_child(_combo_label)
	if combo >= 2:
		y += LINE_H
	var earned: Array = _summary.get("bonuses", [])
	for id in ResultSummary.BONUS_IDS:
		var done := earned.has(id)
		var star := TextureRect.new()
		star.texture = load(STAR_ON if done else STAR_OFF)
		star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		star.stretch_mode = TextureRect.STRETCH_SCALE
		star.size = Vector2(14, 14)
		star.position = Vector2(left, y + 1.0)
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		star.modulate.a = UNDONE_ALPHA   # unticked until its turn in the tally
		star.set_meta("done", done)
		add_child(star)
		_seal_stars.append(star)
		_seal_ids.append(id)
		var text := _label(Localizer.t(str(ResultSummary.BONUS_KEYS[id])), FONT_SMALL,
			UiHelpers.TEXT_PRIMARY if done else Color(UiHelpers.TEXT_PRIMARY, UNDONE_ALPHA))
		text.position = Vector2(left + 18.0, y)
		text.size = Vector2(col_w - 18.0, LINE_H)
		add_child(text)
		y += LINE_H

	if has_medal:
		var mx := right - MEDAL_PX
		_medal = TextureRect.new()
		(_medal as TextureRect).texture = load(MEDAL_ART)
		(_medal as TextureRect).expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		(_medal as TextureRect).stretch_mode = TextureRect.STRETCH_SCALE
		_medal.name = "ResultMedal"
		_medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_medal.size = Vector2(MEDAL_PX, MEDAL_PX)
		_medal.position = Vector2(mx, top)
		_medal.pivot_offset = _medal.size * 0.5
		add_child(_medal)
		if bool(_summary.get("medal", false)):
			_medal.modulate.a = 0.0
			_medal_caption = _label(Localizer.t("medal_earned") % [int(_summary.get("medal_count", 0)), int(_summary.get("medal_total", 0))],
				FONT_SMALL, UiHelpers.GOLD)
			_medal_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_medal_caption.clip_text = false
			_medal_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_medal_caption.position = Vector2(mx - 12.0, top + MEDAL_PX - 4.0)
			_medal_caption.size = Vector2(MEDAL_PX + 24.0, 3.0 * 14.0)
			_medal_caption.modulate.a = 0.0
			add_child(_medal_caption)

# Starts the count-up. Call once, when the card is on screen.
func play() -> void:
	if _finished:
		return
	var seconds := float(_summary.get("seconds", 0.0))
	_tween = create_tween()
	_tween.tween_method(func(v: float): _time_label.text = Localizer.t("result_time") % ResultSummary.format_time(v),
		0.0, seconds, COUNT_S)
	_tween.tween_callback(func():
		if bool(_summary.get("new_record", false)):
			_time_label.text += "  " + Localizer.t("result_new_record"))
	_tween.tween_property(_combo_label, "modulate:a", 1.0, 0.15)
	for i in _seal_stars.size():
		var star: TextureRect = _seal_stars[i]
		_tween.tween_property(star, "modulate:a", 1.0 if bool(star.get_meta("done")) else UNDONE_ALPHA, SEAL_S)
	if _medal != null and bool(_summary.get("medal", false)):
		_medal.scale = Vector2(1.8, 1.8)
		_tween.tween_property(_medal, "modulate:a", 1.0, 0.1)
		_tween.parallel().tween_property(_medal, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tween.parallel().tween_property(_medal_caption, "modulate:a", 1.0, 0.25)
	_tween.tween_callback(_finish)

func _gui_input(event: InputEvent) -> void:
	if _finished:
		return
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		skip()

# One tap: straight to the final state.
func skip() -> void:
	if _finished:
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_time_label.text = Localizer.t("result_time") % ResultSummary.format_time(float(_summary.get("seconds", 0.0)))
	if bool(_summary.get("new_record", false)):
		_time_label.text += "  " + Localizer.t("result_new_record")
	_combo_label.modulate.a = 1.0
	for star in _seal_stars:
		star.modulate.a = 1.0 if bool(star.get_meta("done")) else UNDONE_ALPHA
	if _medal != null:
		_medal.modulate.a = 1.0
		_medal.scale = Vector2.ONE
	if _medal_caption != null:
		_medal_caption.modulate.a = 1.0
	_finish()

func _finish() -> void:
	if _finished:
		return
	_finished = true
	tally_finished.emit()

func is_finished() -> bool:
	return _finished
