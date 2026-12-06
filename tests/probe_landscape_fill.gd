extends SceneTree

# Landscape fill table: for every Level (Endless rounds reuse the same 15 profiles) and landscape
# envelope, how much of the Board frame the pile covers once the renderer fits it (uniform scale,
# bounded by the card cap). fill_w / fill_h = pile bbox / inner area per axis, area = both.
# A uniform fit always fills one axis; the other one is the empty band the user does not accept.
#   godot --headless --path . --script res://tests/probe_landscape_fill.gd [-- --fast]
# --fast: 640x360 and 740x360 only. Exit code 1 when a Level covers less than MIN_FILL on an axis
# (unless the card cap is what limits it) or does not generate.

const MIN_FILL := 0.90
const MAX_HOLE := 0.12  # largest empty block (share of the pile box) the probe tolerates
const BOARD_PAD := 2.0

func _init() -> void:
	LevelLoader.deterministic = true
	var fast := OS.get_cmdline_user_args().has("--fast")
	BoardEnvelope.fill_enabled = not OS.get_cmdline_user_args().has("--nofill")
	var viewports: Array = [Vector2(640, 360), Vector2(740, 360)]
	if not fast:
		viewports = [Vector2(640, 360), Vector2(720, 360), Vector2(740, 360), Vector2(780, 360), Vector2(840, 360), Vector2(640, 480)]
	if OS.get_cmdline_user_args().has("--portrait"):
		viewports = [Vector2(360, 640), Vector2(360, 800), Vector2(360, 780), Vector2(480, 640)]
	var failures: Array[String] = []
	for vp in viewports:
		var env := BoardEnvelope.measured(vp)
		var hint := 1 if vp.y > vp.x else 0
		# --nofill: the previous derivation (baseline for before/after tables), card cap 96, never fails.
		var CARD_CAP := env.card_cap() if BoardEnvelope.fill_enabled else BoardEnvelope.MAX_CARD_PX
		var avail := env.size - Vector2(BOARD_PAD * 2.0, BOARD_PAD * 2.0)
		print("== %dx%d  container %.1fx%.1f  inner %.1fx%.1f" % [vp.x, vp.y, env.size.x, env.size.y, avail.x, avail.y])
		print("lvl | card px | base | layers | fill_w | fill_h | fill_area | ms")
		for id in LevelLoader.load_all_level_ids():
			var started := Time.get_ticks_msec()
			var level := LevelLoader.load_level(id, env.size, hint)
			var ms := Time.get_ticks_msec() - started
			if level.has("error"):
				failures.append("%dx%d L%s: %s" % [vp.x, vp.y, id, str(level["error"])])
				continue
			var low := Vector2(1e9, 1e9)
			var high := Vector2(-1e9, -1e9)
			for c in level["cards"]:
				var p := Vector2(float(c["x"]), float(c["y"]))
				low = low.min(p)
				high = high.max(p)
			var card := float(level.get("card_size", 48.0))
			var bbox := high - low + Vector2(card, card)
			var scale := minf(avail.x / bbox.x, avail.y / bbox.y)
			var rendered := minf(card * scale, CARD_CAP)
			scale = rendered / card
			var fill := Vector2(bbox.x * scale / avail.x, bbox.y * scale / avail.y)
			var metrics: Dictionary = level.get("generation_metrics", {})
			# Card-cap limited: the card is already at the cap (few-card Levels in a big frame), so the
			# pile cannot cover the frame with cards that big; that is not a derivation problem.
			var capped := card * minf(avail.x / bbox.x, avail.y / bbox.y) > CARD_CAP - 0.5
			# Measured here, independent of the generator: the pile centred in the frame at its rendered card;
			# largest empty rectangle inside the FRAME (share of the frame) and lone cards.
			var domain_size := avail / scale
			var domain := Rect2(low - (domain_size - (bbox)) * 0.5, domain_size)
			var hole := BoardSpread.frame_hole(level["cards"], card, domain)
			var lone := BoardSpread.isolated_cards(level["cards"], card)
			print("L%s | %5.1f%s | %dx%d | %d | %.2f | %.2f | %.2f | %d | hole %.2f | lone %d" % [id, rendered, "^" if capped else "", int(metrics.get("columns", 0)), int(metrics.get("rows", 0)), int(metrics.get("layer_count", 0)), fill.x, fill.y, fill.x * fill.y, ms, hole, lone])
			if BoardEnvelope.fill_enabled and hole > MAX_HOLE:
				failures.append("%dx%d L%s: a %.0f%% empty block of the frame (limit %.0f%%)" % [vp.x, vp.y, id, hole * 100.0, MAX_HOLE * 100.0])
			if BoardEnvelope.fill_enabled and lone > 0:
				failures.append("%dx%d L%s: %d isolated card(s)" % [vp.x, vp.y, id, lone])
			if not capped and minf(fill.x, fill.y) < MIN_FILL:
				failures.append("%dx%d L%s: fills only %.2f x %.2f of the frame" % [vp.x, vp.y, id, fill.x, fill.y])
	for failure in failures:
		print("FILL FAIL: ", failure)
	print("FILL RESULT: %d problem(s)" % failures.size())
	quit(1 if not failures.is_empty() else 0)
