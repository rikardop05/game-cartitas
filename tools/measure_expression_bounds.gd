extends SceneTree

## Measures the visible (alpha > ALPHA_BYTE_MIN) bounding box of every hero expression frame in HeroRoster.EXPRESSIONS
## and writes data/expression_bounds.json:
##   { "<res path of the frame PNG>": [x, y, w, h] }   normalised to the image (0..1)
## The Mascot places an expression by its painted pixels (same height and foot line as the base portrait).
## Normalised values stay valid when the imported size changes (higher-resolution art, process/size_limit).
## Re-run when an expression PNG is added or replaced:
##   godot --headless --path . --script res://tools/measure_expression_bounds.gd
## Optional user arg: a root folder that replaces "res://" for READING the PNGs (e.g. a staging tree):
##   godot --headless --path . --script res://tools/measure_expression_bounds.gd -- E:/some/staging

const OUT := "res://data/expression_bounds.json"
const OUT_PORTRAITS := "res://data/hero_portrait_sizes.json"
const ALPHA_BYTE_MIN := 8 # a pixel is visible when its alpha byte is greater than this (hero_roster.gd contract)

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var root := args[0] if args.size() > 0 else ProjectSettings.globalize_path("res://")
	var out := {}
	var paths: Array[String] = []
	for hero in HeroRoster.EXPRESSIONS:
		for path in HeroRoster.EXPRESSIONS[hero]:
			if not paths.has(str(path)):
				paths.append(str(path))
	paths.sort()
	var failures := 0
	for path in paths:
		var file := root.path_join(path.trim_prefix("res://"))
		var image := Image.load_from_file(file)
		if image == null or image.is_empty():
			printerr("cannot read ", file)
			failures += 1
			continue
		image.convert(Image.FORMAT_RGBA8)
		var rect := _visible_rect(image)
		var w := float(image.get_width())
		var h := float(image.get_height())
		out[path] = [snappedf(rect.position.x / w, 0.00001), snappedf(rect.position.y / h, 0.00001),
				snappedf(rect.size.x / w, 0.00001), snappedf(rect.size.y / h, 0.00001)]
		print("BOUNDS ", path, " image=", image.get_size(), " px=", rect)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://data"))
	var out_file := FileAccess.open(OUT, FileAccess.WRITE)
	if out_file == null:
		printerr("cannot write ", OUT)
		quit(1)
		return
	out_file.store_string(JSON.stringify(out, "  ", true))
	out_file.close()
	print("expression bounds written: %d of %d" % [out.size(), paths.size()])

	# Pixel size of each base portrait (hero_<id>.png): the Mascot only needs its aspect to size the figure
	# box, so it does not have to load the (large) texture while an expression frame is drawn.
	var sizes := {}
	for hero in HeroRoster.EXPRESSIONS:
		var portrait := HeroRoster.texture_path("hero_%s" % hero)
		var portrait_file := root.path_join(portrait.trim_prefix("res://"))
		if not FileAccess.file_exists(portrait_file):
			continue
		var portrait_image := Image.load_from_file(portrait_file)
		if portrait_image == null or portrait_image.is_empty():
			printerr("cannot read ", portrait_file)
			failures += 1
			continue
		sizes[portrait] = [portrait_image.get_width(), portrait_image.get_height()]
	var sizes_file := FileAccess.open(OUT_PORTRAITS, FileAccess.WRITE)
	if sizes_file == null:
		printerr("cannot write ", OUT_PORTRAITS)
		quit(1)
		return
	sizes_file.store_string(JSON.stringify(sizes, "  ", true))
	sizes_file.close()
	print("portrait sizes written: %d" % sizes.size())
	quit(1 if failures > 0 else 0)

# Alpha bounding box in pixels; scans inward from each edge so a typical frame costs a few rows/columns.
func _visible_rect(image: Image) -> Rect2i:
	var w := image.get_width()
	var h := image.get_height()
	var data := image.get_data()
	var top := -1
	for y in h:
		if _row_has_ink(data, w, y, 0, w):
			top = y
			break
	if top < 0:
		return Rect2i(0, 0, w, h)
	var bottom := top
	for y in range(h - 1, top - 1, -1):
		if _row_has_ink(data, w, y, 0, w):
			bottom = y
			break
	var left := 0
	for x in w:
		if _column_has_ink(data, w, x, top, bottom):
			left = x
			break
	var right := left
	for x in range(w - 1, left - 1, -1):
		if _column_has_ink(data, w, x, top, bottom):
			right = x
			break
	return Rect2i(left, top, right - left + 1, bottom - top + 1)

func _row_has_ink(data: PackedByteArray, w: int, y: int, x0: int, x1: int) -> bool:
	var i := (y * w + x0) * 4 + 3
	for x in range(x0, x1):
		if data[i] > ALPHA_BYTE_MIN:
			return true
		i += 4
	return false

func _column_has_ink(data: PackedByteArray, w: int, x: int, y0: int, y1: int) -> bool:
	var i := (y0 * w + x) * 4 + 3
	for y in range(y0, y1 + 1):
		if data[i] > ALPHA_BYTE_MIN:
			return true
		i += w * 4
	return false
