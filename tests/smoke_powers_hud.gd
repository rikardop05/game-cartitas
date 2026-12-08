extends SceneTree

# W2.2 powers on the Level HUD: each power shows its short name under the icon (both orientations,
# inside its cell), a power at 0 is disabled and greyed, and a tap on it makes Ace say how to earn
# more (campaign: clear Levels; Endless: a power every few rounds). Throwaway save.

const THROWAWAY_SAVE := "user://smoke_powers_hud_save.json"

var _failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	var game = root.get_node_or_null("Game")
	if game == null:
		_fail("Game autoload unavailable")
		_finish()
		return
	var saved_progress = game.progress
	var saved_settings: Dictionary = game.settings.duplicate(true)
	var saved_path: String = game.save_path
	game.save_path = THROWAWAY_SAVE
	game.progress = ProgressManager.new()
	game.progress.tutorial_done = true  # the first-run tutorial owns Ace's bubble
	game.settings["locale"] = "pt"
	Localizer.current = "pt"
	for orientation in ["landscape", "portrait"]:
		game.settings["orientation"] = orientation
		game.sync_content_scale()
		for mode in ["level", "endless"]:
			await _scenario(game, orientation, mode)
	game.endless_run = null
	game.progress = saved_progress
	game.settings = saved_settings
	game.save_path = saved_path
	Localizer.current = str(saved_settings.get("locale", "pt"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(THROWAWAY_SAVE))
	_finish()

func _scenario(game, orientation: String, mode: String) -> void:
	var tag := "%s/%s" % [orientation, mode]
	game.progress.inventory = {"hold": 3, "undo": 0, "refresh": 2}
	game.current_level_id = "1"
	game.endless_run = null
	if mode == "endless":
		game.endless_run = EndlessRun.new()
		game.endless_run.power_stock = {"hold": 1, "undo": 0, "refresh": 2}
	var level := (load("res://scenes/level.tscn") as PackedScene).instantiate()
	root.add_child(level)
	await _frames(40)
	# The opening plaque (~0.9 s, real time) ends with the how-to line in Ace's bubble: tap after it.
	await create_timer(1.3).timeout
	for p in PowerManager.POWERS:
		var btn := level.find_child("Power_%s" % p, true, false) as Button
		if btn == null:
			_fail("[%s] no button for %s" % [tag, p])
			continue
		var name_lbl := btn.find_child("PowerName", true, false) as Label
		_check(name_lbl != null and name_lbl.text == Localizer.t("power_" + p), "[%s] %s shows its short name" % [tag, p])
		if name_lbl != null:
			var face := name_lbl.get_theme_font("font")
			var width := face.get_string_size(name_lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, name_lbl.get_theme_font_size("font_size")).x
			_check(width <= btn.size.x + 0.5, "[%s] the %s name fits its cell (%.0f in %.0f)" % [tag, p, width, btn.size.x])
			_check(name_lbl.get_theme_font_size("font_size") >= 7, "[%s] the %s name stays legible" % [tag, p])
	var empty := level.find_child("Power_undo", true, false) as Button
	if empty != null:
		_check(empty.disabled and empty.find_child("PowerName", true, false).modulate.r < 0.9, "[%s] a power at 0 is disabled and greyed" % tag)
		level.call("_on_power_empty", "undo")
		await _frames(1)
		var expected: String = Localizer.t("power_empty_level") % Localizer.t("power_undo")
		if mode == "endless":
			expected = Localizer.t("power_empty_endless") % [Localizer.t("power_undo"), EndlessRun.GRANT_EVERY_ROUNDS]
		var bubble_text := _bubble_text(level)
		_check(bubble_text == expected, "[%s] tapping the empty power explains how to earn more (got '%s')" % [tag, bubble_text])
	level.queue_free()
	await _frames(3)

func _bubble_text(level: Node) -> String:
	var mascot = level.get("mascot")
	if mascot == null:
		return ""
	var bubble_label = mascot.get("_bubble_label")
	if bubble_label is Label:
		return (bubble_label as Label).text
	for node in (mascot as Node).find_children("*", "Label", true, false):
		var label := node as Label
		if label.text.contains(Localizer.t("power_undo")):
			return label.text
	for node in (mascot as Node).find_children("*", "RichTextLabel", true, false):
		var rich := node as RichTextLabel
		if rich.get_parsed_text().contains(Localizer.t("power_undo")):
			return rich.get_parsed_text()
	return ""

func _check(ok: bool, message: String) -> void:
	if not ok:
		_fail(message)

func _fail(message: String) -> void:
	_failures.append(message)
	printerr("SMOKE POWERS HUD FAIL: %s" % message)

func _finish() -> void:
	if _failures.is_empty():
		print("SMOKE POWERS HUD OK")
		quit(0)
	else:
		print("SMOKE POWERS HUD FAILED (%d)" % _failures.size())
		quit(1)
