extends SceneTree

## Measures the "ink" (alpha bounding box) of every Hero Card face and writes data/hero_card_ink.json:
##   { "<res path of the face PNG>": [x, y, w, h] }   normalised to the image (0..1)
## The Collection uses it to centre and scale each hero by the painted pixels, not by the PNG rectangle.
## Faces are the final card art when present, else the hero portrait used as placeholder.
## Re-run when a face PNG is added or replaced:
##   godot --headless --path . --script res://tools/measure_hero_ink.gd

const OUT := "res://data/hero_card_ink.json"
const ALPHA_MIN := 0.5 # pixels fainter than this are not ink (soft shadows, stray dust)

func _init() -> void:
	var out := {}
	for level_id in LevelLoader.load_all_level_ids():
		var card := LevelLoader.hero_card_for_level(level_id)
		if card.is_empty():
			continue
		var path := HeroCardArt.face_path(str(card["art"]), str(card["hero"]))
		if path == "" or out.has(path):
			continue
		var image := Image.load_from_file(ProjectSettings.globalize_path(path))
		if image == null or image.is_empty():
			printerr("cannot read ", path)
			continue
		var rect := HeroCardArt.ink_rect_of_image(image, ALPHA_MIN)
		out[path] = [snappedf(rect.position.x, 0.0001), snappedf(rect.position.y, 0.0001), snappedf(rect.size.x, 0.0001), snappedf(rect.size.y, 0.0001)]
		print("INK ", path, " ", out[path], " image=", image.get_size())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://data"))
	var file := FileAccess.open(OUT, FileAccess.WRITE)
	file.store_string(JSON.stringify(out, "  "))
	file.close()
	print("wrote ", OUT, " (", out.size(), " faces)")
	quit(0)
