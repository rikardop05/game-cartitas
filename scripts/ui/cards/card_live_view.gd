class_name CardLiveView
extends RefCounted

# A live (per-frame) 3D card render: one SubViewport with a Card3D inside, owned by
# CardRender3D's pool. `texture` is the ViewportTexture to draw, and the setters forward to the
# Card3D, so callers drive it exactly like a Card3D instance.

var viewport: SubViewport
var card: Card3D
var face := ""
var px := Vector2i.ZERO
var in_use := false
var shared := false
var last_used := 0

var texture: Texture2D

func set_face(value: String) -> void:
	face = value
	if texture != null:
		texture.set_meta("card_face", value)
	if card != null and is_instance_valid(card):
		card.set_face(value)

func set_tilt(x_deg: float, y_deg: float) -> void:
	if card != null and is_instance_valid(card):
		card.set_tilt(x_deg, y_deg)

func set_character_forward_tilt(degrees: float) -> void:
	if card != null and is_instance_valid(card):
		card.set_character_forward_tilt(degrees)

func set_shine(value: float) -> void:
	if card != null and is_instance_valid(card):
		card.set_shine(value)

func set_holo(value: float, phase: float = 0.0) -> void:
	if card != null and is_instance_valid(card):
		card.set_holo(value, phase)

func set_sway(amount_deg: float, phase: float, speed: float) -> void:
	if card != null and is_instance_valid(card):
		card.set_sway(amount_deg, phase, speed)

func reset_fx() -> void:
	if card != null and is_instance_valid(card):
		card.reset_fx()

func fx_state() -> Dictionary:
	if card != null and is_instance_valid(card):
		return card.fx_state()
	return {}

func flip_to(next_face: String, seconds: float) -> Signal:
	if card == null or not is_instance_valid(card):
		return Signal()
	return card.flip_to(next_face, seconds)
