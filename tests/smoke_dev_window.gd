extends SceneTree

# Developer window option (`-- --window=WxH` / presets): argument parsing, and that the automatic
# desktop fit is skipped so the client area is EXACTLY the requested size (also tiny ones), the
# orientation comes from W > H, and the orientation toggle swaps W and H.

var _failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var game = root.get_node_or_null("Game")
	if game == null:
		printerr("SMOKE FAIL: Game autoload not available")
		quit(1)
		return
	var parse := func(arg: String) -> Vector2i:
		return game.parse_window_arg(PackedStringArray([arg]))
	_check(parse.call("--window=250x545") == Vector2i(250, 545), "WxH parses")
	_check(parse.call("--window=545X250") == Vector2i(545, 250), "uppercase X parses")
	# Physical sizes at 96 ppi: width = diag * ppi * w / sqrt(w^2 + h^2).
	_check(parse.call("--window=phone20x9") == Vector2i(256, 569), "phone20x9 (6.5in) = 256x569 (%s)" % parse.call("--window=phone20x9"))
	_check(parse.call("--window=phone20x9:land") == Vector2i(569, 256), "preset :land swaps")
	_check(parse.call("--window=phone16x9") == Vector2i(259, 460), "phone16x9 (5.5in) = 259x460 (%s)" % parse.call("--window=phone16x9"))
	_check(parse.call("--window=phone19_5x9") == Vector2i(245, 532), "phone19_5x9 (6.1in) = 245x532 (%s)" % parse.call("--window=phone19_5x9"))
	_check(parse.call("--window=tablet4x3") == Vector2i(576, 768), "tablet4x3 (10in) = 576x768")
	_check(game.preset_size("phone20x9", 109.0) == Vector2i(291, 646), "27in 2560x1440 monitor (109 ppi): phone20x9 = 291x646 (%s)" % game.preset_size("phone20x9", 109.0))
	_check(game.preset_size("tablet4x3", 64.0) == Vector2i(384, 512), "preset_size scales linearly with ppi")
	_check(parse.call("--window=tablet4x3@192") == Vector2i(1152, 1536), "@ppi suffix scales the size")
	_check(parse.call("--window=tablet4x3@110:land") == Vector2i(880, 660), "@ppi combines with :land (%s)" % parse.call("--window=tablet4x3@110:land"))
	_check(game.parse_window_arg(PackedStringArray(["--ppi=48", "--window=tablet4x3"])) == Vector2i(288, 384), "--ppi arg applies to presets")
	_check(parse.call("--window=phone20x9@0") == Vector2i.ZERO, "invalid ppi is ignored")
	_check(parse.call("--window=250x545@110") == Vector2i(250, 545), "explicit WxH ignores ppi")
	_check(parse.call("--window=") == Vector2i.ZERO, "empty value is ignored")
	_check(parse.call("--window=abc") == Vector2i.ZERO, "garbage is ignored")
	_check(parse.call("--window=0x500") == Vector2i.ZERO, "zero side is ignored")
	_check(game.parse_window_arg(PackedStringArray(["--other", "--window=100x200"])) == Vector2i(100, 200),
		"found among other args")
	_check(game.parse_window_arg(PackedStringArray()) == Vector2i.ZERO, "no args = no override")

	var saved_settings: Dictionary = game.settings.duplicate()
	var saved_save_path: String = game.save_path
	game.save_path = "user://smoke_dev_window_save.json"
	game.handheld_override = 0
	game.dev_window_size = Vector2i(250, 545)
	game.set("_dev_orientation_seeded", false)
	game.apply_orientation()
	await process_frame
	await process_frame
	_check(root.size == Vector2i(250, 545), "the window is exactly 250x545, no auto fit (%s)" % root.size)
	_check(str(game.settings["orientation"]) == "portrait", "orientation deduced from W<H = portrait")
	_check(root.content_scale_size == Vector2i(360, 640), "portrait design size")
	game.set_orientation(true)
	await process_frame
	await process_frame
	_check(root.size == Vector2i(545, 250), "toggling orientation swaps W and H (%s)" % root.size)
	_check(root.content_scale_size == Vector2i(640, 360), "landscape design size")
	game.set_orientation(false)
	await process_frame
	_check(root.size == Vector2i(250, 545), "and back (%s)" % root.size)

	# Landscape argument seeds landscape.
	game.dev_window_size = Vector2i(545, 250)
	game.set("_dev_orientation_seeded", false)
	game.apply_orientation()
	await process_frame
	_check(str(game.settings["orientation"]) == "landscape" and root.size == Vector2i(545, 250),
		"W>H deduces landscape (%s)" % root.size)

	# Handheld: the developer window is never applied.
	game.handheld_override = 1
	root.size = Vector2i(1080, 2400)
	game.apply_orientation()
	await process_frame
	_check(root.size == Vector2i(1080, 2400), "a handheld ignores the developer window")

	game.handheld_override = -1
	game.dev_window_size = Vector2i.ZERO
	game.settings = saved_settings
	game.save_path = saved_save_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://smoke_dev_window_save.json"))
	if _failures.is_empty():
		print("SMOKE OK")
		quit(0)
		return
	for failure in _failures:
		printerr("SMOKE FAIL: " + failure)
	quit(1)

func _check(ok: bool, message: String) -> void:
	if ok:
		print("PASS " + message)
		return
	_failures.append(message)
	print("FAIL " + message)
