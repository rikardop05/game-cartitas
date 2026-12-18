extends SceneTree

## Enlarges the paper edge from each round6 maximum-tilt checker capture by 2x.

const OUT_DIR := "res://docs/qa/card-3d/round6"
const CROP_RECT := Rect2i(340, 340, 128, 128)
const TILTS := [
	"tilt_x+14_y+14",
	"tilt_x+14_y-14",
	"tilt_x-14_y+14",
	"tilt_x-14_y-14",
]

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var base_dir := ProjectSettings.globalize_path(OUT_DIR)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		base_dir = args[0]
	for tag in TILTS:
		var input_path := "%s/hover_%s_checker.png" % [base_dir, tag]
		var image := Image.load_from_file(input_path)
		if image == null or image.is_empty():
			printerr("ROUND6 CROP FAIL: missing %s" % input_path)
			quit(1)
			return
		var crop := image.get_region(CROP_RECT)
		crop.resize(CROP_RECT.size.x * 2, CROP_RECT.size.y * 2, Image.INTERPOLATE_NEAREST)
		var output_path := "%s/hover_%s_paper_edge_crop2x.png" % [base_dir, tag]
		var error := crop.save_png(output_path)
		if error != OK:
			printerr("ROUND6 CROP FAIL: %s" % output_path)
			quit(1)
			return
		print("SHOT %s %dx%d" % [output_path, crop.get_width(), crop.get_height()])
	print("ROUND6 CROPS OK")
	quit(0)
