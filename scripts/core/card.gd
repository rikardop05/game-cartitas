class_name Card
extends RefCounted

enum State { HIDDEN, AVAILABLE, SELECTED, MATCHED, REMOVED }
enum Source { BOARD, DECK_A, DECK_B }
enum Location { BOARD, CLEARING_ZONE, RESERVE }

const SIZE := Vector2(64, 64)
const DISPLAY_SIZE := Vector2(48, 48)

var id: String = ""
var type: String = ""
var position: Vector2 = Vector2.ZERO
var layer: int = 0
var state: int = State.HIDDEN
var source: int = Source.BOARD
var location: int = Location.BOARD
# Veil are properties of the card (not the position), so Refresh carries them with the card.
# veiled = shows the card back; blind = stays veiled even when free, reveals on entering the zone.
var veiled: bool = false
var blind: bool = false

func _init(p_id: String = "", p_type: String = "", p_position: Vector2 = Vector2.ZERO, p_layer: int = 0) -> void:
	id = p_id
	type = p_type
	position = p_position
	layer = p_layer

func get_rect() -> Rect2:
	return Rect2(position, SIZE)

func get_display_rect() -> Rect2:
	return Rect2(position, DISPLAY_SIZE)

func is_removed() -> bool:
	return state == State.REMOVED

func is_active() -> bool:
	return state != State.REMOVED
