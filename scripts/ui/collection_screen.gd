class_name CollectionScreen
extends Control

# Hero Card Collection: one slot per Level that defines a hero_card, in Level order.
# Earned slots show the card face (HeroCardArt) in a frame, with a "New" seal until seen;
# locked slots show a silhouette (or the card back) with the Level and its current stars,
# and a padlock when the Level itself is still locked. Tapping an earned card opens it big
# with name and lore and marks it seen. Spec: docs/spec-hero-cards.md.

const BACK_ICON_ART := "res://assets/ui/kit/v2/icon_back.png"
const BACKGROUND_ART := "res://assets/ui/menu_backgrounds/menu_bg_library.png"
const LEVEL_SELECT_SCENE := "res://scenes/level_select.tscn"
const LANDSCAPE_GRID := Vector2i(5, 3)
const PORTRAIT_GRID := Vector2i(3, 5)
const CARD_ASPECT := 1.5 # height / width (2:3)
const MIN_SLOT_WIDTH := 56.0
const MARGIN := 8.0
const BACKDROP_COLORS := [
	Color("#7a5a3a"), Color("#4f6b4a"), Color("#6b4f4a"), Color("#4a5f78"), Color("#6a5a7a"),
]

var cards: Array[Dictionary] = [] # [{"level": "1", "id", "hero", "art"}], Level order
var _slots := {} # card id -> slot Control
var _scroll: ScrollContainer
var _grid_holder: CenterContainer
var _counter: Label
var _detail: Control
var _highlight_pending := ""
var _last_layout_size := Vector2.ZERO

func _ready() -> void:
	theme = UiHelpers.warm_theme()
	cards = _load_cards()
	_highlight_pending = str(Game.collection_highlight)
	Game.collection_highlight = ""
	_build_scene()
	resized.connect(_on_resized)
	call_deferred("_rebuild_grid")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _detail != null:
			_close_detail()
		else:
			_on_back()

# ---- data ---------------------------------------------------------------------------

static func _load_cards() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var by_level := LevelLoader.hero_cards_by_level()
	var ids: Array = by_level.keys()
	ids.sort_custom(func(a, b): return int(a) < int(b))
	for level_id in ids:
		var card: Dictionary = (by_level[level_id] as Dictionary).duplicate()
		card["level"] = str(level_id)
		out.append(card)
	return out

func earned_count() -> int:
	var n := 0
	for card in cards:
		if Game.progress.has_hero_card(str(card["id"])):
			n += 1
	return n

# "earned", "locked" (Level reachable, card not won yet) or "level_locked".
func slot_state(card: Dictionary) -> String:
	if Game.progress.has_hero_card(str(card["id"])):
		return "earned"
	if Game.progress.is_level_unlocked(card["level"]):
		return "locked"
	return "level_locked"

func _landscape() -> bool:
	var view := get_viewport_rect().size
	return view.x >= view.y

# ---- scene --------------------------------------------------------------------------

func _build_scene() -> void:
	var landscape := _landscape()
	var background := UiHelpers.make_background(landscape, 0, BACKGROUND_ART)
	background.name = "CollectionBackground"
	add_child(background)
	var dim := ColorRect.new()
	dim.name = "BackgroundDim"
	dim.color = Color(0.05, 0.04, 0.03, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	_scroll = ScrollContainer.new()
	_scroll.name = "CollectionScroll"
	_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_grid_holder = CenterContainer.new()
	_grid_holder.name = "GridHolder"
	_grid_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_grid_holder)
	_build_header()

func _header_height() -> float:
	return 44.0 if _landscape() else 50.0

func _build_header() -> void:
	var header := PanelContainer.new()
	header.name = "CollectionHeader"
	header.set_anchors_preset(Control.PRESET_TOP_WIDE)
	header.offset_bottom = _header_height()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.12, 0.10, 0.84)
	style.border_color = Color("#c49a55", 0.8)
	style.border_width_bottom = 2
	header.add_theme_stylebox_override("panel", style)
	add_child(header)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	header.add_child(row)

	var back := Button.new()
	back.name = "BackButton"
	back.tooltip_text = Localizer.t("back")
	back.set_meta("label", Localizer.t("back"))
	back.custom_minimum_size = Vector2(44.0, 44.0)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		back.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var icon := TextureRect.new()
	icon.texture = UiHelpers.hires_texture(BACK_ICON_ART)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 4.0
	icon.offset_top = 4.0
	icon.offset_right = -4.0
	icon.offset_bottom = -4.0
	back.add_child(icon)
	if icon.texture == null:
		back.text = "‹"
	back.pressed.connect(_play_click)
	back.pressed.connect(_on_back)
	row.add_child(back)

	var title := Label.new()
	title.name = "CollectionTitle"
	title.text = Localizer.t("collection_title")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", UiHelpers.TEXT_PRIMARY)
	row.add_child(title)

	_counter = UiHelpers.symbol_label("", 14)
	_counter.name = "CollectionCount"
	_counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_counter.add_theme_color_override("font_color", UiHelpers.GOLD)
	row.add_child(_counter)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(6.0, 0.0)
	row.add_child(pad)
	_refresh_counter()

func _refresh_counter() -> void:
	if _counter != null:
		_counter.text = Localizer.t("collection_count") % [earned_count(), cards.size()]

# ---- grid ---------------------------------------------------------------------------

func _on_resized() -> void:
	if size != _last_layout_size:
		_rebuild_grid()

# Slot size: fit the whole grid on screen when the cards stay at least MIN_SLOT_WIDTH wide
# (touch target); otherwise keep that width and let the view scroll.
func slot_size_for(view: Vector2, grid: Vector2i, gap: float) -> Vector2:
	var avail := Vector2(view.x - MARGIN * 2.0, view.y - _header_height() - MARGIN * 2.0)
	var by_width := (avail.x - gap * (grid.x - 1)) / float(grid.x)
	var by_height := ((avail.y - gap * (grid.y - 1)) / float(grid.y)) / CARD_ASPECT
	var width := minf(by_width, by_height)
	width = maxf(width, MIN_SLOT_WIDTH)
	width = minf(width, by_width)
	return Vector2(width, width * CARD_ASPECT)

func _rebuild_grid() -> void:
	if _grid_holder == null:
		return
	_last_layout_size = size
	for child in _grid_holder.get_children():
		_grid_holder.remove_child(child)
		child.queue_free()
	_slots.clear()
	var landscape := _landscape()
	var grid_size := LANDSCAPE_GRID if landscape else PORTRAIT_GRID
	var gap := 6.0 if landscape else 8.0
	var view := get_viewport_rect().size
	var slot_size := slot_size_for(view, grid_size, gap)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_top", int(_header_height() + MARGIN))
	margin.add_theme_constant_override("margin_bottom", int(MARGIN))
	margin.add_theme_constant_override("margin_left", int(MARGIN))
	margin.add_theme_constant_override("margin_right", int(MARGIN))
	_grid_holder.add_child(margin)
	var grid := GridContainer.new()
	grid.name = "CollectionGrid"
	grid.columns = grid_size.x
	grid.add_theme_constant_override("h_separation", int(gap))
	grid.add_theme_constant_override("v_separation", int(gap))
	margin.add_child(grid)
	for card in cards:
		var slot := _make_slot(card, slot_size)
		grid.add_child(slot)
		_slots[str(card["id"])] = slot
	_refresh_counter()
	if _highlight_pending != "":
		var target := _highlight_pending
		_highlight_pending = ""
		call_deferred("_highlight", target)

func _make_slot(card: Dictionary, slot_size: Vector2) -> Control:
	var state := slot_state(card)
	var id := str(card["id"])
	var slot := Button.new()
	slot.name = "Slot_%s" % id
	slot.custom_minimum_size = slot_size
	slot.size = slot_size
	slot.focus_mode = Control.FOCUS_ALL
	for style_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		slot.add_theme_stylebox_override(style_name, StyleBoxEmpty.new())
	slot.set_meta("card_id", id)
	slot.set_meta("state", state)
	slot.set_meta("level", str(card["level"]))
	slot.set_meta("is_new", state == "earned" and not Game.progress.is_card_seen(id))
	var visual := make_card_visual(card, slot_size, state != "earned")
	slot.add_child(visual)
	if state == "earned":
		slot.tooltip_text = _card_name(id)
		slot.pressed.connect(_open_detail.bind(card))
		slot.pressed.connect(_play_click)
		if bool(slot.get_meta("is_new")):
			slot.add_child(_make_new_badge(slot_size))
	else:
		slot.tooltip_text = Localizer.t("collection_locked")
		_add_locked_caption(slot, card, slot_size, state)
	return slot

func _add_locked_caption(slot: Control, card: Dictionary, slot_size: Vector2, state: String) -> void:
	var caption := VBoxContainer.new()
	caption.name = "LockedCaption"
	caption.set_anchors_preset(Control.PRESET_FULL_RECT)
	caption.alignment = BoxContainer.ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font_size := clampi(int(slot_size.x * 0.17), 8, 13)
	if state == "level_locked":
		var lock := UiHelpers.symbol_label("🔒", clampi(int(slot_size.x * 0.34), 14, 28))
		lock.name = "LockMark"
		lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caption.add_child(lock)
	else:
		var level_label := Label.new()
		level_label.name = "LevelLabel"
		level_label.text = "%s %s" % [Localizer.t("level"), str(card["level"])]
		level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		level_label.add_theme_font_size_override("font_size", font_size)
		level_label.add_theme_color_override("font_color", UiHelpers.TEXT_PRIMARY)
		UiHelpers.add_text_shadow(level_label, 3)
		level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caption.add_child(level_label)
		var stars := Game.progress.get_stars(card["level"])
		var star_label := UiHelpers.symbol_label("★".repeat(stars) + "☆".repeat(maxi(0, 3 - stars)), font_size + 2)
		star_label.name = "StarsLabel"
		star_label.set_meta("stars", stars)
		star_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		star_label.add_theme_color_override("font_color", UiHelpers.GOLD)
		UiHelpers.add_text_shadow(star_label, 3)
		star_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caption.add_child(star_label)
	slot.add_child(caption)

func _make_new_badge(slot_size: Vector2) -> Control:
	var badge_size := Vector2.ONE * clampf(slot_size.x * 0.42, 22.0, 56.0)
	var texture := HeroCardArt.new_badge_texture()
	var badge: Control
	if texture != null:
		var rect := TextureRect.new()
		rect.texture = texture
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		badge = rect
	else:
		var plate := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#c0392b")
		style.border_color = Color("#ffe9a8")
		style.set_border_width_all(2)
		style.set_corner_radius_all(8)
		style.content_margin_left = 3
		style.content_margin_right = 3
		style.content_margin_top = 0
		style.content_margin_bottom = 0
		plate.add_theme_stylebox_override("panel", style)
		var label := Label.new()
		label.text = Localizer.t("collection_new")
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", clampi(int(slot_size.x * 0.15), 8, 12))
		label.add_theme_color_override("font_color", Color.WHITE)
		plate.add_child(label)
		badge = plate
		badge_size = Vector2(maxf(slot_size.x * 0.6, 28.0), 16.0)
	badge.name = "NewBadge"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size = badge_size
	badge.position = Vector2(clampf(slot_size.x - badge_size.x * 0.75, 0.0, slot_size.x - badge_size.x), -badge_size.y * 0.25)
	return badge

# Card visual: painted backdrop + face + frame (a coded gold border when the frame PNG is
# missing). `locked` darkens the face into a silhouette (or uses the card back).
static func make_card_visual(card: Dictionary, card_size: Vector2, locked: bool) -> Control:
	var root := Control.new()
	root.name = "CardVisual"
	root.custom_minimum_size = card_size
	root.size = card_size
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var radius := clampi(int(card_size.x * 0.07), 4, 12)

	var backdrop := Panel.new()
	backdrop.name = "Backdrop"
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back_style := StyleBoxFlat.new()
	var palette_index := absi(str(card["id"]).hash()) % BACKDROP_COLORS.size()
	back_style.bg_color = Color("#1c1a22") if locked else BACKDROP_COLORS[palette_index]
	back_style.set_corner_radius_all(radius)
	backdrop.add_theme_stylebox_override("panel", back_style)
	root.add_child(backdrop)

	var resolved := HeroCardArt.resolve_face(str(card["art"]), str(card["hero"]))
	var texture: Texture2D = resolved["texture"]
	var placeholder: bool = resolved["is_placeholder"]
	var use_back := false
	if locked and placeholder:
		var back_texture := HeroCardArt.back_texture()
		if back_texture != null:
			texture = back_texture
			use_back = true
	var face := TextureRect.new()
	face.name = "Face"
	face.texture = texture
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if (not placeholder or use_back) else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	var inset := 0.0 if not placeholder else card_size.x * 0.06
	face.offset_left = inset
	face.offset_right = -inset
	face.offset_top = inset
	face.offset_bottom = -inset
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if locked and not use_back:
		face.modulate = Color(0.04, 0.04, 0.07, 1.0) # silhouette
	root.add_child(face)
	root.set_meta("is_placeholder", placeholder)
	root.set_meta("uses_back", use_back)

	var frame_texture := HeroCardArt.frame_texture()
	if frame_texture != null:
		var frame := TextureRect.new()
		frame.name = "Frame"
		frame.texture = frame_texture
		frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame.stretch_mode = TextureRect.STRETCH_SCALE
		frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		frame.set_anchors_preset(Control.PRESET_FULL_RECT)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(frame)
	else:
		var frame := Panel.new()
		frame.name = "Frame"
		frame.set_anchors_preset(Control.PRESET_FULL_RECT)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var frame_style := StyleBoxFlat.new()
		frame_style.bg_color = Color(0, 0, 0, 0)
		frame_style.border_color = Color("#8a7a66") if locked else Color("#e8c46a")
		frame_style.set_border_width_all(clampi(int(card_size.x * 0.045), 2, 6))
		frame_style.set_corner_radius_all(radius)
		frame.add_theme_stylebox_override("panel", frame_style)
		root.add_child(frame)
	return root

# ---- highlight ----------------------------------------------------------------------

func _highlight(card_id: String) -> void:
	var slot := _slots.get(card_id) as Control
	if slot == null or not is_instance_valid(slot):
		return
	_scroll.ensure_control_visible(slot)
	var glow := Panel.new()
	glow.name = "HighlightGlow"
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1.0, 0.9, 0.5, 0.18)
	style.border_color = Color("#fff3b0")
	style.set_border_width_all(3)
	style.set_corner_radius_all(8)
	style.shadow_color = Color(1.0, 0.85, 0.3, 0.7)
	style.shadow_size = 8
	glow.add_theme_stylebox_override("panel", style)
	slot.add_child(glow)
	slot.set_meta("highlighted", true)
	glow.modulate.a = 0.0
	var tween := glow.create_tween().set_loops(4)
	tween.tween_property(glow, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_SINE)
	tween.tween_property(glow, "modulate:a", 0.25, 0.45).set_trans(Tween.TRANS_SINE)
	tween.finished.connect(func():
		if is_instance_valid(glow):
			glow.modulate.a = 1.0)

# ---- detail -------------------------------------------------------------------------

func _card_name(card_id: String) -> String:
	return Localizer.t("hero_card_%s_name" % card_id)

func _card_lore(card_id: String) -> String:
	return Localizer.t("hero_card_%s_lore" % card_id)

func _open_detail(card: Dictionary) -> void:
	if _detail != null:
		return
	var id := str(card["id"])
	if not Game.progress.has_hero_card(id):
		return
	Game.progress.mark_seen(id)
	Game.save_progress()
	_refresh_slot_seen(id)
	_refresh_counter()
	var view := get_viewport_rect().size
	var landscape := _landscape()
	_detail = Control.new()
	_detail.name = "CardDetail"
	_detail.set_anchors_preset(Control.PRESET_FULL_RECT)
	_detail.mouse_filter = Control.MOUSE_FILTER_STOP
	_detail.set_meta("card_id", id)
	add_child(_detail)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.add_child(dim)
	_detail.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed:
			_close_detail())

	var text_width := minf(view.x - 24.0, 260.0)
	var card_h: float
	if landscape:
		card_h = minf(view.y - 28.0, 300.0)
	else:
		card_h = minf(view.y * 0.56, (view.x - 32.0) * CARD_ASPECT)
	var card_size := Vector2(card_h / CARD_ASPECT, card_h)
	var box: BoxContainer = HBoxContainer.new() if landscape else VBoxContainer.new()
	box.name = "DetailBox"
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16 if landscape else 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.add_child(box)
	var card_holder := CenterContainer.new()
	card_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_holder.custom_minimum_size = card_size
	var big := make_card_visual(card, card_size, false)
	big.name = "DetailCard"
	card_holder.add_child(big)
	box.add_child(card_holder)

	var text_box := VBoxContainer.new()
	text_box.custom_minimum_size = Vector2(text_width, 0.0)
	text_box.alignment = BoxContainer.ALIGNMENT_CENTER
	text_box.add_theme_constant_override("separation", 8)
	text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h_align := HORIZONTAL_ALIGNMENT_LEFT if landscape else HORIZONTAL_ALIGNMENT_CENTER
	var name_label := Label.new()
	name_label.name = "DetailName"
	name_label.text = _card_name(id)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.horizontal_alignment = h_align
	name_label.add_theme_font_size_override("font_size", 20)
	name_label.add_theme_color_override("font_color", UiHelpers.GOLD)
	UiHelpers.add_text_shadow(name_label)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_box.add_child(name_label)
	var lore_label := Label.new()
	lore_label.name = "DetailLore"
	lore_label.text = _card_lore(id)
	lore_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lore_label.horizontal_alignment = h_align
	lore_label.add_theme_font_size_override("font_size", 13)
	lore_label.add_theme_color_override("font_color", UiHelpers.TEXT_PRIMARY)
	UiHelpers.add_text_shadow(lore_label, 3)
	lore_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_box.add_child(lore_label)
	var close := Button.new()
	close.name = "DetailClose"
	close.text = Localizer.t("close")
	close.custom_minimum_size = Vector2(120.0, 44.0)
	close.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if landscape else Control.SIZE_SHRINK_CENTER
	close.pressed.connect(_close_detail)
	close.pressed.connect(_play_click)
	text_box.add_child(close)
	box.add_child(text_box)

func _close_detail() -> void:
	if _detail != null:
		_detail.queue_free()
		_detail = null

func _refresh_slot_seen(card_id: String) -> void:
	var slot := _slots.get(card_id) as Control
	if slot == null:
		return
	slot.set_meta("is_new", false)
	var badge := slot.get_node_or_null("NewBadge")
	if badge != null:
		slot.remove_child(badge)
		badge.queue_free()

# ---- navigation ---------------------------------------------------------------------

func _on_back() -> void:
	if str(Game.collection_return) == "levels":
		Game.collection_return = "menu"
		get_tree().change_scene_to_file(LEVEL_SELECT_SCENE)
	else:
		Game.go_to_menu()

func _play_click() -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio != null:
		audio.play_ui_click()
