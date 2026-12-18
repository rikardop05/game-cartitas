extends RefCounted

# The optimised shadow blur must match the original one to the byte. The original algorithm is
# kept here as the reference and both are run over the 16 card faces and the three shadow
# variants the game uses (board 1.5/0.30, reserve 2.4/0.42, zone 3.4/0.62): the maximum channel
# difference must stay at 1/255 or less. Also reports the cost per shadow for each version.

const FACES := [
	"boar", "cat", "cat_mage", "duck", "frog", "gem", "heart", "joker",
	"leaf", "mouse", "owl", "rhino", "sacer", "whale", "wolf", "back",
]
const VARIANTS := [[1.5, 0.30], [2.4, 0.42], [3.4, 0.62]]

func test_shadow_matches_the_reference() -> void:
	var worst := 0
	for face in FACES:
		var texture := UiHelpers.hires_texture("res://assets/cards/card_%s.png" % face)
		Assert.is_true(texture != null, "%s loads" % face)
		if texture == null:
			continue
		for variant in VARIANTS:
			var reference := _reference_shadow(texture, float(variant[0]), float(variant[1]))
			var result := UiHelpers.shadow_texture(texture, float(variant[0]), float(variant[1]))
			Assert.is_true(reference != null and result != null,
				"%s at %.1f/%.2f renders" % [face, variant[0], variant[1]])
			if reference == null or result == null:
				continue
			var a := reference.get_image()
			var b := result.get_image()
			Assert.is_true(a.get_size() == b.get_size(),
				"%s at %.1f/%.2f keeps the size" % [face, variant[0], variant[1]])
			if a.get_size() != b.get_size():
				continue
			var diff := _max_channel_diff(a, b)
			worst = maxi(worst, diff)
			Assert.is_true(diff <= 1, "%s at %.1f/%.2f differs by %d (limit 1)" % [
				face, variant[0], variant[1], diff])
	print("SHADOW BLUR max channel difference over %d shadows: %d/255" % [FACES.size() * VARIANTS.size(), worst])

func test_shadow_cost() -> void:
	var texture := UiHelpers.hires_texture("res://assets/cards/card_cat.png")
	if texture == null:
		return
	for variant in VARIANTS:
		var t0 := Time.get_ticks_usec()
		_reference_shadow(texture, float(variant[0]), float(variant[1]))
		var before := float(Time.get_ticks_usec() - t0) / 1000.0
		# A fresh key so the cache does not hide the real cost.
		UiHelpers._shadow_cache.clear()
		UiHelpers._shadow_cache_lru.clear()
		t0 = Time.get_ticks_usec()
		UiHelpers.shadow_texture(texture, float(variant[0]), float(variant[1]))
		var after := float(Time.get_ticks_usec() - t0) / 1000.0
		print("SHADOW COST %.1f/%.2f: before %.1f ms, after %.1f ms (%.0fx)" % [
			variant[0], variant[1], before, after, before / maxf(0.01, after)])
		UiHelpers._shadow_cache.clear()
		UiHelpers._shadow_cache_lru.clear()

func _max_channel_diff(a: Image, b: Image) -> int:
	var worst := 0
	for y in a.get_height():
		for x in a.get_width():
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			worst = maxi(worst, absi(roundi((ca.r - cb.r) * 255.0)))
			worst = maxi(worst, absi(roundi((ca.g - cb.g) * 255.0)))
			worst = maxi(worst, absi(roundi((ca.b - cb.b) * 255.0)))
			worst = maxi(worst, absi(roundi((ca.a - cb.a) * 255.0)))
	return worst

# --- the original implementation, kept verbatim as the reference -----------------------------

func _reference_shadow(texture: Texture2D, softness: float, strength: float) -> ImageTexture:
	var image := UiHelpers._editable_image(texture)
	if image == null:
		return null
	var w := image.get_width()
	var h := image.get_height()
	var scale := minf(1.0, 256.0 / float(maxi(w, h)))
	if scale < 1.0:
		w = maxi(1, roundi(w * scale))
		h = maxi(1, roundi(h * scale))
		image.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var radius := clampi(roundi(softness * scale), 1, 8)
	var alpha := _reference_blur(image, radius)
	var out := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	for y in h:
		for x in w:
			var a := clampf(alpha[y * w + x] * strength, 0.0, 1.0)
			if a > 0.002:
				out.set_pixel(x, y, Color(0.04, 0.02, 0.01, a))
	return ImageTexture.create_from_image(out)

func _reference_blur(image: Image, radius: int) -> PackedFloat32Array:
	var w := image.get_width()
	var h := image.get_height()
	var src := PackedFloat32Array()
	src.resize(w * h)
	for y in h:
		for x in w:
			src[y * w + x] = image.get_pixel(x, y).a
	var tmp := PackedFloat32Array()
	tmp.resize(w * h)
	for _pass in 2:
		for y in h:
			for x in w:
				var total := 0.0
				for k in range(-radius, radius + 1):
					total += src[y * w + clampi(x + k, 0, w - 1)]
				tmp[y * w + x] = total / float(radius * 2 + 1)
		for y in h:
			for x in w:
				var total := 0.0
				for k in range(-radius, radius + 1):
					total += tmp[clampi(y + k, 0, h - 1) * w + x]
				src[y * w + x] = total / float(radius * 2 + 1)
	return src
