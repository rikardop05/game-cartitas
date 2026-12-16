class_name Mascot
extends Control

# A full-body hero portrait (assets/ui/heroes/) plus a speech bubble that floats
# above or beside it. The portrait is fixed per Level / Endless round by hero_for().
# Every active hero has a delivered expression set (HeroRoster.EXPRESSIONS) and swaps its
# frame by mood. The voice is always the neutral "hero"
# line family, so the same lines fit every portrait. Everything ignores the mouse so
# it never steals taps.
#
# Usage: add it as a child, give it a size (default 64x96), then call
# say("match") / say("win", {"stars": 3}) / set_mood(Mascot.Mood.SAD).
# The mascot no longer speaks on a timer (W4.3): the Level screen's MascotHints decides when
# (8 s without a player action, or right after an error) and which hint, and asks for it with
# say() / say_text(). `idle_tips` = false switches those hints off. The line picker is the
# session-wide Game.mascot_lines().

enum Mood { IDLE, HAPPY, WORRIED, SAD }

# Layout box and roster live in HeroRoster (data-only, testable headless).
const BASE_SIZE := HeroRoster.BASE_SIZE
const HEROES := HeroRoster.HEROES
const FALLBACK_HERO := HeroRoster.FALLBACK_HERO
const DEFAULT_CHARACTER := HeroRoster.DEFAULT_HERO
const HERO_DIR := HeroRoster.HERO_DIR
# Rigged idle for the bunny (L8 and the Endless rounds that draw her): a 2D
# skeleton scene played over the portrait while the mood is IDLE.
const RIG_CHARACTER := "bunny"
const RIG_SCENE := "res://assets/ui/heroes/bunny_rig/bunny_rig.tscn"
const INK := Color("#3a2410")
const CARD_FACE := Color("#fff1d2")
# Common heroes show mood with a subtle tint only; the character never moves.
const WORRIED_TINT := Color(0.84, 0.88, 0.99)
const SAD_TINT := Color(0.72, 0.74, 0.80)
# On-screen texel scale below which the portrait samples its mipmaps (see _sync_texture_filter).
const MIPMAP_BELOW_SCALE := 0.5
const BUBBLE_FONT_SIZE := 9
const BUBBLE_TEXT_MAX_WIDTH := 108.0
const BUBBLE_WIDE_MAX_WIDTH := 260.0
const BUBBLE_GAP := 6.0
const BUBBLE_MIN_FONT := 8
# The painted plate's rubies and leaves take this much width beyond the text (design px).
const BUBBLE_PLATE_EXTRA := 48.0
const BUBBLE_SIDE_GAP := 5.0
const BUBBLE_SIDE_MARGIN := 4.0
const BUBBLE_MIN_SECONDS := 3.5
# Event -> minimum seconds between two bubbles of that event, so frequent events
# (every trio, every near-full zone) do not turn the mascot into a chatterbox.
const EVENT_COOLDOWNS := {"match": 8.0, "combo": 8.0, "zone_warning": 6.0}
# Event -> [mood, seconds before going back to idle (0 = stay)].
const EVENT_MOODS := {
	"intro": [Mood.HAPPY, 2.0],
	"instruction": [Mood.HAPPY, 2.0],
	"round_intro": [Mood.HAPPY, 2.0],
	"match": [Mood.HAPPY, 1.8],
	"combo": [Mood.HAPPY, 1.8],
	"zone_warning": [Mood.WORRIED, 5.0],
	"power_used": [Mood.HAPPY, 1.5],
	"win": [Mood.HAPPY, 0.0],
	"lose": [Mood.SAD, 0.0],
}

var lines: MascotLines
var idle_tips := true  # read by the screen's hint logic (false = no hints)
# Global rect of a free band beside the mascot. When it has an area the bubble sits to
# the right of the mascot inside it (tail pointing left) instead of above it, so the
# screen can keep the bubble off buttons and counters.
var side_bubble_bounds := Rect2()
# Global rect the bubble must stay inside while it floats above the mascot (an empty
# rect means the whole viewport). The screen sets it to the free band above the
# mascot so the bubble never reaches the board.
var free_bounds := Rect2()
# Callable(Rect2 global) -> bool set by the screen: true when that area would cover playable
# cards (cards in the Clearing Zone). The bubble is hidden instead of placed there.
var cover_check := Callable()
# true: the plate sits at the top-left of free_bounds (landscape: the corner right of the Back arrow)
# instead of above the mascot.
var top_left_anchor := false
# Where a line goes when it does not fit the corner (landscape: the free bar over the Clearing Zone).
var fallback_bounds := Rect2()
# Pool used by the idle-tip timer; Endless switches it to "idle_tip_endless" so the
# campaign-only tip about stars is never shown there.
var idle_event := "idle_tip"
var mood: Mood = Mood.IDLE
# Hero id ("cat", "wolf_ranger", ...): changes the portrait and the expression set; the
# voice stays neutral.
var character := DEFAULT_CHARACTER:
	set(value):
		var id := str(value)
		character = id if HeroRoster.is_known_hero(id) else DEFAULT_CHARACTER
		if _texture_ready:
			_load_texture()
		queue_redraw()

var _rng := RandomNumberGenerator.new()
var _level_id := ""
# File stem of the portrait/frame currently drawn ("thinking", "hero_bunny_sequence", ...),
# for checks.
var frame_id := ""
var _texture_ready := false
# Base portrait: the framing reference for each hero's expression set. Only its pixel size (aspect) is
# needed to frame the figure, and it comes from data (HeroRoster.portrait_size), so the large texture
# is loaded lazily, only when it is actually drawn (a hero without an expression frame, never the rig).
var _texture: Texture2D
var _portrait_size := Vector2.ZERO
var _base_frame_id := ""
# Frame for the current mood when the hero has a delivered set (null otherwise).
var _expression_texture: Texture2D
var _expression_path := ""
var _expression_bounds := Rect2i()
var _rig: Node2D
var _rig_active := false
var _rig_scene: PackedScene
var _rig_anim: AnimationPlayer
var _bubble_root: Control
var _bubble: SpeechBubble
var _bubble_label: Label
var _fade_tween: Tween
var _clock := 0.0
var _last_said := {}
var _bubble_left := 0.0
var _layout_frames := 0
var _mood_left := 0.0
# Texel scale from which the portrait drops mipmaps; a probe sets INF to A/B the old filter.
var mipmap_below_scale := MIPMAP_BELOW_SCALE

# Portrait for a campaign Level or an Endless round (the original 9 heroes rotate from round 1).
static func hero_for(level_id: String, endless_round: int = 0) -> String:
	return HeroRoster.hero_for(level_id, endless_round)

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = BASE_SIZE
	size = BASE_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_rng.randomize()
	# The session-wide picker keeps the no-repeat memory across Mascot instances.
	lines = Game.mascot_lines()
	_level_id = Game.current_level_id
	var endless_round := 0
	if Game.endless_run != null:
		endless_round = Game.endless_run.current_round
	character = hero_for(_level_id, endless_round)
	_texture_ready = true
	_load_texture()

func _ready() -> void:
	_build_bubble()
	# The rig scene is loaded once here, never inside a mood change: load() + instantiate() on
	# the way back to IDLE cost a ~65 ms frame (the skeleton setup also prints its Bone2D
	# warnings there). It is created up front only for the hero that uses it, so the one-time
	# cost lands on the level load.
	if ResourceLoader.exists(RIG_SCENE):
		_rig_scene = load(RIG_SCENE)
	if character == RIG_CHARACTER:
		_sync_rig()
	resized.connect(_place_rig)
	# A window resize changes the stretch (physical scale) without resizing the Mascot.
	get_viewport().size_changed.connect(queue_redraw)

# Shows the line for an event and sets the matching mood. Returns the Localizer
# key that was shown, or "" when nothing was said (unknown event, cooldown,
# or the mascot is hidden).
func say(event: String, context: Dictionary = {}) -> String:
	if _bubble == null or not is_visible_in_tree():
		return ""
	_apply_event_mood(event)
	if EVENT_COOLDOWNS.has(event) and _clock - float(_last_said.get(event, -1000.0)) < float(EVENT_COOLDOWNS[event]):
		return ""
	# The portrait's id never reaches the picker: every hero uses the neutral family.
	var key := lines.pick(event, context, MascotLines.HERO_CHARACTER)
	if key == "":
		return ""
	_last_said[event] = _clock
	_show_bubble(Localizer.t(key))
	return key

# Shows a ready-made line (not drawn from a pool) for `seconds` (0 = by its length).
# `event` only picks the mood. Returns false when nothing was shown.
func say_text(text: String, seconds: float = 0.0, event: String = "") -> bool:
	if _bubble == null or not is_visible_in_tree() or text == "":
		return false
	_apply_event_mood(event)
	_show_bubble(text, seconds)
	return true

# Global rect of the bubble while it is on screen (empty rect when hidden).
func bubble_global_rect() -> Rect2:
	# Still invisible (alpha 0) while the bubble waits to be laid out and placed.
	if _bubble == null or _bubble_root == null or not _bubble_root.visible or _bubble_root.modulate.a < 0.99:
		return Rect2()
	return _bubble.plate_global_rect()

# Text for an event without showing a bubble (used by the end-screen panel).
func localized_line(event: String, context: Dictionary = {}) -> String:
	var key := lines.pick(event, context, MascotLines.HERO_CHARACTER)
	return Localizer.t(key) if key != "" else ""

# duration > 0 returns to Mood.IDLE after that many seconds.
func set_mood(new_mood: Mood, duration: float = 0.0) -> void:
	mood = new_mood
	_mood_left = duration if new_mood != Mood.IDLE else 0.0
	_apply_mood_look()
	queue_redraw()

# True from the moment a bubble is requested until it is hidden (also while it still waits to be placed).
func bubble_active() -> bool:
	return _bubble_root != null and _bubble_root.visible

func hide_bubble(immediate: bool = false) -> void:
	_bubble_left = 0.0
	_layout_frames = 0
	if _bubble_root == null or not _bubble_root.visible:
		return
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if immediate:
		# No fading ghost over whatever the bubble was covering (e.g. the Clearing Zone cards).
		_bubble_root.visible = false
		_bubble_root.modulate.a = 1.0
		return
	_fade_tween = create_tween()
	_fade_tween.tween_property(_bubble_root, "modulate:a", 0.0, 0.2)
	_fade_tween.tween_callback(func(): _bubble_root.visible = false)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock += delta
	if _mood_left > 0.0:
		_mood_left -= delta
		if _mood_left <= 0.0:
			set_mood(Mood.IDLE)
	if _layout_frames > 0:
		_layout_frames -= 1
		if _layout_frames == 0:
			_place_bubble()
		return
	if _bubble_left > 0.0:
		_bubble_left -= delta
		if _bubble_left <= 0.0:
			hide_bubble()

func _apply_event_mood(event: String) -> void:
	if EVENT_MOODS.has(event):
		var entry: Array = EVENT_MOODS[event]
		set_mood(entry[0], float(entry[1]))

func _apply_mood_look() -> void:
	if HeroRoster.has_expressions(character):
		# The delivered expression frames carry the mood; no tint over the art.
		self_modulate = Color.WHITE
		_refresh_expression()
		_sync_rig()
		queue_redraw()
		return
	match mood:
		Mood.WORRIED:
			self_modulate = WORRIED_TINT
		Mood.SAD:
			self_modulate = SAD_TINT
		_:
			self_modulate = Color.WHITE
	_sync_rig()
	queue_redraw()

# ---------------------------------------------------------------- speech bubble

func _build_bubble() -> void:
	_bubble_root = Control.new()
	_bubble_root.name = "BubbleRoot"
	_bubble_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble_root.z_index = 10
	_bubble_root.visible = false
	add_child(_bubble_root)

	# The painted plate (W4.3 / P-2): the same SpeechBubble the tutorial uses, without a tail.
	# The text label lives inside it.
	_bubble = SpeechBubble.new()
	_bubble.name = "Bubble"
	_bubble_root.add_child(_bubble)
	_bubble_label = _bubble.get_node("BubbleText") as Label

func _show_bubble(text: String, seconds: float = 0.0) -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_bubble.set_text(text, _bubble_max_width(), BUBBLE_FONT_SIZE + 1, BUBBLE_MIN_FONT, top_left_anchor)
	# Hidden until placed (a couple of frames), so it never flashes at the old spot.
	_bubble_root.modulate.a = 0.0
	_bubble_root.visible = true
	_layout_frames = 2
	_bubble_left = seconds if seconds > 0.0 else maxf(BUBBLE_MIN_SECONDS, 0.06 * text.length() + 1.5)

func _side_mode() -> bool:
	return side_bubble_bounds.has_area()

# Widest plate (design px, caps included) the bubble may take: the free band, the side column, or the default.
func _bubble_max_width() -> float:
	var wide := BUBBLE_WIDE_MAX_WIDTH + BUBBLE_PLATE_EXTRA
	var narrow := BUBBLE_TEXT_MAX_WIDTH + BUBBLE_PLATE_EXTRA
	if not _side_mode():
		if free_bounds.has_area():
			return clampf(free_bounds.size.x, 60.0, wide if free_bounds.size.x > narrow else narrow)
		return narrow
	# Room between the mascot and the band's right edge; a narrow side column caps it.
	var room := side_bubble_bounds.end.x - (global_position.x + size.x + BUBBLE_SIDE_GAP)
	return maxf(60.0, minf(maxf(narrow, room), side_bubble_bounds.size.x))

func _place_bubble() -> void:
	var bounds := get_viewport_rect().size
	var plate := _bubble.visible_rect().size  # the painted plate; the art box has transparent margins
	var global_target: Vector2
	if _side_mode():
		global_target = Vector2(
			global_position.x + size.x + BUBBLE_SIDE_GAP,
			side_bubble_bounds.end.y - plate.y)  # bottom-aligned, next to the mascot's head
		global_target.x = clampf(
			global_target.x,
			side_bubble_bounds.position.x,
			maxf(side_bubble_bounds.position.x, side_bubble_bounds.end.x - plate.x))
		global_target.y = clampf(global_target.y, side_bubble_bounds.position.y, maxf(side_bubble_bounds.position.y, side_bubble_bounds.end.y - plate.y))
	else:
		global_target = global_position + Vector2(size.x * 0.5 - plate.x * 0.5, -plate.y - BUBBLE_GAP)
	# Keep the whole plate inside the viewport (or the free band), wherever the mascot sits.
	var area := Rect2(Vector2(3.0, 3.0), bounds - Vector2(6.0, 6.0))
	if not _side_mode() and free_bounds.has_area():
		area = free_bounds
	global_target.x = clampf(global_target.x, area.position.x, maxf(area.position.x, area.end.x - plate.x))
	global_target.y = clampf(global_target.y, area.position.y, maxf(area.position.y, area.end.y - plate.y))
	if top_left_anchor and not _side_mode() and free_bounds.has_area():
		# A fixed corner (top-left, right of the Back arrow): the plate hangs from the band's top edge.
		global_target = area.position
	_bubble.place_plate_at(global_target)
	var corner := top_left_anchor and not _side_mode() and free_bounds.has_area()
	# A text that does not fit its plate is never shown spilling over the frame.
	var ok := not _bubble.overflow
	if corner and _bubble.plate_global_rect().end.y > area.end.y + 0.5:
		ok = false   # taller than the corner strip: it would reach the clock or the Board
	# Never over playable cards: the screen says whether the plate would cover any.
	if ok and cover_check.is_valid() and cover_check.call(_bubble.plate_global_rect()):
		ok = false
		# In the corner a smaller type (a shorter plate) may still clear the cards: try each size down to the minimum.
		if corner:
			var text := _bubble.text()
			var max_w := _bubble_max_width()
			for px in range(_bubble.font_size - 1, BUBBLE_MIN_FONT - 1, -1):
				_bubble.set_text(text, max_w, px, BUBBLE_MIN_FONT, true)
				_bubble.place_plate_at(area.position)
				if not _bubble.overflow and not cover_check.call(_bubble.plate_global_rect()):
					ok = true
					break
	if not ok and corner and fallback_bounds.has_area():
		# The corner strip is too small for this line: use the free bar over the Zone (hidden there if cards sit on it).
		var wide := BUBBLE_WIDE_MAX_WIDTH + BUBBLE_PLATE_EXTRA
		_bubble.set_text(_bubble.text(), clampf(fallback_bounds.size.x, 60.0, wide), BUBBLE_FONT_SIZE + 1, BUBBLE_MIN_FONT)
		var p := _bubble.visible_rect().size
		var pos := global_position + Vector2(size.x * 0.5 - p.x * 0.5, -p.y - BUBBLE_GAP)
		pos.x = clampf(pos.x, fallback_bounds.position.x, maxf(fallback_bounds.position.x, fallback_bounds.end.x - p.x))
		pos.y = clampf(pos.y, fallback_bounds.position.y, maxf(fallback_bounds.position.y, fallback_bounds.end.y - p.y))
		_bubble.place_plate_at(pos)
		ok = not _bubble.overflow and not (cover_check.is_valid() and cover_check.call(_bubble.plate_global_rect()))
	if not ok:
		hide_bubble(true)
		return
	# Fully opaque at once: a fade-in made the bubble read as see-through over the HUD.
	_bubble_root.modulate.a = 1.0

# ------------------------------------------------------------------- the drawing

func _draw() -> void:
	var s := size / BASE_SIZE
	# Static floor shadow; the character itself never bobs, sways or hops.
	var shadow_center := Vector2(size.x * 0.5, size.y - 1.5 * s.y)
	var shadow := PackedVector2Array()
	for i in 16:
		var a := TAU * float(i) / 16.0
		shadow.append(shadow_center + Vector2(cos(a) * 13.0 * s.x, sin(a) * 2.2 * s.y))
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.22))
	if _rig_active:
		_sync_texture_filter(Rect2(), null)
		return
	if _expression_texture != null:
		var expression_rect := _expression_rect(_expression_texture)
		_sync_texture_filter(expression_rect, _expression_texture)
		draw_texture_rect(_expression_texture, expression_rect, false)
		return
	var rect := _sprite_rect()
	var base := _base_texture()
	if base != null:
		_sync_texture_filter(rect, base)
		draw_texture_rect(base, rect, false)
	else:
		_draw_placeholder(rect)

# Physical screen pixels per texel of `texture` drawn into `rect` (canvas scale x the window's
# stretch). Trilinear mipmapping only pays off below half size: between 0.5x and 1x it blends in
# the half-resolution mip and visibly blurs this static, never-moving art, and above 1x the mips
# are unused. So plain bilinear from MIPMAP_BELOW_SCALE up, mipmaps below it (and for the rig).
func _sync_texture_filter(rect: Rect2, texture: Texture2D) -> void:
	var wanted := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if texture != null and texture.get_height() > 0 and is_inside_tree():
		var physical := get_global_transform_with_canvas().get_scale().y * get_viewport().get_final_transform().get_scale().y
		if rect.size.y / float(texture.get_height()) * physical >= mipmap_below_scale:
			wanted = CanvasItem.TEXTURE_FILTER_LINEAR
	if texture_filter != wanted:
		texture_filter = wanted

# The hero's figure box, shared by the base portrait, every expression and the bunny rig: as tall
# as the control (x the hero's framing height), aspect preserved, foot on the bottom edge, centred.
# A figure wider than the control spills to the LEFT only: the control's right edge is the limit
# the level layout keeps clear of the Board. Sizing by height (not by fitting the base portrait's
# aspect) keeps squat heroes from standing lower than the tall ones.
func _sprite_rect() -> Rect2:
	var source := _portrait_size if _portrait_size.x > 0.0 and _portrait_size.y > 0.0 else Vector2(3.0, 4.0)
	var framing := HeroRoster.framing(character)
	var height := size.y * float(framing["height"])
	var width := height * source.x / maxf(1.0, source.y)
	var x := (size.x - width) * 0.5 + size.x * float(framing["dx"])
	x = minf(x, size.x - width)
	return Rect2(Vector2(x, size.y - height), Vector2(width, height))

func _fit_rect(source: Vector2) -> Rect2:
	var k := minf(size.x / source.x, size.y / source.y)
	var drawn := source * k
	return Rect2(Vector2((size.x - drawn.x) * 0.5, size.y - drawn.y), drawn)

# Places an expression frame so its VISIBLE box (alpha bounds) matches the base portrait's
# drawn box: same height and foot line, centred. Base portraits have no transparent margin,
# so their visible box is _sprite_rect().
func _expression_rect(texture: Texture2D) -> Rect2:
	var base_rect := _sprite_rect()
	var visible := _expression_bounds
	if visible.size.x <= 0 or visible.size.y <= 0:
		return _fit_rect(texture.get_size())
	var k := base_rect.size.y / float(visible.size.y)
	var target := Vector2(
		base_rect.get_center().x - visible.size.x * k * 0.5,
		base_rect.end.y - visible.size.y * k)
	# Same rule as the figure box: a wide pose spills left, never past the control's right edge.
	target.x = minf(target.x, maxf(base_rect.end.x, size.x) - visible.size.x * k)
	var origin := target - Vector2(visible.position) * k
	return Rect2(origin, texture.get_size() * k)

# The base portrait, loaded the first time it is actually drawn (see _texture above).
func _base_texture() -> Texture2D:
	if _texture == null and _base_frame_id != "":
		_texture = UiHelpers.hires_texture(HERO_DIR % _base_frame_id)
	return _texture

func _load_texture() -> void:
	# The base portrait is the framing reference and remains visible if a mood frame fails.
	# Missing art falls back to the wolf knight and then to any delivered hero, never blank.
	var order: Array = ["hero_%s" % character, "hero_%s" % FALLBACK_HERO]
	for id in HEROES:
		order.append("hero_%s" % id)
	_texture = null
	_portrait_size = Vector2.ZERO
	_base_frame_id = ""
	for name in order:
		if not ResourceLoader.exists(HERO_DIR % name):
			continue
		_base_frame_id = name
		_portrait_size = HeroRoster.portrait_size(name)
		if _portrait_size.x <= 0.0 or _portrait_size.y <= 0.0:
			# No entry in data/hero_portrait_sizes.json: measure it from the texture (and keep it).
			_texture = UiHelpers.hires_texture(HERO_DIR % name)
			_portrait_size = _texture.get_size() if _texture != null else Vector2.ZERO
		break
	frame_id = _base_frame_id
	_refresh_expression()
	queue_redraw()
	_sync_rig()

# Loads the frame for the current mood when the hero has a delivered set. The base portrait
# stays loaded as the framing reference (and as the fallback if a frame file is missing).
func _refresh_expression() -> void:
	_expression_texture = null
	_expression_path = ""
	_expression_bounds = Rect2i()
	frame_id = _base_frame_id
	if _base_frame_id == "":
		return
	var path := HeroRoster.expression_for(character, int(mood))
	if path.is_empty():
		return
	var texture := UiHelpers.hires_texture(path)
	if texture == null:
		return
	_expression_texture = texture
	_expression_path = path
	_expression_bounds = HeroRoster.expression_bounds(character, int(mood))
	frame_id = path.get_file().get_basename()

# The bunny idle rig replaces the still portrait only while the mood is IDLE; any
# expression frame (or the tint of a hero without a set) keeps the painted portrait.
func _rig_wanted() -> bool:
	return character == RIG_CHARACTER and mood == Mood.IDLE

func _sync_rig() -> void:
	var want := _rig_wanted() and _base_frame_id != "" and _rig_scene != null
	if not want:
		if _rig != null and _rig_active:
			# Hidden and stopped, never freed: a fresh instance on the next IDLE meant a full
			# skeleton rebuild (and its warnings) inside a gameplay frame.
			_rig.visible = false
			if _rig_anim != null:
				_rig_anim.stop()
		_rig_active = false
		queue_redraw()
		return
	if _rig == null:
		var node := _rig_scene.instantiate()
		_rig = node as Node2D
		if _rig == null:
			node.queue_free()
			_rig_active = false
			return
		_rig.name = "IdleRig"
		_rig_anim = _rig.find_child("AnimationPlayer", true, false) as AnimationPlayer
		add_child(_rig)
	_rig.visible = true
	_rig.self_modulate = self_modulate
	if _rig_anim != null:
		# A fresh instance always started its idle at time 0: re-shown, it starts over, so the
		# animation timing is exactly the old one.
		_rig_anim.stop()
		_rig_anim.play()
	_rig_active = true
	_place_rig()
	queue_redraw()

# Fits the rig's drawn bounds inside _sprite_rect(), bottom-aligned and centred, so the idle
# lines up with the static portraits. The new rig is a skeleton of several Polygon2D pieces
# (body, ears, hair, cloak, arms, legs), so the union of their rest-pose polygons is used
# rather than one named node; a small margin covers the idle sway of the cloak/hair.
func _place_rig() -> void:
	if _rig == null or not _rig_active:
		return
	var box := _rig_bounds()
	if box.size.y <= 0.0 or box.size.x <= 0.0:
		return
	var rect := _sprite_rect()
	var k := rect.size.y / box.size.y
	_rig.scale = Vector2(k, k)
	var left := minf(rect.get_center().x - box.size.x * k * 0.5, maxf(rect.end.x, size.x) - box.size.x * k)
	_rig.position = Vector2(left - box.position.x * k, rect.end.y - box.end.y * k)

# Union of every visible Polygon2D of the rig, in rig-local coordinates (rest pose).
func _rig_bounds() -> Rect2:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var found := false
	var stack: Array[Node] = [_rig]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is Polygon2D:
			var poly := node as Polygon2D
			if poly.visible and not poly.polygon.is_empty():
				var xf := _rig_local_transform(poly)
				for p in poly.polygon:
					var q: Vector2 = xf * p
					lo = lo.min(q)
					hi = hi.max(q)
					found = true
		for child in node.get_children():
			if child is Node2D:
				stack.append(child)
	if not found:
		return Rect2()
	var box := Rect2(lo, hi - lo)
	return box.grow(maxf(box.size.x, box.size.y) * 0.02)

# Transform of `node` relative to the rig root (walks up to, but not including, _rig).
func _rig_local_transform(node: Node) -> Transform2D:
	var xf := Transform2D.IDENTITY
	var cur: Node = node
	while cur != null and cur != _rig:
		if cur is Node2D:
			xf = (cur as Node2D).transform * xf
		cur = cur.get_parent()
	return xf

# Last resort when no hero portrait exists: a simple silhouette, still visible.
func _draw_placeholder(rect: Rect2) -> void:
	var body := rect.grow(-rect.size.x * 0.08)
	draw_rect(body, Color("#8a6647"))
	draw_rect(Rect2(body.position + Vector2(body.size.x * 0.08, body.size.y * 0.04), Vector2(body.size.x * 0.84, body.size.y * 0.4)), Color("#a37b58"))
	draw_circle(body.position + Vector2(body.size.x * 0.32, body.size.y * 0.24), body.size.x * 0.07, INK)
	draw_circle(body.position + Vector2(body.size.x * 0.68, body.size.y * 0.24), body.size.x * 0.07, INK)
	draw_line(body.position + Vector2(body.size.x * 0.3, body.size.y * 0.42), body.position + Vector2(body.size.x * 0.7, body.size.y * 0.42), INK, 1.5, true)
