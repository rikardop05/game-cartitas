extends SceneTree

## Board-generation cost probe (headless OK, NOT part of the battery). Loads Level <id> N times with
## fresh random seeds, printing each load's wall time, the peak static memory and whether the W3.6
## fallback board was used (the loader pushes a warning "using the fallback board").
## Usage: godot --headless --path . --script res://tests/probe_level_gen.gd -- [level_id] [runs] [WxH]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var level_id := args[0] if args.size() > 0 else "9"
	var runs := int(args[1]) if args.size() > 1 else 20
	var size_arg := args[2] if args.size() > 2 else "340x420"
	var parts := size_arg.split("x")
	var board := Vector2(float(parts[0]), float(parts[1]))
	var worst_ms := 0
	var worst_mem := 0.0
	var base := OS.get_static_memory_usage()
	for i in runs:
		randomize()
		var t0 := Time.get_ticks_msec()
		var level: Dictionary = LevelLoader.load_level(level_id, board)
		var ms := Time.get_ticks_msec() - t0
		var mem := float(OS.get_static_memory_usage() - base) / 1048576.0
		worst_ms = maxi(worst_ms, ms)
		worst_mem = maxf(worst_mem, mem)
		var cards: Array = level.get("cards", [])
		var metrics: Dictionary = level.get("metrics", {})
		print("PROBE run %d: %d ms, %d cards, +%.1f MB static, generator=%s" % [i, ms, cards.size(), mem, str(metrics.get("generator", metrics.get("status", "?")))])
	print("PROBE WORST: %d ms, +%.1f MB static over the base" % [worst_ms, worst_mem])
	quit(0)
