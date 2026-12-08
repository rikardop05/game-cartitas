class_name HelpPanel
extends RefCounted

# The Help overlay, ONE builder for the main menu ("?" badge) and the Level (HUD help / Settings > Help):
# the Fantasy Collection UI pack pieces exactly as the Collection's card detail uses them - dark veil,
# title_plaque_empty with the localized title, description_board (leafy corners and gem at native scale)
# holding the rules, and the red X (button_close_icon_red). The board grows in height up to the screen and,
# when the text still does not fit, the text scrolls INSIDE the board's stone, never over its borders.
# No Game / autoload is named here (the headless suite loads this script without them).

const ART_DIR := "res://assets/ui/collection/"
const PLAQUE_ART := ART_DIR + "title_plaque_empty.png"  # 1074x230
const PLAQUE_ASPECT := 1074.0 / 230.0
const CLOSE_ART := ART_DIR + "button_close_icon_red.png"
const BOARD_ART := ART_DIR + "description_board.png"  # 1538x884
# Same horizontal slices as the Collection detail: leafy corners and the central gem keep their scale.
const BOARD_SLICES := [[0, 340, true], [340, 640, false], [640, 890, true], [890, 1160, false], [1160, 1538, true]]
const FIXED_TOP := 200.0     # source px (alpha-cropped art): leaves, gem and the first carved line
const FIXED_BOTTOM := 175.0  # source px: the lower carved line and the border
const BOARD_SCALE := 0.15    # design px per source px of every fixed piece
const SIDE_SRC := 85.0       # source px of the side border: text starts past it
const DIM := 0.95            # the same veil as the Collection detail (CollectionScreen.DETAIL_DIM)
const MARGIN := 8.0
const CLOSE_PX := 48.0
# W4.2 tabs: the Settings option plates (977x126 / 983x131), centred under the plaque. The touch row is
# TAB_H tall; the art is only as tall as its width gives.
const TAB_H := 30.0
const TAB_ART_W := 170.0
const TAB_ASPECT := 977.0 / 126.0
const TAB_OFF_ART := "res://assets/ui/settings/option_normal.png"
const TAB_ON_ART := "res://assets/ui/settings/option_highlight.png"

# Layout of the pieces for a viewport (pure, so the headless suite can check it).
static func layout(view: Vector2, text_height_at: Callable, tab_h: float = 0.0) -> Dictionary:
	var landscape := view.x >= view.y
	var plaque_h := 46.0 if landscape else 48.0
	var plaque_w := minf(plaque_h * PLAQUE_ASPECT, view.x - 2.0 * (MARGIN + CLOSE_PX + 8.0))
	plaque_h = plaque_w / PLAQUE_ASPECT
	var board_w := minf(view.x - 2.0 * MARGIN, 470.0 if landscape else 340.0)
	var gap := 6.0
	var bottom_margin := 8.0 if landscape else 24.0  # the portrait bottom keeps clear of the gesture bar
	# Symmetric: ~14 design px (28 px on a 1280x720 window) of stone between each border and the text.
	var inset_x := SIDE_SRC * BOARD_SCALE + 14.0
	var inset_top := FIXED_TOP * BOARD_SCALE + 2.0
	var inset_bottom := FIXED_BOTTOM * BOARD_SCALE + 2.0
	var text_w := board_w - 2.0 * inset_x
	var max_board_h := view.y - MARGIN - plaque_h - gap - bottom_margin - tab_h  # tab_h: the Rules / How to play row (0 without tabs)
	# Largest type that makes the whole text fit; below 11 px it scrolls instead.
	var size := 14
	var wanted_h := 0.0
	while size >= 11:
		wanted_h = float(text_height_at.call(size, text_w)) + inset_top + inset_bottom
		if wanted_h <= max_board_h:
			break
		size -= 1
	size = maxi(size, 11)
	wanted_h = float(text_height_at.call(size, text_w)) + inset_top + inset_bottom
	# With tabs both pages share one board, as tall as the screen allows (How to play needs the room).
	var board_h := max_board_h if tab_h > 0.0 else minf(wanted_h, max_board_h)
	var stack_h := plaque_h + gap + tab_h + board_h
	var top := maxf(MARGIN, (view.y - bottom_margin - stack_h) * 0.5)
	var plaque := Rect2((view.x - plaque_w) * 0.5, top, plaque_w, plaque_h)
	var tabs := Rect2((view.x - board_w) * 0.5, plaque.end.y + gap, board_w, tab_h) if tab_h > 0.0 else Rect2()
	var board := Rect2((view.x - board_w) * 0.5, plaque.end.y + gap + tab_h, board_w, board_h)
	var text := Rect2(board.position + Vector2(inset_x, inset_top), Vector2(text_w, board_h - inset_top - inset_bottom))
	return {
		"plaque": plaque, "board": board, "text": text, "font_size": size, "tabs": tabs,
		"scrolls": wanted_h > max_board_h + 0.5,
		"close": Rect2(view.x - MARGIN - CLOSE_PX, MARGIN, CLOSE_PX, CLOSE_PX),
	}

# The overlay Control, sized to `view`. `title` and `body` are already localized by the caller (Localizer);
# `on_close` runs for the red X and for a tap on the veil (the owner also wires Esc / Back).
## `options` (all optional): "tabs" (bool) adds the Rules / How to play tabs (W4.2); "review" (Callable) shows
## "Replay tutorial" on the How to play page (the main menu's Help only).
static func build(view: Vector2, title: String, body: String, on_close: Callable, options: Dictionary = {}) -> Control:
	var tabs_on := bool(options.get("tabs", false))
	var root := Control.new()
	root.name = "HelpPanel"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiHelpers.warm_theme()
	# The veil closes on a tap outside, so the overlay can never trap the player (always the first child).
	var shade := ColorRect.new()
	shade.name = "Shade"
	shade.color = Color(0, 0, 0, DIM)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed:
			on_close.call())
	root.add_child(shade)

	var probe := Label.new()
	probe.theme = root.theme
	probe.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	probe.text = body
	var measure := func(font_size: int, width: float) -> float:
		# Wrapped lines x (glyph height + the Label's line spacing), plus a little air.
		var font := probe.get_theme_font("font")
		var line_h := font.get_height(font_size)
		var lines := roundf(font.get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, width, font_size).y / maxf(1.0, line_h))
		return lines * (line_h + float(probe.get_theme_constant("line_spacing"))) + 6.0
	var spec := layout(view, measure, TAB_H if tabs_on else 0.0)
	probe.free()
	var plaque_rect: Rect2 = spec["plaque"]
	var board_rect: Rect2 = spec["board"]
	var text_rect: Rect2 = spec["text"]

	var board := UiHelpers.sliced_panel(UiHelpers.hires_texture(BOARD_ART), board_rect.size, BOARD_SLICES,
		FIXED_TOP, FIXED_BOTTOM, BOARD_SCALE, "help_board")
	board.name = "HelpBoard"
	board.position = board_rect.position
	root.add_child(board)

	var plaque := TextureRect.new()
	plaque.name = "HelpPlaque"
	plaque.texture = UiHelpers.hires_texture(PLAQUE_ART)
	plaque.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plaque.stretch_mode = TextureRect.STRETCH_SCALE
	plaque.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	plaque.position = plaque_rect.position
	plaque.size = plaque_rect.size
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(plaque)
	var heading := Label.new()
	heading.name = "HelpTitle"
	heading.text = title
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.add_theme_color_override("font_color", UiHelpers.GOLD)
	UiHelpers.add_text_shadow(heading)
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title_rect := Rect2(plaque_rect.position + Vector2(plaque_rect.size.x * 0.2, plaque_rect.size.y * 0.16),
		Vector2(plaque_rect.size.x * 0.6, plaque_rect.size.y * 0.72))  # below the plaque's gem
	heading.position = title_rect.position
	heading.size = title_rect.size
	heading.add_theme_font_size_override("font_size", int(minf(20.0, plaque_rect.size.y * 0.5)))
	root.add_child(heading)

	# The rules, inside the board's stone; scrolls there when even the smallest type does not fit.
	var scroll := ScrollContainer.new()
	scroll.name = "HelpScroll"
	scroll.position = text_rect.position
	scroll.size = text_rect.size
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	root.add_child(scroll)
	var label := Label.new()
	label.name = "HelpText"
	label.text = body
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.custom_minimum_size = Vector2(text_rect.size.x - (10.0 if bool(spec["scrolls"]) else 0.0), 0.0)
	if tabs_on and not bool(spec["scrolls"]):
		# With tabs the board is always tall: a short text sits in the middle of its stone, not at the top.
		label.custom_minimum_size.y = text_rect.size.y
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", int(spec["font_size"]))
	label.add_theme_color_override("font_color", UiHelpers.TEXT_PRIMARY)
	UiHelpers.add_text_shadow(label, 3)
	scroll.add_child(label)

	if tabs_on:
		_add_tabs(root, spec, scroll, options.get("review", Callable()))

	root.add_child(_close_button(spec["close"], on_close))
	return root

# The two tabs under the plaque (the Settings option plates: highlighted = active) and the How to play
# page, which takes the Rules text's place inside the same board.
static func _add_tabs(root: Control, spec: Dictionary, rules_scroll: Control, review: Callable) -> void:
	var tabs_rect: Rect2 = spec["tabs"]
	var text_rect: Rect2 = spec["text"]
	var how := HowToPlay.create(text_rect.size, review)
	how.position = text_rect.position
	how.visible = false
	root.add_child(how)
	var tab_w := minf(TAB_ART_W, (tabs_rect.size.x - 6.0) * 0.5)
	var art_h := minf(TAB_H, tab_w / TAB_ASPECT)
	var buttons: Array[Button] = []
	var faces: Array[TextureRect] = []
	var show := func(which: int):
		rules_scroll.visible = which == 0
		how.visible = which == 1
		for i in 2:
			faces[i].texture = UiHelpers.hires_texture(TAB_ON_ART if i == which else TAB_OFF_ART)
			buttons[i].set_meta("active", i == which)
	for i in 2:
		var btn := Button.new()
		btn.name = "HelpTabRules" if i == 0 else "HelpTabHow"
		btn.flat = true
		btn.focus_mode = Control.FOCUS_ALL
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		var text := Localizer.t("help_tab_rules" if i == 0 else "help_tab_how")
		btn.set_meta("label", text)
		btn.tooltip_text = text
		btn.size = Vector2(tab_w, tabs_rect.size.y)
		btn.position = Vector2(tabs_rect.get_center().x + (-tab_w - 3.0 if i == 0 else 3.0), tabs_rect.position.y)
		var face := TextureRect.new()
		face.name = "Face"
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_SCALE
		face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.position = Vector2(0.0, (tabs_rect.size.y - art_h) * 0.5)
		face.size = Vector2(tab_w, art_h)
		btn.add_child(face)
		var label := Label.new()
		label.name = "TabText"
		label.text = text
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# The stone is only ~70% of the plate's height, but the text is allowed the whole plate (no vertical
		# clip) so it can use the largest type its width allows (W4.2 review: tabs read small in portrait).
		label.position = face.position + Vector2(tab_w * 0.1, -1.0)  # the font sits low in its line
		label.size = Vector2(tab_w * 0.8, art_h)
		label.theme = root.theme  # measure with the real (warm theme) font, not the engine default
		var font := label.get_theme_font("font")
		var px := 15
		while px > 8 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > label.size.x - 2.0:
			px -= 1
		label.add_theme_font_size_override("font_size", px)
		label.add_theme_color_override("font_color", UiHelpers.GOLD)
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		label.add_theme_constant_override("outline_size", 2)
		btn.add_child(label)
		root.add_child(btn)
		buttons.append(btn)
		faces.append(face)
	for i in 2:
		buttons[i].pressed.connect(show.bind(i))
	show.call(0)

# The red X of the pack (a 48 px touch target); the same action as Back / Esc.
static func _close_button(rect: Rect2, on_close: Callable) -> Button:
	var close := Button.new()
	close.name = "HelpClose"
	close.tooltip_text = Localizer.t("close")
	close.set_meta("label", Localizer.t("close"))
	close.position = rect.position
	close.custom_minimum_size = rect.size
	close.size = rect.size
	for style_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		close.add_theme_stylebox_override(style_name, StyleBoxEmpty.new())
	var icon := TextureRect.new()
	icon.name = "CloseIcon"
	icon.texture = UiHelpers.hires_texture(CLOSE_ART)
	icon.set_meta("source_path", CLOSE_ART)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	close.add_child(icon)
	if icon.texture == null:
		close.text = "×"
	close.pressed.connect(on_close)
	return close
