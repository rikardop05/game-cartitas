extends RefCounted

# Centralized fallback art for the card back and the joker face (spec §5.2 / §6.1 / §6.2).
# Prefer the painted PNGs when they exist; otherwise draw a deterministic code fallback once and
# cache it. Kept free of Game/Node references (preload like SafeArea) so the campaign veil/gust
# and the Memory screen share the same back without loading scenes.
#   1) card_back.png  -> royal-blue back with a gold frame and a central gold diamond.
#   2) card_joker.png -> purple face with a gold frame and a code-drawn jester crown (no emoji).

const BACK_PATH := "res://assets/cards/card_back.png"
const JOKER_PATH := "res://assets/cards/card_joker.png"
const FALLBACK_SIZE := 256

static var _back_fallback: Texture2D = null
static var _joker_fallback: Texture2D = null

# The 3D render of the back/joker (CardRender3D autoload) when it is available; the painted PNG
# stays the fallback while it renders and in headless tests. Looked up at call time, never named
# directly, so this script still compiles in the headless runner.
static func _render_3d() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("CardRender3D")

static func back_texture() -> Texture2D:
	var renderer := _render_3d()
	if renderer != null:
		var rendered = renderer.call("static_texture", "back")
		if rendered is Texture2D and rendered != null:
			return rendered
	if ResourceLoader.exists(BACK_PATH):
		var painted := UiHelpers.hires_texture(BACK_PATH)
		if painted != null:
			return painted
	if _back_fallback == null:
		_back_fallback = _make_back_fallback()
	return _back_fallback

static func joker_texture() -> Texture2D:
	var renderer := _render_3d()
	if renderer != null:
		var rendered = renderer.call("static_texture", "joker")
		if rendered is Texture2D and rendered != null:
			return rendered
	if ResourceLoader.exists(JOKER_PATH):
		var painted := UiHelpers.hires_texture(JOKER_PATH)
		if painted != null:
			return painted
	if _joker_fallback == null:
		_joker_fallback = _make_joker_fallback()
	return _joker_fallback

static func _make_back_fallback() -> Texture2D:
	var size := FALLBACK_SIZE
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var royal := Color("#1d2f78")
	var deep := Color("#101a4a")
	var gold := Color("#d9a94e")
	var light_gold := Color("#f4d27a")
	var dark_gold := Color("#8c6126")
	var outer := Rect2i(0, 0, size, size)
	var body := Rect2i(10, 10, size - 20, size - 20)
	var inner_line := Rect2i(15, 15, size - 30, size - 30)
	for y in size:
		var ty := float(y) / float(size - 1)
		for x in size:
			if not _rounded_contains(outer, 18, x, y):
				continue
			var color := royal.lerp(deep, ty * 0.6 + 0.08 * absf(float(x) / float(size) - 0.5))
			if not _rounded_contains(body, 13, x, y):
				# Frame: lighter on the top/left bevel, darker on the bottom/right.
				var rim := float(x + y) / float(size * 2)
				color = gold.lerp(light_gold, 0.25) if rim < 0.42 else gold.lerp(dark_gold, 0.35)
			elif not _rounded_contains(inner_line, 9, x, y):
				color = Color("#122052")
			img.set_pixel(x, y, color)
	# Subtle inner diamond field + corner studs.
	var center := Vector2i(size / 2, size / 2)
	for y in size:
		for x in size:
			if not _rounded_contains(body, 13, x, y):
				continue
			var d := absi(x - center.x) + absi(y - center.y)
			if d <= 66 and d > 60:
				img.set_pixel(x, y, gold.darkened(0.1))
			elif d <= 58:
				img.set_pixel(x, y, gold if d > 40 else Color("#162560"))
			elif d <= 40 and d > 33:
				img.set_pixel(x, y, light_gold)
			elif d <= 20:
				img.set_pixel(x, y, gold)
	_fill_circle(img, Vector2i(30, 30), 5, gold)
	_fill_circle(img, Vector2i(size - 31, 30), 5, gold)
	_fill_circle(img, Vector2i(30, size - 31), 5, gold)
	_fill_circle(img, Vector2i(size - 31, size - 31), 5, gold)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _make_joker_fallback() -> Texture2D:
	var size := FALLBACK_SIZE
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var purple := Color("#5a2f8a")
	var deep := Color("#32194f")
	var gold := Color("#d9a94e")
	var light_gold := Color("#f4d27a")
	var dark_gold := Color("#8c6126")
	var outer := Rect2i(0, 0, size, size)
	var body := Rect2i(10, 10, size - 20, size - 20)
	var inner_line := Rect2i(15, 15, size - 30, size - 30)
	for y in size:
		var ty := float(y) / float(size - 1)
		for x in size:
			if not _rounded_contains(outer, 18, x, y):
				continue
			var color := purple.lerp(deep, ty * 0.62)
			if not _rounded_contains(body, 13, x, y):
				var rim := float(x + y) / float(size * 2)
				color = gold.lerp(light_gold, 0.25) if rim < 0.42 else gold.lerp(dark_gold, 0.35)
			elif not _rounded_contains(inner_line, 9, x, y):
				color = Color("#3a1e5c")
			img.set_pixel(x, y, color)
	# Code-drawn jester crown: three spikes over a band, with bells and a red jewel.
	var cx := size / 2
	var band_top := 154
	var band_bottom := 176
	var left_spike := PackedVector2Array([Vector2(cx - 58, band_top), Vector2(cx - 28, band_top), Vector2(cx - 64, 104)])
	var mid_spike := PackedVector2Array([Vector2(cx - 24, band_top), Vector2(cx + 24, band_top), Vector2(cx, 78)])
	var right_spike := PackedVector2Array([Vector2(cx + 28, band_top), Vector2(cx + 58, band_top), Vector2(cx + 64, 104)])
	for y in range(60, band_bottom + 4):
		for x in range(cx - 80, cx + 81):
			if not _rounded_contains(body, 13, x, y):
				continue
			var p := Vector2(x + 0.5, y + 0.5)
			if _in_triangle(p, left_spike) or _in_triangle(p, mid_spike) or _in_triangle(p, right_spike):
				img.set_pixel(x, y, gold)
			elif x >= cx - 54 and x <= cx + 54 and y >= band_top and y <= band_bottom:
				img.set_pixel(x, y, light_gold if y < band_top + 6 else gold)
			elif x >= cx - 54 and x <= cx + 54 and y == band_bottom + 1:
				img.set_pixel(x, y, dark_gold)
	_fill_circle(img, Vector2i(cx - 64, 100), 9, gold)
	_fill_circle(img, Vector2i(cx, 74), 10, gold)
	_fill_circle(img, Vector2i(cx + 64, 100), 9, gold)
	_fill_circle(img, Vector2i(cx - 64, 100), 4, Color("#fff1c2"))
	_fill_circle(img, Vector2i(cx, 74), 4, Color("#fff1c2"))
	_fill_circle(img, Vector2i(cx + 64, 100), 4, Color("#fff1c2"))
	_fill_circle(img, Vector2i(cx, (band_top + band_bottom) / 2), 7, Color("#c9424a"))
	_fill_circle(img, Vector2i(cx, (band_top + band_bottom) / 2), 3, Color("#ffe0a8"))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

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
