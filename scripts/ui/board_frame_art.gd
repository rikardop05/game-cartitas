class_name BoardFrameArt
extends Control

## The landscape Board frame (assets/ui/kit/v2/board_frame_hq.png) drawn WITHOUT distorting its
## ornaments: the four corner blocks (with their leaves/studs) and the four centre ornaments are
## drawn at one fixed scale; only the plain wood runs between them stretch to the requested size.
## Source numbers are measured on the 1575x999 art (crop = opaque bounds, alpha > 50%).

const ART_PATH := "res://assets/ui/kit/v2/board_frame_hq.png"
## Opaque bounds of the art (x, y, w, h in source px); the fuzzy alpha fringe outside it is skipped.
const CROP := Rect2(26.0, 43.0, 1524.0, 902.0)
## Design px per source px (a ~8 px wood bar at 640x360).
const SCALE := 0.305
## Square corner block and edge band thickness, in crop px.
const CORNER := 200.0
const BAND := 100.0
## Centre ornament extents along each edge (crop px): [start, end].
const ORNAMENT_X := Vector2(686.0, 836.0)
const ORNAMENT_Y := Vector2(377.0, 517.0)
## Inner hole inset per side, in design px (bar inner edge, ornaments poke a bit further in).
const HOLE_LEFT := 13.2
const HOLE_TOP := 16.8
const HOLE_RIGHT := 13.2
const HOLE_BOTTOM := 15.9

var texture: Texture2D

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

## Smallest frame that still fits both corner blocks and the centre ornament on each edge.
static func minimum_size() -> Vector2:
	return Vector2(
		(2.0 * CORNER + (ORNAMENT_X.y - ORNAMENT_X.x)) * SCALE,
		(2.0 * CORNER + (ORNAMENT_Y.y - ORNAMENT_Y.x)) * SCALE)

## Width : height of the art with no stretching at all (1524:902).
static func natural_aspect() -> float:
	return CROP.size.x / CROP.size.y

func _src(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(CROP.position + Vector2(x, y), Vector2(w, h))

func _draw() -> void:
	if texture == null:
		return
	var w := size.x
	var h := size.y
	var min_size := minimum_size()
	var s := SCALE * minf(1.0, minf(w / min_size.x, h / min_size.y))
	var c := CORNER * s
	var b := BAND * s
	var cw := CROP.size.x
	var ch := CROP.size.y
	# Corner blocks.
	draw_texture_rect_region(texture, Rect2(0.0, 0.0, c, c), _src(0.0, 0.0, CORNER, CORNER))
	draw_texture_rect_region(texture, Rect2(w - c, 0.0, c, c), _src(cw - CORNER, 0.0, CORNER, CORNER))
	draw_texture_rect_region(texture, Rect2(0.0, h - c, c, c), _src(0.0, ch - CORNER, CORNER, CORNER))
	draw_texture_rect_region(texture, Rect2(w - c, h - c, c, c), _src(cw - CORNER, ch - CORNER, CORNER, CORNER))
	# Horizontal edges: [left run][ornament][right run].
	var orn_w := (ORNAMENT_X.y - ORNAMENT_X.x) * s
	var left_src := ORNAMENT_X.x - CORNER
	var right_src := (cw - CORNER) - ORNAMENT_X.y
	var run_w := maxf(0.0, w - 2.0 * c - orn_w)
	var left_w := run_w * left_src / (left_src + right_src)
	var right_w := run_w - left_w
	for top in [true, false]:
		var y: float = 0.0 if top else h - b
		var sy: float = 0.0 if top else ch - BAND
		draw_texture_rect_region(texture, Rect2(c, y, left_w, b), _src(CORNER, sy, left_src, BAND))
		draw_texture_rect_region(texture, Rect2(c + left_w, y, orn_w, b), _src(ORNAMENT_X.x, sy, ORNAMENT_X.y - ORNAMENT_X.x, BAND))
		draw_texture_rect_region(texture, Rect2(c + left_w + orn_w, y, right_w, b), _src(ORNAMENT_X.y, sy, right_src, BAND))
	# Vertical edges: [top run][ornament][bottom run].
	var orn_h := (ORNAMENT_Y.y - ORNAMENT_Y.x) * s
	var top_src := ORNAMENT_Y.x - CORNER
	var bottom_src := (ch - CORNER) - ORNAMENT_Y.y
	var run_h := maxf(0.0, h - 2.0 * c - orn_h)
	var top_h := run_h * top_src / (top_src + bottom_src)
	var bottom_h := run_h - top_h
	for left in [true, false]:
		var x: float = 0.0 if left else w - b
		var sx: float = 0.0 if left else cw - BAND
		draw_texture_rect_region(texture, Rect2(x, c, b, top_h), _src(sx, CORNER, BAND, top_src))
		draw_texture_rect_region(texture, Rect2(x, c + top_h, b, orn_h), _src(sx, ORNAMENT_Y.x, BAND, ORNAMENT_Y.y - ORNAMENT_Y.x))
		draw_texture_rect_region(texture, Rect2(x, c + top_h + orn_h, b, bottom_h), _src(sx, ORNAMENT_Y.y, BAND, bottom_src))
