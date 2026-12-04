extends SceneTree

# Generation sweep over Board envelopes: the 15 Levels in portrait 360x640, portrait 360x800,
# landscape 640x360 and landscape 4:3 (480x360). For every (envelope, Level) it prints the card
# size (design px), the derived base, the layers, free_ratio, solvability and the generation time.
#   godot --headless --path . --script res://tests/probe_portrait_envelopes.gd [-- --fast]
# --fast (CI battery): the two canonical envelopes only. Fails when a board does not generate, is
# unsolvable, falls under the hard card floor, or a generation exceeds TIME_FAIL_MS; slow ones
# (> TIME_WARN_MS) are listed as warnings.

const BoardChecks = preload("res://tests/board_checks.gd")
const TIME_WARN_MS := 1000
const TIME_FAIL_MS := 2500

func _init() -> void:
	LevelLoader.deterministic = true
	var fast := OS.get_cmdline_user_args().has("--fast")
	var envelopes: Array = [
		["portrait 360x640", BoardEnvelope.canonical_portrait()],
		["landscape 640x360", BoardEnvelope.canonical_landscape()],
	]
	if not fast:
		envelopes.append(["portrait 360x800", BoardEnvelope.measured(Vector2(360, 800))])
		envelopes.append(["landscape 480x360", BoardEnvelope.measured(Vector2(480, 360))])
		# Loose desktop windows (stretch "expand" keeps 360 px of height: 1280x720 / 1920x1080 are the
		# canonical 640x360; 1024x768 -> design 640x480; 2560x1080 ultrawide -> design 853x360).
		envelopes.append(["window 1024x768 (design 640x480)", BoardEnvelope.measured(Vector2(640, 480))])
		envelopes.append(["phone 1440x720 (design 720x360)", BoardEnvelope.measured(Vector2(720, 360))])
		envelopes.append(["phone 1480x720 (design 740x360)", BoardEnvelope.measured(Vector2(740, 360))])
		envelopes.append(["wide 1680x720 (design 840x360)", BoardEnvelope.measured(Vector2(840, 360))])
		envelopes.append(["ultrawide 2560x1080 (design 853x360)", BoardEnvelope.measured(Vector2(853, 360))])
	var failures: Array[String] = []
	var warnings: Array[String] = []
	var total_ms := 0
	for entry in envelopes:
		var label: String = entry[0]
		var env: BoardEnvelope = entry[1]
		print("== %s  board envelope %.0fx%.0f (%s)" % [label, env.size.x, env.size.y, env.signature()])
		print("lvl | card px | base (cols x rows) | cards | layers | per layer | free (ok) | solvable | ms")
		for id in LevelLoader.load_all_level_ids():
			var started := Time.get_ticks_msec()
			var level: Dictionary = LevelLoader.load_level(id, env.size)
			var wall := Time.get_ticks_msec() - started
			total_ms += wall
			var tag := "%s L%s" % [label, id]
			if level.has("error"):
				failures.append("%s: %s" % [tag, str(level["error"])])
				print("L%s | ERROR %s" % [id, str(level["error"])])
				continue
			var m: Dictionary = level["generation_metrics"]
			var solvable := SolvabilityChecker.is_solvable(level)
			var problems := BoardChecks.problems(level)
			var card_px := float(m.get("envelope_card_px", 0.0))
			print("L%s | %5.1f%s | %dx%d | %d | %d | %s | %.2f (%s) | %s | %d" % [
				id, card_px, "" if bool(m.get("meets_min_card", false)) else "*",
				int(m.get("columns", 0)), int(m.get("rows", 0)), (level["cards"] as Array).size(),
				int(m.get("layer_count", 0)), str(m.get("cards_per_layer", [])),
				float(m.get("free_ratio", 0.0)), str(m.get("free_ratio_ok", false)), str(solvable), wall])
			if not solvable:
				failures.append("%s: not solvable" % tag)
			if not problems.is_empty():
				failures.append("%s: board structure %s" % [tag, str(problems)])
			var fallback := bool(m.get("geometry_fallback", false))
			if fallback:
				print("   (L%s: canonical geometry fallback, the renderer scales it to fit)" % id)
			elif card_px < LevelConfig.MIN_CARD_SIZE_PX - 0.01:
				failures.append("%s: card %.1fpx under the hard floor" % [tag, card_px])
			if not bool(m.get("geometry_feasible", true)) and not fallback:
				# The derivation had to fall back to the deepest stack at the hard floor card; it still
				# generated, so this is a warning (canonical envelopes must be feasible: unit tests).
				warnings.append("%s: derived geometry at its limit (hard-floor card, deepest stack)" % tag)
			if wall > TIME_FAIL_MS:
				failures.append("%s: generation took %d ms" % [tag, wall])
			elif wall > TIME_WARN_MS:
				warnings.append("%s: %d ms" % [tag, wall])
	print("(* = card under the %.0fpx portrait / %.0fpx landscape target)" % [BoardEnvelope.MIN_CARD_PX_PORTRAIT, BoardEnvelope.MIN_CARD_PX_LANDSCAPE])
	print("TOTAL %d ms" % total_ms)
	for w in warnings:
		print("PROBE WARN slow: %s" % w)
	if not failures.is_empty():
		for f in failures:
			printerr("PROBE FAIL: %s" % f)
		quit(1)
		return
	print("PROBE PORTRAIT ENVELOPES OK")
	quit(0)
