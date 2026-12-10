class_name TutorialDirector
extends Control

# First-run tutorial (W4.1, docs/spec-tutorial.md). Runs the steps of levels/tutorial.json on top of
# the Level screen: each step has a text (Localizer key), a target and the event that ends it. The
# targets are picked from the live game state (never fixed card ids), so the script survives any
# generator change. While a guided step is on, only its target accepts a tap (the screen asks
# allows_card / allows_deck / allows_power); a tap elsewhere is not punished, the hint just pulses.
#
# The screen reports what happened (on_move, on_power, on_won); the director never touches the
# GameController. Finishing or skipping calls Game.finish_tutorial, the one scene change.

const PAW_ART := "res://assets/ui/tutorial/pointer_paw.png"
const RING_ART := "res://assets/ui/fx/impact/ring.png"
const PLATE_ART := "res://assets/ui/collection/generated/menu_plate_blank.png"
const PAW_SIZE := 44.0
const PAW_TIP := Vector2(0.08, 0.08)  # fingertip, as a fraction of the paw art
const DIM := 0.55
const DIM_NO_TARGET := 0.35
const HOLE_PAD := 4.0
const SKIP_GAP := 4.0   # per side inside the logo column
const SKIP_EDGE := 6.0  # from the screen edge
const DONE_SECONDS := 2.5
const TAP_DEBOUNCE_MS := 250
const RING_GOLD := Color(1.0, 0.86, 0.35, 0.95)
const TEXT_SHADOW := Color(0, 0, 0, 0.85)

const VEIL_SHADER := """
shader_type canvas_item;
uniform vec4 hole = vec4(0.0);
uniform vec2 area = vec2(1.0);
uniform float dim = 0.55;
uniform float feather = 12.0;
void fragment() {
	vec2 p = UV * area;
	float a = dim;
	if (hole.z > 0.0 && hole.w > 0.0) {
		vec2 d = abs(p - (hole.xy + hole.zw * 0.5)) - hole.zw * 0.5;
		float dist = length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
		a = dim * smoothstep(-feather * 0.35, feather, dist);  // soft edge, centred just inside the hole
	}
	COLOR = vec4(0.0, 0.0, 0.0, a);
}
"""

var steps: Array = []
var index := -1
var next_level := ""
var replay := false
var trio_type := ""
var target_kind := "none"   # card | zone | power | none
var target_id := ""
var nudges := 0
var finished := false
var won := false
# Seconds the whole tutorial took (the spec's 60-90 s budget is checked on this).
var elapsed := 0.0

var _screen: Node
var _veil: ColorRect
var _mat: ShaderMaterial
var _paw: TextureRect
var _ring: TextureRect
var _bubble: SpeechBubble
var _continue: Label
var _skip: Button
var _paw_tween: Tween
var _ring_tween: Tween
var _last_tap_ms := -100000
var _started := false
var _free_play_hide := 0.0

# ---------------------------------------------------------------- pure target picking (tested)

# The board is generated for each device's Board Envelope, so one seed cannot promise the lesson
# everywhere. From the data file's seed on, the first board that teaches it is used: a type with
# all 3 copies free (the first trio) and at least one covered card. Deterministic per envelope.
const SEED_TRIES := 60

static func load_board(board_size: Vector2, orientation_hint: int) -> Dictionary:
	var data = JSON.parse_string(FileAccess.get_file_as_string(LevelLoader.TUTORIAL_PATH))
	if not (data is Dictionary) or not ((data as Dictionary).get("profile") is Dictionary):
		return LevelLoader.load_file(LevelLoader.TUTORIAL_PATH, board_size, orientation_hint)
	var base_seed := int(data["profile"].get("seed", 1))
	var fallback := {}
	for i in SEED_TRIES:
		var attempt: Dictionary = (data as Dictionary).duplicate(true)
		attempt["profile"]["seed"] = base_seed + i
		var level := LevelLoader.resolve(attempt, board_size, orientation_hint)
		if level.has("error"):
			continue
		if fallback.is_empty():
			fallback = level
		if board_teaches(level):
			return level
	if not fallback.is_empty():
		return fallback
	return LevelLoader.load_file(LevelLoader.TUTORIAL_PATH, board_size, orientation_hint)

static func board_teaches(level: Dictionary) -> bool:
	var controller := GameController.new()
	controller.start_level(level, {})
	var free := {}
	var covered := 0
	for card in controller.board.cards:
		if card.state == Card.State.AVAILABLE:
			free[card.type] = int(free.get(card.type, 0)) + 1
		else:
			covered += 1
	if covered == 0:
		return false
	for type in free:
		if int(free[type]) >= 3:
			return true
	return false

static func available_cards(controller) -> Array:
	var out: Array = []
	for card in controller.board.cards:
		if card.location == Card.Location.BOARD and not card.is_removed() and card.state == Card.State.AVAILABLE:
			out.append(card)
	return out

static func zone_counts(controller) -> Dictionary:
	var counts := {}
	for card in controller.zone.cards:
		counts[card.type] = int(counts.get(card.type, 0)) + 1
	return counts

# The type to build the first trio with: the most available copies (cards already in the Zone count).
static func pick_trio_type(controller) -> String:
	var zone := zone_counts(controller)
	var best := ""
	var best_score := -1
	for card in available_cards(controller):
		var score := 0
		for other in available_cards(controller):
			if other.type == card.type:
				score += 1
		score += int(zone.get(card.type, 0))
		if score > best_score:
			best_score = score
			best = card.type
	return best

static func trio_target(controller, type: String) -> String:
	var cards := available_cards(controller)
	for card in cards:
		if card.type == type:
			return card.id
	# The planned type has no free copy left: any free card of a type already in the Zone, else any.
	var zone := zone_counts(controller)
	for card in cards:
		if zone.has(card.type):
			return card.id
	return cards[0].id if not cards.is_empty() else ""

static func covered_target(controller) -> String:
	for card in controller.board.cards:
		if card.location == Card.Location.BOARD and not card.is_removed() and card.state != Card.State.AVAILABLE:
			return card.id
	return ""

# A free card that does not pair with anything in the Zone (the "mistake" Undo takes back).
static func unpaired_target(controller) -> String:
	var zone := zone_counts(controller)
	var cards := available_cards(controller)
	for card in cards:
		if not zone.has(card.type):
			return card.id
	return cards[0].id if not cards.is_empty() else ""

# ---------------------------------------------------------------- setup

func setup(screen: Node, level: Dictionary, is_replay: bool) -> void:
	_screen = screen
	steps = level.get("steps", []).duplicate(true)
	next_level = str(level.get("next", ""))
	replay = is_replay
	name = "TutorialDirector"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 850
	_build()

func _build() -> void:
	_veil = ColorRect.new()
	_veil.name = "TutorialVeil"
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = VEIL_SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	_veil.material = _mat
	_veil.visible = false
	add_child(_veil)

	_ring = TextureRect.new()
	_ring.name = "TutorialRing"
	_ring.texture = UiHelpers.hires_texture(RING_ART)
	_ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ring.stretch_mode = TextureRect.STRETCH_SCALE
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.modulate = RING_GOLD
	_ring.visible = false
	add_child(_ring)

	_paw = TextureRect.new()
	_paw.name = "TutorialPaw"
	_paw.texture = UiHelpers.hires_texture(PAW_ART)
	_paw.set_meta("source_path", PAW_ART)
	_paw.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_paw.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	_paw.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_paw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paw.size = Vector2(PAW_SIZE, PAW_SIZE)
	_paw.visible = false
	add_child(_paw)

	_bubble = SpeechBubble.new()
	_bubble.name = "TutorialBubble"
	_bubble.visible = false
	add_child(_bubble)

	_continue = Label.new()
	_continue.name = "TutorialContinue"
	_continue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_continue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_continue.add_theme_font_size_override("font_size", 9)
	_continue.add_theme_color_override("font_color", UiHelpers.TEXT_PRIMARY)
	_continue.add_theme_color_override("font_outline_color", TEXT_SHADOW)
	_continue.add_theme_constant_override("outline_size", 3)
	_continue.text = Localizer.t("tut_tap_continue")
	_continue.visible = false
	add_child(_continue)

	_skip = _make_skip_button()
	add_child(_skip)

# The pack's blank menu plate with "Skip tutorial" (Localizer) on its stone; where the HUD logo sits.
func _make_skip_button() -> Button:
	var btn := Button.new()
	btn.name = "TutorialSkip"
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.tooltip_text = Localizer.t("tut_skip")
	btn.set_meta("label", Localizer.t("tut_skip"))
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var face := TextureRect.new()
	face.name = "Face"
	face.texture = UiHelpers.hires_texture(PLATE_ART)
	face.set_meta("source_path", PLATE_ART)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_SCALE
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn.add_child(face)
	var label := Label.new()
	label.name = "SkipText"
	label.text = Localizer.t("tut_skip")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", UiHelpers.GOLD)
	label.add_theme_color_override("font_outline_color", TEXT_SHADOW)
	label.add_theme_constant_override("outline_size", 3)
	# The stone between the two banners (the plate art is 1124x336).
	label.anchor_left = 0.2
	label.anchor_right = 0.8
	label.anchor_top = 0.2
	label.anchor_bottom = 0.8
	btn.add_child(label)
	btn.button_down.connect(func(): face.modulate = Color(0.85, 0.85, 0.85))
	btn.button_up.connect(func(): face.modulate = Color.WHITE)
	btn.pressed.connect(func(): skip(false))
	return btn

# `logo` = the HUD logo rect (global). The plate keeps its art aspect and a 44 px touch height.
func place_skip(logo: Rect2) -> void:
	var view := get_viewport_rect().size
	var aspect := 1124.0 / 336.0
	# The art never leaves the logo column (minus a gap to the neighbours) nor the screen; only the
	# touch area is taller than the art when the column is narrow (landscape).
	var max_w := minf(logo.size.x - 2.0 * SKIP_GAP, view.x - 2.0 * SKIP_EDGE)
	var art_h := minf(maxf(44.0, logo.size.y), max_w / aspect)
	var art_w := art_h * aspect
	var touch_h := maxf(art_h, minf(44.0, maxf(logo.size.y, art_h)))
	_skip.size = Vector2(art_w, touch_h)
	var pos := Vector2(logo.get_center().x - art_w * 0.5, logo.get_center().y - touch_h * 0.5)
	pos.x = clampf(pos.x, SKIP_EDGE, maxf(SKIP_EDGE, view.x - SKIP_EDGE - art_w))
	pos.y = clampf(pos.y, SKIP_EDGE, maxf(SKIP_EDGE, view.y - SKIP_EDGE - touch_h))
	_skip.global_position = pos
	var face := _skip.get_node("Face") as Control
	face.set_anchors_preset(Control.PRESET_TOP_LEFT)
	face.position = Vector2(0.0, (touch_h - art_h) * 0.5)
	face.size = Vector2(art_w, art_h)
	var label := _skip.get_node("SkipText") as Label
	label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	# Only the stone between the banners (20.5%..78% of the art) with 4 px of air each side (W4.1 review nit).
	var stone_l := art_w * 0.205 + 4.0
	var stone_r := art_w * 0.78 - 4.0
	label.position = Vector2(stone_l, face.position.y + art_h * 0.2)
	label.clip_text = true  # no minimum width from the text: the measuring below is the only fit
	label.custom_minimum_size = Vector2.ZERO
	label.size = Vector2(stone_r - stone_l, art_h * 0.6)
	var fit_w := label.size.x - 2.0
	# The language may have changed in the settings. A column too narrow for the full text gets the short word.
	var font := label.get_theme_font("font")  # the font the Label really draws with
	label.add_theme_constant_override("outline_size", 2)
	var full := Localizer.t("tut_skip")
	label.text = full
	var size_px := 13
	while size_px > 8 and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > fit_w:
		size_px -= 1
	if font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > fit_w:
		label.text = Localizer.t("tut_skip_short")
		size_px = 12
		while size_px > 7 and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > fit_w:
			size_px -= 1
	label.add_theme_font_size_override("font_size", size_px)
	_skip.tooltip_text = full
	_continue.text = Localizer.t("tut_tap_continue")

# ---------------------------------------------------------------- flow

func start() -> void:
	if _started or finished:
		return
	_started = true
	_go(0)

func current_step() -> Dictionary:
	return steps[index] if index >= 0 and index < steps.size() else {}

func current_until() -> String:
	return str(current_step().get("until", ""))

func _go(i: int) -> void:
	index = i
	nudges = 0
	if index >= steps.size():
		_show_free()
		return
	var step := current_step()
	var target := str(step.get("target", "none"))
	_pick_target(target)
	# A step whose target does not exist on this board (no covered card left) is skipped.
	if target != "none" and target_id == "":
		_go(index + 1)
		return
	_refresh_view()

func _pick_target(target: String) -> void:
	var controller = _screen.controller
	target_kind = "none"
	target_id = ""
	match target:
		"free_triple_card":
			if trio_type == "":
				trio_type = pick_trio_type(controller)
			target_kind = "card"
			target_id = trio_target(controller, trio_type)
		"covered_card":
			target_kind = "card"
			target_id = covered_target(controller)
		"free_unpaired_card":
			target_kind = "card"
			target_id = unpaired_target(controller)
		"zone":
			target_kind = "zone"
			target_id = "zone"
		"none":
			pass
		_:
			if target.begins_with("power:"):
				target_kind = "power"
				target_id = target.trim_prefix("power:")

func _refresh_view() -> void:
	if finished:
		return
	var until := current_until()
	var text := Localizer.t(str(current_step().get("text", "")))
	var rect := target_rect()
	var free_play := until == "board_clear"
	_veil.visible = not free_play
	if not free_play:
		_mat.set_shader_parameter("area", size)
		_mat.set_shader_parameter("dim", DIM if rect.has_area() else DIM_NO_TARGET)
		var local := Rect2(rect.position - global_position, rect.size).grow(HOLE_PAD) if rect.has_area() else Rect2()
		_mat.set_shader_parameter("hole", Vector4(local.position.x, local.position.y, local.size.x, local.size.y))
	_show_pointer(rect if target_kind != "zone" else Rect2(rect.get_center() - Vector2(20, 20), Vector2(40, 40)), rect.has_area())
	_show_text(text, rect)
	_continue.visible = until == "tap"
	if _continue.visible:
		var plate := _bubble.plate_global_rect()
		_continue.size = Vector2(plate.size.x, 12)
		_continue.global_position = Vector2(plate.position.x, plate.end.y + 1.0)
	if free_play:
		_free_play_hide = 4.0

# Global rect of the current target (empty when there is none or it is gone).
func target_rect() -> Rect2:
	match target_kind:
		"card":
			var nodes: Dictionary = _screen._board_nodes
			var node := nodes.get(target_id) as Control
			if node != null and is_instance_valid(node):
				return node.get_global_rect()
		"zone":
			return _screen_rect("zone")
		"power":
			var buttons: Dictionary = _screen.power_buttons
			var btn := buttons.get(target_id) as Control
			if btn != null and is_instance_valid(btn):
				return btn.get_global_rect()
	return Rect2()

func _screen_rect(key: String) -> Rect2:
	var r: Rect2 = _screen._rect(key)
	return Rect2(r.position + (_screen as Control).get_global_rect().position, r.size)

func _show_pointer(rect: Rect2, on: bool) -> void:
	if _paw_tween != null and _paw_tween.is_valid():
		_paw_tween.kill()
	if _ring_tween != null and _ring_tween.is_valid():
		_ring_tween.kill()
	_paw.visible = on and _paw.texture != null
	_ring.visible = on and _ring.texture != null
	if not on:
		return
	var view := get_viewport_rect().size
	var center := rect.get_center()
	var flip_h := center.x > view.x * 0.62
	var flip_v := center.y > view.y * 0.72
	_paw.flip_h = flip_h
	_paw.flip_v = flip_v
	var tip := Vector2((1.0 - PAW_TIP.x) if flip_h else PAW_TIP.x, (1.0 - PAW_TIP.y) if flip_v else PAW_TIP.y) * PAW_SIZE
	_paw.pivot_offset = tip
	var rest := center - tip - global_position
	_paw.position = rest
	_paw.scale = Vector2.ONE
	var toward := Vector2(-1.0 if not flip_h else 1.0, -1.0 if not flip_v else 1.0) * 3.0
	_paw_tween = create_tween().set_loops()
	_paw_tween.tween_property(_paw, "position", rest + toward, 0.35).set_trans(Tween.TRANS_SINE)
	_paw_tween.parallel().tween_property(_paw, "scale", Vector2(0.92, 0.92), 0.35)
	_paw_tween.tween_property(_paw, "position", rest, 0.45).set_trans(Tween.TRANS_SINE)
	_paw_tween.parallel().tween_property(_paw, "scale", Vector2.ONE, 0.45)
	_paw_tween.tween_interval(0.4)
	var side := maxf(rect.size.x, rect.size.y) * 1.25
	_ring.size = Vector2(side, side)
	_ring.pivot_offset = _ring.size * 0.5
	_ring.position = center - _ring.size * 0.5 - global_position
	_ring_tween = create_tween().set_loops()
	_ring_tween.tween_property(_ring, "scale", Vector2(1.25, 1.25), 1.2).from(Vector2(0.75, 0.75))
	_ring_tween.parallel().tween_property(_ring, "modulate:a", 0.0, 1.2).from(RING_GOLD.a)

# The bubble goes to the first free band that covers neither the target nor the Zone's cards:
# the how-to band, then the top or the bottom of the Board.
func _show_text(text: String, avoid: Rect2) -> void:
	var view := get_viewport_rect().size
	var bands: Array[Rect2] = []
	# Landscape: the top-left corner (right of the Back arrow) comes first, like the mascot's bubble.
	if bool(_screen.get("_is_landscape")):
		var corner: Rect2 = _screen.call("_landscape_bubble_band")
		if corner.has_area():
			bands.append(corner)
	bands.append(_screen_rect("instruction_area"))
	var board := _screen_rect("board_inner")
	if board.has_area():
		bands.append(Rect2(board.position, Vector2(board.size.x, 48.0)))
		bands.append(Rect2(Vector2(board.position.x, board.end.y - 48.0), Vector2(board.size.x, 48.0)))
	# Never over a card this step or the next one needs (the targets are read from the live board),
	# nor over the Zone's cards. Each band is also scanned sideways: the first free spot wins.
	var avoid_rects: Array[Rect2] = []
	if avoid.has_area():
		avoid_rects.append(avoid.grow(HOLE_PAD))
	for i in [index, index + 1]:
		for id in _step_card_ids(i):
			var node := (_screen._board_nodes as Dictionary).get(id) as Control
			if node != null and is_instance_valid(node):
				avoid_rects.append(node.get_global_rect().grow(HOLE_PAD))
	if not _screen.controller.zone.cards.is_empty():
		avoid_rects.append(_screen_rect("zone_cards"))
	# Any other playable card on the Board counts too (a free card the step does not name still must not be covered).
	var card_rects: Array[Rect2] = []
	for node in (_screen._board_nodes as Dictionary).values():
		var card := node as Control
		if card != null and is_instance_valid(card) and card.is_visible_in_tree():
			card_rects.append(card.get_global_rect().grow(-1.5))
	var best_pos := Vector2.ZERO
	var best_cost := INF
	var best_w := 0.0
	var best_one_line := false
	# Each band is tried with the preferred layout, then with smaller type (down to 8, the limit used everywhere) on one line.
	for band in bands:
		if not band.has_area():
			continue
		var max_w := minf(band.size.x, view.x - 8.0)
		for one_line in [false, true]:   # the plain layout, then a smaller type on one line
			_bubble.set_text(text, max_w, 10, 8, one_line)
			if _bubble.overflow:
				continue   # this band is too narrow for the text: never let it spill out of the plate
			var plate := _bubble.visible_rect().size
			var span_x := maxf(0.0, band.size.x - plate.x)
			var span_y := maxf(0.0, band.size.y - plate.y)
			for ky in 3:
				for k in 8:
					var pos := Vector2(
						band.position.x + span_x * (float(k) / 7.0),
						band.position.y + span_y * (float(ky) / 2.0) if span_y > 1.0 else band.get_center().y - plate.y * 0.5)
					pos.x = clampf(pos.x, 4.0, maxf(4.0, view.x - 4.0 - plate.x))
					pos.y = clampf(pos.y, 1.0, maxf(1.0, view.y - 4.0 - plate.y))
					var placed := Rect2(pos, plate)
					var cost := 0.0
					for r in avoid_rects:
						cost += placed.intersection(r).get_area() * 100.0   # the target, the next one, the Zone's cards
					for r in card_rects:
						cost += placed.intersection(r).get_area()
					if cost < best_cost - 0.5:
						best_cost = cost
						best_pos = pos
						best_w = max_w
						best_one_line = one_line
			if best_cost <= 0.5:
				break
		if best_cost <= 0.5:
			break
	_bubble.set_text(text, best_w, 10, 8, best_one_line)
	_bubble.place_plate_at(best_pos)
	_bubble.visible = true

# Ids of the board cards a step points at (all free copies of the trio type for the trio steps).
func _step_card_ids(i: int) -> Array:
	if i < 0 or i >= steps.size():
		return []
	var controller = _screen.controller
	match str(steps[i].get("target", "none")):
		"free_triple_card":
			if trio_type == "":
				trio_type = pick_trio_type(controller)
			var ids: Array = []
			for card in available_cards(controller):
				if card.type == trio_type:
					ids.append(card.id)
			return ids
		"covered_card":
			return [covered_target(controller)]
		"free_unpaired_card":
			return [unpaired_target(controller)]
	return []

func _show_free() -> void:
	_veil.visible = false
	_show_pointer(Rect2(), false)
	_continue.visible = false

# ---------------------------------------------------------------- what the screen asks / reports

func allows_card(card_id: String) -> bool:
	if finished or not _started:
		return false
	match current_until():
		"card_to_zone", "match":
			return card_id == target_id
		"board_clear":
			return true
	return index >= steps.size()

func allows_deck() -> bool:
	return _started and not finished and (current_until() == "board_clear" or index >= steps.size())

func allows_power(power: String) -> bool:
	if not _started or finished:
		return false
	if current_until() == "board_clear" or index >= steps.size():
		return true
	return target_kind == "power" and power == target_id

# A tap the current step does not accept: no penalty, the pointer pulses again.
func refused() -> void:
	nudges += 1
	if _paw.visible:
		var pop := create_tween()
		pop.tween_property(_paw, "modulate", Color(1.3, 1.2, 0.9), 0.1)
		pop.tween_property(_paw, "modulate", Color.WHITE, 0.2)

func on_move(result: Dictionary) -> void:
	if finished or not _started:
		return
	match current_until():
		"card_to_zone":
			_go(index + 1)
		"match":
			if not (result.get("matched_ids", []) as Array).is_empty():
				_go(index + 1)
			else:
				_pick_target("free_triple_card")
				_refresh_view()
		"board_clear":
			if _bubble.visible:
				_bubble.visible = false

func on_power(power: String) -> void:
	if finished or not _started:
		return
	if current_until() == "power:%s" % power:
		_go(index + 1)

# The Board is clear: a goodbye line, then on to the next Level (or back to the menu on a replay).
func on_won() -> void:
	if finished:
		return
	won = true
	_veil.visible = false
	_show_pointer(Rect2(), false)
	_continue.visible = false
	_skip.visible = false
	_show_text(Localizer.t("tut_done_replay" if replay else "tut_done_first"), Rect2())
	await get_tree().create_timer(DONE_SECONDS).timeout
	_finish(false)

func skip(exit_to_menu: bool) -> void:
	_finish(exit_to_menu)

func _finish(exit_to_menu: bool) -> void:
	if finished:
		return
	finished = true
	Game.finish_tutorial(next_level, exit_to_menu)

# ---------------------------------------------------------------- input and time

func _process(delta: float) -> void:
	if not _started or finished:
		return
	if _screen.controller != null and _screen.controller.status == GameController.Status.PLAYING:
		elapsed += delta
	if _free_play_hide > 0.0:
		_free_play_hide -= delta
		if _free_play_hide <= 0.0:
			_bubble.visible = false

# "Tap to continue" steps: any press advances, except on the Skip plate or while the game is paused
# (pause / help / settings opened by that same press). Only mouse buttons: a touch also arrives as an
# emulated mouse press, so counting both would skip two steps.
func _input(event: InputEvent) -> void:
	if not _started or finished or current_until() != "tap":
		return
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if _skip.visible and _skip.get_global_rect().has_point(mb.global_position):
		return
	var now := Time.get_ticks_msec()
	if now - _last_tap_ms < TAP_DEBOUNCE_MS:
		return
	_last_tap_ms = now
	call_deferred("_tap_advance", index)

func _tap_advance(at_index: int) -> void:
	if finished or index != at_index or current_until() != "tap":
		return
	if _screen.controller == null or _screen.controller.status != GameController.Status.PLAYING:
		return
	_go(index + 1)

# Re-places the view after a layout change (rotation, settings rebuild).
func relayout() -> void:
	if _started and not finished:
		_refresh_view()
