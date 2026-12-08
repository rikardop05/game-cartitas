extends SceneTree

# Probe for levels/tutorial.json: for each seed, both canonical envelopes must give a type with 3
# available cards and at least one covered card. Usage: --script tests/probe_tutorial_board.gd -- <seed_from> <count>

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var from := int(args[0]) if args.size() > 0 else 7001
	var count := int(args[1]) if args.size() > 1 else 1
	var raw = JSON.parse_string(FileAccess.get_file_as_string(LevelLoader.TUTORIAL_PATH))
	var envelopes := {"portrait": [Vector2(332, 264), 1], "landscape": [Vector2(466, 214), 0]}
	for s in range(from, from + count):
		var data: Dictionary = raw.duplicate(true)
		data["profile"]["seed"] = s
		var line := "seed %d:" % s
		var good := true
		for key in envelopes:
			var level := LevelLoader.resolve(data, envelopes[key][0], envelopes[key][1])
			if level.has("error"):
				line += " %s ERROR %s" % [key, level["error"]]
				good = false
				continue
			var c := GameController.new()
			c.start_level(level, {"undo": 1})
			var free := {}
			var covered := 0
			for card in c.board.cards:
				if card.state == Card.State.AVAILABLE:
					free[card.type] = int(free.get(card.type, 0)) + 1
				else:
					covered += 1
			var triple := false
			for t in free:
				if int(free[t]) >= 3:
					triple = true
			line += " %s free=%s covered=%d px=%.0f" % [key, str(free), covered, float(level.get("card_size", 0))]
			good = good and triple and covered > 0
		print(("GOOD " if good else "bad  ") + line)
	quit(0)
