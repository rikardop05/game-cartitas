class_name HowToPlay
extends Control

# The "How to play" tab of the Help (W4.2, docs/spec-tutorial.md §3): five short vignettes, one at a
# time, each an animated stage built only from the game's own art (card faces, the Zone bar, the
# power icons, the combo burst atlas) plus a one-or-two line caption (Localizer). The stage loops by
# itself; it turns the page every PAGE_SECONDS and on a tap. Page dots are the pack's stars.
# No Game / autoload is named here (the headless suite builds it without them).

const PAGES := 5
const PAGE_SECONDS := 5.5
const BAR_ART := "res://assets/ui/kit/v2/bar_zone.png"           # 1980x322
const BAR_ASPECT := 1980.0 / 322.0
const BAR_INSET := 0.08                                          # fraction of the bar kept clear on each side
const SLOTS := 7
const SLOT_ART := "res://assets/ui/collection/generated/card_frame_standard_open.png"
const SLOT_TINT := Color(1.0, 0.92, 0.78, 0.55)
const TABLE_ART := "res://assets/ui/kit/v2/card_available_frame.png"
const BURST_ART := "res://assets/ui/fx/combo_burst/combo_burst.png"  # grid from combo_burst.json
# Peak span of the old 8x2 sheet: the scale this vignette was tuned for, kept when the new
# sheet's wider peak needs a smaller drawn cell.
const BURST_PEAK_REFERENCE := 0.66
const BURST_SECONDS := 0.80  # 24 frames at 30 fps
const PAW_ART := "res://assets/ui/tutorial/pointer_paw.png"
const PAW_TIP := Vector2(0.08, 0.08)
const STAR_ON := "res://assets/ui/collection/star_filled.png"
const STAR_OFF := "res://assets/ui/collection/star_outline.png"
const PLATE_ART := "res://assets/ui/collection/generated/menu_plate_blank.png"  # 1124x336
const POWER_ICON := "res://assets/ui/icons/icon_power_%s.png"
const POWER_IDS := ["hold", "undo", "refresh"]
const REVIEW_H := 36.0
const DOT := 12.0
const TEXT_SHADOW := Color(0, 0, 0, 0.85)

var page := -1
var stage: Control
var caption: Label
var review_button: Button
var dots: Array[TextureRect] = []
var _tween: Tween
var _timer: Timer
var _pending_page := 0
var _layout := {}

# Rects (local to a control of `size`) of the stage, the caption, the page dots and the review button.
static func layout(size: Vector2, has_review: bool) -> Dictionary:
	var landscape := size.x >= size.y
	var review_h := REVIEW_H if has_review else 0.0
	if landscape:
		var stage_w := floorf(size.x * 0.55)
		var x0 := stage_w + 10.0
		var rw := maxf(40.0, size.x - x0)
		var review := Rect2(x0, size.y - review_h, rw, review_h) if has_review else Rect2()
		var dots_y := (review.position.y - 6.0 if has_review else size.y) - DOT
		return {
			"stage": Rect2(0, 0, stage_w, size.y),
			"caption": Rect2(x0, 0, rw, maxf(20.0, dots_y - 4.0)),
			"dots": Rect2(x0, dots_y, rw, DOT),
			"review": review,
			"landscape": true,
		}
	var stage_h := minf(size.x * 0.95, size.y * 0.62)
	var review_p := Rect2(0, size.y - review_h, size.x, review_h) if has_review else Rect2()
	var dots_yp := (review_p.position.y - 6.0 if has_review else size.y) - DOT
	var cap_y := stage_h + 6.0
	return {
		"stage": Rect2(0, 0, size.x, stage_h),
		"caption": Rect2(0, cap_y, size.x, maxf(20.0, dots_yp - 4.0 - cap_y)),
		"dots": Rect2(0, dots_yp, size.x, DOT),
		"review": review_p,
		"landscape": false,
	}

# `review` (optional): the "Replay tutorial" action, shown only when valid (the menu's Help).
static func create(size: Vector2, review: Callable = Callable()) -> HowToPlay:
	var how := HowToPlay.new()
	how.name = "HowToPlay"
	how.size = size
	how.custom_minimum_size = size
	how.mouse_filter = Control.MOUSE_FILTER_IGNORE
	how._build(size, review)
	return how

func _build(size: Vector2, review: Callable) -> void:
	_layout = layout(size, review.is_valid())
	var stage_rect: Rect2 = _layout["stage"]
	stage = Control.new()
	stage.name = "HowStage"
	stage.position = stage_rect.position
	stage.size = stage_rect.size
	stage.clip_contents = true
	stage.mouse_filter = Control.MOUSE_FILTER_STOP
	stage.gui_input.connect(_on_stage_input)
	add_child(stage)

	caption = Label.new()
	caption.name = "HowCaption"
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if _layout["landscape"] else HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.clip_text = true
	caption.add_theme_color_override("font_color", UiHelpers.TEXT_PRIMARY)
	UiHelpers.add_text_shadow(caption, 3)
	var cap_rect: Rect2 = _layout["caption"]
	caption.position = cap_rect.position
	caption.size = cap_rect.size
	add_child(caption)

	var dots_rect: Rect2 = _layout["dots"]
	var gap := 5.0
	var row_w := PAGES * DOT + (PAGES - 1) * gap
	var x := dots_rect.position.x + (dots_rect.size.x - row_w) * 0.5
	for i in PAGES:
		var dot := _tex(STAR_OFF)
		dot.name = "HowDot%d" % i
		dot.size = Vector2(DOT, DOT)
		dot.position = Vector2(x + i * (DOT + gap), dots_rect.position.y)
		add_child(dot)
		dots.append(dot)

	if review.is_valid():
		review_button = _make_review(_layout["review"], review)
		add_child(review_button)

	_timer = Timer.new()
	_timer.wait_time = PAGE_SECONDS
	_timer.one_shot = false
	_timer.timeout.connect(func(): show_page((page + 1) % PAGES))
	add_child(_timer)

func _ready() -> void:
	show_page(_pending_page)
	_timer.start()

func _on_stage_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		show_page((page + 1) % PAGES)
		_timer.start()

func show_page(i: int) -> void:
	i = posmod(i, PAGES)
	if not is_inside_tree():
		_pending_page = i
		page = i
		return
	page = i
	if _tween != null and _tween.is_valid():
		_tween.kill()
	for child in stage.get_children():
		stage.remove_child(child)
		child.queue_free()
	for d in dots.size():
		(dots[d] as TextureRect).texture = UiHelpers.hires_texture(STAR_ON if d == i else STAR_OFF)
	_fit_caption(Localizer.t("how_%d" % (i + 1)))
	_tween = create_tween().set_loops()
	match i:
		0: _page_tap()
		1: _page_trio()
		2: _page_covered()
		3: _page_deck()
		4: _page_powers()

func _fit_caption(text: String) -> void:
	caption.text = text
	var font := caption.get_theme_font("font")
	var width := caption.size.x
	var size_px := 14
	while size_px > 9:
		var h := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, size_px).y
		if h <= caption.size.y:
			break
		size_px -= 1
	caption.add_theme_font_size_override("font_size", size_px)

# ---------------------------------------------------------------- stage geometry

func _bar_rect() -> Rect2:
	var s := stage.size
	var w := s.x * 0.94
	var h := w / BAR_ASPECT
	return Rect2((s.x - w) * 0.5, s.y - h * 2.1, w, h)  # room under it for the burst

func _slot_center(i: int) -> Vector2:
	var bar := _bar_rect()
	var inner_w := bar.size.x * (1.0 - 2.0 * BAR_INSET)
	return Vector2(bar.position.x + bar.size.x * BAR_INSET + inner_w * (float(i) + 0.5) / float(SLOTS), bar.get_center().y)

func _zone_card_px() -> float:
	var bar := _bar_rect()
	var slot_w := bar.size.x * (1.0 - 2.0 * BAR_INSET) / float(SLOTS)
	return minf(slot_w * 1.05, bar.size.y * 0.9)

func _board_card_px() -> float:
	var s := stage.size
	var bar := _bar_rect()
	return clampf(minf(s.x * 0.24, (bar.position.y - 12.0) * 0.55), 22.0, 72.0)

func _board_y() -> float:
	return (_bar_rect().position.y) * 0.5

func _tex(path: String) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = UiHelpers.hires_texture(path)
	rect.set_meta("source_path", path)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

func _card(type: String, px: float, center: Vector2) -> TextureRect:
	var card := _tex("res://assets/cards/card_%s.png" % type)
	card.name = "HowCard_" + type
	card.size = Vector2(px, px)
	card.pivot_offset = card.size * 0.5
	card.position = center - card.size * 0.5
	stage.add_child(card)
	return card

func _bar() -> void:
	var rect := _bar_rect()
	var bar := _tex(BAR_ART)
	bar.name = "HowZoneBar"
	bar.position = rect.position
	bar.size = rect.size
	stage.add_child(bar)
	# The empty slot frames the Level draws on the bar (same art and tint).
	var zc := _zone_card_px()
	for i in SLOTS:
		var socket := _tex(SLOT_ART)
		socket.name = "HowSlot%d" % i
		socket.size = Vector2(zc, zc)
		socket.position = _slot_center(i) - socket.size * 0.5
		socket.modulate = SLOT_TINT
		stage.add_child(socket)

func _paw(start: Vector2) -> TextureRect:
	var paw := _tex(PAW_ART)
	paw.name = "HowPaw"
	var px := clampf(stage.size.x * 0.17, 22.0, 40.0)
	paw.size = Vector2(px, px)
	paw.pivot_offset = PAW_TIP * px
	paw.position = start - PAW_TIP * px
	stage.add_child(paw)
	return paw

func _tip(paw: TextureRect, target: Vector2) -> Vector2:
	return target - PAW_TIP * paw.size.x

# ---------------------------------------------------------------- the five vignettes

# 1. A tap on a free card sends it to the Zone.
func _page_tap() -> void:
	_bar()
	var c := _board_card_px()
	var y := _board_y()
	var step := c * 1.22
	var cx := stage.size.x * 0.5
	var a := _card("wolf", c, Vector2(cx - step, y))
	_card("owl", c, Vector2(cx, y))
	_card("cat", c, Vector2(cx + step, y))
	var paw := _paw(Vector2(stage.size.x * 0.9, y - c * 0.9))
	var paw_home := paw.position
	var a_pos := a.position
	var zc := _zone_card_px()
	var slot := _slot_center(0) - Vector2(c, c) * 0.5
	_tween.tween_property(paw, "position", _tip(paw, a.position + a.size * 0.5), 0.5).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(a, "scale", Vector2(0.88, 0.88), 0.1)
	_tween.tween_property(a, "scale", Vector2.ONE, 0.1)
	_tween.tween_property(a, "position", slot, 0.45).set_trans(Tween.TRANS_SINE)
	_tween.parallel().tween_property(a, "scale", Vector2.ONE * (zc / c), 0.45)
	_tween.parallel().tween_property(paw, "modulate:a", 0.0, 0.3)
	_tween.tween_interval(1.1)
	_tween.tween_callback(func():
		a.position = a_pos
		a.scale = Vector2.ONE
		paw.position = paw_home
		paw.modulate.a = 1.0)

# 2. Three of a kind clear: the real combo burst.
func _page_trio() -> void:
	_bar()
	var c := _board_card_px()
	var y := _board_y()
	var step := c * 1.22
	var cx := stage.size.x * 0.5
	var zc := _zone_card_px()
	var cards: Array[TextureRect] = []
	var homes: Array[Vector2] = []
	for i in 3:
		var card := _card("wolf", c, Vector2(cx + (i - 1) * step, y))
		cards.append(card)
		homes.append(card.position)
	var burst_px := zc * 3.6
	var info := UiHelpers.combo_burst_info()
	var grid := Vector2i(int(info["hframes"]), int(info["vframes"]))
	var frames := int(info["frame_count"])
	# The new sheet's peak fills more of its cell than the old one: draw the cell smaller so the
	# visible explosion keeps the size this vignette had at BURST_PEAK_REFERENCE.
	burst_px *= BURST_PEAK_REFERENCE / float(info["peak_span"])
	var atlas := AtlasTexture.new()
	atlas.atlas = UiHelpers.hires_texture(BURST_ART)
	var cell := Vector2.ZERO
	if atlas.atlas != null:
		cell = atlas.atlas.get_size() / Vector2(grid)
	atlas.region = Rect2(Vector2.ZERO, cell)
	var burst := TextureRect.new()
	burst.name = "HowBurst"
	burst.texture = atlas
	burst.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	burst.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	burst.mouse_filter = Control.MOUSE_FILTER_IGNORE
	burst.size = Vector2(burst_px, burst_px)
	burst.position = _slot_center(1) - burst.size * 0.5
	burst.modulate.a = 0.0
	stage.add_child(burst)
	var set_frame := func(f: int):
		atlas.region = Rect2(Vector2(f % grid.x, f / grid.x) * cell, cell)
	for i in 3:
		var slot := _slot_center(i) - Vector2(c, c) * 0.5
		_tween.tween_property(cards[i], "position", slot, 0.4).set_trans(Tween.TRANS_SINE)
		_tween.parallel().tween_property(cards[i], "scale", Vector2.ONE * (zc / c), 0.4)
		_tween.tween_interval(0.12)
	_tween.tween_callback(func(): burst.modulate.a = 1.0)
	_tween.tween_method(set_frame, 0, frames - 1, BURST_SECONDS)
	for card in cards:
		_tween.parallel().tween_property(card, "modulate:a", 0.0, 0.3).set_delay(0.12)
	_tween.tween_callback(func(): burst.modulate.a = 0.0)
	_tween.tween_interval(0.9)
	_tween.tween_callback(func():
		for i in 3:
			cards[i].position = homes[i]
			cards[i].scale = Vector2.ONE
			cards[i].modulate.a = 1.0
		set_frame.call(0))

# 3. A dark (covered) card waits for the one on top.
func _page_covered() -> void:
	_bar()
	var c := _board_card_px()
	var y := _board_y()
	var cx := stage.size.x * 0.5
	var zc := _zone_card_px()
	var under := _card("owl", c, Vector2(cx - c * 0.18, y + c * 0.16))
	under.modulate = Color(0.42, 0.42, 0.46)
	var top := _card("cat", c, Vector2(cx + c * 0.2, y - c * 0.16))
	var paw := _paw(Vector2(stage.size.x * 0.9, y - c * 0.9))
	var paw_home := paw.position
	var under_pos := under.position
	var top_pos := top.position
	var slot := _slot_center(0) - Vector2(c, c) * 0.5
	_tween.tween_property(paw, "position", _tip(paw, under.position + Vector2(c * 0.3, c * 0.8)), 0.5).set_trans(Tween.TRANS_SINE)
	for dx in [3.0, -3.0, 3.0, 0.0]:
		_tween.tween_property(under, "position:x", under_pos.x + dx, 0.06)
	_tween.tween_interval(0.35)
	_tween.tween_property(paw, "position", _tip(paw, top.position + top.size * 0.5), 0.4).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(top, "position", slot, 0.45).set_trans(Tween.TRANS_SINE)
	_tween.parallel().tween_property(top, "scale", Vector2.ONE * (zc / c), 0.45)
	_tween.parallel().tween_property(paw, "modulate:a", 0.0, 0.3)
	_tween.tween_property(under, "modulate", Color.WHITE, 0.3)
	_tween.tween_property(under, "scale", Vector2(1.1, 1.1), 0.12)
	_tween.tween_property(under, "scale", Vector2.ONE, 0.12)
	_tween.tween_interval(0.9)
	_tween.tween_callback(func():
		under.position = under_pos
		under.modulate = Color(0.42, 0.42, 0.46)
		top.position = top_pos
		top.scale = Vector2.ONE
		paw.position = paw_home
		paw.modulate.a = 1.0)

# 4. A Support Deck deals an extra card to the Zone.
func _page_deck() -> void:
	_bar()
	var c := _board_card_px()
	var y := _board_y()
	var zc := _zone_card_px()
	var table := _tex(TABLE_ART)
	table.name = "HowDeckTable"
	table.size = Vector2(c * 1.25, c * 1.25)
	var table_center := Vector2(stage.size.x * 0.5, y)
	table.position = table_center - table.size * 0.5
	stage.add_child(table)
	# The pile as the Level draws it: edges fanned to one side and the next card's face under the top one,
	# so the table is never bare after the draw.
	var fan := maxf(2.0, c * 0.05)
	for i in 2:
		var edge := _card("frog", c * 0.9, table_center + Vector2(-fan * float(2 - i), 0.0))
		edge.name = "HowDeckEdge%d" % i
		edge.modulate = Color(0.7, 0.7, 0.72)
	_card("frog", c * 0.9, table_center)
	var card := _card("boar", c * 0.9, table_center)
	var paw := _paw(Vector2(stage.size.x * 0.9, y - c * 0.9))
	var paw_home := paw.position
	var card_pos := card.position
	var slot := _slot_center(0) - card.size * 0.5
	_tween.tween_property(paw, "position", _tip(paw, table_center), 0.5).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(card, "scale", Vector2(0.9, 0.9), 0.1)
	_tween.tween_property(card, "scale", Vector2.ONE, 0.1)
	_tween.tween_property(card, "position", slot, 0.45).set_trans(Tween.TRANS_SINE)
	_tween.parallel().tween_property(card, "scale", Vector2.ONE * (zc / card.size.x), 0.45)
	_tween.parallel().tween_property(paw, "modulate:a", 0.0, 0.3)
	_tween.tween_interval(1.1)
	_tween.tween_callback(func():
		card.position = card_pos
		card.scale = Vector2.ONE
		paw.position = paw_home
		paw.modulate.a = 1.0)

# 5. The three powers, one after the other.
func _page_powers() -> void:
	var s := stage.size
	var icon_px := clampf(minf(s.x * 0.25, s.y * 0.42), 24.0, 64.0)
	var icons: Array[TextureRect] = []
	for i in POWER_IDS.size():
		var cx := s.x * (float(i) + 0.5) / float(POWER_IDS.size())
		var icon := _tex(POWER_ICON % POWER_IDS[i])
		icon.name = "HowPower_" + str(POWER_IDS[i])
		icon.size = Vector2(icon_px, icon_px)
		icon.pivot_offset = icon.size * 0.5
		icon.position = Vector2(cx - icon_px * 0.5, s.y * 0.5 - icon_px * 0.65)
		icon.modulate = Color(0.78, 0.78, 0.78)
		stage.add_child(icon)
		icons.append(icon)
		var name_label := Label.new()
		name_label.name = "HowPowerName_" + str(POWER_IDS[i])
		name_label.text = Localizer.t("power_" + str(POWER_IDS[i]))
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_label.clip_text = true
		name_label.size = Vector2(s.x / float(POWER_IDS.size()) - 2.0, 16.0)
		name_label.position = Vector2(cx - name_label.size.x * 0.5, icon.position.y + icon_px + 2.0)
		var font := name_label.get_theme_font("font")
		var px := 12
		while px > 8 and font.get_string_size(name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > name_label.size.x:
			px -= 1
		name_label.add_theme_font_size_override("font_size", px)
		name_label.add_theme_color_override("font_color", UiHelpers.GOLD)
		name_label.add_theme_color_override("font_outline_color", TEXT_SHADOW)
		name_label.add_theme_constant_override("outline_size", 3)
		stage.add_child(name_label)
	for icon in icons:
		_tween.tween_property(icon, "scale", Vector2(1.22, 1.22), 0.25).set_trans(Tween.TRANS_BACK)
		_tween.parallel().tween_property(icon, "modulate", Color.WHITE, 0.25)
		_tween.tween_interval(0.7)
		_tween.tween_property(icon, "scale", Vector2.ONE, 0.2)
		_tween.parallel().tween_property(icon, "modulate", Color(0.78, 0.78, 0.78), 0.2)
	_tween.tween_interval(0.5)

static func _fit_font(label: Label, width: float, max_px: int, min_px: int) -> void:
	var font := label.get_theme_font("font")
	var px := max_px
	while px > min_px and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	label.add_theme_font_size_override("font_size", px)

# ---------------------------------------------------------------- the "Replay tutorial" plate

func _make_review(rect: Rect2, action: Callable) -> Button:
	var btn := Button.new()
	btn.name = "HowReplay"
	btn.flat = true
	btn.focus_mode = Control.FOCUS_ALL
	var label_text := Localizer.t("tut_replay")
	btn.tooltip_text = label_text
	btn.set_meta("label", label_text)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var aspect := 1124.0 / 336.0
	# Wider than the plate's own aspect (it stretches in x only, a little) so the text keeps clear of the banners.
	var art_h := minf(rect.size.y, 38.0)
	var art_w := minf(rect.size.x, 168.0)
	aspect = art_w / art_h
	btn.size = Vector2(art_w, rect.size.y)
	btn.position = Vector2(rect.position.x + (rect.size.x - art_w) * 0.5 if not _layout["landscape"] else rect.position.x + (rect.size.x - art_w) * 0.5, rect.position.y)
	var face := _tex(PLATE_ART)
	face.name = "Face"
	face.stretch_mode = TextureRect.STRETCH_SCALE  # fills its box (the stone/banner fractions below assume it)
	face.position = Vector2(0, (rect.size.y - art_h) * 0.5)
	face.size = Vector2(art_w, art_h)
	btn.add_child(face)
	var label := Label.new()
	label.name = "ReplayText"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.clip_text = true
	label.text = label_text
	# Only the stone between the two banners (x 20.5%..78% of the plate art, y 30%..76%), with 6 px of air
	# to each banner (W4.2 review: the text used to run over them).
	var stone_l := art_w * 0.205 + 6.0
	var stone_r := art_w * 0.78 - 6.0
	label.position = Vector2(stone_l, face.position.y + art_h * 0.28)
	label.size = Vector2(stone_r - stone_l, art_h * 0.5)
	label.theme = UiHelpers.warm_theme()
	label.add_theme_font_size_override("font_size", 14)
	# Measured once in the tree too: before it, the Label still reports the engine's default font, not the
	# warm theme's (the real, wider one), and the text would run over the banners.
	_fit_font(label, label.size.x - 2.0, 14, 8)
	label.ready.connect(func(): _fit_font(label, label.size.x - 2.0, 14, 8))
	label.add_theme_color_override("font_color", UiHelpers.GOLD)
	label.add_theme_color_override("font_outline_color", TEXT_SHADOW)
	label.add_theme_constant_override("outline_size", 2)
	btn.add_child(label)
	btn.button_down.connect(func(): face.modulate = Color(0.85, 0.85, 0.85))
	btn.button_up.connect(func(): face.modulate = Color.WHITE)
	btn.pressed.connect(action)
	return btn
