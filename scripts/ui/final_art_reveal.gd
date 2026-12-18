class_name FinalArtReveal
extends Control

# Full-screen reveal of the final art (data/rewards.json, unlocked with all the medals): dim, the
# illustration fades/zooms in inside a gold frame (never cropped: the whole picture is shown), title
# and Continue. Any tap during the animation jumps to the end. Emits signals; the owner closes it.

const KeyFocus := preload("res://scripts/ui/key_focus.gd")

signal revealed(art_id: String)
signal continued

const GOLD := Color("#ffe36e")
const KIT_DIR := "res://assets/ui/kit/v2/"
const CONTINUE_ART := {"pt": "Continuar_.png", "en": "Layer 2.png"}
const PLATE_WIDTH := 170.0
const MARGIN := 10.0
const REWARDS_PATH := "res://data/rewards.json"
# While final_art_2.png is pending (spec §6.6 / F7), its placeholder is the darkened art 1 plus a
# gold badge with its number.
const PLACEHOLDER_ART := "res://assets/ui/rewards/final_art_1.png"
const PLACEHOLDER_TINT := Color(0.55, 0.52, 0.68, 1.0)

var rule: Dictionary = {}
var finished := false

var _tween: Tween
var _shade: ColorRect
var _picture: Control
var _title: Label
var _button: Button

const HOST_Z := 1200

## Adds a reveal of `rule` over `host` (or returns the one already open). Shown once: a completed reveal
## (`revealed`) marks it shown and saves; a quit before the end leaves it pending for the next opening.
## `game` is the Game autoload, passed by the host: this class also compiles in --script tools before the
## autoloads exist, so it never names `Game` (nor looks it up by an absolute path, see
## smoke_lifecycle_notifications).
static func show_on(host: Control, rule: Dictionary, game: Node) -> FinalArtReveal:
	var open := find_on(host)
	if open != null:
		return open
	var reveal := FinalArtReveal.new()
	reveal.z_index = HOST_Z
	reveal.setup(rule, host.get_viewport_rect().size)
	host.add_child(reveal)
	var art_id := str(rule.get("id", ""))
	reveal.revealed.connect(func(_id: String):
		if game != null:
			game.progress.mark_final_art_shown(art_id)
			game.save_progress())
	reveal.continued.connect(func(): reveal.queue_free())
	reveal.play()
	return reveal

## All final-art rules of data/rewards.json (final_art_1 at 15 medals, final_art_2 at 30, ...).
## Supports the legacy single final_art object, the current top-level final_art/final_art_2
## objects and a list. Pending art files are still returned so their placeholder can be shown.
static func final_art_rules() -> Array[Dictionary]:
	if not FileAccess.file_exists(REWARDS_PATH):
		return []
	var data = JSON.parse_string(FileAccess.get_file_as_string(REWARDS_PATH))
	var out: Array[Dictionary] = []
	_collect_rules(data, out, {})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ma := int(a.get("medals_required", 0))
		var mb := int(b.get("medals_required", 0))
		if ma != mb:
			return ma < mb
		return str(a.get("id", "")) < str(b.get("id", "")))
	return out

static func _collect_rules(data, out: Array[Dictionary], seen: Dictionary) -> void:
	if data is Array:
		for item in data:
			_collect_rules(item, out, seen)
		return
	if not (data is Dictionary):
		return
	var dict: Dictionary = data
	if dict.has("id") and dict.has("art") and dict.has("medals_required"):
		var rule := {
			"id": str(dict.get("id", "")),
			"medals_required": int(dict.get("medals_required", 0)),
			"art": str(dict.get("art", "")),
		}
		if rule["id"] != "" and rule["art"] != "" and not seen.has(rule["id"]):
			seen[rule["id"]] = true
			out.append(rule)
		return
	for key in dict:
		var value = dict[key]
		if value is Dictionary or value is Array:
			_collect_rules(value, out, seen)

static func rule_by_id(art_id: String) -> Dictionary:
	for rule in final_art_rules():
		if str(rule.get("id", "")) == art_id:
			return rule
	return {}

static func art_is_placeholder(rule: Dictionary) -> bool:
	var art := str(rule.get("art", ""))
	return art != "" and not ResourceLoader.exists(art)

# The painted art when it exists, else the fallback art 1 for the code placeholder.
static func art_texture(rule: Dictionary) -> Texture2D:
	var art := str(rule.get("art", ""))
	if art != "" and ResourceLoader.exists(art):
		return UiHelpers.hires_texture(art)
	if ResourceLoader.exists(PLACEHOLDER_ART):
		return UiHelpers.hires_texture(PLACEHOLDER_ART)
	return null

# Badge number of a placeholder rule ("final_art_2" -> "2").
static func art_badge_text(rule: Dictionary) -> String:
	var id := str(rule.get("id", ""))
	if id.begins_with("final_art_"):
		var suffix := id.substr("final_art_".length())
		if suffix != "":
			return suffix
	return "2"

# First earned final art whose reveal was not shown yet (lowest medal threshold first).
static func pending_rule(game: Node) -> Dictionary:
	if game == null or game.get("tutorial_active") == true:
		return {}
	var progress = game.get("progress")
	if progress == null or not progress.has_method("final_art_ready"):
		return {}
	var fallback_total := int(progress.call("medal_count")) if progress.has_method("medal_count") else 0
	if game.has_method("_medal_total"):
		fallback_total = maxi(fallback_total, int(game.call("_medal_total")))
	for rule in final_art_rules():
		if bool(progress.call("final_art_ready", rule, fallback_total)):
			return rule
	return {}

## The pending reveal (earned, not shown yet; checks every rule in data/rewards.json) over `host`,
## or null when none. The menu, the map and the Collection call it when they open.
static func show_pending(host: Control, game: Node) -> FinalArtReveal:
	if host == null or not host.is_inside_tree() or game == null:
		return null
	var rule := pending_rule(game)
	if rule.is_empty():
		return null
	return show_on(host, rule, game)

static func find_on(host: Node) -> FinalArtReveal:
	if host == null:
		return null
	for child in host.get_children():
		if child is FinalArtReveal and not child.is_queued_for_deletion():
			return child
	return null

## Android back / Esc on a host screen: true when an open reveal took it (skip, then Continue).
static func route_back(host: Node) -> bool:
	var reveal := find_on(host)
	if reveal == null:
		return false
	reveal.handle_back()
	return true

func setup(final_art: Dictionary, view_size: Vector2) -> void:
	rule = final_art
	name = "FinalArtReveal"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build(view_size)
	gui_input.connect(_on_gui_input)

func _build(view: Vector2) -> void:
	_shade = ColorRect.new()
	_shade.name = "RevealShade"
	_shade.color = Color(0.02, 0.01, 0.05, 0.0)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)

	var texture: Texture2D = art_texture(rule)
	var placeholder := art_is_placeholder(rule)
	var aspect := 16.0 / 9.0
	if texture != null and texture.get_height() > 0:
		aspect = float(texture.get_width()) / float(texture.get_height())
	var title_h := 30.0
	var button_h := 44.0
	var landscape := view.x >= view.y
	# Fit the whole picture between the title (top) and the button (bottom): landscape puts the button over
	# the lower corner of the frame area's side margin, portrait stacks everything.
	var avail := Vector2(view.x - 2.0 * MARGIN, view.y - title_h - button_h - 3.0 * MARGIN - 6.0)
	if landscape:
		avail = Vector2(view.x - 2.0 * MARGIN, view.y - title_h - button_h - 3.0 * MARGIN - 6.0)
	var pic_w := minf(avail.x, avail.y * aspect)
	var pic := Vector2(pic_w, pic_w / aspect)
	var total_h := title_h + pic.y + button_h + 2.0 * 6.0
	var top := maxf(MARGIN, (view.y - total_h) * 0.5)

	_title = Label.new()
	_title.name = "RevealTitle"
	_title.text = Localizer.t("final_art_title")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 22 if landscape else 20)
	_title.add_theme_color_override("font_color", GOLD)
	_title.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.1, 0.9))
	_title.add_theme_constant_override("outline_size", 4)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.position = Vector2(0.0, top)
	_title.size = Vector2(view.x, title_h)
	_title.modulate.a = 0.0
	add_child(_title)

	_picture = Control.new()
	_picture.name = "RevealPicture"
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.position = Vector2((view.x - pic.x) * 0.5, top + title_h + 6.0)
	_picture.size = pic
	_picture.pivot_offset = pic * 0.5
	_picture.modulate.a = 0.0
	add_child(_picture)
	var frame := Panel.new()
	frame.name = "Frame"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.set_border_width_all(3)
	style.border_color = GOLD
	style.set_corner_radius_all(4)
	style.shadow_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.5)
	style.shadow_size = 14
	frame.add_theme_stylebox_override("panel", style)
	frame.position = Vector2(-3, -3)
	frame.size = pic + Vector2(6, 6)
	_picture.add_child(frame)
	var art := TextureRect.new()
	art.name = "Art"
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.size = pic
	if placeholder:
		art.modulate = PLACEHOLDER_TINT
	_picture.add_child(art)
	if placeholder:
		var badge := Label.new()
		badge.name = "PlaceholderBadge"
		badge.text = art_badge_text(rule)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_theme_font_size_override("font_size", maxi(28, int(pic.y * 0.42)))
		badge.add_theme_color_override("font_color", GOLD)
		badge.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.1, 0.95))
		badge.add_theme_constant_override("outline_size", 6)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.size = pic
		_picture.add_child(badge)

	var locale := "pt" if Localizer.current == "pt" else "en"
	var path := KIT_DIR + str(CONTINUE_ART[locale])
	var plate: Texture2D = UiHelpers.hires_texture(path) if ResourceLoader.exists(path) else null
	var size := Vector2(PLATE_WIDTH, button_h)
	if plate != null:
		size = Vector2(PLATE_WIDTH, PLATE_WIDTH * float(plate.get_height()) / float(plate.get_width()))
	_button = Button.new()
	_button.name = "RevealContinue"
	_button.flat = true
	_button.focus_mode = Control.FOCUS_NONE
	_button.text = "" if plate != null else Localizer.t("hero_card_continue")
	_button.tooltip_text = Localizer.t("hero_card_continue")
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	if plate != null:
		var face := TextureRect.new()
		face.name = "Face"
		face.texture = plate
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.set_anchors_preset(Control.PRESET_FULL_RECT)
		_button.add_child(face)
	_button.size = size
	_button.position = Vector2((view.x - size.x) * 0.5, top + title_h + 6.0 + pic.y + 12.0)
	_button.modulate.a = 0.0
	_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_button.pressed.connect(func(): continued.emit())
	add_child(_button)

func play() -> void:
	finished = false
	var t := create_tween()
	_tween = t
	t.tween_property(_shade, "color:a", 0.92, 0.3)
	_picture.scale = Vector2(0.92, 0.92)
	t.parallel().tween_property(_picture, "modulate:a", 1.0, 0.6).set_delay(0.15)
	t.parallel().tween_property(_picture, "scale", Vector2.ONE, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.15)
	t.tween_property(_title, "modulate:a", 1.0, 0.3)
	t.tween_property(_button, "modulate:a", 1.0, 0.25)
	t.tween_callback(_finish)

func skip() -> void:
	if finished:
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_shade.color.a = 0.92
	_picture.modulate.a = 1.0
	_picture.scale = Vector2.ONE
	_title.modulate.a = 1.0
	_button.modulate.a = 1.0
	_finish()

func _finish() -> void:
	if finished:
		return
	finished = true
	_button.mouse_filter = Control.MOUSE_FILTER_STOP
	KeyFocus.make_focusable(_button)
	revealed.emit(str(rule.get("id", "")))

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or event is InputEventMouse:
		return
	var accept := event.is_action_pressed("ui_accept")
	var cancel := event.is_action_pressed("ui_cancel")
	if not (accept or cancel):
		return
	get_viewport().set_input_as_handled()
	if not finished:
		skip()
	else:
		_button.pressed.emit()

func handle_back() -> void:
	if not is_visible_in_tree():
		return
	if not finished:
		skip()
	else:
		_button.pressed.emit()

func _on_gui_input(event: InputEvent) -> void:
	if finished:
		return
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
		skip()
