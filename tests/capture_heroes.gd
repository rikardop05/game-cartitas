extends SceneTree

## Windowed capture of every Mascot expression: 14 heroes x 4 moods in the in-game 2:3 box
## (120x180 here), two images of 7 heroes (columns) x 4 moods (rows). Usage:
##   godot --path . --script tests/capture_heroes.gd -- <out_dir_absolute> <prefix>

const HEROES := ["bunny", "cat", "cat_mage", "wolf_ranger", "wolf_knight", "knight", "boar", "mouse", "owl", "frog", "rhino", "sacer", "whale", "duck"]
const CELL := Vector2(96.0, 144.0)
const GAP := 6.0

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "E:/tmp_audit/heroes"
	var prefix: String = args[1] if args.size() > 1 else "heroes"
	DirAccess.make_dir_recursive_absolute(out)
	var view := Vector2i(int(GAP + 7.0 * (CELL.x + GAP)), int(GAP + 4.0 * (CELL.y + GAP)))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(view)
	root.size = view
	await _frames(3)
	for part in 2:
		var panel := ColorRect.new()
		panel.color = Color("#3a3548")
		panel.size = Vector2(view)
		root.add_child(panel)
		for column in 7:
			for mood in 4:
				var m = load("res://scripts/ui/mascot.gd").new()
				m.idle_tips = false
				m.character = HEROES[part * 7 + column]
				m.size = CELL
				m.position = Vector2(GAP + column * (CELL.x + GAP), GAP + mood * (CELL.y + GAP))
				panel.add_child(m)
				m.set_mood(mood)
		await _frames(25)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%d.png" % [out, prefix, part + 1])
		panel.queue_free()
		await process_frame
	quit(0)
