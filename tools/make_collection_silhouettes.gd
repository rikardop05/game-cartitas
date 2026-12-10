extends SceneTree

## Builds the small silhouette textures the Collection uses for cards that are still locked.
## Locked cards used to draw the full lossless hero portrait (~1040x1450, ~6 MB in VRAM) and only
## darken it with modulate (0.04, 0.04, 0.07). This writes a downscaled copy of each portrait
## (same aspect ratio, longest edge MAX_EDGE, RGBA kept as is) so the card can show the same dark
## shape from a ~1 MB texture. The colours are NOT flattened: the card keeps its modulate, so the
## result is the downscaled portrait times (0.04, 0.04, 0.07) exactly as before.
## The ink rectangles in data/hero_card_ink.json are normalised, so they stay valid for the copy.
##
## The faces come from the keys of data/hero_card_ink.json (the portraits the Collection places).
## Usage:   godot --headless --path . --script res://tools/make_collection_silhouettes.gd
## Then:    godot --headless --path . --import   (creates the .import files for the new PNGs)
## Output:  res://assets/ui/collection/silhouettes/<portrait file name>.png (e.g. hero_cat.png)

const INK_PATH := "res://data/hero_card_ink.json"
const OUT_DIR := "res://assets/ui/collection/silhouettes"
const MAX_EDGE := 512

func _init() -> void:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(INK_PATH))
	if not (parsed is Dictionary):
		printerr("cannot read ", INK_PATH)
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var faces: Array = parsed.keys()
	faces.sort()
	var written := 0
	for face_path: String in faces:
		var source := Image.load_from_file(ProjectSettings.globalize_path(face_path))
		if source == null or source.is_empty():
			printerr("cannot load ", face_path)
			continue
		source.convert(Image.FORMAT_RGBA8)
		var w := source.get_width()
		var h := source.get_height()
		var scale := minf(1.0, float(MAX_EDGE) / float(maxi(w, h)))
		if scale < 1.0:
			source.resize(maxi(1, roundi(w * scale)), maxi(1, roundi(h * scale)), Image.INTERPOLATE_LANCZOS)
		var out_path := OUT_DIR.path_join(face_path.get_file())
		var error := source.save_png(ProjectSettings.globalize_path(out_path))
		if error != OK:
			printerr("cannot write ", out_path, " (", error, ")")
			continue
		written += 1
		print("%s  %dx%d -> %dx%d" % [out_path, w, h, source.get_width(), source.get_height()])
	print("silhouettes written: %d of %d" % [written, faces.size()])
	quit(0 if written == faces.size() else 1)
