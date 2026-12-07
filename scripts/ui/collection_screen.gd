class_name CollectionScreen
extends Control

# Hero Card Collection: one slot per Level that defines a hero_card, in Level order.
# Earned slots show the card face (HeroCardArt) in a frame, with a "New" seal until seen;
# locked slots show a silhouette (or the card back) with the Level and its current stars,
# and a padlock when the Level itself is still locked. Tapping an earned card opens it big
# with name and lore and marks it seen. Spec: docs/spec-hero-cards.md.

const BACK_ICON_ART := "res://assets/ui/kit/v2/icon_back.png" # fallback when the pack art is missing
const ART_DIR := "res://assets/ui/collection/" # Fantasy Collection UI pack (no baked-in text is used)
const BACK_PACK_ART := ART_DIR + "button_back.png"
const TITLE_PLAQUE_ART := ART_DIR + "title_plaque_empty.png" # 1074x230
const TITLE_PLAQUE_SIZE := Vector2(1074.0, 230.0)
const POPUP_ART := ART_DIR + "detail_popup_frame.png"
const BOARD_ART := ART_DIR + "description_board.png" # 1538x884
const BOARD_SIZE := Vector2(1538.0, 884.0)
const LOCKED_BORDER_ART := ART_DIR + "generated/card_frame_locked_border.png" # border of card_frame_locked only
const LOCK_ART := ART_DIR + "generated/card_lock.png" # its padlock only (same 384x592 canvas)
const STAR_FILLED_ART := ART_DIR + "star_filled.png"
const STAR_OUTLINE_ART := ART_DIR + "star_outline.png"
# Card frames: native size and the opening (where backdrop + face go) in native px. The standard frame
# decides the scale of every variant, so the selected one (a little smaller) is simply centred.
const FRAME_SPECS := {
	"standard": {"file": "card_frame_standard", "size": Vector2(384.0, 594.0), "inner": Rect2(35.0, 38.0, 314.0, 520.0)},
	"selected": {"file": "card_frame_selected", "size": Vector2(378.0, 580.0), "inner": Rect2(32.0, 31.0, 314.0, 520.0)},
	"padlock": {"file": "card_frame_locked", "size": Vector2(384.0, 592.0), "inner": Rect2(26.0, 25.0, 325.0, 536.0)},
}
# detail_popup_frame (1670x1028) regions in native px. The red X is part of the art: only a hit area goes over it.
const POPUP_SIZE := Vector2(1670.0, 1028.0)
const POPUP_OPEN_ART := ART_DIR + "generated/detail_popup_frame_open.png" # same art, card opening transparent (tools/make_collection_popup_open.gd)
const POPUP_CARD := Rect2(98.0, 100.0, 534.0, 855.0) # the purple opening (+3 px tucked under the edge)
const POPUP_NAME := Rect2(880.0, 234.0, 450.0, 77.0)
const POPUP_LORE := Rect2(790.0, 425.0, 720.0, 320.0) # between the two divider lines, as wide as the dark panel
const POPUP_CLOSE_PLAQUE := Rect2(870.0, 853.0, 468.0, 91.0)
const POPUP_X := Rect2(1452.0, 5.0, 190.0, 190.0)
# description_board slices in source px (x0, x1, fixed): leafy corners and the central gem/diamonds stay native.
const BOARD_SLICES := [[0, 340, true], [340, 640, false], [640, 890, true], [890, 1160, false], [1160, 1538, true]]
const BOARD_TEXT := Rect2(0.07, 0.17, 0.86, 0.66) # lore area inside description_board, as fractions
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
	icon.texture = UiHelpers.hires_texture(BACK_PACK_ART)
	if icon.texture == null:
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
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", UiHelpers.TEXT_PRIMARY)
	var plaque_texture := UiHelpers.hires_texture(TITLE_PLAQUE_ART)
	if plaque_texture != null:
		# Plaque at its native aspect (leaves and gem never stretched); the localized Label sits on top.
		var plaque_h := _header_height() - 4.0
		var plaque_size := Vector2(plaque_h * TITLE_PLAQUE_SIZE.x / TITLE_PLAQUE_SIZE.y, plaque_h)
		var holder := Control.new()
		holder.name = "TitlePlaque"
		holder.custom_minimum_size = plaque_size
		holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var plaque := TextureRect.new()
		plaque.texture = plaque_texture
		plaque.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		plaque.stretch_mode = TextureRect.STRETCH_SCALE
		plaque.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		plaque.set_anchors_preset(Control.PRESET_FULL_RECT)
		plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(plaque)
		title.set_anchors_preset(Control.PRESET_FULL_RECT)
		title.offset_left = plaque_size.x * 0.2
		title.offset_right = -plaque_size.x * 0.2
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(title)
		row.add_child(holder)
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(spacer)
	else:
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	# A Level that is still locked gets the padlock frame (the padlock is part of its art); a reachable
	# card not won yet keeps the standard frame with the dark silhouette, Level and stars.
	var visual := make_card_visual(card, slot_size, state != "earned", "padlock" if state == "level_locked" else "standard")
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
		var lock: Control
		if UiHelpers.hires_texture(ART_DIR + "card_frame_locked.png") != null:
			# The padlock is painted in the locked frame: an empty marker keeps the node for state checks.
			lock = Control.new()
			lock.set_meta("painted_by_frame", true)
		else:
			var lock_label := UiHelpers.symbol_label("🔒", clampi(int(slot_size.x * 0.34), 14, 28))
			lock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lock = lock_label
		lock.name = "LockMark"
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
		var star_filled := UiHelpers.hires_texture(STAR_FILLED_ART)
		var star_outline := UiHelpers.hires_texture(STAR_OUTLINE_ART)
		if star_filled != null and star_outline != null:
			var row := HBoxContainer.new()
			row.name = "StarsRow"
			row.set_meta("stars", stars)
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", 1)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var star_px := float(font_size + 4)
			for i in 3:
				var star := TextureRect.new()
				star.name = "Star%d" % i
				star.set_meta("filled", i < stars)
				star.texture = star_filled if i < stars else star_outline
				star.custom_minimum_size = Vector2(star_px, star_px)
				star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				star.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				star.mouse_filter = Control.MOUSE_FILTER_IGNORE
				row.add_child(star)
			caption.add_child(row)
		else:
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

# Card visual from the Fantasy Collection UI frames. The painted frames have an opaque purple opening,
# so the order is frame -> backdrop -> face (face cover-fitted and clipped inside the opening).
# `variant`: "standard" (earned / reachable), "selected" (highlight), "padlock" (Level still locked:
# silhouette and padlock are painted in the frame) or "bare" (no frame: the popup's purple panel is the frame).
# `locked` darkens the face into a silhouette (or uses the card back). Falls back to the coded
# gold border when the frame PNG is missing.
static func make_card_visual(card: Dictionary, card_size: Vector2, locked: bool, variant: String = "standard") -> Control:
	var spec: Dictionary = FRAME_SPECS.get(variant, FRAME_SPECS["standard"])
	var frame_texture: Texture2D = null
	if variant != "bare":
		frame_texture = UiHelpers.hires_texture(ART_DIR + str(spec["file"]) + ".png")
		if frame_texture == null:
			return _make_card_visual_coded(card, card_size, locked)
	var root := Control.new()
	root.name = "CardVisual"
	root.custom_minimum_size = card_size
	root.size = card_size
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_meta("variant", variant)
	var inner := Rect2(Vector2.ZERO, card_size)
	var frame_pos := Vector2.ZERO
	var frame_size := card_size
	# "padlock": the border and the padlock are separate overlays (tools/make_collection_locked_parts.gd)
	# drawn over the card's OWN dark silhouette; only without them does the whole painted frame go first.
	var border_texture: Texture2D = null
	var lock_texture: Texture2D = null
	if variant == "padlock":
		border_texture = UiHelpers.hires_texture(LOCKED_BORDER_ART)
		lock_texture = UiHelpers.hires_texture(LOCK_ART)
	var overlays := border_texture != null and lock_texture != null
	if variant != "bare":
		var standard_size: Vector2 = FRAME_SPECS["standard"]["size"]
		var fit := minf(card_size.x / standard_size.x, card_size.y / standard_size.y)
		frame_size = (spec["size"] as Vector2) * fit
		frame_pos = (card_size - frame_size) * 0.5
		if not overlays:
			root.add_child(_frame_rect(frame_texture, frame_pos, frame_size, "Frame"))
		var opening: Rect2 = spec["inner"]
		inner = Rect2(frame_pos + opening.position * fit, opening.size * fit)
	if variant == "padlock" and not overlays:
		root.set_meta("is_placeholder", true)
		root.set_meta("uses_back", false)
		return root

	var backdrop := Panel.new()
	backdrop.name = "Backdrop"
	backdrop.position = inner.position
	backdrop.size = inner.size
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back_style := StyleBoxFlat.new()
	var palette_index := absi(str(card["id"]).hash()) % BACKDROP_COLORS.size()
	back_style.bg_color = Color("#1c1a22") if locked else BACKDROP_COLORS[palette_index]
	back_style.set_corner_radius_all(clampi(int(inner.size.x * 0.05), 2, 10))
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
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED # fills the whole opening, placeholder or final art
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face.position = inner.position
	face.size = inner.size
	face.clip_contents = true
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if locked and not use_back:
		face.modulate = Color(0.04, 0.04, 0.07, 1.0) # silhouette
	root.add_child(face)
	if overlays:
		root.add_child(_frame_rect(border_texture, frame_pos, frame_size, "Frame"))
		root.add_child(_frame_rect(lock_texture, frame_pos, frame_size, "LockArt"))
	root.set_meta("is_placeholder", placeholder)
	root.set_meta("uses_back", use_back)
	return root

static func _frame_rect(texture: Texture2D, pos: Vector2, rect_size: Vector2, node_name: String) -> TextureRect:
	var frame := TextureRect.new()
	frame.name = node_name
	frame.texture = texture
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	frame.position = pos
	frame.size = rect_size
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return frame

# Fallback when the pack frames are missing: painted backdrop + face + coded gold border.
static func _make_card_visual_coded(card: Dictionary, card_size: Vector2, locked: bool) -> Control:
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
	if str(slot.get_meta("state", "")) == "earned":
		_apply_selected_frame(slot)
	var glow := Panel.new()
	glow.name = "HighlightGlow"
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1.0, 0.9, 0.5, 0.18)
	style.border_color = Color("#fff3b0")
	var selected_art := slot.get_node_or_null("CardVisual") != null and str(slot.get_node("CardVisual").get_meta("variant", "")) == "selected"
	style.set_border_width_all(0 if selected_art else 3) # the selected frame already paints the glowing edge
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

# Swaps the slot's card visual for the same card in the "selected" frame (same size, same slot).
func _apply_selected_frame(slot: Control) -> void:
	var old := slot.get_node_or_null("CardVisual")
	if old == null:
		return
	var card := {}
	for entry in cards:
		if str(entry["id"]) == str(slot.get_meta("card_id", "")):
			card = entry
	if card.is_empty() or UiHelpers.hires_texture(ART_DIR + "card_frame_selected.png") == null:
		return
	var fresh := make_card_visual(card, slot.size, false, "selected")
	slot.add_child(fresh)
	slot.move_child(fresh, old.get_index())
	slot.remove_child(old)
	old.queue_free()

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

	var popup_art := UiHelpers.hires_texture(POPUP_ART)
	if popup_art != null and landscape:
		_build_popup_landscape(card, popup_art, view)
		return
	if popup_art != null and UiHelpers.hires_texture(BOARD_ART) != null and UiHelpers.hires_texture(TITLE_PLAQUE_ART) != null:
		_build_popup_portrait(card, view)
		return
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

# ---- detail popup (Fantasy Collection UI) ---------------------------------------------

static func _scaled(rect: Rect2, factor: float) -> Rect2:
	return Rect2(rect.position * factor, rect.size * factor)

# Largest font size in [min_size, start] at which the Label's text fits `rect_size` (wrapped when autowrap is on).
static func _fit_font_size(label: Label, rect_size: Vector2, start: int, min_size: int) -> void:
	var font := label.get_theme_font("font")
	var wrap := label.autowrap_mode != TextServer.AUTOWRAP_OFF
	var chosen := min_size
	for font_size in range(start, min_size - 1, -1):
		var measured := font.get_multiline_string_size(label.text, label.horizontal_alignment, rect_size.x if wrap else -1.0, font_size)
		if measured.x <= rect_size.x + 0.5 and measured.y * 1.12 <= rect_size.y:
			chosen = font_size
			break
	label.add_theme_font_size_override("font_size", chosen)

func _popup_name_label(id: String) -> Label:
	var name_label := Label.new()
	name_label.name = "DetailName"
	name_label.text = _card_name(id)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.add_theme_color_override("font_color", UiHelpers.GOLD)
	UiHelpers.add_text_shadow(name_label)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return name_label

func _popup_lore_label(id: String, align: int) -> Label:
	var lore_label := Label.new()
	lore_label.name = "DetailLore"
	lore_label.text = _card_lore(id)
	lore_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lore_label.horizontal_alignment = align
	lore_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lore_label.add_theme_color_override("font_color", UiHelpers.TEXT_PRIMARY)
	UiHelpers.add_text_shadow(lore_label, 3)
	lore_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lore_label

func _popup_close_button(button_size: Vector2, font_size: int) -> Button:
	var close := Button.new()
	close.name = "DetailClose"
	close.text = Localizer.t("close")
	close.custom_minimum_size = button_size
	close.size = button_size
	for style_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		close.add_theme_stylebox_override(style_name, StyleBoxEmpty.new())
	close.add_theme_font_size_override("font_size", font_size)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		close.add_theme_color_override(color_name, Color("#f6e3b4"))
	close.pressed.connect(_close_detail)
	close.pressed.connect(_play_click)
	return close

# Landscape: the whole popup is the painted frame; card, name, lore and button go on its regions.
func _build_popup_landscape(card: Dictionary, popup_art: Texture2D, view: Vector2) -> void:
	var id := str(card["id"])
	var factor := minf((view.x - 8.0) / POPUP_SIZE.x, (view.y - 6.0) / POPUP_SIZE.y)
	var popup_size := POPUP_SIZE * factor
	var popup := Control.new()
	popup.name = "DetailBox"
	popup.position = ((view - popup_size) * 0.5).round()
	popup.size = popup_size
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.add_child(popup)
	# With the open-frame variant the card goes UNDER the frame (gem, vine and edge stay on top);
	# otherwise the card sits over the original frame's purple panel.
	var open_art := UiHelpers.hires_texture(POPUP_OPEN_ART)
	var art := TextureRect.new()
	art.name = "DetailFrame"
	art.texture = open_art if open_art != null else popup_art
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var card_rect := _scaled(POPUP_CARD, factor)
	var big := make_card_visual(card, card_rect.size, false, "bare")
	big.name = "DetailCard"
	big.position = card_rect.position
	if open_art != null:
		popup.add_child(big)
		popup.add_child(art)
	else:
		popup.add_child(art)
		popup.add_child(big)

	var name_rect := _scaled(POPUP_NAME, factor)
	var name_label := _popup_name_label(id)
	name_label.position = name_rect.position
	name_label.size = name_rect.size
	popup.add_child(name_label)
	_fit_font_size(name_label, name_rect.size, int(minf(20.0, name_rect.size.y * 0.8)), 9)

	var lore_rect := _scaled(POPUP_LORE, factor)
	var lore_label := _popup_lore_label(id, HORIZONTAL_ALIGNMENT_LEFT)
	lore_label.position = lore_rect.position
	lore_label.size = lore_rect.size
	popup.add_child(lore_label)
	_fit_font_size(lore_label, lore_rect.size, 13, 9)

	var plaque := _scaled(POPUP_CLOSE_PLAQUE, factor)
	var close_size := Vector2(maxf(plaque.size.x, 120.0), maxf(plaque.size.y, 44.0))
	var close := _popup_close_button(close_size, int(clampf(plaque.size.y * 0.6, 10.0, 16.0)))
	close.position = plaque.get_center() - close_size * 0.5
	popup.add_child(close)

	# The red X is painted in the frame: an invisible hit area (at least a touch target) closes the popup.
	var x_rect := _scaled(POPUP_X, factor)
	var x_size := Vector2.ONE * maxf(x_rect.size.x, 44.0)
	var x_button := Button.new()
	x_button.name = "DetailCloseIcon"
	x_button.tooltip_text = Localizer.t("close")
	x_button.custom_minimum_size = x_size
	x_button.size = x_size
	x_button.position = x_rect.get_center() - x_size * 0.5
	for style_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		x_button.add_theme_stylebox_override(style_name, StyleBoxEmpty.new())
	x_button.pressed.connect(_close_detail)
	x_button.pressed.connect(_play_click)
	popup.add_child(x_button)

# Portrait: the landscape popup is too wide for a phone held upright, so it is assembled from the same
# pack pieces stacked vertically: title plaque (name), framed card, description board (lore), plaque button.
func _build_popup_portrait(card: Dictionary, view: Vector2) -> void:
	var id := str(card["id"])
	var plaque_texture := UiHelpers.hires_texture(TITLE_PLAQUE_ART)
	var plaque_w := minf(view.x - 40.0, 264.0)
	var plaque_h := plaque_w * TITLE_PLAQUE_SIZE.y / TITLE_PLAQUE_SIZE.x
	var board_w := minf(view.x - 24.0, 336.0)
	var board_h := 104.0 # the lore is 2-4 lines: a low board (sliced: ornaments keep their native scale)
	var close_w := 210.0
	var close_h := maxf(44.0, close_w * TITLE_PLAQUE_SIZE.y / TITLE_PLAQUE_SIZE.x)
	var separation := 6.0
	var bottom_margin := 24.0 # keeps the Close button clear of the gesture bar
	var reserved := plaque_h + board_h + close_h + separation * 3.0 + bottom_margin + 8.0
	var card_h := maxf(minf((view.x - 32.0) * CARD_ASPECT, view.y - reserved), 120.0)
	var card_size := Vector2(card_h / CARD_ASPECT, card_h)

	var box := VBoxContainer.new()
	box.name = "DetailBox"
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_bottom = -bottom_margin
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", int(separation))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.add_child(box)

	var name_holder := _plaque_holder(plaque_texture, Vector2(plaque_w, plaque_h))
	box.add_child(name_holder)
	var name_label := _popup_name_label(id)
	name_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	name_label.offset_left = plaque_w * 0.2
	name_label.offset_right = -plaque_w * 0.2
	name_label.offset_top = plaque_h * 0.16 # below the gem that crowns the plaque
	name_holder.add_child(name_label)
	_fit_font_size(name_label, Vector2(plaque_w * 0.6, plaque_h * 0.8), int(minf(20.0, plaque_h * 0.5)), 9)

	var card_holder := CenterContainer.new()
	card_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_holder.custom_minimum_size = card_size
	var big := make_card_visual(card, card_size, false)
	big.name = "DetailCard"
	card_holder.add_child(big)
	box.add_child(card_holder)

	var board_holder := _plaque_holder(null, Vector2(board_w, board_h))
	board_holder.add_child(UiHelpers.sliced_bar(UiHelpers.hires_texture(BOARD_ART), Vector2(board_w, board_h), BOARD_SLICES, "collection_board"))
	box.add_child(board_holder)
	var lore_rect := Rect2(Vector2(board_w, board_h) * BOARD_TEXT.position, Vector2(board_w, board_h) * BOARD_TEXT.size)
	var lore_label := _popup_lore_label(id, HORIZONTAL_ALIGNMENT_CENTER)
	lore_label.position = lore_rect.position
	lore_label.size = lore_rect.size
	board_holder.add_child(lore_label)
	_fit_font_size(lore_label, lore_rect.size, 13, 9)

	var close_holder := _plaque_holder(plaque_texture, Vector2(close_w, close_h))
	box.add_child(close_holder)
	var close := _popup_close_button(Vector2(close_w, close_h), 14)
	close.position = Vector2.ZERO
	for style_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		var shifted := StyleBoxEmpty.new()
		shifted.content_margin_top = close_h * 0.3 # text sits below the plaque's gem, never touching it
		close.add_theme_stylebox_override(style_name, shifted)
	close_holder.add_child(close)

# A fixed-size Control (centred in its parent box) with a painted texture at its native aspect behind it.
func _plaque_holder(texture: Texture2D, holder_size: Vector2) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = holder_size
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art := TextureRect.new()
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(art)
	return holder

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
	var audio := Audio
	if audio != null:
		audio.play_ui_click()
