class_name HeroCardReveal
extends Control

# Full-screen reveal of a freshly unlocked Hero Card, shown over the victory composition.
# Sequence (~2.5 s, tweens only): dim -> card back rises with a pulsing glow -> Y flip
# (scale.x 1 -> 0 -> 1) onto the face -> gold rays and sparks -> title + name -> lore ->
# buttons. Any tap during the animation jumps to the final state. Landscape also shows the
# Hero (expression "sequence") beside the card when the face is final art.
# Pure UI: it emits signals and the owner decides what they do (marking the card seen,
# closing, opening the Collection).

const KeyFocus := preload("res://scripts/ui/key_focus.gd")

signal revealed(card_id: String)
signal continued
signal collection_requested(card_id: String)

const GOLD := Color("#ffe36e")
const TEXT := Color("#fff3d6")
const SEQUENCE_MOOD := 1
const CARD_ASPECT := 2.0 / 3.0
const BUTTON_MIN := Vector2(150, 44)
# Painted kit plate whose art carries the "Continue" label (same plate as the victory screen).
const KIT_DIR := "res://assets/ui/kit/v2/"
const CONTINUE_ART := {"pt": "Continuar_.png", "en": "Layer 2.png"}
const PLATE_WIDTH := 200.0
# Label-less copy of the menu plate (tools/make_menu_blank_plate.gd) for the secondary button.
const BLANK_PLATE_ART := "res://assets/ui/collection/generated/menu_plate_blank.png"
const SECONDARY_TINT := Color(0.86, 0.86, 0.9, 1.0)

var card: Dictionary = {}
var landscape := true
var finished := false

var _tween: Tween
var _shade: ColorRect
var _rays: Control
var _glow: Panel
var _card_holder: Control
var _back: Control
var _face: Control
var _title: Label
var _name: Label
var _lore: Label
var _buttons: Array[Button] = []
var _hero: TextureRect
var _rest_pos := Vector2.ZERO
var _sparks: CPUParticles2D

# `view_size` is the Design Size of the screen (640x360 or 360x640).
func setup(hero_card: Dictionary, is_landscape: bool, view_size: Vector2) -> void:
	card = hero_card
	landscape = is_landscape
	name = "HeroCardReveal"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build(view_size)
	gui_input.connect(_on_gui_input)

func _build(view: Vector2) -> void:
	var card_id := str(card.get("id", ""))
	var hero := str(card.get("hero", ""))
	var art := str(card.get("art", ""))

	_shade = ColorRect.new()
	_shade.name = "RevealShade"
	_shade.color = Color(0.02, 0.01, 0.05, 0.0)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)

	# Layout: card + text column. Portrait stacks everything; landscape puts the card in the
	# middle-left and the text column on the right.
	var card_h: float
	var card_pos: Vector2
	var text_rect: Rect2
	if landscape:
		card_h = minf(view.y - 70.0, 230.0)
		var card_w := card_h * CARD_ASPECT
		card_pos = Vector2(view.x * 0.40 - card_w * 0.5, (view.y - card_h) * 0.5 + 6.0)
		text_rect = Rect2(view.x * 0.40 + card_w * 0.5 + 24.0, 22.0, view.x - (view.x * 0.40 + card_w * 0.5 + 24.0) - 22.0, view.y - 44.0)
	else:
		card_h = 250.0
		var card_w2 := card_h * CARD_ASPECT
		card_pos = Vector2((view.x - card_w2) * 0.5, 60.0)
		text_rect = Rect2(24.0, card_pos.y + card_h + 14.0, view.x - 48.0, view.y - (card_pos.y + card_h + 14.0) - 20.0)
	var card_size := Vector2(card_h * CARD_ASPECT, card_h)

	# Hero beside the card (landscape, only when the face is final art, not the portrait).
	if landscape and not HeroCardArt.is_placeholder(art, hero):
		var path := HeroRoster.expression_for(hero, SEQUENCE_MOOD)
		if path != "" and ResourceLoader.exists(path):
			_hero = TextureRect.new()
			_hero.name = "RevealHero"
			_hero.texture = UiHelpers.hires_texture(path)
			_hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_hero.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			_hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_hero.position = Vector2(0, view.y * 0.14)
			_hero.size = Vector2(maxf(40.0, card_pos.x - 4.0), view.y * 0.86)
			_hero.modulate.a = 0.0
			add_child(_hero)

	# Rays behind the card (thin rotated bars around its centre).
	var centre := card_pos + card_size * 0.5
	_rays = Control.new()
	_rays.name = "RevealRays"
	_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rays.position = centre
	_rays.size = Vector2.ZERO
	_rays.modulate.a = 0.0
	# Rays stay a halo around the card: they never reach the text column.
	var ray_len := card_h * 0.52
	for i in 12:
		var ray := ColorRect.new()
		ray.color = Color(GOLD.r, GOLD.g, GOLD.b, 0.09)
		ray.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ray.size = Vector2(ray_len, 7.0)
		ray.pivot_offset = Vector2(0.0, 3.5)
		ray.position = Vector2(0.0, -3.5)
		ray.rotation = TAU * float(i) / 12.0
		_rays.add_child(ray)
	add_child(_rays)

	_glow = Panel.new()
	_glow.name = "RevealGlow"
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glow_style := StyleBoxFlat.new()
	glow_style.bg_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.0)
	glow_style.set_corner_radius_all(12)
	glow_style.shadow_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.55)
	glow_style.shadow_size = 26
	_glow.add_theme_stylebox_override("panel", glow_style)
	_glow.position = card_pos
	_glow.size = card_size
	_glow.modulate.a = 0.0
	add_child(_glow)

	_card_holder = Control.new()
	_card_holder.name = "RevealCard"
	_card_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_holder.position = card_pos
	_card_holder.size = card_size
	_card_holder.pivot_offset = card_size * 0.5
	_card_holder.set_meta("card_id", card_id)
	_rest_pos = card_pos
	add_child(_card_holder)
	_back = _make_back(card_size)
	_face = _make_face(card_size, art, hero)
	_face.visible = false
	_card_holder.add_child(_back)
	_card_holder.add_child(_face)

	_sparks = _make_sparks(centre)
	if _sparks != null:
		add_child(_sparks)

	# Text block.
	var column := VBoxContainer.new()
	column.name = "RevealText"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 6)
	column.alignment = BoxContainer.ALIGNMENT_CENTER if landscape else BoxContainer.ALIGNMENT_BEGIN
	column.position = text_rect.position
	column.size = text_rect.size
	add_child(column)
	_title = _label("RevealTitle", Localizer.t("hero_card_new_title"), 22 if landscape else 24, GOLD, column)
	_name = _label("RevealName", Localizer.t("hero_card_%s_name" % card_id), 16, TEXT, column)
	_lore = _label("RevealLore", Localizer.t("hero_card_%s_lore" % card_id), 11, Color(TEXT.r, TEXT.g, TEXT.b, 0.85), column)
	_lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lore.custom_minimum_size = Vector2(text_rect.size.x, 0.0)
	for l in [_title, _name, _lore]:
		l.modulate.a = 0.0

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)
	_buttons.append(_plate_button("RevealContinue", Localizer.t("hero_card_continue"), column, func(): continued.emit()))
	_buttons.append(_option_button("RevealCollection", Localizer.t("hero_card_view_collection"), column, func(): collection_requested.emit(card_id)))
	for b in _buttons:
		b.modulate.a = 0.0
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _label(node_name: String, text: String, size: int, color: Color, parent: Node) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.1, 0.9))
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

# Secondary action: stone fill with gold trim, matching the painted plates.
func _button(node_name: String, text: String, parent: Node, callback: Callable) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.custom_minimum_size = Vector2(PLATE_WIDTH - 24.0, 44.0)
	btn.add_theme_font_size_override("font_size", 15)
	for key in ["font_color", "font_hover_color", "font_pressed_color"]:
		btn.add_theme_color_override(key, GOLD)
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#4a4452")
		if state == "hover":
			style.bg_color = Color("#5a5364")
		elif state == "pressed":
			style.bg_color = Color("#38333f")
		style.set_corner_radius_all(8)
		style.set_border_width_all(3)
		style.border_color = Color("#e0a030")
		style.content_margin_left = 14
		style.content_margin_right = 14
		btn.add_theme_stylebox_override(state, style)
	btn.pressed.connect(callback)
	parent.add_child(btn)
	return btn

# Size of the Continue plate (the secondary button is drawn at exactly the same size and centre).
func _plate_size() -> Vector2:
	var locale := "pt" if Localizer.current == "pt" else "en"
	var path := KIT_DIR + str(CONTINUE_ART[locale])
	var texture: Texture2D = UiHelpers.hires_texture(path) if ResourceLoader.exists(path) else null
	if texture == null:
		return Vector2(PLATE_WIDTH - 24.0, 44.0)
	return Vector2(PLATE_WIDTH, PLATE_WIDTH * float(texture.get_height()) / float(texture.get_width()))

# Secondary action in the Settings pack style: option_normal sliced (gem ends keep their native scale)
# with the label in the pack's bitmap font (SettingsUi.font), same size as the Continue plate.
func _option_button(node_name: String, text: String, parent: Node, callback: Callable) -> Button:
	var art := UiHelpers.hires_texture(BLANK_PLATE_ART)
	if art == null:
		return _button(node_name, text, parent, callback)
	var size := _plate_size()
	var btn := Button.new()
	btn.name = node_name
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.custom_minimum_size = size
	btn.tooltip_text = text
	btn.set_meta("label", text)
	btn.set_meta("source_path", BLANK_PLATE_ART)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	# Same menu plate as Continue (blank copy, same size), slightly darker to read as secondary.
	var bar := TextureRect.new()
	bar.name = "Face"
	bar.texture = art
	bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bar.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar.modulate = SECONDARY_TINT
	btn.add_child(bar)
	var label := Label.new()
	label.name = "Text"
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	SettingsUi.apply_font(label, 14)
	btn.add_child(label)
	# The text sits on the stone between the two gem blocks (centre ~49% of the bar, ~58% wide, measured on
	# the capture). The pack's bitmap font is fixed-size, so a long translation is scaled down to fit instead.
	var stone_w := size.x * 0.56
	var text_w := label.get_minimum_size().x
	label.size = Vector2(text_w, size.y)
	label.position = Vector2(size.x * 0.5 - text_w * 0.5, size.y * 0.03)
	label.pivot_offset = label.size * 0.5
	# Target ~70% of the CONTINUAR lettering height; a long translation shrinks by width to keep >= 15 px
	# of stone clear on each side.
	var fit := minf(1.05, (stone_w - 30.0) / maxf(text_w, 1.0))
	label.scale = Vector2(fit, fit)
	btn.button_down.connect(func(): bar.modulate = SECONDARY_TINT * 0.85)
	btn.button_up.connect(func(): bar.modulate = SECONDARY_TINT)
	btn.pressed.connect(callback)
	parent.add_child(btn)
	return btn

# Continue uses the painted kit plate (its art holds the label); falls back to the gold button.
func _plate_button(node_name: String, text: String, parent: Node, callback: Callable) -> Button:
	var locale := "pt" if Localizer.current == "pt" else "en"
	var path := KIT_DIR + str(CONTINUE_ART[locale])
	var texture: Texture2D = UiHelpers.hires_texture(path) if ResourceLoader.exists(path) else null
	if texture == null:
		return _button(node_name, text, parent, callback)
	var size := Vector2(PLATE_WIDTH, PLATE_WIDTH * float(texture.get_height()) / float(texture.get_width()))
	var btn := Button.new()
	btn.name = node_name
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.custom_minimum_size = size
	btn.tooltip_text = text
	btn.set_meta("source_path", path)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var face := TextureRect.new()
	face.name = "Face"
	face.texture = texture
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn.add_child(face)
	btn.button_down.connect(func(): face.modulate = Color(0.85, 0.85, 0.85))
	btn.button_up.connect(func(): face.modulate = Color.WHITE)
	btn.pressed.connect(callback)
	parent.add_child(btn)
	return btn

func _make_back(size: Vector2) -> Control:
	# Pack art, same size as the face so the flip does not change style: dark backdrop, the locked card's
	# grey border on top and a gold "?" inside.
	var border := UiHelpers.hires_texture(CollectionScreen.LOCKED_BORDER_ART)
	if border != null:
		var back := Control.new()
		back.name = "RevealBack"
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.size = size
		var fill := Panel.new()
		fill.name = "BackFill"
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fill.position = size * 0.04
		fill.size = size * 0.92
		var fill_style := StyleBoxFlat.new()
		fill_style.bg_color = Color("#1c1626")
		fill_style.set_corner_radius_all(int(size.x * 0.06))
		fill.add_theme_stylebox_override("panel", fill_style)
		back.add_child(fill)
		var frame := TextureRect.new()
		frame.name = "BackFrame"
		frame.texture = border
		frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame.stretch_mode = TextureRect.STRETCH_SCALE
		frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.size = size
		back.add_child(frame)
		var q := Label.new()
		q.name = "BackMark"
		q.text = "?"
		q.add_theme_font_size_override("font_size", int(size.y * 0.35))
		q.add_theme_color_override("font_color", GOLD)
		q.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.1, 0.9))
		q.add_theme_constant_override("outline_size", 6)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		q.mouse_filter = Control.MOUSE_FILTER_IGNORE
		q.size = size
		back.add_child(q)
		return back
	var panel := Panel.new()
	panel.name = "RevealBack"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size = size
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#3b2a6b")
	style.set_corner_radius_all(14)
	style.set_border_width_all(4)
	style.border_color = GOLD
	panel.add_theme_stylebox_override("panel", style)
	var mark := Label.new()
	mark.text = "?"
	mark.add_theme_font_size_override("font_size", int(size.y * 0.35))
	mark.add_theme_color_override("font_color", GOLD)
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.size = size
	panel.add_child(mark)
	return panel

# The face is the Collection's own card composition (themed background -> hero by its ink box -> frame),
# built by the same function, so the two screens cannot drift apart. The gold glow stays behind it.
func _make_face(size: Vector2, _art: String, _hero: String) -> Control:
	var visual := CollectionScreen.make_card_visual(card, size, false, "standard")
	visual.name = "RevealFace"
	return visual

func _make_sparks(centre: Vector2) -> CPUParticles2D:
	if CardImpactFx.no_particles:
		return null
	var p := CPUParticles2D.new()
	p.name = "RevealSparks"
	p.position = centre
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 40
	p.lifetime = 1.1
	p.direction = Vector2.UP
	p.spread = 180.0
	p.initial_velocity_min = 90.0
	p.initial_velocity_max = 200.0
	p.gravity = Vector2(0, 80)
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.0
	p.color = GOLD
	return p

# --- sequence ---------------------------------------------------------------

func play() -> void:
	finished = false
	var t := create_tween()
	_tween = t
	t.tween_property(_shade, "color:a", 0.9, 0.3)
	# The back rises from below the card's final spot with a pulsing glow.
	var rest := _rest_pos
	_card_holder.position = rest + Vector2(0, 50)
	_card_holder.modulate.a = 0.0
	t.parallel().tween_property(_card_holder, "position", rest, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.1)
	t.parallel().tween_property(_card_holder, "modulate:a", 1.0, 0.4).set_delay(0.1)
	t.parallel().tween_property(_glow, "modulate:a", 1.0, 0.5).set_delay(0.2)
	t.tween_property(_glow, "modulate:a", 0.45, 0.2)
	t.tween_property(_glow, "modulate:a", 1.0, 0.2)
	# Y flip onto the face.
	t.tween_property(_card_holder, "scale:x", 0.0, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_callback(_swap_to_face)
	t.tween_property(_card_holder, "scale:x", 1.0, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(_rays, "modulate:a", 1.0, 0.3)
	if _hero != null:
		t.parallel().tween_property(_hero, "modulate:a", 1.0, 0.4)
	t.tween_callback(_burst)
	t.tween_property(_title, "modulate:a", 1.0, 0.25)
	t.parallel().tween_property(_name, "modulate:a", 1.0, 0.25).set_delay(0.1)
	t.tween_property(_lore, "modulate:a", 1.0, 0.25)
	for b in _buttons:
		t.parallel().tween_property(b, "modulate:a", 1.0, 0.25)
	t.tween_callback(_finish)
	var spin := create_tween().set_loops()
	spin.tween_property(_rays, "rotation", TAU, 14.0).from(0.0)

func _swap_to_face() -> void:
	_back.visible = false
	_face.visible = true

func _burst() -> void:
	if _sparks != null and is_instance_valid(_sparks):
		_sparks.restart()
		_sparks.emitting = true

# Jump to the end of the sequence (tap during the animation).
func skip() -> void:
	if finished:
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_shade.color.a = 0.9
	_card_holder.position = _rest_pos
	_card_holder.modulate.a = 1.0
	_card_holder.scale = Vector2.ONE
	_swap_to_face()
	_glow.modulate.a = 1.0
	_rays.modulate.a = 1.0
	if _hero != null:
		_hero.modulate.a = 1.0
	for l in [_title, _name, _lore]:
		l.modulate.a = 1.0
	for b in _buttons:
		b.modulate.a = 1.0
	_finish()

func _finish() -> void:
	if finished:
		return
	finished = true
	for b in _buttons:
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		KeyFocus.make_focusable(b)
	KeyFocus.chain(_buttons)
	revealed.emit(str(card.get("id", "")))

# Keyboard / gamepad (W1.4): Enter or Esc first skips the animation; then Enter (nothing focused) is
# Continue, Esc is always Continue, and the arrows/Tab focus the plates. A focused plate takes Enter itself.
# Read in _input (before the GUI): with nothing focused the Viewport would answer Tab by focusing some
# Control behind the reveal.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or event is InputEventMouse:
		return
	var viewport := get_viewport()
	var accept := event.is_action_pressed("ui_accept")
	var cancel := event.is_action_pressed("ui_cancel")
	if not finished:
		if accept or cancel or KeyFocus.is_nav(event):
			skip()
			viewport.set_input_as_handled()
		return
	var focused := viewport.gui_get_focus_owner()
	var on_plate := focused is Button and _buttons.has(focused)
	if cancel or (accept and not on_plate):
		viewport.set_input_as_handled()
		if not _buttons.is_empty() and is_instance_valid(_buttons[0]):
			_buttons[0].pressed.emit()
	elif KeyFocus.is_nav(event) and not on_plate and not _buttons.is_empty():
		viewport.set_input_as_handled()
		_buttons[0].grab_focus()

# Android back (W1.2), the same as Esc: skips the animation, then continues.
func handle_back() -> void:
	if not is_visible_in_tree():
		return
	if not finished:
		skip()
	elif not _buttons.is_empty() and is_instance_valid(_buttons[0]):
		_buttons[0].pressed.emit()

func _on_gui_input(event: InputEvent) -> void:
	if finished:
		return
	var pressed := false
	if event is InputEventMouseButton:
		pressed = event.pressed
	elif event is InputEventScreenTouch:
		pressed = event.pressed
	if pressed:
		skip()
