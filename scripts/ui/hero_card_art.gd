class_name HeroCardArt
extends RefCounted

# Resolves Hero Card textures. Data-only (no autoload dependency, headless-safe).
# Face: assets/ui/hero_cards/<art>.png, or the hero portrait as a placeholder until the
# final art is delivered (swap by file only, no code change). Frame/back/badge return
# null when missing so callers can paint their own fallback.

const DIR := "res://assets/ui/hero_cards/"
const FRAME_PATH := DIR + "hero_card_frame.png"
const BACK_PATH := DIR + "hero_card_back.png"
const NEW_BADGE_PATH := DIR + "hero_card_new_badge.png"

static func art_path(art: String) -> String:
	return DIR + art + ".png"

static func has_final_art(art: String) -> bool:
	return art != "" and ResourceLoader.exists(art_path(art))

# {"texture": Texture2D or null, "is_placeholder": bool}. `hero` is a HeroRoster id.
static func resolve_face(art: String, hero: String) -> Dictionary:
	if has_final_art(art):
		var texture := UiHelpers.hires_texture(art_path(art))
		if texture != null:
			return {"texture": texture, "is_placeholder": false}
	var portrait_path := HeroRoster.texture_path("hero_" + hero)
	var portrait: Texture2D = null
	if hero != "" and ResourceLoader.exists(portrait_path):
		portrait = UiHelpers.hires_texture(portrait_path)
	return {"texture": portrait, "is_placeholder": true}

static func face_texture(art: String, hero: String) -> Texture2D:
	return resolve_face(art, hero)["texture"]

static func is_placeholder(art: String, hero: String) -> bool:
	return bool(resolve_face(art, hero)["is_placeholder"])

static func frame_texture() -> Texture2D:
	return _optional(FRAME_PATH)

static func back_texture() -> Texture2D:
	return _optional(BACK_PATH)

static func new_badge_texture() -> Texture2D:
	return _optional(NEW_BADGE_PATH)

static func _optional(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	return UiHelpers.hires_texture(path)
