extends SceneTree

## card_frame_standard.png / card_frame_selected.png have an opaque purple opening. This writes
## generated/<name>_open.png: the same frame with the opening transparent, so a background and the hero can be
## drawn UNDER the frame (order: background -> hero -> frame). Prints the opening bounds in source px.
## Usage: godot --headless --path . --script res://tools/make_collection_card_frames_open.gd
## Then:  godot --headless --path . --import

const FRAMES := ["card_frame_standard", "card_frame_selected"]
const TOLERANCE := 0.5 # summed RGB distance from the opening's purple (the selected frame has a soft gradient)
const GROW := 2 # also clear the anti-aliased fringe next to the edge
const BOX_PAD := 4

func _init() -> void:
	for frame_name in FRAMES:
		_open(frame_name)
	quit(0)

func _open(frame_name: String) -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path("res://assets/ui/collection/%s.png" % frame_name))
	if image == null or image.is_empty():
		printerr("cannot load ", frame_name)
		return
	image.convert(Image.FORMAT_RGBA8)
	var w := image.get_width()
	var h := image.get_height()
	var seed := Vector2i(w / 2, int(h * 0.3))
	var reference := image.get_pixelv(seed)
	var cleared := {}
	var stack: Array[Vector2i] = [seed]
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
	var lo := Vector2i(w, h)
	var hi := Vector2i.ZERO
	for index: int in cleared:
		var x: int = index % w
		var y: int = index / w
		lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
		hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	var grown := cleared.duplicate()
	for index: int in cleared:
		var px: int = index % w
		var py: int = index / w
		for dy in range(-GROW, GROW + 1):
			for dx in range(-GROW, GROW + 1):
				var nx: int = px + dx
				var ny: int = py + dy
				if nx >= 0 and ny >= 0 and nx < w and ny < h:
					grown[ny * w + nx] = true
	# purple left in pockets the flood did not reach (inside the opening's bounds)
	for y in range(maxi(0, lo.y - BOX_PAD), mini(h, hi.y + BOX_PAD + 1)):
		for x in range(maxi(0, lo.x - BOX_PAD), mini(w, hi.x + BOX_PAD + 1)):
			var c := image.get_pixel(x, y)
			if c.a > 0.1 and c.b >= c.g * 1.08 and c.r >= c.g * 1.02 and (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) > 0.14 and absf(c.r - reference.r) + absf(c.g - reference.g) + absf(c.b - reference.b) <= TOLERANCE:
				grown[y * w + x] = true
	for index: int in grown:
		var x: int = index % w
		var y: int = index / w
		var c := image.get_pixel(x, y)
		image.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/ui/collection/generated"))
	image.save_png(ProjectSettings.globalize_path("res://assets/ui/collection/generated/%s_open.png" % frame_name))
	print("FRAME ", frame_name, " opening=", Rect2i(lo, hi - lo + Vector2i.ONE), " canvas=", image.get_size())
