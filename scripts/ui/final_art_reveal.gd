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

## The pending reveal (earned, not shown yet: Game.pending_final_art) over `host`, or null when none.
## The menu, the map and the Collection call it when they open.
static func show_pending(host: Control, game: Node) -> FinalArtReveal:
	if host == null or not host.is_inside_tree() or game == null:
		return null
	var rule: Dictionary = game.pending_final_art()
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

	var texture: Texture2D = UiHelpers.hires_texture(str(rule.get("art", "")))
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
	_picture.add_child(art)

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
