extends SceneTree

## Splits assets/ui/collection/card_frame_locked.png (grey border + a generic painted silhouette + padlock)
## into two overlays so each locked slot can show ITS OWN hero silhouette between them:
##   generated/card_frame_locked_border.png  the border only (opening made transparent)
##   generated/card_lock.png                 the padlock only (same canvas size, everything else transparent)
## Usage: godot --headless --path . --script res://tools/make_collection_locked_parts.gd
## Then run `godot --headless --path . --import` so Godot creates the .import files.

const SOURCE := "res://assets/ui/collection/card_frame_locked.png"
const OUT_DIR := "res://assets/ui/collection/generated"
const DARK := 0.30 # luminance below this inside the opening = painted background / silhouette
const LOCK_GROW := 2 # px of dark outline kept around the padlock
const LOCK_BOX := Rect2i(110, 215, 170, 175) # where the padlock sits in the 384x592 canvas

func _init() -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path(SOURCE))
	if image == null or image.is_empty():
		printerr("cannot load ", SOURCE)
		quit(1)
		return
	image.convert(Image.FORMAT_RGBA8)
	var w := image.get_width()
	var h := image.get_height()
	# 1. opening = dark pixels connected to the centre-bottom of the card (silhouette body).
	var opening := _flood(image, Vector2i(w / 2, int(h * 0.88)), func(c: Color) -> bool: return c.a > 0.5 and _lum(c) < DARK)
	# 2. border = non-opening opaque pixels connected to the left edge strip.
	var border := _flood_outside(image, Vector2i(6, h / 2), opening)
	# 3. padlock = opaque pixels that are neither opening nor border (the gold island), grown a little.
	var lock := {}
	for y in h:
		for x in w:
			var index := y * w + x
			# Stray pixels of the border's inner shadow are not part of the padlock: keep the central island only.
			if LOCK_BOX.has_point(Vector2i(x, y)) and image.get_pixel(x, y).a > 0.5 and not opening.has(index) and not border.has(index):
				lock[index] = true
	var grown := lock.duplicate()
	for index: int in lock:
		var px: int = index % w
		var py: int = index / w
		for dy in range(-LOCK_GROW, LOCK_GROW + 1):
			for dx in range(-LOCK_GROW, LOCK_GROW + 1):
				var nx: int = px + dx
				var ny: int = py + dy
				if nx < 0 or ny < 0 or nx >= w or ny >= h:
					continue
				var neighbour: int = ny * w + nx
				if opening.has(neighbour) and image.get_pixel(nx, ny).a > 0.5:
					grown[neighbour] = true
	var border_image := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var lock_image := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var index := y * w + x
			var c := image.get_pixel(x, y)
			if not opening.has(index) and not grown.has(index):
				border_image.set_pixel(x, y, c)
			elif grown.has(index):
				lock_image.set_pixel(x, y, c)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	border_image.save_png(ProjectSettings.globalize_path(OUT_DIR + "/card_frame_locked_border.png"))
	lock_image.save_png(ProjectSettings.globalize_path(OUT_DIR + "/card_lock.png"))
	print("border px=", border.size(), " opening px=", opening.size(), " lock px=", grown.size(), " canvas=", image.get_size())
	quit(0)

static func _lum(c: Color) -> float:
	return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b

# Opaque pixels connected to `start` without crossing `blocked` (a set of pixel indices).
static func _flood_outside(image: Image, start: Vector2i, blocked: Dictionary) -> Dictionary:
	var w := image.get_width()
	var h := image.get_height()
	var seen := {}
	var stack: Array[Vector2i] = [start]
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h:
			continue
		var index := p.y * w + p.x
		if seen.has(index) or blocked.has(index) or image.get_pixelv(p).a <= 0.5:
			continue
		seen[index] = true
		stack.append(Vector2i(p.x + 1, p.y))
		stack.append(Vector2i(p.x - 1, p.y))
		stack.append(Vector2i(p.x, p.y + 1))
		stack.append(Vector2i(p.x, p.y - 1))
	return seen

# 4-connected flood fill; returns the set of visited pixel indices (y * width + x).
static func _flood(image: Image, start: Vector2i, accept: Callable) -> Dictionary:
	var w := image.get_width()
	var h := image.get_height()
	var seen := {}
	var stack: Array[Vector2i] = [start]
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h:
			continue
		var index := p.y * w + p.x
		if seen.has(index) or not accept.call(image.get_pixelv(p)):
			continue
		seen[index] = true
		stack.append(Vector2i(p.x + 1, p.y))
		stack.append(Vector2i(p.x - 1, p.y))
		stack.append(Vector2i(p.x, p.y + 1))
		stack.append(Vector2i(p.x, p.y - 1))
	return seen
