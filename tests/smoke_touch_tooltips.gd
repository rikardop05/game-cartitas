extends SceneTree

# Tooltips are off on touch devices (a tap = hover, and the tip got stuck at the menu's corner) and
# untouched on the PC. Covers both cases, plain controls and the real main menu.

var _failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)
		printerr("SMOKE TOUCH TOOLTIPS FAIL: ", what)

func _tooltips_under(node: Node) -> int:
	var count := 0
	for child in node.find_children("*", "Control", true, false):
		if (child as Control).tooltip_text != "":
			count += 1
	return count

func _run() -> void:
	var game := root.get_node_or_null("Game")
	if game == null:
		printerr("SMOKE TOUCH TOOLTIPS FAIL: Game autoload not available")
		quit(1)
		return
	game.save_path = "user://smoke_touch_tooltips_save.json"

	# PC: tooltips stay, before and after the pointer enters.
	TouchTooltips.force = 0
	var pc := Button.new()
	pc.tooltip_text = "Ajuda"
	root.add_child(pc)
	pc.mouse_entered.emit()
	_check(pc.tooltip_text == "Ajuda", "PC keeps a tooltip set before it enters the tree")
	pc.tooltip_text = "Later"
	pc.mouse_entered.emit()
	_check(pc.tooltip_text == "Later", "PC keeps a tooltip set later and hovered")
	pc.queue_free()

	# Touch: a tooltip set before adding is dropped, and one set later is dropped on hover.
	TouchTooltips.force = 1
	var touch := Button.new()
	touch.tooltip_text = "Ajuda"
	root.add_child(touch)
	_check(touch.tooltip_text == "", "touch drops a tooltip set before it enters the tree")
	touch.tooltip_text = "Later"
	touch.mouse_entered.emit()
	_check(touch.tooltip_text == "", "touch drops a tooltip set later when the pointer enters (tap = hover)")
	touch.queue_free()

	# The real main menu, both ways.
	TouchTooltips.force = 0
	var menu_pc := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(menu_pc)
	await _frames(6)
	_check(_tooltips_under(menu_pc) > 0, "PC main menu still has tooltips")
	menu_pc.queue_free()
	await _frames(2)

	TouchTooltips.force = 1
	var menu_touch := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(menu_touch)
	await _frames(6)
	_check(_tooltips_under(menu_touch) == 0, "touch main menu has no tooltips (%d left)" % _tooltips_under(menu_touch))
	menu_touch.queue_free()
	await _frames(2)

	TouchTooltips.force = -1
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://smoke_touch_tooltips_save.json"))
	if _failures.is_empty():
		print("SMOKE TOUCH TOOLTIPS OK")
		quit(0)
	else:
		quit(1)
