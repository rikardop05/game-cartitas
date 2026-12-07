extends SceneTree

## detail_popup_frame.png has an opaque purple opening for the card. This writes
## generated/detail_popup_frame_open.png: the same art with that opening transparent, so the card face can
## be drawn UNDER the frame (the gem, vine and gold edge stay on top of it). Prints the opening's bounds in
## source px (used for CollectionScreen.POPUP_CARD).
## Usage: godot --headless --path . --script res://tools/make_collection_popup_open.gd
## Then: godot --headless --path . --import

const SOURCE := "res://assets/ui/collection/detail_popup_frame.png"
const OUT := "res://assets/ui/collection/generated/detail_popup_frame_open.png"
const SEED := Vector2i(356, 500)
const TOLERANCE := 0.32 # summed RGB distance from the opening's purple
const GROW := 2 # also clear the anti-aliased fringe next to the gold edge
const BOX_PAD := 10 # the whole-box purple sweep covers the opening's bounds plus this many px
const FRINGE := 12 # px around the opening searched for left-over purple blended into the edge shadow

func _init() -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path(SOURCE))
	if image == null or image.is_empty():
		printerr("cannot load ", SOURCE)
		quit(1)
		return
	image.convert(Image.FORMAT_RGBA8)
	var w := image.get_width()
	var h := image.get_height()
	var reference := image.get_pixelv(SEED)
	var cleared := {}
	var stack: Array[Vector2i] = [SEED]
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h:
			continue
		var index := p.y * w + p.x
		if cleared.has(index):
			continue
		var c := image.get_pixelv(p)
		if c.a < 0.5 or absf(c.r - reference.r) + absf(c.g - reference.g) + absf(c.b - reference.b) > TOLERANCE:
			continue
		cleared[index] = true
		stack.append(Vector2i(p.x + 1, p.y))
		stack.append(Vector2i(p.x - 1, p.y))
		stack.append(Vector2i(p.x, p.y + 1))
		stack.append(Vector2i(p.x, p.y - 1))
	var grown := cleared.duplicate()
	var fringe := {} # within FRINGE px of the opening: cleared only when still purple-ish
	for index: int in cleared:
		var px: int = index % w
		var py: int = index / w
		for dy in range(-FRINGE, FRINGE + 1):
			for dx in range(-FRINGE, FRINGE + 1):
				var nx: int = px + dx
				var ny: int = py + dy
				if nx < 0 or ny < 0 or nx >= w or ny >= h:
					continue
				var near: int = ny * w + nx
				if absi(dx) <= GROW and absi(dy) <= GROW:
					grown[near] = true
				elif not cleared.has(near):
					var c := image.get_pixel(nx, ny)
					# purple residue of the original panel: blue and red both above green (gold has blue < green)
					if c.a > 0.1 and c.b >= c.g * 1.08 and c.r >= c.g * 1.02:
						fringe[near] = true
	for index: int in fringe:
		grown[index] = true
	# Purple can also be left in pockets the flood never reaches (behind and between the vine's leaves):
	# inside the opening's whole bounding box, every opaque purple-ish pixel goes.
	var box_lo := Vector2i(w, h)
	var box_hi := Vector2i.ZERO
	for index: int in cleared:
		var bx: int = index % w
		var by: int = index / w
		box_lo = Vector2i(mini(box_lo.x, bx), mini(box_lo.y, by))
		box_hi = Vector2i(maxi(box_hi.x, bx), maxi(box_hi.y, by))
	for y in range(maxi(0, box_lo.y - BOX_PAD), mini(h, box_hi.y + BOX_PAD + 1)):
		for x in range(maxi(0, box_lo.x - BOX_PAD), mini(w, box_hi.x + BOX_PAD + 1)):
			var c := image.get_pixel(x, y)
			if c.a > 0.1 and c.b >= c.g * 1.08 and c.r >= c.g * 1.02 and (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) > 0.14:
				grown[y * w + x] = true
	var lo := Vector2i(w, h)
	var hi := Vector2i.ZERO
	for index: int in cleared:
		var x: int = index % w
		var y: int = index / w
		lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
		hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	for index: int in grown:
		var x: int = index % w
		var y: int = index / w
		var c := image.get_pixel(x, y)
		# keep leaves (green) that overlap the opening
		if c.g > c.r * 1.05 and c.g > c.b * 1.4:
			continue
		image.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/ui/collection/generated"))
	image.save_png(ProjectSettings.globalize_path(OUT))
	print("opening px=", cleared.size(), " bounds=", Rect2i(lo, hi - lo + Vector2i.ONE), " canvas=", image.get_size())
	quit(0)
