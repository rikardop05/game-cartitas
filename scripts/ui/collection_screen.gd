class_name CollectionScreen
extends Control

const SafeArea := preload("res://scripts/ui/safe_area.gd")
const UiTypography := preload("res://scripts/ui/ui_typography.gd")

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
# The painted stone window of the plaque (fractions of its canvas): the title is centred there,
# not on the whole plaque, so the ornaments never push it onto the bottom rim.
const TITLE_PLAQUE_WINDOW := Rect2(0.17, 0.35, 0.66, 0.42)
const CLOSE_ART := ART_DIR + "button_close_icon_red.png" # 256x250
const BOARD_ART := ART_DIR + "description_board.png" # 1538x884
const BOARD_SIZE := Vector2(1538.0, 884.0)
const BACKGROUND_DIR := ART_DIR + "backgrounds/card_bg_%s.png" # card_bg_forest / arcane / kingdom (data field "bg")
const DETAIL_DIM := 0.95 # opacity of the black veil behind the detail view (was 0.78: the grid still showed through)
const HERO_HEIGHT := 0.90 # ink height as a share of the opening height (all heroes, unless width-limited)
const HERO_MAX_WIDTH := 0.96 # ink width never exceeds this share of the opening width
const HERO_BOTTOM := 0.03 # gap between the heroes' feet and the base of the opening (share of its height)
const LOCKED_BORDER_ART := ART_DIR + "generated/card_frame_locked_border.png" # border of card_frame_locked only
const LOCK_ART := ART_DIR + "generated/card_lock.png" # its padlock only (same 384x592 canvas)
const STAR_FILLED_ART := ART_DIR + "star_filled.png"
const STAR_OUTLINE_ART := ART_DIR + "star_outline.png"
# Card frames: native size and the opening (where backdrop + face go) in native px. The standard frame
# decides the scale of every variant, so the selected one (a little smaller) is simply centred.
const FRAME_SPECS := {
	"standard": {"file": "card_frame_standard", "size": Vector2(384.0, 594.0), "inner": Rect2(30.0, 30.0, 325.0, 533.0)},
	"selected": {"file": "card_frame_selected", "size": Vector2(378.0, 580.0), "inner": Rect2(25.0, 25.0, 327.0, 527.0)},
	"padlock": {"file": "card_frame_locked", "size": Vector2(384.0, 592.0), "inner": Rect2(26.0, 25.0, 325.0, 536.0)},
}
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
# 30 Hero Cards are shown in pages of 15 (same 5x3 / 3x5 grid and card size). The second page only
# exists while Levels 16-30 define Hero Cards. Lateral arrows sit in the side margins so they never
# shrink or cover the grid, and work with touch, keyboard and gamepad focus.
const PAGE_SIZE := 15
const PAGE_ARROW_SIZE := 44.0
const PAGE_ARROW_RESERVE := 50.0   # arrow (44) + air on each side when pages exist
const PAGE_EDGE_MARGIN := 4.0

var cards: Array[Dictionary] = [] # [{"level": "1", "id", "hero", "art"}], Level order
var _slots := {} # card id -> slot Control
var _scroll: ScrollContainer
var _grid_holder: CenterContainer
var _counter: Label
var _detail: Control
var _highlight_pending := ""
var _last_layout_size := Vector2.ZERO
var _page := 0
var _prev_button: Button
var _next_button: Button
var _page_indicator: Label

func _ready() -> void:
	theme = UiHelpers.warm_theme()
	cards = _load_cards()
	_highlight_pending = str(Game.collection_highlight)
	Game.collection_highlight = ""
	if _highlight_pending != "":
		_page = _page_for_card(_highlight_pending)
	_build_scene()
	resized.connect(_on_resized)
	call_deferred("_rebuild_grid")
	# Earned final art whose reveal never played (skipped win, migrated save): show it here once.
	call_deferred("_show_pending_final_art")

func _show_pending_final_art() -> void:
	FinalArtReveal.show_pending(self, Game)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _detail != null:
			_close_detail()
		else:
			_on_back()

# W1.2: the Android back follows the same rule as Esc (quit_on_go_back is off).
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if FinalArtReveal.route_back(self):
			return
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
	# W2.5: the grid scrolls inside the safe area (camera cutout).
	var safe := SafeArea.insets(get_viewport())
	_scroll.offset_left = safe.position.x
	_scroll.offset_top = safe.position.y
	_scroll.offset_right = -safe.size.x
	_scroll.offset_bottom = -safe.size.y
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_grid_holder = CenterContainer.new()
	_grid_holder.name = "GridHolder"
	_grid_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_grid_holder)
	_build_header()
	_build_page_controls()

func _header_height() -> float:
	return 44.0 if _landscape() else 50.0

func _build_header() -> void:
	var header := PanelContainer.new()
	header.name = "CollectionHeader"
	header.set_anchors_preset(Control.PRESET_TOP_WIDE)
	# W2.5: the band reaches the top edge; its Back and title start below / beside the cutout.
	var safe := SafeArea.insets(get_viewport())
	header.offset_bottom = safe.position.y + _header_height()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.12, 0.10, 0.84)
	style.border_color = Color("#c49a55", 0.8)
	style.border_width_bottom = 2
	style.content_margin_left = safe.position.x
	style.content_margin_top = safe.position.y
	style.content_margin_right = safe.size.x
	header.add_theme_stylebox_override("panel", style)
	add_child(header)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6 if not _landscape() else 9)
	header.add_child(row)
	var final_rules := FinalArtReveal.final_art_rules()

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
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", UiHelpers.TEXT_PRIMARY)
	var plaque_texture := UiHelpers.hires_texture(TITLE_PLAQUE_ART)
	if plaque_texture != null:
		# Plaque at its native aspect (leaves and gem never stretched); the localized Label sits on top.
		var plaque_h := _header_height() - 4.0
		if not _landscape() and not final_rules.is_empty():
			# Portrait: room for the final-art thumbnails beside the counter.
			plaque_h -= 14.0 if final_rules.size() > 1 else 10.0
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
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(title)
		row.add_child(holder)
		# The game font, fitted and optically centred in the painted window (the Label's own
		# line box is asymmetric, which used to drop the text towards the bottom rim).
		var window := Rect2(plaque_size * TITLE_PLAQUE_WINDOW.position, plaque_size * TITLE_PLAQUE_WINDOW.size)
		UiTypography.fit_label(title, window, UiTypography.Role.TITLE, 18, UiTypography.role_floor(UiTypography.Role.TITLE))
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(spacer)
	else:
		UiTypography.apply_role(title, UiTypography.Role.TITLE, 18)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(title)

	for i in final_rules.size():
		var final_entry := _make_final_art_entry(i)
		if final_entry != null:
			row.add_child(final_entry)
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

# ---- final art ----------------------------------------------------------------------
# Each reward in data/rewards.json (id, medals_required, art) gets a 16:9 entry in the header:
# final_art_1 (15 medals) and final_art_2 (30). Locked: the art darkened with "Medalhas N/required";
# unlocked (medal total reached, see ProgressManager.final_art_earned; the reveal animation does not
# have to have played): the thumbnail opens the whole picture full screen (tap / Esc / back / close
# button to leave). A missing art file shows the code placeholder (art 1 darkened + number badge).
# A pending reveal plays when the Collection opens (FinalArtReveal.show_pending).

const FINAL_ART_THUMB := Vector2(76.0, 42.75)

static func final_art_rules() -> Array[Dictionary]:
	return FinalArtReveal.final_art_rules()

static func final_art_rule() -> Dictionary:
	var rules := FinalArtReveal.final_art_rules()
	return rules[0] if not rules.is_empty() else {}

func final_art_unlocked(rule: Dictionary = {}) -> bool:
	if rule.is_empty():
		rule = final_art_rule()
	return not rule.is_empty() and Game.progress.final_art_earned(rule, LevelLoader.hero_cards_by_level().size())

func _make_final_art_entry(rule_index: int = 0) -> Control:
	var rules := FinalArtReveal.final_art_rules()
	if rule_index < 0 or rule_index >= rules.size():
		return null
	var rule: Dictionary = rules[rule_index]
	var art_id := str(rule.get("id", ""))
	var unlocked := final_art_unlocked(rule)
	var required := int(rule.get("medals_required", LevelLoader.hero_cards_by_level().size()))
	var placeholder := FinalArtReveal.art_is_placeholder(rule)
	var texture := FinalArtReveal.art_texture(rule)
	var compact := rules.size() > 1
	var thumb_h := (38.0 if _landscape() else 30.0) if compact else (38.0 if _landscape() else 36.0)
	var thumb := Vector2(thumb_h * float(texture.get_width()) / float(texture.get_height()), thumb_h) if texture != null else FINAL_ART_THUMB
	var pad := Vector2(4.0, 4.0) if compact else Vector2(6.0, 6.0)
	var inset := pad * 0.5
	var btn := Button.new()
	btn.name = "FinalArtEntry" if rule_index == 0 else "FinalArtEntry%d" % (rule_index + 1)
	btn.set_meta("state", "unlocked" if unlocked else "locked")
	btn.set_meta("id", art_id)
	btn.set_meta("placeholder", placeholder)
	btn.custom_minimum_size = thumb + pad
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.focus_mode = Control.FOCUS_ALL
	for style_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		btn.add_theme_stylebox_override(style_name, StyleBoxEmpty.new())
	var frame := Panel.new()
	frame.name = "FinalArtFrame"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.04, 0.08, 1.0)
	style.set_border_width_all(2)
	style.border_color = UiHelpers.GOLD if unlocked else Color("#7a7068")
	style.set_corner_radius_all(3)
	frame.add_theme_stylebox_override("panel", style)
	btn.add_child(frame)
	var art := TextureRect.new()
	art.name = "FinalArtThumb"
	art.texture = texture
	if unlocked and texture != null and not placeholder:
		# A thumbnail of the whole picture is unreadable at this size: show the centre (the knight with the
		# banner and the heroes around her) so it is recognised. The full picture opens on tap.
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		var tw := float(texture.get_width())
		var th := float(texture.get_height())
		var crop_w := tw * 0.30
		var crop_h := minf(crop_w / (thumb.x / thumb.y), th)
		atlas.region = Rect2(tw * 0.5 - crop_w * 0.5, th * 0.30 - crop_h * 0.5 + th * 0.05, crop_w, crop_h)
		art.texture = atlas
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.position = inset
	art.size = thumb
	if placeholder:
		art.modulate = FinalArtReveal.PLACEHOLDER_TINT
	btn.add_child(art)
	if not unlocked:
		# Locked: a flat dark veil over the picture (the same idea as the locked Hero Cards). Darkening the
		# texture itself (modulate) showed dither/mosaic noise on the device.
		var veil := ColorRect.new()
		veil.name = "FinalArtVeil"
		veil.color = Color(0.05, 0.04, 0.09, 0.50 if placeholder else 0.86)
		veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		veil.position = inset
		veil.size = thumb
		btn.add_child(veil)
	if placeholder:
		_add_final_art_placeholder_badge(btn, thumb, inset, rule, unlocked)
	if unlocked:
		btn.tooltip_text = Localizer.t("final_art_name")
		btn.pressed.connect(_open_final_art.bind(rule))
		btn.pressed.connect(_play_click)
	else:
		btn.tooltip_text = Localizer.t("collection_locked")
		var label := Label.new()
		label.name = "FinalArtProgress"
		label.text = Localizer.t("final_art_progress") % [Game.progress.medal_count(), required]
		label.set_meta("text_one_line", label.text)
		label.text = label.text.replace(" ", "\n")   # "Medalhas / 7/15": two short lines fit the thumbnail
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		# Two lines must fit the tile: size the type from its height (line height ~1.3 x size, plus margin).
		var font_px := clampi(int(floorf((thumb.y - 6.0) / 2.9)), 6, 9)
		label.add_theme_font_size_override("font_size", font_px)
		label.add_theme_constant_override("line_spacing", -2)
		label.clip_text = true
		label.add_theme_color_override("font_color", UiHelpers.GOLD)
		label.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.1, 0.95))
		label.add_theme_constant_override("outline_size", 3)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.position = inset
		label.size = thumb
		btn.add_child(label)
	return btn

func _add_final_art_placeholder_badge(btn: Button, thumb: Vector2, inset: Vector2, rule: Dictionary, unlocked: bool) -> void:
	var badge := Label.new()
	badge.name = "FinalArtPlaceholderBadge"
	badge.text = FinalArtReveal.art_badge_text(rule)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_color_override("font_color", UiHelpers.GOLD)
	badge.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.1, 0.95))
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if unlocked:
		badge.position = inset
		badge.size = thumb
		badge.add_theme_font_size_override("font_size", maxi(12, int(thumb.y * 0.62)))
		badge.add_theme_constant_override("outline_size", 4)
	else:
		var badge_px := clampf(thumb.y * 0.36, 10.0, 14.0)
		badge.position = Vector2(inset.x + thumb.x - badge_px - 1.0, inset.y)
		badge.size = Vector2(badge_px, badge_px)
		badge.add_theme_font_size_override("font_size", int(badge_px * 0.78))
		badge.add_theme_constant_override("outline_size", 3)
	btn.add_child(badge)

func _open_final_art(rule: Dictionary) -> void:
	if _detail != null:
		return
	var view := get_viewport_rect().size
	var root := Control.new()
	root.name = "FinalArtView"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.z_index = 50
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.05, DETAIL_DIM)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	var placeholder := FinalArtReveal.art_is_placeholder(rule)
	var texture := FinalArtReveal.art_texture(rule)
	var aspect := float(texture.get_width()) / float(texture.get_height()) if texture != null else 16.0 / 9.0
	var margin := 10.0
	var close_px := 36.0
	var w := minf(view.x - 2.0 * margin, (view.y - 2.0 * margin - (0.0 if view.x >= view.y else 0.0)) * aspect)
	var pic := Vector2(w, w / aspect)
	var art := TextureRect.new()
	art.name = "FinalArtFull"
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.position = (view - pic) * 0.5
	art.size = pic
	if placeholder:
		art.modulate = FinalArtReveal.PLACEHOLDER_TINT
	root.add_child(art)
	var line := Panel.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.set_border_width_all(3)
	style.border_color = UiHelpers.GOLD
	line.add_theme_stylebox_override("panel", style)
	line.position = art.position - Vector2(3, 3)
	line.size = pic + Vector2(6, 6)
	root.add_child(line)
	if placeholder:
		var badge := Label.new()
		badge.name = "FinalArtPlaceholderBadge"
		badge.text = FinalArtReveal.art_badge_text(rule)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_theme_font_size_override("font_size", maxi(36, int(pic.y * 0.38)))
		badge.add_theme_color_override("font_color", UiHelpers.GOLD)
		badge.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.1, 0.95))
		badge.add_theme_constant_override("outline_size", 6)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.position = art.position
		badge.size = pic
		root.add_child(badge)
	root.gui_input.connect(func(event: InputEvent):
		if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
			_close_detail())
	var close := _popup_close_button(close_px)
	close.position = Vector2(view.x - margin - close_px, margin)
	root.add_child(close)
	add_child(root)
	_detail = root

func _refresh_counter() -> void:
	if _counter != null:
		_counter.text = Localizer.t("collection_count") % [earned_count(), cards.size()]
		# With the final-art entries in the header, their own cards carry the progress ("Medalhas 7/15",
		# "Medalhas 7/30"): a second card count beside them would repeat (locked) or contradict (unlocked).
		_counter.visible = FinalArtReveal.final_art_rules().is_empty()

# ---- pagination ---------------------------------------------------------------------

func page_count() -> int:
	return maxi(1, ceili(float(cards.size()) / float(PAGE_SIZE)))

func current_page() -> int:
	return _page

func _page_for_card(card_id: String) -> int:
	for i in cards.size():
		if str(cards[i]["id"]) == card_id:
			return i / PAGE_SIZE
	return 0

func _page_cards() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var start := _page * PAGE_SIZE
	var end := mini(start + PAGE_SIZE, cards.size())
	for i in range(start, end):
		out.append(cards[i])
	return out

func go_to_page(page: int) -> void:
	var target := clampi(page, 0, page_count() - 1)
	if target == _page:
		return
	_page = target
	_play_click()
	_rebuild_grid()

func _on_page_arrow(delta: int) -> void:
	if _detail != null:
		return
	go_to_page(_page + delta)

func _build_page_controls() -> void:
	_prev_button = _make_page_arrow("PagePrevButton", -1, "collection_prev_page", "Página anterior", "Previous page")
	_next_button = _make_page_arrow("PageNextButton", 1, "collection_next_page", "Próxima página", "Next page")
	_page_indicator = Label.new()
	_page_indicator.name = "PageIndicator"
	_page_indicator.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page_indicator.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiTypography.apply_role(_page_indicator, UiTypography.Role.RIM_HINT, 11)
	_page_indicator.add_theme_color_override("font_color", UiHelpers.TEXT_MUTED)
	_page_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page_indicator)
	_update_page_controls()

func _make_page_arrow(node_name: String, delta: int, tip_key: String, tip_pt: String, tip_en: String) -> Button:
	# The map's back arrow icon, mirrored for "next": no new art is needed and both arrows keep
	# the same painted style.
	var arrow := Button.new()
	arrow.name = node_name
	arrow.tooltip_text = _text_with_fallback(tip_key, tip_pt, tip_en)
	arrow.custom_minimum_size = Vector2(PAGE_ARROW_SIZE, PAGE_ARROW_SIZE)
	arrow.size = arrow.custom_minimum_size
	arrow.focus_mode = Control.FOCUS_ALL
	arrow.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		arrow.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var icon := TextureRect.new()
	icon.name = "ArrowIcon"
	icon.texture = UiHelpers.hires_texture(BACK_ICON_ART)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.flip_h = delta > 0
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	arrow.add_child(icon)
	arrow.mouse_entered.connect(func():
		if not arrow.disabled:
			icon.modulate = Color(1.16, 1.1, 0.92))
	arrow.mouse_exited.connect(func():
		if not arrow.disabled:
			icon.modulate = Color.WHITE)
	arrow.button_down.connect(func():
		if not arrow.disabled:
			icon.modulate = Color(0.78, 0.72, 0.6))
	arrow.button_up.connect(func():
		if not arrow.disabled:
			icon.modulate = Color.WHITE)
	arrow.focus_entered.connect(func(): icon.modulate = Color(1.2, 1.14, 0.95))
	arrow.focus_exited.connect(func():
		if not arrow.disabled:
			icon.modulate = Color.WHITE)
	arrow.pressed.connect(_on_page_arrow.bind(delta))
	arrow.pressed.connect(_play_click)
	add_child(arrow)
	return arrow

func _dim_page_arrow(button: Button, dimmed: bool) -> void:
	if button == null:
		return
	var icon := button.get_node_or_null("ArrowIcon") as TextureRect
	if icon != null:
		icon.modulate = Color(1, 1, 1, 0.4) if dimmed else Color.WHITE

func _update_page_controls() -> void:
	var multi := page_count() > 1
	for control in [_prev_button, _next_button, _page_indicator]:
		if control != null:
			control.visible = multi
	if not multi:
		return
	var has_prev := _page > 0
	var has_next := _page < page_count() - 1
	_prev_button.disabled = not has_prev
	_next_button.disabled = not has_next
	_prev_button.focus_mode = Control.FOCUS_ALL if has_prev else Control.FOCUS_NONE
	_next_button.focus_mode = Control.FOCUS_ALL if has_next else Control.FOCUS_NONE
	_dim_page_arrow(_prev_button, not has_prev)
	_dim_page_arrow(_next_button, not has_next)
	var key := "collection_page"
	var text := Localizer.t(key)
	var fmt := text if text != key else "%d/%d"
	_page_indicator.text = fmt % [_page + 1, page_count()]
	_layout_page_controls()

func _layout_page_controls() -> void:
	if _prev_button == null or _next_button == null or _page_indicator == null:
		return
	var view := get_viewport_rect().size
	var safe := SafeArea.insets(get_viewport())
	var top := safe.position.y + _header_height()
	var content_h := view.y - safe.position.y - safe.size.y - _header_height()
	var y := top + maxf(0.0, (content_h - PAGE_ARROW_SIZE) * 0.5)
	var left_x := safe.position.x + PAGE_EDGE_MARGIN
	var right_x := view.x - safe.size.x - PAGE_EDGE_MARGIN - PAGE_ARROW_SIZE
	_prev_button.position = Vector2(left_x, y)
	_next_button.position = Vector2(right_x, y)
	_page_indicator.position = Vector2(right_x, y + PAGE_ARROW_SIZE + 4.0)
	_page_indicator.size = Vector2(PAGE_ARROW_SIZE, 16.0)

func _text_with_fallback(key: String, pt: String, en: String) -> String:
	var text := Localizer.t(key)
	if text != key:
		return text
	return pt if Localizer.current == "pt" else en

# ---- grid ---------------------------------------------------------------------------

func _on_resized() -> void:
	if size != _last_layout_size:
		_rebuild_grid()

# Slot size: fit the whole grid on screen when the cards stay at least MIN_SLOT_WIDTH wide
# (touch target); otherwise keep that width and let the view scroll. `reserve_side` keeps the page
# arrows in their own side columns without covering cards.
func slot_size_for(view: Vector2, grid: Vector2i, gap: float, reserve_side: float = 0.0) -> Vector2:
	var avail := Vector2(view.x - MARGIN * 2.0 - reserve_side * 2.0, view.y - _header_height() - MARGIN * 2.0)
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
	_page = clampi(_page, 0, page_count() - 1)
	for child in _grid_holder.get_children():
		_grid_holder.remove_child(child)
		child.queue_free()
	_slots.clear()
	var landscape := _landscape()
	var grid_size := LANDSCAPE_GRID if landscape else PORTRAIT_GRID
	var gap := 6.0 if landscape else 8.0
	var view := get_viewport_rect().size
	var reserve := PAGE_ARROW_RESERVE if page_count() > 1 else 0.0
	var slot_size := slot_size_for(view, grid_size, gap, reserve)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_top", int(_header_height() + MARGIN))
	margin.add_theme_constant_override("margin_bottom", int(MARGIN))
	margin.add_theme_constant_override("margin_left", int(MARGIN))
	margin.add_theme_constant_override("margin_right", int(MARGIN))
	_grid_holder.add_child(margin)
	var grid := GridContainer.new()
	grid.name = "CollectionGrid"
	grid.columns = grid_size.x
	grid.set_meta("page", _page)
	grid.add_theme_constant_override("h_separation", int(gap))
	grid.add_theme_constant_override("v_separation", int(gap))
	margin.add_child(grid)
	for card in _page_cards():
		var slot := _make_slot(card, slot_size)
		grid.add_child(slot)
		_slots[str(card["id"])] = slot
	_refresh_counter()
	_update_page_controls()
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
	# standard / selected: the generated "_open" frame (opening transparent) goes ON TOP of background and hero.
	var open_texture: Texture2D = null
	if variant == "standard" or variant == "selected":
		open_texture = UiHelpers.hires_texture(ART_DIR + "generated/" + str(spec["file"]) + "_open.png")
	if variant != "bare":
		var standard_size: Vector2 = FRAME_SPECS["standard"]["size"]
		var fit := minf(card_size.x / standard_size.x, card_size.y / standard_size.y)
		frame_size = (spec["size"] as Vector2) * fit
		frame_pos = (card_size - frame_size) * 0.5
		if not overlays and open_texture == null:
			root.add_child(_frame_rect(frame_texture, frame_pos, frame_size, "Frame"))
		var opening: Rect2 = spec["inner"]
		inner = Rect2(frame_pos + opening.position * fit, opening.size * fit)
	if variant == "padlock" and not overlays:
		root.set_meta("is_placeholder", true)
		root.set_meta("uses_back", false)
		return root

	# Background: the card's themed picture (data field "bg") cover-fitted in the opening, else the painted
	# palette panel. Locked cards keep the dark panel so only their silhouette shows.
	var bg_texture: Texture2D = null
	if not locked and str(card.get("bg", "")) != "":
		bg_texture = UiHelpers.hires_texture(BACKGROUND_DIR % str(card["bg"]))
	if bg_texture != null:
		var bg := TextureRect.new()
		bg.name = "Backdrop"
		bg.texture = bg_texture
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		bg.position = inner.position
		bg.size = inner.size
		bg.clip_contents = true
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(bg)
	else:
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

	var texture: Texture2D = null
	var placeholder: bool
	var use_back := false
	if locked:
		# A locked card only draws a black silhouette: do not load the big lossless portrait for it.
		placeholder = not HeroCardArt.has_final_art(str(card["art"]))
		if placeholder:
			var back_texture := HeroCardArt.back_texture()
			if back_texture != null:
				texture = back_texture
				use_back = true
		if not use_back:
			texture = HeroCardArt.silhouette_texture(HeroCardArt.face_path(str(card["art"]), str(card["hero"])))
	if texture == null:
		# Unlocked cards (and a locked one without a silhouette) use the portrait itself.
		var resolved := HeroCardArt.resolve_face(str(card["art"]), str(card["hero"]))
		texture = resolved["texture"]
		placeholder = resolved["is_placeholder"]
	var face_clip := Control.new() # clips the hero to the opening
	face_clip.name = "FaceClip"
	face_clip.position = inner.position
	face_clip.size = inner.size
	face_clip.clip_contents = true
	face_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var face := TextureRect.new()
	face.name = "Face"
	face.texture = texture
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if use_back or texture == null:
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED # the card back fills the opening
		face.position = Vector2.ZERO
		face.size = inner.size
	else:
		# Every hero is scaled and centred by its painted pixels (alpha bounding box): the same relative
		# height, horizontal centre of the ink on the centre of the opening, feet near the base.
		face.stretch_mode = TextureRect.STRETCH_SCALE
		var ink := HeroCardArt.ink_rect(HeroCardArt.face_path(str(card["art"]), str(card["hero"])), texture)
		var texture_size := texture.get_size()
		var ink_px := ink.size * texture_size
		var k := minf(inner.size.y * HERO_HEIGHT / maxf(ink_px.y, 1.0), inner.size.x * HERO_MAX_WIDTH / maxf(ink_px.x, 1.0))
		var ink_target := ink_px * k
		var ink_pos := Vector2((inner.size.x - ink_target.x) * 0.5, inner.size.y * (1.0 - HERO_BOTTOM) - ink_target.y)
		face.size = texture_size * k
		face.position = ink_pos - ink.position * texture_size * k
	if locked and not use_back:
		face.modulate = Color(0.04, 0.04, 0.07, 1.0) # silhouette
	face_clip.add_child(face)
	root.add_child(face_clip)
	if open_texture != null:
		root.add_child(_frame_rect(open_texture, frame_pos, frame_size, "Frame"))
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
		var target_page := _page_for_card(card_id)
		if target_page != _page:
			_page = target_page
			_rebuild_grid()
			slot = _slots.get(card_id) as Control
	if slot == null or not is_instance_valid(slot):
		return
	_scroll.ensure_control_visible(slot)
	if str(slot.get_meta("state", "")) == "earned":
		_apply_selected_frame(slot)
	var glow := Panel.new()
	glow.name = "HighlightGlow"
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var visual := slot.get_node_or_null("CardVisual")
	var selected_art := visual != null and str(visual.get_meta("variant", "")) == "selected"
	var style: StyleBox
	if selected_art:
		# The selected frame paints its own glowing edge: no tint or halo over the hero (it washed it out).
		style = StyleBoxEmpty.new()
	else:
		var flat := StyleBoxFlat.new()
		flat.bg_color = Color(1.0, 0.9, 0.5, 0.18)
		flat.border_color = Color("#fff3b0")
		flat.set_border_width_all(3)
		flat.set_corner_radius_all(8)
		flat.shadow_color = Color(1.0, 0.85, 0.3, 0.7)
		flat.shadow_size = 8
		style = flat
	glow.add_theme_stylebox_override("panel", style)
	slot.add_child(glow)
	slot.set_meta("highlighted", true)
	# The pulse goes on the glow Panel, or on the frame alone when the selected art is used.
	var pulsed: CanvasItem = visual.get_node_or_null("Frame") if selected_art and visual.get_node_or_null("Frame") != null else glow
	pulsed.modulate.a = 0.0 if pulsed == glow else 1.0
	var low := 0.25 if pulsed == glow else 0.55
	var tween := pulsed.create_tween().set_loops(4)
	tween.tween_property(pulsed, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_SINE)
	tween.tween_property(pulsed, "modulate:a", low, 0.45).set_trans(Tween.TRANS_SINE)
	tween.finished.connect(func():
		if is_instance_valid(pulsed):
			pulsed.modulate.a = 1.0)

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
	dim.color = Color(0, 0, 0, DETAIL_DIM) # strong enough that the grid never competes with the card and plaques
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.add_child(dim)
	_detail.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed:
			_close_detail())

	if UiHelpers.hires_texture(BOARD_ART) != null and UiHelpers.hires_texture(TITLE_PLAQUE_ART) != null:
		_build_detail(card, view, landscape)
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

# The red X button of the pack (a touch target of `px` x `px`); same action as Back / Escape. Its tooltip
# is the localized "Close".
func _popup_close_button(px: float) -> Button:
	var close := Button.new()
	close.name = "DetailClose"
	close.tooltip_text = Localizer.t("close")
	close.set_meta("label", Localizer.t("close"))
	close.custom_minimum_size = Vector2(px, px)
	close.size = Vector2(px, px)
	for style_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		close.add_theme_stylebox_override(style_name, StyleBoxEmpty.new())
	var icon := TextureRect.new()
	icon.texture = UiHelpers.hires_texture(CLOSE_ART)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	close.add_child(icon)
	if icon.texture == null:
		close.text = "×"
	close.pressed.connect(_close_detail)
	close.pressed.connect(_play_click)
	return close

# Detail view assembled from separate pack pieces (no all-in-one popup frame): the big card (frame +
# themed background + hero), the title plaque with the name, the description board with the lore and the
# red X. Landscape: card on the left, plaque over board on the right. Portrait: stacked, with a bottom
# margin for the gesture bar.
func _build_detail(card: Dictionary, view: Vector2, landscape: bool) -> void:
	var id := str(card["id"])
	var margin := 8.0
	var close_px := 48.0
	var plaque_texture := UiHelpers.hires_texture(TITLE_PLAQUE_ART)
	var plaque_ratio := TITLE_PLAQUE_SIZE.x / TITLE_PLAQUE_SIZE.y
	var root := Control.new()
	root.name = "DetailBox"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.add_child(root)

	var card_size: Vector2
	var card_pos: Vector2
	var plaque_rect: Rect2
	var board_rect: Rect2
	if landscape:
		var card_h := minf(view.y - margin * 2.0, 330.0)
		card_size = Vector2(card_h / CARD_ASPECT, card_h)
		var gap := 14.0
		var column_w := minf(view.x - margin * 2.0 - card_size.x - gap, 360.0)
		var group_w := card_size.x + gap + column_w
		card_pos = Vector2((view.x - group_w) * 0.5, (view.y - card_h) * 0.5)
		var column_x := card_pos.x + card_size.x + gap
		var plaque_h := 52.0
		var plaque_w := minf(plaque_h * plaque_ratio, column_w - close_px - 8.0)
		plaque_h = plaque_w / plaque_ratio
		var board_h := minf(card_h - plaque_h - 10.0, 210.0)
		var column_h := plaque_h + 10.0 + board_h
		var column_y := (view.y - column_h) * 0.5
		plaque_rect = Rect2(column_x + (column_w - close_px - plaque_w) * 0.5, column_y, plaque_w, plaque_h)
		board_rect = Rect2(column_x, column_y + plaque_h + 10.0, column_w, board_h)
	else:
		var plaque_w := minf(view.x - margin * 2.0 - close_px - 8.0, 240.0)
		var plaque_h := plaque_w / plaque_ratio
		var board_h := 104.0 # 2-4 lines of lore: a low board (sliced, so the ornaments keep their native scale)
		var board_w := minf(view.x - 24.0, 336.0)
		var gap := 6.0
		var bottom_margin := 24.0 # keeps the stack clear of the gesture bar
		var card_h := maxf(minf((view.x - 32.0) * CARD_ASPECT, view.y - margin - plaque_h - board_h - gap * 2.0 - bottom_margin), 120.0)
		card_size = Vector2(card_h / CARD_ASPECT, card_h)
		var stack_h := plaque_h + gap + card_h + gap + board_h
		var top := maxf(margin, (view.y - bottom_margin - stack_h) * 0.5)
		plaque_rect = Rect2((view.x - close_px - 8.0 - plaque_w) * 0.5 + margin, top, plaque_w, plaque_h)
		card_pos = Vector2((view.x - card_size.x) * 0.5, top + plaque_h + gap)
		board_rect = Rect2((view.x - board_w) * 0.5, card_pos.y + card_h + gap, board_w, board_h)

	var big := make_card_visual(card, card_size, false)
	big.name = "DetailCard"
	big.position = card_pos
	root.add_child(big)

	var plaque := TextureRect.new()
	plaque.name = "NamePlaque"
	plaque.texture = plaque_texture
	plaque.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plaque.stretch_mode = TextureRect.STRETCH_SCALE
	plaque.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	plaque.position = plaque_rect.position
	plaque.size = plaque_rect.size
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(plaque)
	var name_label := _popup_name_label(id)
	var name_rect := Rect2(plaque_rect.position + Vector2(plaque_rect.size.x * 0.2, plaque_rect.size.y * 0.16), Vector2(plaque_rect.size.x * 0.6, plaque_rect.size.y * 0.72)) # below the gem
	name_label.position = name_rect.position
	name_label.size = name_rect.size
	root.add_child(name_label)
	_fit_font_size(name_label, name_rect.size, int(minf(20.0, plaque_rect.size.y * 0.5)), 9)

	var board := UiHelpers.sliced_bar(UiHelpers.hires_texture(BOARD_ART), board_rect.size, BOARD_SLICES, "collection_board")
	board.name = "DescriptionBoard"
	board.position = board_rect.position
	root.add_child(board)
	var lore_rect := Rect2(board_rect.position + board_rect.size * BOARD_TEXT.position, board_rect.size * BOARD_TEXT.size)
	var lore_label := _popup_lore_label(id, HORIZONTAL_ALIGNMENT_CENTER)
	lore_label.position = lore_rect.position
	lore_label.size = lore_rect.size
	root.add_child(lore_label)
	_fit_font_size(lore_label, lore_rect.size, 13, 9)

	var close := _popup_close_button(close_px)
	close.position = Vector2(view.x - margin - close_px, margin)
	root.add_child(close)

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
