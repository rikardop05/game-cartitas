class_name TouchTooltips
extends RefCounted

# Tooltips are useless on a phone: a tap produces a hover and the tooltip then stays stuck on screen
# (the 'Help' tip pinned at the menu's top-left corner). ONE central switch, installed by the Game
# autoload: on a touch device every Control that enters the tree loses its tooltip, and any Control
# the pointer later enters loses one set after it was added. On the PC nothing changes.
#
# `force` lets tests pick the case: -1 auto (touchscreen or a mobile build), 0 never, 1 always.

static var force := -1

static func active() -> bool:
	if force >= 0:
		return force == 1
	return DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") \
		or OS.has_feature("android") or OS.has_feature("ios")

static func install(tree: SceneTree) -> void:
	var hook := Callable(TouchTooltips, "on_node_added")
	if not tree.node_added.is_connected(hook):
		tree.node_added.connect(hook)

static func on_node_added(node: Node) -> void:
	var control := node as Control
	if control == null or not active():
		return  # PC: no per-Control hook at all
	var blank := Callable(TouchTooltips, "blank").bind(control)
	if not control.mouse_entered.is_connected(blank):
		control.mouse_entered.connect(blank)
	blank.call()

# A no-op on the PC (checked when it runs, so the decision follows `force` / the device).
static func blank(control: Control) -> void:
	if is_instance_valid(control) and active() and control.tooltip_text != "":
		control.tooltip_text = ""
