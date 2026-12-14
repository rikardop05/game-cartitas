extends RefCounted

# Placeholder art for the Level mechanics (spec §6.4 / §6.5): chain overlays, lock badges, the
# Hero Order plate and the generic "any hero" emblem. Painted files are used when they exist;
# otherwise a deterministic code fallback is drawn once and cached. Kept free of Node/autoload
# references (preload like card_back_art.gd) so screens and tests can share it.

const CHAIN_VINE_PATH := "res://assets/ui/fx/chain_vine.png"
const CHAIN_STONE_PATH := "res://assets/ui/fx/chain_stone.png"
const ORDER_PLATE_PATH := "res://assets/ui/hud/order_plate.png"
const GUST_COUNTER_PATH := "res://assets/ui/hud/gust_counter.png"
const INVASION_WARNING_PATH := "res://assets/ui/hud/invasion_warning.png"
const FALLBACK_SIZE := 256

static var _chain_cache: Dictionary = {}
static var _badge_cache: Dictionary = {}
static var _plate_fallback: Texture2D = null
static var _emblem_fallback: Texture2D = null
static var _gust_fallback: Texture2D = null
static var _invasion_fallback: Texture2D = null

static func chain_texture(kind: String) -> Texture2D:
	if kind == LockRules.STONE:
		if ResourceLoader.exists(CHAIN_STONE_PATH):
			var painted := UiHelpers.hires_texture(CHAIN_STONE_PATH)
			if painted != null:
				return painted
	else:
		if ResourceLoader.exists(CHAIN_VINE_PATH):
			var painted_vine := UiHelpers.hires_texture(CHAIN_VINE_PATH)
			if painted_vine != null:
				return painted_vine
	if not _chain_cache.has(kind):
		_chain_cache[kind] = _make_chain_fallback(kind)
	return _chain_cache[kind]

static func lock_badge_texture(kind: String) -> Texture2D:
	if not _badge_cache.has(kind):
		_badge_cache[kind] = _make_badge_fallback(kind)
	return _badge_cache[kind]

static func order_plate_texture() -> Texture2D:
	if ResourceLoader.exists(ORDER_PLATE_PATH):
		var painted := UiHelpers.hires_texture(ORDER_PLATE_PATH)
		if painted != null:
			return painted
	if _plate_fallback == null:
		_plate_fallback = _make_order_plate_fallback()
	return _plate_fallback

static func hero_emblem_texture() -> Texture2D:
	if _emblem_fallback == null:
		_emblem_fallback = _make_hero_emblem_fallback()
	return _emblem_fallback

static func gust_counter_texture() -> Texture2D:
	if ResourceLoader.exists(GUST_COUNTER_PATH):
		var painted := UiHelpers.hires_texture(GUST_COUNTER_PATH)
		if painted != null:
			return painted
	if _gust_fallback == null:
		_gust_fallback = _make_gust_counter_fallback()
	return _gust_fallback

static func invasion_warning_texture() -> Texture2D:
	if ResourceLoader.exists(INVASION_WARNING_PATH):
		var painted := UiHelpers.hires_texture(INVASION_WARNING_PATH)
		if painted != null:
			return painted
	if _invasion_fallback == null:
		_invasion_fallback = _make_invasion_warning_fallback()
	return _invasion_fallback

# --- code fallbacks -------------------------------------------------------------------------

static func _make_chain_fallback(kind: String) -> Texture2D:
	var size := FALLBACK_SIZE
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var a := Vector2(20.0, 20.0)
	var b := Vector2(size - 20.0, size - 20.0)
	var c := Vector2(size - 20.0, 20.0)
	var d := Vector2(20.0, size - 20.0)
	if kind == LockRules.STONE:
		_draw_iron_chain(img, a, b)
		_draw_iron_chain(img, c, d)
	else:
		_draw_vine_chain(img, a, b)
		_draw_vine_chain(img, c, d)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _draw_vine_chain(img: Image, start: Vector2, end: Vector2) -> void:
	var size := img.get_width()
	var dark := Color("#1f3a18")
	var body := Color("#4f7f2b")
	var light := Color("#8fbf4a")
	var thorn := Color("#3c6422")
	var dir := (end - start).normalized()
	var normal := Vector2(-dir.y, dir.x)
	for y in size:
		for x in size:
			var p := Vector2(x + 0.5, y + 0.5)
			var d := _distance_to_segment(p, start, end)
			if d <= 14.0:
				var col := dark
				if d <= 9.5:
					col = thorn if d > 7.0 else body
				if d <= 3.2:
					col = light
				img.set_pixel(x, y, col)
	# Thorns along the vine (small pointed leaves either side).
	for step in [0.18, 0.34, 0.5, 0.66, 0.82]:
		var center := start.lerp(end, float(step)) + normal * (10.0 if int(round(float(step) * 100.0)) % 4 == 0 else -10.0)
		_draw_diamond(img, center, dir, normal, 10.0, 5.0, dark, body)

static func _draw_iron_chain(img: Image, start: Vector2, end: Vector2) -> void:
	var dir := (end - start).normalized()
	var normal := Vector2(-dir.y, dir.x)
	var outer := Color("#252a30")
	var metal := Color("#8e96a1")
	var bright := Color("#c6ccd4")
	var count := 8
	for i in count:
		var t := (float(i) + 0.5) / float(count)
		var center := start.lerp(end, t)
		var along := 17.0
		var across := 9.5
		if i % 2 == 1:
			along = 12.0
			across = 11.0
		var min_x := maxi(0, int(center.x - 22.0))
		var max_x := mini(img.get_width() - 1, int(center.x + 22.0))
		var min_y := maxi(0, int(center.y - 22.0))
		var max_y := mini(img.get_height() - 1, int(center.y + 22.0))
		for y in range(min_y, max_y + 1):
			for x in range(min_x, max_x + 1):
				var p := Vector2(x + 0.5, y + 0.5) - center
				var u := p.dot(dir)
				var w := p.dot(normal)
				var e := sqrt((u / along) * (u / along) + (w / across) * (w / across))
				if e > 1.14 or e < 0.56:
					continue
				var col := outer
				if e > 0.92 and e <= 1.14:
					col = outer
				elif w < -1.5:
					col = bright
				else:
					col = metal if i % 2 == 0 else metal.darkened(0.12)
				img.set_pixel(x, y, col)

static func _draw_diamond(img: Image, center: Vector2, dir: Vector2, normal: Vector2, half_long: float, half_wide: float, outline: Color, fill: Color) -> void:
	var min_x := maxi(0, int(center.x - half_long - 2.0))
	var max_x := mini(img.get_width() - 1, int(center.x + half_long + 2.0))
	var min_y := maxi(0, int(center.y - half_long - 2.0))
	var max_y := mini(img.get_height() - 1, int(center.y + half_long + 2.0))
	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			var p := Vector2(x + 0.5, y + 0.5) - center
			var u := absf(p.dot(dir)) / half_long
			var w := absf(p.dot(normal)) / half_wide
			if u + w <= 1.0:
				img.set_pixel(x, y, fill if u + w <= 0.72 else outline)

static func _make_badge_fallback(kind: String) -> Texture2D:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var is_stone := kind == LockRules.STONE
	var body := Color("#717780") if is_stone else Color("#2f7a3a")
	var border := Color("#2a2e35") if is_stone else Color("#d9a94e")
	var shackle := Color("#9aa1aa") if is_stone else Color("#d9a94e")
	var shackle_dark := Color("#2a2e35") if is_stone else Color("#8c6126")
	var dark := Color("#22262c")
	# Padlock shackle (ring above the body).
	var center := Vector2(64.0, 50.0)
	for y in range(10, 64):
		for x in range(24, 104):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(center)
			if d <= 31.0 and d >= 17.0 and y <= 52:
				var col := shackle if d > 19.5 and d <= 28.5 else shackle_dark
				img.set_pixel(x, y, col)
	# Body: rounded metal/green block with beveled rim.
	var outer := Rect2i(18, 46, 92, 70)
	var inner := Rect2i(25, 53, 78, 56)
	for y in range(44, min(size, 118)):
		for x in range(16, min(size, 112)):
			if not _rounded_contains(outer, 16, x, y):
				continue
			var col := body
			if not _rounded_contains(inner, 12, x, y):
				col = border
			else:
				var edge_gap := mini(mini(x - inner.position.x, inner.end.x - 1 - x), mini(y - inner.position.y, inner.end.y - 1 - y))
				if edge_gap <= 2:
					col = body.lightened(0.14) if is_stone else body.lightened(0.10)
			if is_stone and _rounded_contains(Rect2i(34, 60, 60, 42), 12, x, y):
				col = Color("#3a3f46")
			img.set_pixel(x, y, col)
	if not is_stone:
		_fill_circle(img, Vector2i(64, 78), 9, dark)
		for y in range(82, 98):
			for x in range(59, 70):
				if absf(float(x) - 64.0) <= 4.0 - float(y - 82) * 0.12:
					img.set_pixel(x, y, dark)
	# Rivets on the corners of the body.
	for point in [Vector2i(28, 58), Vector2i(100, 58), Vector2i(28, 104), Vector2i(100, 104)]:
		_fill_circle(img, point, 3, border.lightened(0.25))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _make_order_plate_fallback() -> Texture2D:
	var width := 256
	var height := 128
	var img := Image.create(width, height, false, Image.FORMAT_RGBA8)
	var outer := Rect2i(2, 2, width - 4, height - 4)
	var frame := Rect2i(10, 10, width - 20, height - 20)
	var inner := Rect2i(18, 18, width - 36, height - 36)
	var metal_dark := Color("#4c3018")
	var metal := Color("#b07c36")
	var metal_light := Color("#e0b25e")
	var parchment := Color("#ead6a6")
	var parchment_dark := Color("#d2b780")
	for y in height:
		for x in width:
			if not _rounded_contains(outer, 20, x, y):
				continue
			var col := metal
			if not _rounded_contains(frame, 16, x, y):
				var rim := float(x + y) / float(width + height)
				col = metal_light if rim < 0.42 else metal_dark if rim > 0.58 else metal
			else:
				col = parchment
				if not _rounded_contains(inner, 12, x, y):
					col = parchment_dark
				elif (y - inner.position.y) % 7 == 0 and x > inner.position.x + 6 and x < inner.end.x - 6:
					col = parchment.darkened(0.035)
			img.set_pixel(x, y, col)
	for point in [Vector2i(20, 20), Vector2i(width - 21, 20), Vector2i(20, height - 21), Vector2i(width - 21, height - 21)]:
		_fill_circle(img, point, 5, metal_light)
		_fill_circle(img, point, 2, metal_dark)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _make_hero_emblem_fallback() -> Texture2D:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := Vector2(64.0, 64.0)
	var gold := Color("#e0b25e")
	var gold_dark := Color("#8c6126")
	var field := Color("#3d2d78")
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(center)
			if d <= 56.0:
				var col := field
				if d > 51.0:
					col = gold_dark
				elif d > 43.0:
					col = gold
				img.set_pixel(x, y, col)
	# Crown mark (three spikes + band) in gold.
	var left_spike := PackedVector2Array([Vector2(40, 80), Vector2(58, 80), Vector2(30, 48)])
	var mid_spike := PackedVector2Array([Vector2(54, 80), Vector2(74, 80), Vector2(64, 38)])
	var right_spike := PackedVector2Array([Vector2(70, 80), Vector2(88, 80), Vector2(98, 48)])
	for y in range(34, 86):
		for x in range(26, 104):
			var p := Vector2(x + 0.5, y + 0.5)
			if _in_triangle(p, left_spike) or _in_triangle(p, mid_spike) or _in_triangle(p, right_spike):
				img.set_pixel(x, y, gold)
			elif x >= 42 and x <= 86 and y >= 78 and y <= 88:
				img.set_pixel(x, y, gold if y < 84 else gold_dark)
	_fill_circle(img, Vector2i(30, 48), 4, Color("#fff1c2"))
	_fill_circle(img, Vector2i(64, 38), 4, Color("#fff1c2"))
	_fill_circle(img, Vector2i(98, 48), 4, Color("#fff1c2"))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _make_gust_counter_fallback() -> Texture2D:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := Vector2(64.0, 64.0)
	var bronze_dark := Color("#3d2612")
	var bronze := Color("#a86b30")
	var bronze_light := Color("#e0aa62")
	var inner := Color("#6b431f")
	var swirl := Color("#f0d29a")
	for y in size:
		for x in size:
			var p := Vector2(x + 0.5, y + 0.5)
			var d := p.distance_to(center)
			if d > 58.0:
				continue
			var col := bronze
			if d > 53.0:
				col = bronze_dark
			elif d > 47.0:
				col = bronze_light if p.x + p.y < 128.0 else bronze
			elif d > 39.0:
				col = bronze_dark
			elif d > 35.0:
				col = bronze
			else:
				col = inner
			# Engraved wind swirl: a spiral arm around a small eye, plus a second curve.
			var angle := p.angle()
			var radius := clampf(d / 36.0, 0.0, 1.0)
			var spiral_r := 0.18 + 0.65 * fposmod((angle + PI) / (TAU * 1.5), 1.0)
			if d <= 34.0 and absf(radius - spiral_r) < 0.075:
				col = swirl
			var curve2 := Vector2(64.0 + cos(angle * 1.0 + 0.7) * 22.0, 64.0 + sin(angle * 1.0 + 0.7) * 10.0)
			if d <= 30.0 and p.distance_to(curve2) < 2.2:
				col = swirl
			img.set_pixel(x, y, col)
	_fill_circle(img, Vector2i(64, 64), 4, bronze_dark)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _make_invasion_warning_fallback() -> Texture2D:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var red_dark := Color("#4f1414")
	var red := Color("#c53030")
	var red_light := Color("#ea5a4a")
	var cream := Color("#fff3d6")
	var ink := Color("#2b0d0d")
	for y in range(8, 122):
		for x in range(14, 114):
			var half := 44.0
			if y > 68:
				half = maxf(0.0, 44.0 * (1.0 - float(y - 68) / 48.0))
			var dx := absf(float(x) + 0.5 - 64.0)
			if dx > half:
				continue
			if y < 26 and not _rounded_contains(Rect2i(20, 10, 88, 56), 18, x, y):
				continue
			var col := red
			if dx > half - 5.0 or y < 16 or y > 112:
				col = red_dark
			elif dx > half - 9.0 and y < 68:
				col = red_light if x < 64 else red
			# Exclamation mark.
			if x >= 57 and x <= 70 and y >= 32 and y <= 78:
				col = ink if (x <= 59 or x >= 68 or y <= 34 or y >= 76) else cream
			if dx > half - 4.0 or y < 14:
				col = red_dark
			img.set_pixel(x, y, col)
	_fill_circle(img, Vector2i(64, 92), 9, ink)
	_fill_circle(img, Vector2i(64, 92), 6, cream)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _distance_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var length_sq := maxf(0.0001, ab.length_squared())
	var t := clampf((p - a).dot(ab) / length_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)

static func _rounded_contains(rect: Rect2i, radius: int, x: int, y: int) -> bool:
	if x < rect.position.x or y < rect.position.y or x >= rect.end.x or y >= rect.end.y:
		return false
	var left := rect.position.x + radius
	var right := rect.end.x - 1 - radius
	var top := rect.position.y + radius
	var bottom := rect.end.y - 1 - radius
	var dx := 0
	if x < left:
		dx = left - x
	elif x > right:
		dx = x - right
	var dy := 0
	if y < top:
		dy = top - y
	elif y > bottom:
		dy = y - bottom
	return dx * dx + dy * dy <= radius * radius

static func _fill_circle(img: Image, center: Vector2i, radius: int, color: Color) -> void:
	var r2 := radius * radius
	for y in range(center.y - radius, center.y + radius + 1):
		for x in range(center.x - radius, center.x + radius + 1):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var dx := x - center.x
			var dy := y - center.y
			if dx * dx + dy * dy <= r2:
				img.set_pixel(x, y, color)

static func _in_triangle(p: Vector2, tri: PackedVector2Array) -> bool:
	var a := tri[0]
	var b := tri[1]
	var c := tri[2]
	var d1 := _sign_point(p, a, b)
	var d2 := _sign_point(p, b, c)
	var d3 := _sign_point(p, c, a)
	var has_neg := d1 < 0.0 or d2 < 0.0 or d3 < 0.0
	var has_pos := d1 > 0.0 or d2 > 0.0 or d3 > 0.0
	return not (has_neg and has_pos)

static func _sign_point(p: Vector2, a: Vector2, b: Vector2) -> float:
	return (p.x - b.x) * (a.y - b.y) - (a.x - b.x) * (p.y - b.y)
