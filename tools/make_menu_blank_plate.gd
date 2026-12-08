extends SceneTree

## Builds a label-less copy of the main-menu plate (same art as Continuar/Iniciar/Opcoes/Sair) so a secondary
## button can carry its own localized text. Source: the EXIT plate (shortest lettering); its centre stone is
## repainted by mirror-tiling the clean stone strip left of the lettering.
## Run: godot --headless --path . --script res://tools/make_menu_blank_plate.gd

const SRC := "res://assets/ui/kit/v2/Layer 1.png"
const OUT := "res://assets/ui/collection/generated/menu_plate_blank.png"
# Inner stone (source px of the 1133x~330 plate): clean strip left of the lettering, and the area to repaint.
const STRIP := Rect2i(247, 112, 168, 134)
const FILL := Rect2i(247, 112, 630, 134)

func _init() -> void:
	var img := Image.load_from_file(ProjectSettings.globalize_path(SRC))
	if img == null:
		printerr("cannot load " + SRC)
		quit(1)
		return
	img.convert(Image.FORMAT_RGBA8)
	var original := img.duplicate() as Image
	var strip := img.get_region(STRIP)
	var mirrored := strip.duplicate() as Image
	mirrored.flip_x()
	var x := FILL.position.x
	var flip := false
	while x < FILL.position.x + FILL.size.x:
		var tile: Image = mirrored if flip else strip
		var w := mini(STRIP.size.x, FILL.position.x + FILL.size.x - x)
		img.blit_rect(tile, Rect2i(0, 0, w, STRIP.size.y), Vector2i(x, FILL.position.y))
		x += STRIP.size.x
		flip = not flip
	# The bottom centre diamond reaches into the repainted band: put the original back.
	var keep := Rect2i(518, 239, 94, 97)
	img.blit_rect(original, keep, keep.position)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/ui/collection/generated"))
	var err := img.save_png(ProjectSettings.globalize_path(OUT))
	print("BLANK PLATE %s err=%d size=%dx%d" % [OUT, err, img.get_width(), img.get_height()])
	quit(err)
