extends RefCounted

# Loaded with `const KeyFocus := preload("res://scripts/ui/key_focus.gd")` by its users (no class_name,
# so it works without a refreshed global class cache).
# Keyboard / gamepad focus for painted plate buttons (W1.4). The plates draw no StyleBox (their art is a
# "Face" child), so the focused one is shown by lifting that same art: a little brighter and larger,
# like the mouse hover but stronger, so it reads on every shade. Buttons without a Face keep the theme's
# own focus style.

const FOCUS_TINT := Color(1.38, 1.32, 1.14)
const FOCUS_SCALE_LOW := 1.06
const FOCUS_SCALE_HIGH := 1.12
const FOCUS_PULSE_S := 0.45
const NAV_ACTIONS := ["ui_up", "ui_down", "ui_left", "ui_right", "ui_focus_next", "ui_focus_prev"]

static func make_focusable(btn: Button) -> void:
	if btn == null or not is_instance_valid(btn):
		return
	btn.focus_mode = Control.FOCUS_ALL
	var face := btn.get_node_or_null("Face") as Control
	if face == null:
		return
	var rest_tint := face.modulate
	btn.focus_entered.connect(func(): glow(face, true, rest_tint))
	btn.focus_exited.connect(func(): glow(face, false, rest_tint))

# Lit = brighter and gently pulsing in size (around its centre); off = back to `rest_tint`, size 1.
static func glow(art: CanvasItem, lit: bool, rest_tint: Color = Color.WHITE) -> void:
	if art == null or not is_instance_valid(art):
		return
	var old: Tween = art.get_meta("focus_pulse") if art.has_meta("focus_pulse") else null
	if old != null and old.is_valid():
		old.kill()
	if art is Control:
		(art as Control).pivot_offset = (art as Control).size * 0.5
	if not lit:
		art.modulate = rest_tint
		art.set("scale", Vector2.ONE)
		art.remove_meta("focus_pulse")
		return
	art.modulate = FOCUS_TINT
	art.set("scale", Vector2.ONE * FOCUS_SCALE_HIGH)
	var pulse := art.create_tween().set_loops()
	pulse.tween_property(art, "scale", Vector2.ONE * FOCUS_SCALE_LOW, FOCUS_PULSE_S).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(art, "scale", Vector2.ONE * FOCUS_SCALE_HIGH, FOCUS_PULSE_S).set_trans(Tween.TRANS_SINE)
	art.set_meta("focus_pulse", pulse)

# Vertical (or horizontal) chain with wrap-around, so the arrows and Tab only cycle the given buttons.
static func chain(buttons: Array, vertical: bool = true) -> void:
	var live: Array[Button] = []
	for b in buttons:
		if b is Button and is_instance_valid(b):
			live.append(b)
	for i in live.size():
		var prev := live[(i - 1 + live.size()) % live.size()]
		var next := live[(i + 1) % live.size()]
		var me := live[i]
		if vertical:
			me.focus_neighbor_top = me.get_path_to(prev)
			me.focus_neighbor_bottom = me.get_path_to(next)
		else:
			me.focus_neighbor_left = me.get_path_to(prev)
			me.focus_neighbor_right = me.get_path_to(next)
		me.focus_previous = me.get_path_to(prev)
		me.focus_next = me.get_path_to(next)

static func is_nav(event: InputEvent) -> bool:
	for action in NAV_ACTIONS:
		if event.is_action_pressed(action):
			return true
	return false
