extends SceneTree

## Windowed (GPU) captures of the real 3D cards on the Level screen: hover with a strong tilt,
## the Clearing Zone with foil, a flip in the middle of the turn, the simulated gyroscope tilt
## (shared live views) and the board with veiled cards plus depth dim, in landscape 1920x1080
## and portrait 1080x1920. The hover and zone shots also save a 3x enlarged crop.
## Usage:
##   godot --path . --script res://tests/capture_card_3d.gd -- <out_dir> [level]

const SAVE := "user://capture_card_3d_save.json"
const VIEWS := [
	{"tag": "1920x1080", "orientation": "landscape", "window": Vector2i(1920, 1080)},
	{"tag": "1080x1920", "orientation": "portrait", "window": Vector2i(1080, 1920)},
]
const ZONE_PICKS := 3
const CROP_PAD := 10.0
const CROP_ZOOM := 3

var _out := ""
var _level := "8"
var _game: Node
var _saved_gyro := false

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

# Physical-pixel rect of a control: the UI is drawn with the canvas_items stretch, so design
# coordinates are multiplied by the window oversample before cropping the window image.
func _physical_rect(rect: Rect2) -> Rect2i:
	var scale := UiHelpers.ui_oversample()
	var scaled := Rect2(rect.position * scale, rect.size * scale)
	return Rect2i(scaled.position.floor(), scaled.size.ceil())

func _shot(name: String, crop_control: Control = null, crop_name: String = "") -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png("%s/%s.png" % [_out, name])
	print("SHOT ", name)
	if crop_control == null or crop_name == "":
		return
	var rect := _physical_rect(crop_control.get_global_rect().grow(CROP_PAD))
	rect = rect.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if rect.size.x < 16 or rect.size.y < 16:
		print("CROP SKIP ", crop_name)
		return
	var crop := image.get_region(rect)
	crop.resize(rect.size.x * CROP_ZOOM, rect.size.y * CROP_ZOOM, Image.INTERPOLATE_LANCZOS)
	crop.save_png("%s/%s.png" % [_out, crop_name])
	print("CROP ", crop_name, " ", rect)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "E:/Cartitas/docs/qa/card-3d"
	_level = args[1] if args.size() > 1 else _level
	DirAccess.make_dir_recursive_absolute(_out)
	LoadingScreen._test_minimum_seconds = 0.1
	_game = root.get_node("Game")
	var saved_path: String = _game.save_path
	var saved_progress = _game.progress
	var saved_orientation = _game.settings.get("orientation", "portrait")
	_saved_gyro = _game.gyro_parallax_enabled()
	_game.save_path = SAVE
	LevelLoader.deterministic = true
	_game.progress = ProgressManager.new()
	for view in VIEWS:
		_game.settings["orientation"] = view["orientation"]
		_game.apply_orientation()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(view["window"])
		root.size = view["window"]
		_game.sync_content_scale()
		await _frames(4)
		_game.endless_run = null
		_game.current_level_id = _level
		change_scene_to_file("res://scenes/level.tscn")
		var scene = await _wait_level()
		if scene == null:
			print("LEVEL FAIL ", view["tag"])
			continue
		await _wait(1.0)
		await _capture_hover(scene, view["tag"])
		await _capture_zone(scene, view["tag"])
		await _capture_flip(scene, view["tag"])
		await _capture_gyro(scene, view["tag"])
		await _capture_veiled_dim(scene, view["tag"])
		scene.queue_free()
		await process_frame
	LevelLoader.deterministic = false
	_game.set_gyro_parallax_enabled(_saved_gyro)
	_game.save_path = saved_path
	_game.progress = saved_progress
	_game.settings["orientation"] = saved_orientation
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("CAPTURE CARD 3D DONE")
	quit(0)

func _wait_level():
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.name == "LevelScreen" and current_scene.get("controller") != null:
			for j in 600:
				await process_frame
				if current_scene.find_child("IntroOverlay", true, false) == null \
						and not current_scene.call("is_dealing") and j > 30:
					break
			return current_scene
	return null

func _art(node: Control) -> TextureRect:
	for child in node.get_children():
		if child is TextureRect:
			return child
	return null

# A free (depth 0) board card: the only ones that accept hover.
func _free_card(scene) -> Button:
	var depths: Dictionary = scene.call("_blocked_depths")
	for id in scene._board_nodes.keys():
		var btn := scene._board_nodes[id] as Button
		if btn != null and is_instance_valid(btn) and int(depths.get(id, 0)) == 0:
			return btn
	return null

func _capture_hover(scene, tag: String) -> void:
	var btn: Button = _free_card(scene)
	if btn == null:
		print("HOVER SKIP ", tag)
		return
	var face: Control = btn.get_child(0) as Control
	var area := Rect2(Vector2.ZERO, face.size)
	if btn.has_meta("face_rect"):
		area = btn.get_meta("face_rect")
	# Top-right corner: both tilt axes at their strongest.
	scene.call("_juice_follow", btn, area.position + area.size * Vector2(0.94, 0.06))
	await _wait(0.35)
	var hover_live = scene.get("_juice_live")
	if hover_live != null and hover_live.card != null:
		print("HOVER live rot=", hover_live.card.rotation)
	await _shot("hover_tilt_%s" % tag, btn, "hover_crop3x_%s" % tag)
	scene.call("_juice_release", btn)
	await _wait(0.4)

# Three legal cards tapped like a player would (the button drives the whole flight), with
# distinct types so they never match and stay in the Zone. Each slot then owns a live view.
func _capture_zone(scene, tag: String) -> void:
	var controller = scene.controller
	var picked := 0
	var guard := 0
	var seen: Dictionary = {}
	while picked < ZONE_PICKS and guard < 60:
		guard += 1
		var target: Button = null
		var target_type := ""
		for id in scene._board_nodes.keys():
			var btn := scene._board_nodes[id] as Button
			if btn == null or not is_instance_valid(btn) or btn.disabled:
				continue
			var card = controller.board.get_card(str(id))
			if card == null or seen.has(card.type):
				continue
			target = btn
			target_type = card.type
			break
		if target == null:
			break
		seen[target_type] = true
		target.pressed.emit()
		picked += 1
		await _wait(1.0)
	scene.render()
	await _frames(4)
	var zone: Control = scene.get("zone_container")
	var zone_lives := 0
	if zone != null:
		for node in zone.get_children():
			var art := _art(node)
			if art != null and str(scene.call("_live_owner", art)) == "zone":
				zone_lives += 1
	print("ZONE picks=%d live=%d" % [picked, zone_lives])
	await _shot("zone_foil_%s" % tag, zone, "zone_crop3x_%s" % tag)

func _capture_flip(scene, tag: String) -> void:
	var btn: Button = _free_card(scene)
	if btn == null:
		print("FLIP SKIP ", tag)
		return
	var face: Control = btn.get_child(0) as Control
	var art := _art(face)
	if art == null:
		print("FLIP SKIP ", tag)
		return
	var current := str(art.get_meta("face_kind", ""))
	var target := "cat" if current != "cat" else "wolf"
	var started: bool = scene.call("_start_board_flip_live", btn, target, Callable())
	if not started:
		print("FLIP SKIP (no live 3D) ", tag)
		return
	await _wait((scene.REVEAL_FLIP_IN_SECONDS + scene.REVEAL_FLIP_OUT_SECONDS) * 0.5)
	await _shot("flip_mid_%s" % tag)
	await _wait(0.25)

# Simulated device tilt: the board cards of each face share one live view (shared_live), so
# every card tilts together exactly like on a phone with the gyroscope parallax on.
func _capture_gyro(scene, tag: String) -> void:
	var tilt = root.get_node_or_null("DeviceTiltService")
	if tilt == null:
		print("GYRO SKIP ", tag)
		return
	var samples := {"gravity": Vector3(0.0, -1.0, 0.0), "gyroscope": Vector3.ZERO}
	tilt.set_sensor_provider(func() -> Dictionary: return samples)
	_game.set_gyro_parallax_enabled(true)
	tilt.set_availability_for_testing(true)
	tilt._process(1.0 / 60.0)
	# The first sample is the neutral pose; the tilt is measured from it (as on a phone).
	samples["gravity"] = Vector3(-0.7, -0.1, 0.7)
	for i in 60:
		tilt._process(1.0 / 60.0)
		await process_frame
	scene.render()
	await _frames(6)
	var lives: Dictionary = scene.get("_gyro_lives")
	var sample_rot := Vector3.ZERO
	for face in lives:
		var view = lives[face]
		if view != null and view.card != null:
			sample_rot = view.card.rotation
			break
	print("GYRO faces=%d rot=%s" % [lives.size(), str(sample_rot)])
	await _shot("gyro_tilt_%s" % tag)
	_game.set_gyro_parallax_enabled(false)
	tilt.set_availability_for_testing(false)
	tilt.set_sensor_provider(Callable())
	scene.render()
	await _frames(2)

func _capture_veiled_dim(scene, tag: String) -> void:
	var controller = scene.controller
	var veiled := 0
	for card in controller.board.cards:
		if veiled >= 3:
			break
		if card.location == Card.Location.BOARD and not card.is_removed():
			card.veiled = true
			veiled += 1
	scene.render()
	await _frames(8)
	await _shot("veiled_dim_%s" % tag)
