class_name MemoryScreen
extends Control

# Modo Memoria (docs/spec-levels-16-30-memory.md §5): table gallery + pair-matching screen.
# Reads MemoryGame state and sends taps; no game rule lives here. The clock is the screen's own
# play clock, frozen when paused, and every flip/pair/burst is presentation only.

const CardBackArt := preload("res://scripts/ui/card_back_art.gd")
const SafeArea := preload("res://scripts/ui/safe_area.gd")
const KeyFocus := preload("res://scripts/ui/key_focus.gd")
const UiTypography := preload("res://scripts/ui/ui_typography.gd")

const MEMORY_MAX_CARD_PX := 120.0
const CARD_MIN_TOUCH_PX := 44.0
const PENDING_FLIP_S := 0.8
const PEEK_S := 1.0
const FLIP_HALF_S := 0.11
# Full 3D flip time (CardRender3D.flip_to): the same half-turn the 2D scale flip took.
const FLIP_LIVE_S := FLIP_HALF_S * 2.0
const HEADER_H := 44.0
const MARGIN := 4.0
const GRID_GAP := 4.0
# Same numbers as level_screen.gd RIM_HINT_PLAQUE_GAP / RIM_HINT_BAND_RESERVE: the landscape bubble
# band is replicated from the Level screen so the hero's bubble sits in the same corner.
const RIM_HINT_PLAQUE_GAP := 4.0
const RIM_HINT_BAND_RESERVE := 90.0
const PAUSE_DUCK_DB := -8.0
const PAUSE_CONFIRM_S := 3.0
const MEMORY_HEROES := [
	"cat", "wolf_ranger", "boar", "mouse", "owl", "frog", "knight",
	"bunny", "wolf_knight", "cat_mage", "rhino", "sacer", "whale", "duck",
]

const BACK_ARROW_ART := "res://assets/ui/hud/icon_back.png"
const PAUSE_ICON_ART := "res://assets/ui/hud/icon_pause.png"
const COMBO_PLATE_ART := "res://assets/ui/fx/combo_plate.png"
const COMBO_PLATE_TEXT_RECT := Rect2(0.18, 0.32, 0.64, 0.46)
const COMBO_PLATE_WIDTH_LANDSCAPE := 120.0
const COMBO_PLATE_WIDTH_PORTRAIT := 110.0
const COMBO_POPUP_SECONDS := 0.8
const MATCH_BURST_ART := "res://assets/ui/fx/match_burst.png"
const COMBO_BURST_ART := "res://assets/ui/fx/combo_burst/combo_burst.png"
# Memory mode sits at the kingdom tavern table (spec §6.3), not on the menu city.
const MEMORY_TABLE_BACKGROUND := "res://assets/ui/backgrounds/memory_table.png"
const MEMORY_TABLE_BACKGROUND_PORTRAIT := "res://assets/ui/backgrounds/memory_table_portrait.png"
# Painted F7d art (assets/ui/memory/). The frames are the art's inner stone window, measured
# on each file as fractions (L, T, R, B), so a plate can be 9-sliced without stretching its
# frame or ornaments.
const TABLE_PANEL_ART := "res://assets/ui/memory/table_panel.png"
const TABLE_PANEL_SIZE := Vector2(497.0, 1024.0)
const TABLE_PANEL_FRAME := Rect2(0.177, 0.122, 0.179, 0.058)
const TABLE_PANEL_LOCKED_ART := "res://assets/ui/memory/table_panel_locked.png"
const TABLE_PANEL_LOCKED_SIZE := Vector2(508.0, 1024.0)
const TABLE_PANEL_LOCKED_FRAME := Rect2(0.171, 0.053, 0.183, 0.063)
const TITLE_PLATE_ART := "res://assets/ui/memory/title_plate.png"
const TITLE_PLATE_SIZE := Vector2(1024.0, 329.0)
# The stone window inside the painted frame (fractions of the art), for insetting the title text.
const TITLE_PLATE_FRAME := Rect2(0.177, 0.328, 0.187, 0.295)
# Fixed pieces (ends, and the crown + gem) vs stretches, in source px of the 1024x329 art.
const TITLE_PLATE_SLICES := [[0, 195, true], [195, 440, false], [440, 590, true], [590, 830, false], [830, 1024, true]]
const HUD_STAT_PLATE_ART := "res://assets/ui/memory/hud_stat_plate.png"
const HUD_STAT_PLATE_SIZE := Vector2(1024.0, 246.0)
const HUD_STAT_PLATE_FRAME := Rect2(0.06, 0.203, 0.06, 0.203)
# Fixed pieces (ends, and the diamonds) vs stretches, in source px of the 1024x246 art.
const HUD_STAT_PLATE_SLICES := [[0, 70, true], [70, 490, false], [490, 538, true], [538, 955, false], [955, 1024, true]]
const LEVEL_BADGE_ART := "res://assets/ui/memory/level_badge.png"
const LEVEL_BADGE_SIZE := Vector2(384.0, 374.0)
const LEVEL_BADGE_FRAME := Rect2(0.172, 0.126, 0.167, 0.118)

# Current game while playing; null on the table gallery.
var game: MemoryGame = null
var current_table := 0
var elapsed_seconds := 0.0

var _in_game := false
var _ended := false
var _paused := false
var _leaving := false
var _introduced := false
var _elapsed := 0.0
var _pending_left := 0.0
var _peek_left := 0.0
var _new_record := false
var _hero_mood: int = Mascot.Mood.IDLE
var _pause_armed := ""
var _pause_arm_left := 0.0
var _duck_applied := false
var _left_in_background := false
var _rebuild_pending := false

var _rng := RandomNumberGenerator.new()
var _layout: Control = null
var _layout_size := Vector2.ZERO
var _landscape_view := false
var _card_views: Array[Dictionary] = []
var _table_buttons: Array[Button] = []
var _score_value: Label = null
var _time_value: Label = null
var _mascot: Mascot = null
var _combo_popup: Control = null

func _ready() -> void:
	theme = UiHelpers.warm_theme()
	_rng.randomize()
	resized.connect(_on_resized)
	_build_scene()

func _exit_tree() -> void:
	_set_duck(false)

func _on_resized() -> void:
	if _rebuild_pending:
		return
	_rebuild_pending = true
	_rebuild_after_resize.call_deferred()

func _rebuild_after_resize() -> void:
	_rebuild_pending = false
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_build_scene()

# ---------------------------------------------------------------- public API (tests / capture)

func start_table(table_number: int, seed_value: int = -1) -> void:
	current_table = clampi(table_number, 1, MemoryGame.TABLES.size())
	var chosen_seed := seed_value
	if chosen_seed < 0:
		chosen_seed = _rng.randi()
	game = MemoryGame.new(current_table, chosen_seed, _card_type_pool())
	_in_game = true
	_ended = false
	_paused = false
	_leaving = false
	_introduced = false
	_elapsed = 0.0
	elapsed_seconds = 0.0
	_pending_left = 0.0
	_peek_left = 0.0
	_new_record = false
	_hero_mood = Mascot.Mood.IDLE
	_pause_armed = ""
	_pause_arm_left = 0.0
	_combo_popup = null
	_build_scene()

func back_to_select() -> void:
	_back_to_select()

static func hero_for_table(table_number: int) -> String:
	var index := posmod(table_number - 1, MEMORY_HEROES.size())
	return str(MEMORY_HEROES[index])

static func _card_type_pool() -> Array[String]:
	var types: Array[String] = []
	for t in CardTypeRegistry.all_types():
		var name := String(t)
		if name != "crystal" and name != MemoryGame.JOKER_TYPE:
			types.append(name)
	return types

# ---------------------------------------------------------------- lifecycle / notifications

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_handle_back(false)
			return
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			if _in_game and not _ended:
				if not _paused:
					_paused = true
					_disarm_pause()
					_set_duck(true)
					_build_pause_overlay.call_deferred()
				_left_in_background = true
			return
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			if _left_in_background:
				_left_in_background = false
				if _in_game and not _ended and _paused and get_node_or_null("PauseOverlay") == null:
					_build_pause_overlay.call_deferred()
			return

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		var viewport := get_viewport()
		if _handle_back(true) and viewport != null:
			viewport.set_input_as_handled()

func _handle_back(from_key: bool) -> bool:
	if _leaving:
		return true
	if _ended:
		_back_to_select()
		return true
	if _paused:
		_close_pause()
		return true
	if _in_game:
		_open_pause(from_key)
		return true
	_go_map()
	return true

func _go_map() -> void:
	if _leaving:
		return
	_leaving = true
	_set_duck(false)
	Game.go_to_map()

func _back_to_select() -> void:
	_in_game = false
	_ended = false
	_paused = false
	_leaving = false
	_pending_left = 0.0
	_peek_left = 0.0
	_new_record = false
	_elapsed = 0.0
	elapsed_seconds = 0.0
	_pause_armed = ""
	_pause_arm_left = 0.0
	_combo_popup = null
	game = null
	current_table = 0
	_set_duck(false)
	_build_scene()

func _process(delta: float) -> void:
	if _pause_armed != "":
		_pause_arm_left -= delta
		if _pause_arm_left <= 0.0:
			_disarm_pause()
	if not _in_game or _ended or _paused:
		return
	_elapsed += delta
	elapsed_seconds = _elapsed
	if _pending_left > 0.0:
		_pending_left -= delta
		if _pending_left <= 0.0:
			_pending_left = 0.0
			if game != null and game.resolve_pending():
				_sync_cards(true)
	if _peek_left > 0.0:
		_peek_left -= delta
		if _peek_left <= 0.0:
			_peek_left = 0.0
			_sync_cards(true)
	_update_hud()

# ---------------------------------------------------------------- scene building

func _build_scene() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_layout = null
	_layout_size = Vector2.ZERO
	for view in _card_views:
		_release_live(view)
	_card_views.clear()
	_table_buttons.clear()
	_score_value = null
	_time_value = null
	_mascot = null
	_combo_popup = null
	_landscape_view = _is_landscape()
	var table_back := MEMORY_TABLE_BACKGROUND if _landscape_view else MEMORY_TABLE_BACKGROUND_PORTRAIT
	var background := UiHelpers.make_background(_landscape_view, 0, table_back)
	background.name = "MemoryBackground"
	add_child(background)
	AmbientLayer.attach(self, table_back, background)
	var dim := ColorRect.new()
	dim.name = "MemoryDim"
	dim.color = Color(0.05, 0.035, 0.025, 0.42)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var safe := SafeArea.rect(get_viewport())
	var layout := Control.new()
	layout.name = "Layout"
	layout.position = safe.position
	layout.size = safe.size
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layout)
	_layout = layout
	_layout_size = safe.size
	if _in_game:
		_build_game(layout)
		if _paused:
			_build_pause_overlay()
		elif _ended:
			_build_result_overlay()
	else:
		_build_select(layout)

func _is_landscape() -> bool:
	var view := get_viewport_rect().size
	return view.x >= view.y

# ---------------------------------------------------------------- table gallery

# Thickness of a painted plate's frame at the scale it is drawn (the frame is measured on the
# art; the plate is drawn to `rect`'s height), for insetting content inside it.
func _plate_insets(rect: Rect2, art_size: Vector2, frame: Rect2) -> Rect2:
	var s := rect.size.y / art_size.y
	return Rect2(frame.position.x * art_size.x * s, frame.position.y * art_size.y * s,
		frame.size.x * art_size.x * s, frame.size.y * art_size.y * s)

func _build_select(layout: Control) -> void:
	var size := layout.size
	var landscape := size.x >= size.y
	_landscape_view = landscape
	var back := _make_icon_button(layout, "BackButton", _back_arrow_texture(), Rect2(MARGIN, 0.0, 44.0, 44.0), _go_map)
	back.tooltip_text = Localizer.t("back")
	# Painted plate behind the title, its text centred on the stone window.
	var title_rect := Rect2(52.0, 0.0, size.x - 104.0, 54.0)
	var title_art := UiHelpers.sliced_bar(UiHelpers.hires_texture(TITLE_PLATE_ART), title_rect.size,
		TITLE_PLATE_SLICES, "memory_title_plate")
	title_art.name = "title_plate"
	title_art.position = title_rect.position
	layout.add_child(title_art)
	var title := Label.new()
	title.name = "Title"
	title.text = Localizer.t("memory_title")
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_color_override("font_color", UiHelpers.TEXT_PRIMARY)
	UiHelpers.add_text_shadow(title, 4)
	var title_insets := _plate_insets(title_rect, TITLE_PLATE_SIZE, TITLE_PLATE_FRAME)
	var title_safe := Rect2(title_rect.position + title_insets.position,
		title_rect.size - title_insets.position - title_insets.size)
	UiTypography.fit_label(title, title_safe, UiTypography.Role.TITLE,
		22 if landscape else 22, UiTypography.role_floor(UiTypography.Role.TITLE))
	layout.add_child(title)
	var tables := MemoryGame.TABLES.size()
	var gap := 8.0 if landscape else 4.0
	var content_y := 60.0
	var content_h := size.y - content_y - 6.0
	if landscape:
		var cell_h := minf(content_h - 8.0, 200.0)
		var cell_w := floorf(minf(140.0, (size.x - 12.0 - gap * float(tables - 1)) / float(tables)))
		var total_w := cell_w * float(tables) + gap * float(tables - 1)
		var x0 := (size.x - total_w) * 0.5
		var y0 := content_y + (content_h - cell_h) * 0.5
		for i in tables:
			var rect := Rect2(x0 + float(i) * (cell_w + gap), y0, cell_w, cell_h)
			_make_table_button(layout, i + 1, rect, true)
	else:
		var cell_w := minf(300.0, size.x - 24.0)
		var cell_h := clampf((content_h - gap * float(tables - 1)) / float(tables), 58.0, 110.0)
		var total_h := cell_h * float(tables) + gap * float(tables - 1)
		var x0 := (size.x - cell_w) * 0.5
		var y0 := content_y + (content_h - total_h) * 0.5
		for i in tables:
			var rect := Rect2(x0, y0 + float(i) * (cell_h + gap), cell_w, cell_h)
			_make_table_button(layout, i + 1, rect, false)

func _make_table_button(layout: Control, table_number: int, rect: Rect2, landscape: bool) -> void:
	var unlocked := Game.progress.is_memory_table_unlocked(table_number)
	var record: Dictionary = Game.progress.memory_best(table_number)
	var btn := Button.new()
	btn.name = "TableButton%d" % table_number
	btn.position = rect.position
	btn.size = rect.size
	btn.custom_minimum_size = rect.size
	btn.set_meta("locked", not unlocked)
	btn.tooltip_text = _t_format("memory_table", table_number) if unlocked else _t_format("memory_locked_hint", table_number - 1)
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(_on_table_pressed.bind(table_number))
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	layout.add_child(btn)
	_table_buttons.append(btn)
	# Painted panel: warm stone + gold rim when open, cold stone + iron rim when locked. The
	# oversampled 9-slice keeps the painted frame sharp on the device upscale.
	var panel_art := TABLE_PANEL_ART if unlocked else TABLE_PANEL_LOCKED_ART
	var panel_frame := TABLE_PANEL_FRAME if unlocked else TABLE_PANEL_LOCKED_FRAME
	var panel_data := UiHelpers.trimmed_nine_patch(UiHelpers.hires_texture(panel_art),
		rect.size, panel_frame, "memory_table_panel_%d" % table_number)
	var panel := UiHelpers.nine_patch_rect(panel_data, rect.size)
	panel.name = "table_panel" if unlocked else "table_panel_locked"
	btn.add_child(panel)
	var inner: Rect2 = panel_data.get("inner", Rect2(Vector2.ZERO, rect.size))
	var column := VBoxContainer.new()
	column.name = "Content"
	# Reserve a few more pixels at the bottom of the true parchment window than at the top;
	# this keeps the table name and the final MiniGrid row away from the lower metal rail.
	column.position = inner.position + Vector2(2.0, 4.0)
	column.size = inner.size - Vector2(4.0, 8.0)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 1)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not unlocked:
		column.modulate = Color(0.64, 0.64, 0.70, 0.85)
	btn.add_child(column)
	var number := Label.new()
	number.name = "Number"
	number.text = str(table_number)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTypography.apply_role(number, UiTypography.Role.HUD_NUMBER, 26 if landscape else 24)
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.add_theme_color_override("font_color", UiHelpers.GOLD if unlocked else Color("#b8af9c"))
	UiHelpers.add_text_shadow(number, 3)
	column.add_child(number)
	var def: Dictionary = MemoryGame.TABLES[table_number - 1]
	var grid: Vector2i = def["portrait"]
	var mini := GridContainer.new()
	mini.name = "MiniGrid"
	mini.columns = grid.x
	mini.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mini.add_theme_constant_override("h_separation", 2 if landscape else 0)
	mini.add_theme_constant_override("v_separation", 2 if landscape else 0)
	mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(mini)
	var cell_px := 9.0 if landscape else 6.25
	var back_tex := CardBackArt.back_texture()
	for i in grid.x * grid.y:
		var cell := TextureRect.new()
		cell.texture = back_tex
		cell.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cell.stretch_mode = TextureRect.STRETCH_SCALE
		cell.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		cell.custom_minimum_size = Vector2(cell_px, cell_px)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mini.add_child(cell)
	var label := Label.new()
	label.name = "Label"
	if not unlocked:
		label.text = Localizer.t("locked")
	elif bool(record.get("completed", false)):
		label.text = Localizer.t("endless_best") % int(record.get("best_score", 0))
	else:
		label.text = _t_format("memory_table", table_number)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTypography.apply_role(label, UiTypography.Role.SECONDARY, 14 if landscape else 12)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", UiHelpers.GOLD if unlocked and bool(record.get("completed", false)) else UiHelpers.TEXT_MUTED)
	column.add_child(label)
	if not unlocked:
		var lock := TextureRect.new()
		lock.name = "Lock"
		lock.texture = MapArt.lock_texture(MapArt.DEFAULT_THEME)
		lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lock.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# In the corner, inside the iron rim.
		lock.position = Vector2(inner.end.x - 30.0, inner.position.y + 2.0)
		lock.size = Vector2(28.0, 28.0)
		btn.add_child(lock)

func _on_table_pressed(table_number: int) -> void:
	if _leaving:
		return
	if not Game.progress.is_memory_table_unlocked(table_number):
		_shake_locked_table(table_number)
		return
	_play_sfx("play_ui_click")
	start_table(table_number)

func _shake_locked_table(table_number: int) -> void:
	_play_sfx("play_blocked")
	var target: Button = null
	for button in _table_buttons:
		if is_instance_valid(button) and button.name == "TableButton%d" % table_number:
			target = button
			break
	if target == null or target.has_meta("shaking"):
		return
	target.set_meta("shaking", true)
	var rest_x := target.position.x
	var tween := target.create_tween()
	for offset in [4.0, -4.0, 2.5, 0.0]:
		tween.tween_property(target, "position:x", rest_x + offset, 0.05)
	tween.tween_callback(func():
		if is_instance_valid(target):
			target.remove_meta("shaking"))

# ---------------------------------------------------------------- game screen

func _build_game(layout: Control) -> void:
	if game == null:
		return
	var size := layout.size
	var landscape := size.x >= size.y
	_landscape_view = landscape
	var cols_rows := MemoryGame.grid_size(current_table, landscape)
	var cols := cols_rows.x
	var rows := cols_rows.y
	if cols <= 0 or rows <= 0:
		return
	var back := _make_icon_button(layout, "BackButton", _back_arrow_texture(), Rect2(MARGIN, 0.0, 44.0, 44.0), _on_hud_back)
	back.tooltip_text = Localizer.t("back")
	var pause_button := _make_icon_button(layout, "PauseButton", UiHelpers.hires_texture(PAUSE_ICON_ART), Rect2(size.x - MARGIN - 44.0, 0.0, 44.0, 44.0), _on_hud_pause)
	pause_button.tooltip_text = Localizer.t("pause")
	var badge := Panel.new()
	badge.name = "TableBadge"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.tooltip_text = _t_format("memory_table", current_table)
	var badge_rect := Vector2(36.0, 34.0)
	var badge_x := 52.0 if landscape else (size.x - badge_rect.x) * 0.5
	badge.position = Vector2(badge_x, 5.0)
	badge.size = badge_rect
	layout.add_child(badge)
	var badge_data := UiHelpers.trimmed_nine_patch(UiHelpers.hires_texture(LEVEL_BADGE_ART),
		badge_rect, LEVEL_BADGE_FRAME, "memory_level_badge")
	var badge_art := UiHelpers.nine_patch_rect(badge_data, badge_rect)
	badge_art.name = "level_badge"
	badge.add_child(badge_art)
	var badge_label := Label.new()
	badge_label.name = "Number"
	badge_label.text = str(current_table)
	badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	badge_label.add_theme_color_override("font_color", UiHelpers.GOLD)
	UiHelpers.add_text_shadow(badge_label, 2)
	badge.add_child(badge_label)
	var badge_safe: Rect2 = badge_data.get("inner", Rect2(Vector2.ZERO, badge_rect))
	UiTypography.fit_label(badge_label, badge_safe, UiTypography.Role.HUD_NUMBER, 18,
		UiTypography.role_floor(UiTypography.Role.HUD_NUMBER))
	# Same geometry source as the Level screen: the hero keeps the exact hero_rect box computed by
	# LevelLayout for this safe size, and the card grid takes the space left clear of the hero/bubble.
	var level_layout := LevelLayout.compute(size)
	var hero_rect: Rect2 = level_layout.get("hero_rect", Rect2())
	var rects: Dictionary = level_layout.get("rects", {})
	var instruction_rect: Rect2 = rects.get("instruction_area", Rect2())
	var grid_area: Rect2
	if landscape:
		var stats_rect := Rect2(132.0, 3.0, maxf(1.0, size.x - 132.0 - 52.0), 38.0)
		var cell_w := maxf(1.0, (stats_rect.size.x - 6.0) * 0.5)
		_build_stats(layout,
			Rect2(stats_rect.position, Vector2(cell_w, stats_rect.size.y)),
			Rect2(stats_rect.position + Vector2(cell_w + 6.0, 0.0), Vector2(cell_w, stats_rect.size.y)),
			true)
		# The hero stands at the left (same box as the Level); the grid fills the area to its right.
		var grid_left := maxf(MARGIN, hero_rect.end.x + GRID_GAP)
		grid_area = Rect2(
			grid_left,
			HEADER_H + MARGIN,
			maxf(1.0, size.x - grid_left - MARGIN),
			maxf(1.0, size.y - HEADER_H - MARGIN * 2.0))
	else:
		# Portrait: the hero keeps the Level's big bottom-left box. The stats flank the table badge in
		# the header, and the grid uses the free band above the hero and the bubble's instruction area
		# (the bubble speaks over that bar, exactly as on the Level screen).
		var header_gap := 2.0
		var score_x := MARGIN + 44.0 + header_gap
		var score_rect := Rect2(score_x, 3.0, maxf(1.0, badge_x - header_gap - score_x), 38.0)
		var time_x := badge_x + badge_rect.x + header_gap
		var time_right := size.x - MARGIN - 44.0 - header_gap
		var time_rect := Rect2(time_x, 3.0, maxf(1.0, time_right - time_x), 38.0)
		_build_stats(layout, score_rect, time_rect, false)
		var grid_top := HEADER_H + MARGIN
		var blocker_top := minf(hero_rect.position.y,
			instruction_rect.position.y if instruction_rect.has_area() else hero_rect.position.y)
		var grid_bottom := blocker_top - GRID_GAP
		grid_area = Rect2(
			MARGIN,
			grid_top,
			maxf(1.0, size.x - MARGIN * 2.0),
			maxf(1.0, grid_bottom - grid_top))
	var usable_w := grid_area.size.x - GRID_GAP * float(cols - 1)
	var usable_h := grid_area.size.y - GRID_GAP * float(rows - 1)
	var side := minf(MEMORY_MAX_CARD_PX, minf(usable_w / float(cols), usable_h / float(rows)))
	side = maxf(side, 1.0)
	if side < CARD_MIN_TOUCH_PX and cols > 0 and rows > 0:
		# Shrink the gap first if a compact screen would squeeze the touch target below 44 px.
		side = minf(MEMORY_MAX_CARD_PX, minf(grid_area.size.x / float(cols), grid_area.size.y / float(rows)))
		side = maxf(side, 1.0)
	var used_gap := GRID_GAP if side >= CARD_MIN_TOUCH_PX else 0.0
	var total_w := side * float(cols) + used_gap * float(cols - 1)
	var total_h := side * float(rows) + used_gap * float(rows - 1)
	var origin := grid_area.position + (grid_area.size - Vector2(total_w, total_h)) * 0.5
	for i in game.card_count():
		var col := i % cols
		var row := i / cols
		var rect := Rect2(origin.x + float(col) * (side + used_gap), origin.y + float(row) * (side + used_gap), side, side)
		_create_card_view(layout, i, rect)
	_build_mascot(layout, level_layout, landscape)
	_update_hud()

func _build_stats(layout: Control, score_rect: Rect2, time_rect: Rect2, landscape: bool) -> void:
	_score_value = _add_stat_cell(layout, "ScoreCell", Localizer.t("score"), score_rect, landscape)
	_time_value = _add_stat_cell(layout, "TimeCell", Localizer.t("time"), time_rect, landscape)

func _add_stat_cell(layout: Control, node_name: String, title_text: String, rect: Rect2, landscape: bool) -> Label:
	var pair := _make_stat_cell(node_name, title_text, landscape, rect)
	var cell: Control = pair[0]
	layout.add_child(cell)
	cell.position = rect.position
	cell.size = rect.size
	return pair[1]

func _make_stat_cell(node_name: String, title_text: String, landscape: bool, rect: Rect2) -> Array:
	var cell := Control.new()
	cell.name = node_name
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.size = rect.size
	# Painted stone plate with fixed end pieces and diamonds; the label and value stay in its window.
	var stat_plate := UiHelpers.sliced_bar(UiHelpers.hires_texture(HUD_STAT_PLATE_ART), rect.size,
		HUD_STAT_PLATE_SLICES, "memory_stat_plate")
	stat_plate.name = "hud_stat_plate"
	cell.add_child(stat_plate)
	var insets := _plate_insets(Rect2(Vector2.ZERO, rect.size), HUD_STAT_PLATE_SIZE, HUD_STAT_PLATE_FRAME)
	var inner := Rect2(insets.position, rect.size - insets.position - insets.size)
	# The plate is a shallow strip: arrange title + live value on one optical line instead
	# of stacking them past the lower bevel at small portrait widths.
	var row := HBoxContainer.new()
	row.name = "StatLine"
	# The row keeps 3 px clear of the painted window on each side; the title sits on the left
	# and the value on the right, so neither can crowd the frame when the value is widest.
	row.position = inner.position + Vector2(3.0, 0.0)
	row.size = inner.size - Vector2(6.0, 0.0)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.add_theme_constant_override("separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(row)
	var title := Label.new()
	title.name = "StatTitle"
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# The game font keeps the caption narrow enough to share the shallow plate with the
	# widest value (88:88) at the smallest screen, without dropping under its role floor.
	UiTypography.apply_role(title, UiTypography.Role.HUD_LABEL, 11)
	title.add_theme_color_override("font_color", UiHelpers.TEXT_MUTED)
	UiHelpers.add_text_shadow(title, 2)
	row.add_child(title)
	var gap := Control.new()
	gap.name = "StatGap"
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gap)
	var value := Label.new()
	value.name = "StatValue"
	value.text = "0"
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	value.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiTypography.apply_role(value, UiTypography.Role.HUD_NUMBER, 14)
	value.add_theme_color_override("font_color", UiHelpers.GOLD)
	UiHelpers.add_text_shadow(value, 2)
	row.add_child(value)
	return [cell, value]

func _create_card_view(layout: Control, index: int, rect: Rect2) -> void:
	var btn := Button.new()
	btn.name = "Card_%d" % index
	btn.position = rect.position
	btn.size = rect.size
	btn.custom_minimum_size = rect.size
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	btn.set_meta("card_index", index)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	btn.pressed.connect(_on_card_pressed.bind(index))
	layout.add_child(btn)
	var visual := Control.new()
	visual.name = "Visual"
	visual.position = Vector2.ZERO
	visual.size = rect.size
	visual.pivot_offset = rect.size * 0.5
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(visual)
	var face := TextureRect.new()
	face.name = "FaceArt"
	face.position = Vector2.ZERO
	face.size = rect.size
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_SCALE
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visual.add_child(face)
	var seal := Panel.new()
	seal.name = "Seal"
	seal.position = Vector2.ZERO
	seal.size = rect.size
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var seal_style := StyleBoxFlat.new()
	seal_style.bg_color = Color(0, 0, 0, 0)
	seal_style.border_color = UiHelpers.GOLD
	seal_style.set_border_width_all(2)
	seal_style.set_corner_radius_all(6)
	seal.add_theme_stylebox_override("panel", seal_style)
	visual.add_child(seal)
	var gem := ColorRect.new()
	gem.name = "SealGem"
	gem.color = UiHelpers.GOLD
	gem.size = Vector2(9, 9)
	gem.position = Vector2(rect.size.x - 12.0, 3.0)
	gem.rotation = PI / 4.0
	gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seal.add_child(gem)
	var state := game.card_state(index)
	var show_face := state != MemoryGame.CardState.DOWN or _peek_active()
	face.texture = _face_texture(index) if show_face else CardBackArt.back_texture()
	seal.visible = state == MemoryGame.CardState.MATCHED
	_card_views.append({
		"button": btn,
		"visual": visual,
		"face": face,
		"seal": seal,
		"index": index,
		"shown_face": show_face,
		"tween": null,
	})

func _face_texture(index: int) -> Texture2D:
	if game == null:
		return CardBackArt.back_texture()
	var type := game.card_type(index)
	if type == MemoryGame.JOKER_TYPE:
		return CardBackArt.joker_texture()
	var painted := UiHelpers.card_texture(type)
	if painted != null:
		return painted
	return CardBackArt.joker_texture()

func _build_mascot(layout: Control, level_layout: Dictionary, landscape: bool) -> void:
	_mascot = null
	var hero := hero_for_table(current_table)
	var mascot := Mascot.new()
	mascot.name = "Mascot"
	mascot.character = hero
	mascot.idle_tips = false
	mascot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mascot.z_index = 5
	mascot.cover_check = _bubble_covers_cards
	layout.add_child(mascot)
	# The screen-wide warm theme gives every Label a thick dark outline and a shadow; the
	# Level's speech bubble has neither, so its dark ink stays crisp.
	_style_bubble_like_the_level(mascot)
	var hero_rect: Rect2 = level_layout.get("hero_rect", Rect2())
	if landscape:
		# Same box and anchoring as level_screen._place_mascot (landscape): the whole hero_rect,
		# top-left anchored, bubble in the top-left band with the instruction bar as fallback.
		mascot.size = hero_rect.size
		mascot.global_position = hero_rect.position + _layout_origin(layout)
		mascot.free_bounds = _landscape_bubble_band(level_layout, layout)
		mascot.top_left_anchor = true
		mascot.fallback_bounds = _global_layout_rect(level_layout, "instruction_area", layout)
		mascot.side_bubble_bounds = Rect2()
	else:
		# Same rule as level_screen._place_mascot (portrait): fit BASE_SIZE inside the hero_rect and
		# stand the feet on the bottom edge of the box; the bubble speaks over the instruction area.
		mascot.top_left_anchor = false
		var scale_to_fit := minf(hero_rect.size.x / Mascot.BASE_SIZE.x, hero_rect.size.y / Mascot.BASE_SIZE.y)
		mascot.size = Mascot.BASE_SIZE * scale_to_fit
		mascot.global_position = Vector2(hero_rect.position.x, hero_rect.end.y - mascot.size.y) + _layout_origin(layout)
		mascot.side_bubble_bounds = Rect2()
		mascot.free_bounds = _global_layout_rect(level_layout, "instruction_area", layout)
	_mascot = mascot
	mascot.set_mood(_hero_mood)
	if not _introduced:
		_introduced = true
		mascot.say("intro")

func _layout_origin(layout: Control) -> Vector2:
	if layout != null:
		return layout.get_global_rect().position
	return get_global_rect().position

func _global_layout_rect(level_layout: Dictionary, rect_name: String, layout: Control) -> Rect2:
	var rects: Dictionary = level_layout.get("rects", {})
	var r: Rect2 = rects.get(rect_name, Rect2())
	return Rect2(r.position + _layout_origin(layout), r.size)

# Mirrors the Level's bubble: same font (the default theme font), same dark ink and no outline
# or shadow (the Memory screen's warm theme would otherwise blur the text).
func _style_bubble_like_the_level(mascot: Mascot) -> void:
	var label := mascot.find_child("BubbleText", true, false) as Label
	if label == null:
		return
	label.add_theme_constant_override("outline_size", 0)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 0)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))

# The Memory HUD owns the whole header row (Back, table badge, Pontos/Tempo, Pause), so the
# bubble band starts under it, stays over the hero's side and never reaches the card grid.
func _landscape_bubble_band(level_layout: Dictionary, layout: Control) -> Rect2:
	var hero: Rect2 = level_layout.get("hero_rect", Rect2())
	var origin := _layout_origin(layout)
	var top := HEADER_H + 4.0
	var left := MARGIN
	var right := maxf(left + 60.0, maxf(MARGIN, hero.end.x + GRID_GAP) - 4.0)
	var bottom := maxf(top + 56.0, hero.position.y - 4.0)
	return Rect2(Vector2(left, top) + origin, Vector2(right - left, bottom - top))

func _bubble_covers_cards(area: Rect2) -> bool:
	for view in _card_views:
		var btn: Button = view["button"]
		if is_instance_valid(btn) and area.intersects(btn.get_global_rect().grow(-1.5)):
			return true
	return false

func _update_hud() -> void:
	if game == null:
		return
	if _score_value != null and is_instance_valid(_score_value):
		_score_value.text = str(game.score)
	if _time_value != null and is_instance_valid(_time_value):
		_time_value.text = ResultSummary.format_time(_elapsed)

# ---------------------------------------------------------------- taps / game events

func _on_card_pressed(index: int) -> void:
	if game == null or _paused or _ended or _leaving:
		return
	var result := game.flip(index)
	var event := str(result.get("event", "ignored"))
	if event == "ignored":
		return
	if result.has("resolved"):
		_pending_left = 0.0
	_sync_cards(true)
	var indices: Array = result.get("indices", [])
	var auto_matched: Array = result.get("auto_matched", [])
	match event:
		"first":
			_pending_left = 0.0
			_play_sfx("play_card_select")
			_update_hud()
		"match", "joker_match", "joker_pair":
			_pending_left = 0.0
			var points := int(result.get("points", 0))
			if points > 0:
				_pop_score(points, _card_center(index))
			for idx in indices:
				_spawn_burst(_card_center(int(idx)))
			_play_sfx("play_match", maxi(1, game.combo_multiplier))
			if game.combo_multiplier >= 2:
				_show_combo_popup(game.combo_multiplier, _rects_for(indices))
			if game.combo_multiplier >= 3:
				_hero_sequence()
			else:
				_hero_calm()
			if event == "joker_pair" and game.consume_peek():
				_start_peek()
			_update_hud()
		"mismatch":
			_pending_left = PENDING_FLIP_S
			_play_sfx("play_blocked")
			if game.misses_in_a_row >= 3:
				_hero_bad_choice()
			else:
				_hero_calm()
			_update_hud()
	if game.is_finished():
		_finish_game()

func _sync_cards(animate: bool) -> void:
	if game == null:
		return
	var peek := _peek_active()
	for i in _card_views.size():
		if i >= game.card_count():
			break
		var view: Dictionary = _card_views[i]
		var state := game.card_state(i)
		var show_face := state != MemoryGame.CardState.DOWN or peek
		if bool(view["shown_face"]) != show_face:
			_set_shown_face(view, show_face, animate)
		var seal: Panel = view["seal"]
		var matched := state == MemoryGame.CardState.MATCHED
		if seal.visible != matched:
			seal.visible = matched

func _set_shown_face(view: Dictionary, show_face: bool, animate: bool) -> void:
	view["shown_face"] = show_face
	var index := int(view["index"])
	var visual: Control = view["visual"]
	var face: TextureRect = view["face"]
	var new_texture := _face_texture(index) if show_face else CardBackArt.back_texture()
	var old_tween: Tween = view.get("tween")
	if old_tween != null and old_tween.is_valid():
		old_tween.kill()
	_release_live(view)
	if not animate or not is_inside_tree():
		visual.scale = Vector2.ONE
		face.texture = new_texture
		return
	visual.scale = Vector2.ONE
	# Prefer the real 3D flip (CardRender3D.flip_to): the live view turns the card in Y and swaps
	# the face at 90 degrees. The 2D scale flip stays as the fallback (headless, or no renderer).
	var target_face := _face_name(index) if show_face else "back"
	var from_face := "back" if show_face else _face_name(index)
	var live = _acquire_live_flip(view, from_face)
	if live != null:
		_run_live_flip(view, live, target_face, new_texture)
		return
	var tween := visual.create_tween()
	tween.tween_property(visual, "scale:x", 0.02, FLIP_HALF_S).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_callback(func(): face.texture = new_texture)
	tween.tween_property(visual, "scale:x", 1.0, FLIP_HALF_S).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	view["tween"] = tween

# The face name used by the 3D card (the spec's face list: type names plus back and joker).
func _face_name(index: int) -> String:
	if game == null:
		return "back"
	return game.card_type(index)

# A live CardRender3D view for this flip, or null when the renderer (or a free view) is not
# available: the caller then keeps the 2D flip. Duck-typed on purpose: the autoload is optional
# in headless runs and older builds, and the Memory screen must still work without it.
func _acquire_live_flip(view: Dictionary, from_face: String) -> Variant:
	var renderer := CardRender3D
	if renderer == null or not renderer.has_method("acquire_live"):
		return null
	# Headless (tests) has no renderer: keep the 2D flip, like the static PNG fallback.
	if renderer.has_method("can_render") and not bool(renderer.call("can_render")):
		return null
	var button: Button = view["button"]
	if button == null or not is_instance_valid(button):
		return null
	var scale := get_viewport().get_final_transform().get_scale()
	var px := Vector2i(roundi(button.size.x * scale.x), roundi(button.size.y * scale.y))
	var live = renderer.call("acquire_live", from_face, px)
	if live == null or not live.has_method("flip_to") or live.get("texture") == null or live.get("card") == null:
		if live != null and renderer.has_method("release_live"):
			renderer.call("release_live", live)
		return null
	return live

func _run_live_flip(view: Dictionary, live, target_face: String, final_texture: Texture2D) -> void:
	var face: TextureRect = view["face"]
	var generation := int(view.get("flip_gen", 0)) + 1
	view["flip_gen"] = generation
	view["live"] = live
	face.texture = live.get("texture")
	await live.call("flip_to", target_face, FLIP_LIVE_S)
	# A newer flip (or a table rebuild) superseded this one: it owns the texture and the view.
	if int(view.get("flip_gen", 0)) != generation or not is_inside_tree():
		return
	face.texture = final_texture
	_release_live(view)

func _release_live(view: Dictionary) -> void:
	if view == null:
		return
	view["flip_gen"] = int(view.get("flip_gen", 0)) + 1
	var live = view.get("live")
	view.erase("live")
	if live == null:
		return
	var renderer := CardRender3D
	if renderer != null and renderer.has_method("release_live"):
		renderer.call("release_live", live)

func _peek_active() -> bool:
	return _peek_left > 0.0

func _start_peek() -> void:
	_peek_left = PEEK_S
	_sync_cards(true)

func _card_rect_local(index: int) -> Rect2:
	if index < 0 or index >= _card_views.size():
		return Rect2()
	var btn: Button = _card_views[index]["button"]
	if not is_instance_valid(btn):
		return Rect2()
	return Rect2(btn.position, btn.size)

func _card_center(index: int) -> Vector2:
	return _card_rect_local(index).get_center()

func _rects_for(indices: Array) -> Array:
	var rects: Array = []
	for idx in indices:
		var rect := _card_rect_local(int(idx))
		if rect.has_area():
			rects.append(rect)
	return rects

func _pop_score(points: int, center: Vector2) -> void:
	if _layout == null or points <= 0:
		return
	var pop := Label.new()
	pop.name = "ScorePopup"
	pop.text = "+%d" % points
	pop.add_theme_font_size_override("font_size", 14)
	pop.add_theme_color_override("font_color", UiHelpers.GOLD)
	pop.add_theme_color_override("font_outline_color", Color(0.16, 0.10, 0.08))
	pop.add_theme_constant_override("outline_size", 4)
	pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pop.z_index = 1900
	_layout.add_child(pop)
	pop.position = center - Vector2(18.0, 10.0)
	var tween := pop.create_tween()
	tween.set_parallel(true)
	tween.tween_property(pop, "position:y", pop.position.y - 20.0, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(pop, "modulate:a", 0.0, 0.7).set_delay(0.25)
	tween.chain().tween_callback(pop.queue_free)

func _show_combo_popup(level: int, rects: Array) -> void:
	if level < 2 or rects.is_empty() or _layout == null:
		return
	var texture := UiHelpers.hires_texture(COMBO_PLATE_ART)
	if texture == null:
		return
	if is_instance_valid(_combo_popup):
		_combo_popup.get_parent().remove_child(_combo_popup)
		_combo_popup.queue_free()
	var area: Rect2 = rects[0]
	for rect in rects:
		area = area.merge(rect)
	var view := _layout.size
	var width := COMBO_PLATE_WIDTH_LANDSCAPE if view.x >= view.y else COMBO_PLATE_WIDTH_PORTRAIT
	var plate_size := Vector2(width, width * texture.get_size().y / texture.get_size().x)
	var plate := TextureRect.new()
	plate.texture = texture
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.stretch_mode = TextureRect.STRETCH_SCALE
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	plate.name = "ComboPopup"
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.size = plate_size
	plate.pivot_offset = plate_size / 2.0
	plate.z_index = 2100
	var label := Label.new()
	label.name = "ComboText"
	label.text = Localizer.t("combo_popup") % mini(level, ComboTracker.MAX_MULTIPLIER)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", UiHelpers.GOLD)
	label.add_theme_color_override("font_outline_color", Color(0.16, 0.10, 0.08))
	label.add_theme_constant_override("outline_size", 2)
	var text_rect := Rect2(plate_size * COMBO_PLATE_TEXT_RECT.position, plate_size * COMBO_PLATE_TEXT_RECT.size)
	UiTypography.fit_label(label, text_rect, UiTypography.Role.HUD_LABEL,
		UiTypography.role_preferred(UiTypography.Role.HUD_LABEL), UiTypography.role_floor(UiTypography.Role.HUD_LABEL))
	plate.add_child(label)
	_layout.add_child(plate)
	_combo_popup = plate
	var top_left := area.get_center() - plate_size / 2.0
	top_left.x = clampf(top_left.x, 2.0, maxf(2.0, view.x - plate_size.x - 2.0))
	top_left.y = clampf(top_left.y, 2.0, maxf(2.0, view.y - plate_size.y - 2.0))
	plate.position = top_left
	plate.scale = Vector2.ONE * 0.7
	var tween := plate.create_tween()
	tween.tween_property(plate, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(plate, "position:y", top_left.y - 16.0, COMBO_POPUP_SECONDS)
	tween.parallel().tween_property(plate, "modulate:a", 0.0, COMBO_POPUP_SECONDS * 0.4).set_delay(COMBO_POPUP_SECONDS * 0.6)
	tween.tween_callback(plate.queue_free)

func _spawn_burst(center: Vector2) -> void:
	if _layout == null:
		return
	var rect := _card_rect_local_for_center(center)
	var side := maxf(44.0, rect.size.x if rect.has_area() else 56.0)
	# Same explosion as the Level Clearing Zone, its peak covering the pair card (ComboBurstFx).
	var burst := ComboBurstFx.spawn(_layout, center + _layout.global_position,
		ComboBurstFx.peak_width_for_card(side), COMBO_BURST_ART)
	if burst != null:
		burst.z_index = 1800
		return
	# Fallback (sheet missing): the old blue burst.
	var texture := UiHelpers.hires_texture(MATCH_BURST_ART)
	if texture == null:
		return
	var fallback := TextureRect.new()
	fallback.texture = texture
	fallback.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fallback.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	fallback.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fallback.z_index = 1800
	fallback.size = Vector2.ONE * (side * 1.9)
	fallback.position = center - fallback.size * 0.5
	fallback.pivot_offset = fallback.size * 0.5
	fallback.scale = Vector2.ONE * 0.55
	_layout.add_child(fallback)
	var tween := fallback.create_tween()
	tween.set_parallel(true)
	tween.tween_property(fallback, "scale", Vector2.ONE * 1.25, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(fallback, "modulate:a", 0.0, 0.32).set_delay(0.05)
	tween.chain().tween_callback(fallback.queue_free)

func _card_rect_local_for_center(center: Vector2) -> Rect2:
	for view in _card_views:
		var btn: Button = view["button"]
		if is_instance_valid(btn) and btn.position.distance_to(center - btn.size * 0.5) < 1.0:
			return Rect2(btn.position, btn.size)
	return Rect2(center - Vector2(28, 28), Vector2(56, 56))

func _play_sfx(method: String, arg = null) -> void:
	if not Audio.has_method(method):
		return
	if arg == null:
		Audio.call(method)
	else:
		Audio.call(method, arg)

func _set_duck(on: bool) -> void:
	if on == _duck_applied:
		return
	_duck_applied = on
	if Audio.has_method("set_music_duck"):
		Audio.call("set_music_duck", PAUSE_DUCK_DB if on else 0.0)

# ---------------------------------------------------------------- hero reactions

func _hero_sequence() -> void:
	_hero_mood = Mascot.Mood.HAPPY
	if _mascot != null and is_instance_valid(_mascot):
		_mascot.say("combo")

func _hero_bad_choice() -> void:
	_hero_mood = Mascot.Mood.WORRIED
	if _mascot != null and is_instance_valid(_mascot):
		_mascot.set_mood(Mascot.Mood.WORRIED, 5.0)
		_mascot.say("zone_warning")

func _hero_calm() -> void:
	if _hero_mood == Mascot.Mood.IDLE:
		return
	_hero_mood = Mascot.Mood.IDLE
	if _mascot != null and is_instance_valid(_mascot):
		_mascot.set_mood(Mascot.Mood.IDLE)

# ---------------------------------------------------------------- finish / result panel

func _finish_game() -> void:
	if _ended or game == null:
		return
	_ended = true
	_paused = false
	_pending_left = 0.0
	_peek_left = 0.0
	_new_record = _record_memory_result()
	_play_sfx("play_level_complete")
	_hero_mood = Mascot.Mood.HAPPY
	if _mascot != null and is_instance_valid(_mascot):
		_mascot.set_mood(Mascot.Mood.HAPPY)
		_mascot.say("win", {"stars": 3})
	_update_hud()
	_build_result_overlay()

func _build_result_overlay() -> void:
	if get_node_or_null("ResultOverlay") != null or game == null:
		return
	var overlay := Control.new()
	overlay.name = "ResultOverlay"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.z_index = 1000
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	var shade := ColorRect.new()
	shade.name = "ResultShade"
	shade.color = Color(0, 0, 0, 0.62)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.name = "ResultPanel"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.13, 0.09, 0.06, 0.97)
	style.border_color = Color("#d9a94e")
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 6
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 14.0
	style.content_margin_bottom = 14.0
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = Vector2(minf(280.0, maxf(220.0, _layout_size.x - 24.0)), 0.0)
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.name = "ResultBody"
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 5)
	panel.add_child(col)
	var title := Label.new()
	title.name = "ResultTitle"
	title.text = Localizer.t("memory_complete")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", UiHelpers.GOLD)
	UiHelpers.add_text_shadow(title, 3)
	col.add_child(title)
	var score_caption := Label.new()
	score_caption.name = "ResultScoreCaption"
	score_caption.text = Localizer.t("score")
	score_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_caption.add_theme_font_size_override("font_size", 11)
	score_caption.add_theme_color_override("font_color", UiHelpers.TEXT_MUTED)
	col.add_child(score_caption)
	var score_label := Label.new()
	score_label.name = "ResultScore"
	score_label.text = str(game.score)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_label.add_theme_font_size_override("font_size", 32)
	score_label.add_theme_color_override("font_color", UiHelpers.GOLD)
	UiHelpers.add_text_shadow(score_label, 4)
	col.add_child(score_label)
	if _new_record:
		var record_label := Label.new()
		record_label.name = "ResultNewRecord"
		record_label.text = Localizer.t("result_new_record")
		record_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		record_label.add_theme_font_size_override("font_size", 13)
		record_label.add_theme_color_override("font_color", UiHelpers.GOLD)
		UiHelpers.add_text_shadow(record_label, 3)
		col.add_child(record_label)
	var stats := [
		["ResultAttempts", "%s: %d" % [Localizer.t("memory_attempts"), game.attempts]],
		["ResultTime", Localizer.t("result_time") % ResultSummary.format_time(_elapsed)],
		["ResultBestCombo", Localizer.t("result_best_combo") % maxi(1, game.max_combo)],
	]
	for entry in stats:
		var line := Label.new()
		line.name = str(entry[0])
		line.text = str(entry[1])
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_theme_font_size_override("font_size", 13)
		line.add_theme_color_override("font_color", UiHelpers.TEXT_PRIMARY)
		line.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		line.add_theme_constant_override("outline_size", 2)
		col.add_child(line)
	var buttons := HBoxContainer.new()
	buttons.name = "ResultButtons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 8)
	col.add_child(buttons)
	var again := _make_result_button("PlayAgainButton", Localizer.t("play_again"), _on_play_again, true)
	buttons.add_child(again)
	var back := _make_result_button("ResultBackButton", Localizer.t("memory_back_to_tables"), _back_to_select, false)
	buttons.add_child(back)

func _make_result_button(node_name: String, text: String, callback: Callable, primary: bool) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.text = text
	btn.custom_minimum_size = Vector2(112.0, 44.0)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_color_override("font_color", Color(0.12, 0.08, 0.04) if primary else UiHelpers.TEXT_PRIMARY)
	btn.pressed.connect(callback)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#e8c069") if primary else Color(0.18, 0.13, 0.09, 0.95)
	normal.border_color = Color("#f7e0a2") if primary else Color("#d9a94e")
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(9)
	normal.content_margin_left = 8.0
	normal.content_margin_right = 8.0
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = normal.bg_color.lightened(0.12)
	var pressed_style := normal.duplicate() as StyleBoxFlat
	pressed_style.bg_color = normal.bg_color.darkened(0.15)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed_style)
	btn.add_theme_stylebox_override("focus", hover)
	return btn

func _record_memory_result() -> bool:
	if current_table <= 0 or game == null:
		return false
	var new_best := Game.progress.record_memory_result(current_table, game.score, game.attempts, _elapsed)
	Game.save_progress()
	return new_best

func _on_play_again() -> void:
	if not _in_game or current_table <= 0:
		return
	start_table(current_table)

# ---------------------------------------------------------------- pause / back

func _on_hud_back() -> void:
	if _ended:
		_back_to_select()
	elif _paused:
		_close_pause()
	elif _in_game:
		_open_pause(false)
	else:
		_go_map()

func _on_hud_pause() -> void:
	if _in_game and not _ended:
		if _paused:
			_close_pause()
		else:
			_open_pause(false)

func _open_pause(from_key: bool = false) -> void:
	if _paused or not _in_game or _ended or _leaving:
		return
	_paused = true
	_disarm_pause()
	_set_duck(true)
	_play_sfx("play_ui_setting")
	if _mascot != null and is_instance_valid(_mascot):
		_mascot.hide_bubble()
	_build_pause_overlay()
	if from_key:
		var resume := find_child("PauseResumeButton", true, false) as Button
		if resume != null:
			resume.grab_focus()

func _close_pause() -> void:
	if not _paused:
		return
	_paused = false
	_disarm_pause()
	var overlay := get_node_or_null("PauseOverlay")
	if overlay != null:
		overlay.name = "PauseOverlayClosing"
		overlay.queue_free()
	_set_duck(false)

func _build_pause_overlay() -> void:
	if not _paused or not _in_game or _ended or not is_inside_tree():
		return
	var old := get_node_or_null("PauseOverlay")
	if old != null:
		old.name = "PauseOverlayOld"
		old.queue_free()
	var overlay := Control.new()
	overlay.name = "PauseOverlay"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.z_index = 880
	add_child(overlay)
	if overlay.get_parent() != self:
		overlay.free()
		return
	var shade := ColorRect.new()
	shade.name = "PauseShade"
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and _paused and not _leaving:
			_close_pause())
	overlay.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	var panel := UiHelpers.options_panel(_landscape_view, 3)
	panel.name = "PausePanel"
	center.add_child(panel)
	var col := panel.find_child("SettingsBody", true, false) as VBoxContainer
	if col == null:
		return
	col.name = "PauseBody"
	var plate_height := 38.0 if _landscape_view else 46.0
	col.add_child(SettingsUi.title_plate("PauseTitle", Localizer.t("pause"), plate_height,
		int(round(plate_height * 0.62)), Color.WHITE, 255.0, SettingsUi.PAUSE_HEADER_ART,
		SettingsUi.PAUSE_TEXT_LEFT_SRC, SettingsUi.PAUSE_TEXT_RIGHT_SRC))
	var rows := VBoxContainer.new()
	rows.name = "PauseRows"
	rows.add_theme_constant_override("separation", 2)
	col.add_child(rows)
	var row_height := 32 if _landscape_view else 36
	var buttons: Array[Button] = [
		_make_pause_row("PauseResumeButton", Localizer.t("resume"), _close_pause, row_height, SettingsUi.Kind.OPTION),
		_make_pause_row("PauseRestartButton", Localizer.t("restart"), _on_pause_restart, row_height, SettingsUi.Kind.VARIANT),
		_make_pause_row("PauseLeaveButton", Localizer.t("leave_level"), _on_pause_leave, row_height, SettingsUi.Kind.OPTION),
	]
	for b in buttons:
		rows.add_child(b)
		b.focus_mode = Control.FOCUS_ALL
		b.focus_entered.connect(_on_pause_row_focus.bind(b))
	KeyFocus.chain(buttons, true)
	SettingsUi.unify_fonts(rows)

func _make_pause_row(node_name: String, text: String, callback: Callable, row_height: int, kind: SettingsUi.Kind) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.text = text
	btn.tooltip_text = text
	btn.custom_minimum_size = Vector2(0.0, row_height)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 16 if row_height >= 36 else 14)
	btn.pressed.connect(callback)
	btn.set_meta("row_height", row_height)
	btn.set_meta("row_kind", kind)
	if SettingsUi.texture(SettingsUi.OPTION_ART) != null:
		SettingsUi.apply_row(btn, kind, row_height, Color.WHITE)
		_fit_pause_row(btn)
		btn.add_theme_stylebox_override("focus", btn.get_theme_stylebox("hover"))
	return btn

func _fit_pause_row(btn: Button) -> void:
	if SettingsUi.texture(SettingsUi.OPTION_ART) == null:
		return
	var row_height := int(btn.get_meta("row_height", 36))
	var kind: SettingsUi.Kind = btn.get_meta("row_kind", SettingsUi.Kind.OPTION)
	var base_size := 16 if row_height >= 36 else 14
	SettingsUi.apply_font(btn, base_size)
	SettingsUi.fit_text(btn, kind, row_height, base_size, 232.0)

func _pause_row_name_for(key: String) -> String:
	return "PauseRestartButton" if key == "restart" else "PauseLeaveButton"

func _on_pause_row_focus(row: Button) -> void:
	if _pause_armed != "" and row.name != _pause_row_name_for(_pause_armed):
		_disarm_pause()

func _arm_pause(key: String) -> void:
	_pause_armed = key
	_pause_arm_left = PAUSE_CONFIRM_S
	_update_pause_row_texts()

func _disarm_pause() -> void:
	if _pause_armed == "":
		return
	_pause_armed = ""
	_pause_arm_left = 0.0
	_update_pause_row_texts()

func _update_pause_row_texts() -> void:
	var overlay := get_node_or_null("PauseOverlay")
	if overlay == null:
		return
	var restart := overlay.find_child("PauseRestartButton", true, false) as Button
	if restart != null:
		restart.text = Localizer.t("restart_confirm") if _pause_armed == "restart" else Localizer.t("restart")
		_fit_pause_row(restart)
	var leave := overlay.find_child("PauseLeaveButton", true, false) as Button
	if leave != null:
		leave.text = Localizer.t("leave_confirm") if _pause_armed == "leave" else Localizer.t("leave_level")
		_fit_pause_row(leave)

func _on_pause_restart() -> void:
	if not _paused or _leaving:
		return
	if _pause_armed != "restart":
		_arm_pause("restart")
		return
	var table := current_table
	_close_pause()
	start_table(table)

func _on_pause_leave() -> void:
	if not _paused or _leaving:
		return
	if _pause_armed != "leave":
		_arm_pause("leave")
		return
	_close_pause()
	_back_to_select()

# ---------------------------------------------------------------- shared widgets

func _make_icon_button(layout: Control, node_name: String, texture: Texture2D, rect: Rect2, callback: Callable) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.position = rect.position
	btn.size = rect.size
	btn.custom_minimum_size = rect.size
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	btn.pressed.connect(callback)
	layout.add_child(btn)
	if texture != null:
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.texture = texture
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.position = Vector2(5.0, 5.0)
		icon.size = rect.size - Vector2(10.0, 10.0)
		btn.add_child(icon)
		btn.mouse_entered.connect(func(): icon.modulate = Color(1.16, 1.16, 1.16))
		btn.mouse_exited.connect(func(): icon.modulate = Color.WHITE)
		btn.button_down.connect(func(): icon.position.y += 1.0)
		btn.button_up.connect(func(): icon.position.y -= 1.0)
	else:
		var label := Label.new()
		label.name = "Icon"
		label.text = "?"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.set_anchors_preset(Control.PRESET_FULL_RECT)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size", 20)
		label.add_theme_color_override("font_color", UiHelpers.TEXT_PRIMARY)
		btn.add_child(label)
	return btn

# Formats a Localizer string only when it really carries the placeholder, so an un-released key
# (still returning its own name) never raises a formatting error.
func _t_format(key: String, value: Variant) -> String:
	var text := Localizer.t(key)
	if "%" in text:
		return text % value
	return text

func _back_arrow_texture() -> Texture2D:
	return UiHelpers.hires_texture(BACK_ARROW_ART)
