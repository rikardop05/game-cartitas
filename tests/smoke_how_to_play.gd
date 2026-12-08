extends SceneTree

# W4.2: the Help with its Rules / How to play tabs. In each view and language: the tabs sit under the plaque
# inside the screen, the board keeps its borders, every one of the five vignettes builds (art, caption
# inside its rect, a lit page dot), a tap on the stage turns the page, "Replay tutorial" is there only
# when the owner passes an action (the main menu) and its plate and the tabs are inside the board.

const VIEWS := [Vector2i(640, 360), Vector2i(740, 360), Vector2i(360, 640), Vector2i(360, 800)]
var _errors: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _fail(msg: String) -> void:
	_errors.append(msg)

func _run() -> void:
	var game = root.get_node_or_null("Game")
	if game == null:
		printerr("SMOKE HOW TO PLAY FAIL: Game autoload missing")
		quit(1)
		return
	for lang in ["pt", "en"]:
		Localizer.current = lang
		for v in VIEWS:
			await _check_view(v, lang, true)
			await _check_view(v, lang, false)
	if _errors.is_empty():
		print("SMOKE HOW TO PLAY OK")
		quit(0)
		return
	for e in _errors:
		printerr("SMOKE HOW TO PLAY FAIL: " + e)
	quit(1)

func _check_view(v: Vector2i, lang: String, with_review: bool) -> void:
	root.size = v
	await _frames(2)
	var tag := "%dx%d %s review=%s" % [v.x, v.y, lang, str(with_review)]
	var opts := {"tabs": true}
	var replayed := [false]
	if with_review:
		opts["review"] = func(): replayed[0] = true
	var help := HelpPanel.build(Vector2(v), Localizer.t("help"), Localizer.t("help_text"), func(): pass, opts)
	root.add_child(help)
	await _frames(3)
	var screen := Rect2(Vector2.ZERO, Vector2(v))
	var board := help.get_node("HelpBoard") as Control
	var plaque := help.get_node("HelpPlaque") as Control
	var rules := help.get_node("HelpTabRules") as Button
	var tab_how := help.get_node("HelpTabHow") as Button
	var how := help.get_node("HowToPlay") as HowToPlay
	for b in [rules, tab_how]:
		var r: Rect2 = (b as Control).get_global_rect()
		if not screen.encloses(r):
			_fail("%s: tab %s leaves the screen %s" % [tag, b.name, r])
		if r.position.y < plaque.get_global_rect().end.y - 0.5 or r.end.y > board.get_global_rect().position.y + 0.5:
			_fail("%s: tab %s is not between the plaque and the board" % [tag, b.name])
		if r.size.y < 28.0:
			_fail("%s: tab %s touch height %.1f" % [tag, b.name, r.size.y])
		var label := (b as Control).get_node("TabText") as Label
		var font := label.get_theme_font("font")
		var fs := label.get_theme_font_size("font_size")
		if font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > label.size.x:
			_fail("%s: tab text %s is wider than its plate" % [tag, label.text])
	if not screen.encloses(board.get_global_rect()):
		_fail("%s: the board leaves the screen" % tag)
	if how.visible:
		_fail("%s: How to play must start hidden" % tag)
	tab_how.pressed.emit()
	await _frames(2)
	if not how.visible or help.get_node("HelpScroll").visible:
		_fail("%s: the How to play tab did not open" % tag)
	var text_rect := Rect2(how.global_position, how.size)
	if not board.get_global_rect().encloses(text_rect):
		_fail("%s: How to play %s is outside the board %s" % [tag, text_rect, board.get_global_rect()])
	for p in HowToPlay.PAGES:
		how.show_page(p)
		await _frames(3)
		if how.stage.get_child_count() < 2:
			_fail("%s: page %d built nothing" % [tag, p])
		var lit := 0
		for d in how.dots:
			if d.texture == UiHelpers.hires_texture(HowToPlay.STAR_ON):
				lit += 1
		if lit != 1:
			_fail("%s: page %d has %d lit dots" % [tag, p, lit])
		var font := how.caption.get_theme_font("font")
		var fs := how.caption.get_theme_font_size("font_size")
		var h := font.get_multiline_string_size(how.caption.text, HORIZONTAL_ALIGNMENT_LEFT, how.caption.size.x, fs).y
		if h > how.caption.size.y + 0.5:
			_fail("%s: page %d caption (%.0f px) does not fit %.0f px" % [tag, p, h, how.caption.size.y])
		for child in how.stage.get_children():
			var c := child as Control
			if c is Label and not how.stage.get_rect().encloses(Rect2(c.position, c.size)):
				_fail("%s: page %d label %s leaves the stage" % [tag, p, c.name])
	how.show_page(0)
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	how._on_stage_input(tap)
	if how.page != 1:
		_fail("%s: a tap on the stage did not turn the page" % tag)
	var plate := help.find_child("HowReplay", true, false) as Button
	if with_review:
		if plate == null:
			_fail("%s: Replay tutorial is missing" % tag)
		else:
			var r: Rect2 = plate.get_global_rect()
			if not board.get_global_rect().encloses(r):
				_fail("%s: the replay plate %s leaves the board" % [tag, r])
			if r.size.y < 34.0:
				_fail("%s: the replay plate is %.1f px tall" % [tag, r.size.y])
			# The text stays between the plate's banners with 6 px of air each side (the stone spans
			# 20.5%..78% of the art).
			var face := plate.get_node("Face") as Control
			var rt := plate.get_node("ReplayText") as Label
			var rfont := rt.get_theme_font("font")
			var rsize := rt.get_theme_font_size("font_size")
			var text_w := rfont.get_string_size(rt.text, HORIZONTAL_ALIGNMENT_LEFT, -1, rsize).x
			var text_x := rt.get_global_rect().get_center().x - text_w * 0.5
			var art_x := face.get_global_rect().position.x
			if text_x < art_x + face.size.x * 0.205 + 5.9 or text_x + text_w > art_x + face.size.x * 0.78 - 5.9:
				_fail("%s: the replay text (%.0f px at %d) runs over the banners" % [tag, text_w, rsize])
			plate.pressed.emit()
			if not replayed[0]:
				_fail("%s: the replay action did not run" % tag)
	elif plate != null:
		_fail("%s: Replay tutorial must not show without an action" % tag)
	rules.pressed.emit()
	await _frames(1)
	if how.visible or not help.get_node("HelpScroll").visible:
		_fail("%s: the Rules tab did not come back" % tag)
	help.queue_free()
	await _frames(2)
