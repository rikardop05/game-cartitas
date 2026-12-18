class_name SettingsUi
extends RefCounted

const Typography := preload("res://scripts/ui/ui_typography.gd")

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
# Vertical stone band of the header art, as fractions of the displayed plate height (measured
# from the art): the title is fitted and centred inside it, never on the ornaments above/below.
const HEADER_TEXT_BAND := Rect2(0.0, 0.26, 1.0, 0.48)
# The Pause plate: same art and slices as the header but without the gear, so its title centres on
# the whole free stone (x ~95..565 of 655) instead of the part right of the gear.
const PAUSE_HEADER_ART := DIR + "pause_header.png"
const PAUSE_TEXT_LEFT_SRC := 95.0
const PAUSE_TEXT_RIGHT_SRC := 90.0

# Where the version footer sits on the Options panel art, as panel fractions: the plain stone of the
# bottom frame between the check badge and the right corner block.
const VERSION_BAND := Rect2(0.60, 0.885, 0.22, 0.07)

# Text sits this far in from the gem ends of a row.
const ROW_TEXT_MARGIN := 22

enum Kind { OPTION, VARIANT, RESET }

static func texture(path: String) -> Texture2D:
	return UiHelpers.hires_texture(path)

# The pack's bitmap font (glyph colours are painted in: keep font_color white, no outline).
static func font(size: int = 16, node: Control = null) -> Font:
	if ResourceLoader.exists(FONT_PATH):
		return Typography.game_font(size, Typography.canvas_scale(node))
	return null

# Panel text in the pack font (when present).
static func apply_font(node: Control, size: int, role: int = Typography.Role.ACTION) -> void:
	if Typography.role_uses_game_font(role):
		node.add_theme_color_override("font_color", Color.WHITE)
		node.add_theme_color_override("font_hover_color", Color.WHITE)
		node.add_theme_color_override("font_pressed_color", Color.WHITE)
		node.add_theme_color_override("font_focus_color", Color.WHITE)
		node.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0))
		node.add_theme_constant_override("outline_size", 0)
	Typography.apply_role(node, role, size)

# The footer sits on the panel's light beige stone: dark ink with a thin light rim reads far better than
# the light-on-light it had (~2.5:1 on the Note9).
const VERSION_TEXT_COLOR := Color(0.16, 0.08, 0.04)
const VERSION_OUTLINE_COLOR := Color(1.0, 0.95, 0.82, 0.9)
const VERSION_OUTLINE_SIZE := 1

# The game version, read from the single source (project.godot application/config/version, W3.3).
static func version_text() -> String:
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	return "" if version.is_empty() else Localizer.t("settings_version") % version

# Compact version footer for a Settings panel (menu and Level use the same one). It is laid
# over the light bottom stone, right of the centred check badge, so it never moves a row. Keep
# this metadata line in the explicit support font: the painted period is optically a middle dot.
static func version_footer() -> Control:
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	if version.is_empty():
		return null
	var parts := Localizer.t("settings_version").split("%s")
	var row := HBoxContainer.new()
	row.name = "SettingsVersion"
	row.tooltip_text = version_text()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 3)
	row.anchor_left = VERSION_BAND.position.x
	row.anchor_right = VERSION_BAND.end.x
	row.anchor_top = VERSION_BAND.position.y
	row.anchor_bottom = VERSION_BAND.end.y
	var word := Label.new()
	word.name = "SettingsVersionWord"
	word.text = parts[0].strip_edges()
	word.mouse_filter = Control.MOUSE_FILTER_IGNORE
	word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	word.size_flags_vertical = Control.SIZE_FILL
	Typography.apply_role(word, Typography.Role.META, 10)
	# Plain white pack font on the stone read ~2.5:1 (Note9, W3.3): dark ink + thin light rim.
	word.add_theme_color_override("font_color", VERSION_TEXT_COLOR)
	word.add_theme_color_override("font_outline_color", VERSION_OUTLINE_COLOR)
	word.add_theme_constant_override("outline_size", VERSION_OUTLINE_SIZE)
	if not word.text.is_empty():
		row.add_child(word)
	var number := Label.new()
	number.name = "SettingsVersionNumber"
	number.text = version + (parts[1].strip_edges() if parts.size() > 1 else "")
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.size_flags_vertical = Control.SIZE_FILL
	Typography.apply_role(number, Typography.Role.META, 10)
	number.add_theme_color_override("font_color", VERSION_TEXT_COLOR)
	number.add_theme_color_override("font_outline_color", VERSION_OUTLINE_COLOR)
	number.add_theme_constant_override("outline_size", VERSION_OUTLINE_SIZE)
	row.add_child(number)
	return row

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
static func fit_text(btn: Button, kind: Kind, row_height: int, size: int, max_bar_width: float,
		inner_clearance_ratio: float = 0.0) -> void:
	var tex := texture(RESET_ART if kind == Kind.RESET else OPTION_ART)
	if tex == null:
		return
	var aspect := float(tex.get_width()) / float(tex.get_height())
	var bar_w := minf(max_bar_width, float(row_height) * aspect)
	# OPTION_SLICES delimit the painted stone miolo between the fixed gem end-caps. The
	# menu Options page requests its 10% clearance relative to this inner width. Other
	# existing Settings panels retain their former 10%-of-art inset unless they opt in.
	var inner_left_fraction := RESET_MARGINS.position.x
	var inner_right_fraction := RESET_MARGINS.position.x
	if kind != Kind.RESET:
		inner_left_fraction = float(OPTION_SLICES[0][1]) / float(tex.get_width())
		inner_right_fraction = 1.0 - float(OPTION_SLICES[2][0]) / float(tex.get_width())
	var inner_fraction := maxf(0.0, 1.0 - inner_left_fraction - inner_right_fraction)
	var left_margin_fraction := maxf(0.10, inner_left_fraction)
	var right_margin_fraction := maxf(0.10, inner_right_fraction)
	if inner_clearance_ratio > 0.0:
		left_margin_fraction = inner_left_fraction + inner_fraction * inner_clearance_ratio
		right_margin_fraction = inner_right_fraction + inner_fraction * inner_clearance_ratio
	var left_margin := ceilf(bar_w * left_margin_fraction)
	var right_margin := ceilf(bar_w * right_margin_fraction)
	var safe_rect := Rect2(left_margin, 0.0, maxf(1.0, bar_w - left_margin - right_margin), float(row_height))
	Typography.set_button_safe_area(btn, safe_rect, Vector2(bar_w, float(row_height)))
	Typography.fit_button(btn, safe_rect, Typography.Role.ACTION, size, Typography.role_floor(Typography.Role.ACTION))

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
		var safe := Typography.text_safe_rect(btn)
		btn.add_theme_font_size_override("font_size", smallest)
		Typography.apply_role(btn, Typography.Role.ACTION, smallest)
		Typography.center_button_ink(btn, safe)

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

# W2.1 Sound page, shared by the menu Options and the in-Level gear panel so both stay identical:
# one labelled VolumeRow per category, then "Restore defaults". [category, label key]; "" is the
# General level (it carries the mute). Ambient has a bus and a saved level (Game.bus_volume) but no
# row until the game ships ambient sound: add ["ambient", "volume_ambient"] here then.
const SOUND_ROWS := [["", "volume_master"], ["music", "volume_music"], ["sfx", "volume_sfx"]]

static func add_sound_rows(rows: VBoxContainer, row_height: int, landscape: bool, on_changed: Callable, on_restore: Callable) -> void:
	var label_size := 12 if landscape else 14
	for entry in SOUND_ROWS:
		var category: String = entry[0]
		var label := Label.new()
		label.name = "VolumeLabel_" + ("master" if category.is_empty() else category)
		label.text = Localizer.t(entry[1])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		apply_font(label, label_size, Typography.Role.SECONDARY)
		rows.add_child(label)
		var volume := VolumeRow.new(row_height, category, false)
		volume.tooltip_text = label.text
		volume.custom_minimum_size.x = 0
		volume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var backing: StyleBox = StyleBoxEmpty.new()
		if not landscape and texture(OPTION_ART) != null:
			backing = row_style(OPTION_ART, row_height)
		volume.add_theme_stylebox_override("panel", backing)
		if on_changed.is_valid():
			volume.changed.connect(on_changed)
		rows.add_child(volume)
	# Last row: [note badge = Mute] and [Restore defaults] filling the rest. The mute keeps every level
	# (General goes to 0 and comes back to its last value). The badge is icon only (gold note = on,
	# greyed note = muted), tooltip "Mute", with a 44 px touch target that overhangs the row.
	var bottom := HBoxContainer.new()
	bottom.name = "SoundActions"
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", SOUND_ACTION_GAP)
	rows.add_child(bottom)
	# Capped: the gem ends scale with the height, and at the tall portrait rows they would eat the label.
	var plate_height := minf(float(row_height), SOUND_ACTION_MAX_HEIGHT)
	var slot := Control.new()
	slot.name = "MuteSlot"
	slot.custom_minimum_size = Vector2(MUTE_TOUCH_SIZE, plate_height)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(slot)
	var mute := Button.new()
	mute.name = "MuteButton"
	mute.tooltip_text = Localizer.t("audio_mute")
	mute.focus_mode = Control.FOCUS_ALL
	mute.expand_icon = true
	mute.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mute.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	var badge_pad := (MUTE_TOUCH_SIZE - plate_height * MUTE_BADGE_SHARE) * 0.5
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var empty := StyleBoxEmpty.new()
		empty.set_content_margin_all(badge_pad)
		mute.add_theme_stylebox_override(state, empty)
	mute.position = Vector2(0.0, (plate_height - MUTE_TOUCH_SIZE) * 0.5)
	mute.size = Vector2(MUTE_TOUCH_SIZE, MUTE_TOUCH_SIZE)
	mute.mouse_entered.connect(func(): mute.modulate = Color(1.12, 1.12, 1.12))
	mute.mouse_exited.connect(func(): mute.modulate = Color.WHITE)
	_set_mute_glyph(mute)
	# A slider dragged to 0 (or back) mutes too: keep the plate's glyph in step.
	for node in rows.find_children("*", "VolumeRow", true, false):
		node.connect("changed", func(_v = null): _set_mute_glyph(mute))
	mute.pressed.connect(func():
		var game := (Engine.get_main_loop() as SceneTree).root.get_node("Game")
		game.set_sound(not game.sound_enabled())
		_set_mute_glyph(mute)
		for node in rows.find_children("*", "VolumeRow", true, false):
			node.call("_sync")
		if on_changed.is_valid():
			on_changed.call())
	slot.add_child(mute)
	var restore := small_plate_button("AudioRestoreButton", Localizer.t("audio_restore_defaults"),
		Vector2(SOUND_ROW_WIDTH - MUTE_TOUCH_SIZE - SOUND_ACTION_GAP, plate_height), SOUND_ACTION_FONT_SIZE, OPTION_VARIANT_ART)
	restore.pressed.connect(on_restore)
	bottom.add_child(restore)

const SOUND_ROW_WIDTH := 260.0
const SOUND_ACTION_MAX_HEIGHT := 28.0
const SOUND_ACTION_GAP := 6
const SOUND_ACTION_FONT_SIZE := 14
# Mute badge: touch target (design px, overhangs the row) and the drawn badge height vs the row.
const MUTE_TOUCH_SIZE := 44.0
const MUTE_BADGE_SHARE := 1.3
# Clear stone between a small plate's label and its gem ends (design px), as on the full rows.
const SMALL_PLATE_GEM_CLEARANCE := 4.0
const SMALL_PLATE_GLYPH_SHARE := 0.55
# Fixed gem ends of the option plates (src px of the 977 px art); the stone between them stretches.
const OPTION_SLICES := [[0, 110, true], [110, 867, false], [867, 977, true]]

# W2.10 Display page (PC only), shared by the menu Options and the Level gear panel. `make_row` is the
# screen's own option-row factory: make_row.call(node_name, text, callback, index) -> Control, so
# the rows look exactly like the main page. `refresh` rebuilds the page (after a change, and when the
# "Keep these settings?" countdown ends or is answered).
#
# On a phone the same page slot is the Device page (W2.9): Vibration (and, later, the refresh rate).
# `device_page` forces that content (tests run on PC).
static func extra_page_available() -> bool:
	var game := (Engine.get_main_loop() as SceneTree).root.get_node("Game")
	return DisplaySettings.is_supported() or DisplaySettings.simulate_phone or bool(game.call("haptics_supported"))

static func extra_page_title_key() -> String:
	return "display_label" if DisplaySettings.is_supported() else "device_label"

static func add_display_rows(rows: VBoxContainer, row_height: int, landscape: bool, make_row: Callable, refresh: Callable, device_page: bool = false) -> void:
	var game := (Engine.get_main_loop() as SceneTree).root.get_node("Game")
	if device_page or not DisplaySettings.is_supported():
		# Device page: the gyroscope parallax (when there is a sensor) and Vibration.
		var index := 0
		if gyro_on_device_page():
			rows.add_child(make_row.call("GyroParallaxButton", gyro_text(game), func():
				game.call("set_gyro_parallax_enabled", not bool(game.call("gyro_parallax_enabled")))
				refresh.call(), index))
			index += 1
		rows.add_child(make_row.call("HapticsButton", haptics_text(game), func():
			game.call("set_haptics_enabled", not bool(game.call("haptics_enabled")))
			if bool(game.call("haptics_enabled")):
				# Let the player feel it (Game.HAPTIC_TRIO_MS, read off the script: Game is passed untyped).
				game.call("vibrate", int(game.get_script().get_script_constant_map().get("HAPTIC_TRIO_MS", 35)))
			refresh.call(), index))
		return
	if DisplaySettings.pending():
		_add_display_keep(rows, row_height, landscape, game, refresh)
		return
	if DisplaySettings.picking():
		_add_display_picker(rows, row_height, landscape, game, make_row, refresh)
		return
	var settings: Dictionary = game.settings
	var index := 0
	for key in DisplaySettings.row_keys(settings):
		var row: Control
		# Mode / Resolution / Monitor / FPS limit open the list of what the row offers; VSync is a toggle.
		var open_list := func():
			DisplaySettings.open_picker(key)
			refresh.call()
		match key:
			"display_mode":
				row = make_row.call("DisplayModeButton", DisplaySettings.mode_text(settings), open_list, index)
			"window_size":
				row = make_row.call("DisplaySizeButton", DisplaySettings.size_text(settings, landscape), open_list, index)
			"monitor":
				row = make_row.call("DisplayMonitorButton", DisplaySettings.monitor_text(settings), open_list, index)
			"vsync":
				row = make_row.call("DisplayVsyncButton", DisplaySettings.vsync_text(settings), func():
					DisplaySettings.change(game, "vsync", not DisplaySettings.vsync(settings))
					refresh.call(), index)
			"fps_limit":
				row = make_row.call("DisplayFpsButton", DisplaySettings.fps_text(settings), open_list, index)
		if row != null:
			if DisplaySettings.locked(key) and row is BaseButton:
				# Embedded in the editor / --window: the row says so and does not pretend to work.
				(row as BaseButton).disabled = true
			rows.add_child(row)
		index += 1

# The list a Display row opened: its name, then one plate per option (scrolls past four), the current one
# marked with dots. Picking applies it at once (mode / resolution / monitor then open "Keep these settings?").
# The check / X on the panel close the list without changing anything.
const PICKER_VISIBLE_ROWS := 4

static func _add_display_picker(rows: VBoxContainer, row_height: int, landscape: bool, game: Node, make_row: Callable, refresh: Callable) -> void:
	var key := DisplaySettings.picker_key()
	var caption := Label.new()
	caption.name = "DisplayPickCaption"
	caption.text = DisplaySettings.picker_caption(key)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	apply_font(caption, 14 if landscape else 16, Typography.Role.SECONDARY)
	rows.add_child(caption)
	var options := DisplaySettings.picker_options(key, landscape)
	var current := DisplaySettings.picker_current_index(game.settings, key, landscape)
	var separation := 4
	var scroll := ScrollContainer.new()
	scroll.name = "DisplayChoiceScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var visible_rows := mini(options.size(), PICKER_VISIBLE_ROWS)
	scroll.custom_minimum_size.y = float(visible_rows * row_height + (visible_rows - 1) * separation)
	var list := VBoxContainer.new()
	list.name = "DisplayChoiceList"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", separation)
	scroll.add_child(list)
	for i in options.size():
		var value = options[i]["value"]
		var label := str(options[i]["label"])
		if i == current:
			label = "> %s <" % label  # plain ASCII: the pack font has no middle dot / bullet
		var row: Control = make_row.call("DisplayChoice%d" % i, label, func():
			DisplaySettings.choose(game, key, value)
			refresh.call(), i)
		row.set_meta("choice_value", value)
		list.add_child(row)
	rows.add_child(scroll)
	# Bring the current choice into view when the list is longer than the window.
	scroll.set_deferred("scroll_vertical", maxi(0, current - (PICKER_VISIBLE_ROWS - 1)) * (row_height + separation))

# Landscape on PC: the Sound and Display page buttons share one row (two pack plates), so the main
# page keeps its height (the landscape panel has no room for one more full row).
static func page_pair_row(row_height: int, sound_cb: Callable, display_cb: Callable) -> HBoxContainer:
	var pair := HBoxContainer.new()
	pair.name = "PageButtons"
	pair.alignment = BoxContainer.ALIGNMENT_CENTER
	pair.add_theme_constant_override("separation", SOUND_ACTION_GAP)
	var plate := Vector2((SOUND_ROW_WIDTH - SOUND_ACTION_GAP) * 0.5, float(row_height))
	var sound := small_plate_button("SoundPageButton", Localizer.t("sound_label"), plate, SOUND_ACTION_FONT_SIZE, OPTION_ART)
	sound.pressed.connect(sound_cb)
	pair.add_child(sound)
	var display := small_plate_button("DisplayPageButton", Localizer.t(extra_page_title_key()), plate, SOUND_ACTION_FONT_SIZE, OPTION_VARIANT_ART)
	display.pressed.connect(display_cb)
	pair.add_child(display)
	return pair

# Rows of the Display page right now (the keep prompt takes 3).
static func display_row_count(settings: Dictionary) -> int:
	if not DisplaySettings.is_supported():
		return 1 + (1 if gyro_on_device_page() else 0)  # Device page: [gyroscope] + Vibration
	if DisplaySettings.picking() and not DisplaySettings.pending():
		return 5  # heading + four plates: the same height as the fullest page
	return 3 if DisplaySettings.pending() else DisplaySettings.row_keys(settings).size()

# On a phone the gyroscope row lives on the Device page (keeps the landscape main page at 5 rows);
# on PC (a test-forced sensor) it stays on the main page.
static func gyro_on_device_page() -> bool:
	var tilt := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("DeviceTiltService")
	return tilt != null and bool(tilt.call("is_available")) and not DisplaySettings.is_supported()

static func gyro_on_main_page() -> bool:
	var tilt := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("DeviceTiltService")
	return tilt != null and bool(tilt.call("is_available")) and DisplaySettings.is_supported()

static func gyro_text(game: Node) -> String:
	return "%s: %s" % [Localizer.t("gyro_parallax_label"), Localizer.t("option_on" if bool(game.call("gyro_parallax_enabled")) else "option_off")]

static func haptics_text(game: Node) -> String:
	return Localizer.t("settings_haptics") % Localizer.t("option_on" if bool(game.call("haptics_enabled")) else "option_off")

# "Keep these settings?" + "Reverting in N s" + [Keep] [Revert]. A Timer on the countdown label
# refreshes the seconds and rebuilds the page once the change is kept or reverted (also by timeout).
static func _add_display_keep(parent_rows: VBoxContainer, row_height: int, landscape: bool, game: Node, refresh: Callable) -> void:
	var label_size := 12 if landscape else 14
	# Centred in the height the panel body leaves under the title.
	var rows := VBoxContainer.new()
	rows.name = "DisplayKeepBlock"
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 6)
	parent_rows.add_child(rows)
	parent_rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var holder := parent_rows.get_parent() as Control
	if holder is HBoxContainer:  # landscape rows sit in a centring HBox
		holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var prompt := Label.new()
	prompt.name = "DisplayKeepPrompt"
	prompt.text = Localizer.t("display_keep_prompt")
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	apply_font(prompt, label_size + 2, Typography.Role.SECONDARY)
	rows.add_child(prompt)
	# What was just changed, so the prompt is not a blank screen that hides the new value.
	var summary_text := DisplaySettings.pending_summary(game.settings, landscape)
	if summary_text != "":
		var summary := Label.new()
		summary.name = "DisplayKeepChange"
		summary.text = summary_text
		summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
		summary.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
		apply_font(summary, label_size + 2, Typography.Role.SECONDARY)
		rows.add_child(summary)
	var countdown := Label.new()
	countdown.name = "DisplayKeepCountdown"
	countdown.text = Localizer.t("display_keep_countdown") % DisplaySettings.seconds_left()
	countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	countdown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	apply_font(countdown, label_size, Typography.Role.SECONDARY)
	rows.add_child(countdown)
	var tick := Timer.new()
	tick.wait_time = 0.2
	tick.autostart = true
	tick.timeout.connect(func():
		if not DisplaySettings.pending():
			tick.stop()
			refresh.call()
			return
		countdown.text = Localizer.t("display_keep_countdown") % DisplaySettings.seconds_left())
	countdown.add_child(tick)
	var actions := HBoxContainer.new()
	actions.name = "DisplayKeepActions"
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", SOUND_ACTION_GAP)
	rows.add_child(actions)
	var plate := Vector2((SOUND_ROW_WIDTH - SOUND_ACTION_GAP) * 0.5, minf(float(row_height), SOUND_ACTION_MAX_HEIGHT))
	var keep := small_plate_button("DisplayKeepButton", Localizer.t("display_keep"), plate, SOUND_ACTION_FONT_SIZE, OPTION_ART)
	keep.pressed.connect(func():
		DisplaySettings.keep(game)
		refresh.call())
	actions.add_child(keep)
	var revert := small_plate_button("DisplayRevertButton", Localizer.t("display_revert"), plate, SOUND_ACTION_FONT_SIZE, OPTION_VARIANT_ART)
	revert.pressed.connect(func():
		DisplaySettings.revert(game)
		refresh.call())
	actions.add_child(revert)

# Drawn width of one gem end of a small plate `height` tall (the 110 px end of the 126 px tall art).
static func small_plate_gem_width(height: float) -> float:
	return height * 110.0 / 126.0

static func _set_mute_glyph(btn: Button) -> void:
	var game := (Engine.get_main_loop() as SceneTree).root.get_node("Game")
	btn.icon = texture(MUSIC_ON_ART if game.sound_enabled() else MUSIC_OFF_ART)
	btn.set_meta("muted", not game.sound_enabled())

# A short pack plate (the option bar sliced: gem ends fixed, stone stretched) with a label, and an
# optional glyph: for two plates sharing one row. Hover / press tint the art like the full rows.
static func small_plate_button(node_name: String, text: String, plate_size: Vector2, font_size: int, art_path: String, with_glyph: bool = false) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.text = text
	btn.tooltip_text = text
	btn.custom_minimum_size = plate_size
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.expand_icon = false
	btn.add_theme_constant_override("icon_max_width", int(plate_size.y * SMALL_PLATE_GLYPH_SHARE))
	btn.add_theme_constant_override("h_separation", 2)
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	# The gem ends are drawn at the plate's height; text keeps just clear of them.
	var text_margin := small_plate_gem_width(plate_size.y) + SMALL_PLATE_GEM_CLEARANCE
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var empty := StyleBoxEmpty.new()
		empty.content_margin_left = text_margin
		empty.content_margin_right = text_margin
		btn.add_theme_stylebox_override(state, empty)
	var tex := texture(art_path)
	if tex != null:
		var art := UiHelpers.sliced_bar(tex, plate_size, OPTION_SLICES, "settings_small_plate_" + art_path.get_file())
		art.name = "PlateArt"
		art.show_behind_parent = true
		art.set_meta("source_path", art_path)
		btn.add_child(art)
		btn.mouse_entered.connect(func(): art.modulate = Color(1.12, 1.12, 1.12))
		btn.mouse_exited.connect(func(): art.modulate = Color.WHITE)
		btn.button_down.connect(func(): art.modulate = Color(0.85, 0.85, 0.85))
		btn.button_up.connect(func(): art.modulate = Color(1.12, 1.12, 1.12) if btn.is_hovered() else Color.WHITE)
	apply_font(btn, font_size, Typography.Role.ACTION)
	var inner := plate_size.x - text_margin * 2.0 - 4.0
	if with_glyph:
		inner -= plate_size.y * SMALL_PLATE_GLYPH_SHARE + 2.0
	var text_left := text_margin + (plate_size.y * SMALL_PLATE_GLYPH_SHARE + 2.0 if with_glyph else 0.0)
	var safe := Rect2(text_left, 0.0, maxf(1.0, inner), plate_size.y)
	Typography.set_button_safe_area(btn, safe, plate_size)
	Typography.fit_button(btn, safe, Typography.Role.ACTION, font_size, Typography.role_floor(Typography.Role.ACTION))
	return btn

# Which of the two idle plates a row uses (alternating keeps the stack from looking copy-pasted).
static func kind_for_index(index: int) -> Kind:
	return Kind.VARIANT if index % 2 == 1 else Kind.OPTION

# The localized title plate: the header art (gear included) drawn sliced at `height`, with the text
# (already localized by the caller) centred on its stone. The plate is as wide as its text needs.
static func title_plate(node_name: String, text: String, height: float, font_size: int, font_color: Color,
		max_width: float = 0.0, art_path: String = HEADER_ART, text_left_src: float = HEADER_LEFT_SRC,
		text_right_src: float = HEADER_RIGHT_SRC, inner_clearance_ratio: float = 0.0) -> Control:
	var tex := texture(art_path)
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
	label.add_theme_color_override("font_color", font_color)
	apply_font(label, font_size, Typography.Role.TITLE)
	var face := label.get_theme_font("font")
	var left := text_left_src * scale
	var right := text_right_src * scale
	var text_width := 0.0
	var required_width := 0.0
	if face != null:
		text_width = Typography.visual_bounds(face, text, font_size).size.x
		var center_width := text_width
		if inner_clearance_ratio > 0.0:
			center_width = text_width / maxf(0.01, 1.0 - 2.0 * inner_clearance_ratio)
		required_width = left + right + center_width + (0.0 if inner_clearance_ratio > 0.0 else 18.0)
		# A long translation shrinks its type instead of widening the plate past the panel's body.
		while max_width > 0.0 and font_size > Typography.role_floor(Typography.Role.TITLE) and required_width > max_width:
			font_size -= 1
			face = font(font_size, label)
			text_width = Typography.visual_bounds(face, text, font_size).size.x
			center_width = text_width / maxf(0.01, 1.0 - 2.0 * inner_clearance_ratio) if inner_clearance_ratio > 0.0 else text_width
			required_width = left + right + center_width + (0.0 if inner_clearance_ratio > 0.0 else 18.0)
		apply_font(label, font_size, Typography.Role.TITLE)
	var width := maxf(floorf(649.0 * scale), ceilf(required_width))
	holder.custom_minimum_size = Vector2(width, height)
	holder.size = Vector2(width, height)
	if tex != null:
		var art := UiHelpers.sliced_bar(tex, Vector2(width, height), HEADER_SLICES, "settings_ui_header")
		art.name = "TitleArt"
		art.set_meta("source_path", art_path)
		holder.add_child(art)
	# Fit and optically centre the title in the painted stone band (not the full plate), keeping
	# an even margin from the rim above and below like the map's top bar.
	var band := Rect2(Vector2(left, height * HEADER_TEXT_BAND.position.y),
		Vector2(maxf(8.0, width - left - right), height * HEADER_TEXT_BAND.size.y))
	# The plate has its own floor (10): its stone band is shorter than the TITLE role floor, so
	# the title must be allowed to shrink instead of overrunning the painted rim vertically.
	Typography.fit_label(label, band.grow(-2.0), Typography.Role.TITLE, font_size, 10)
	holder.add_child(label)
	return holder
