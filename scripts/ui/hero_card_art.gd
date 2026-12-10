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

# Resource path of the face PNG that resolve_face uses ("" when there is none).
static func face_path(art: String, hero: String) -> String:
	if has_final_art(art):
		return art_path(art)
	var portrait_path := HeroRoster.texture_path("hero_" + hero)
	if hero != "" and ResourceLoader.exists(portrait_path):
		return portrait_path
	return ""

const SILHOUETTE_DIR := "res://assets/ui/collection/silhouettes/"

# Light stand-in for a LOCKED card's face (same aspect and RGB as the portrait, far fewer pixels): the
# locked card only draws it as a black silhouette, so it must not load the lossless portrait. Null when
# there is none for `face_path` (the caller then falls back to the portrait itself).
static func silhouette_texture(face_path: String) -> Texture2D:
	if face_path == "":
		return null
	return _optional(SILHOUETTE_DIR + face_path.get_file())

# ---- ink (alpha bounding box) -----------------------------------------------------------
# Heroes are placed by their painted pixels, not by the PNG rectangle. tools/measure_hero_ink.gd writes
# INK_PATH ({face path: [x, y, w, h]} normalised); a face missing from it is measured once at runtime.

const INK_PATH := "res://data/hero_card_ink.json"
static var _ink_table: Dictionary = {}
static var _ink_loaded := false

# Normalised alpha bounding box of `image` (pixels with alpha >= alpha_min); the whole image when empty.
static func ink_rect_of_image(image: Image, alpha_min: float = 0.2) -> Rect2:
	var w := image.get_width()
	var h := image.get_height()
	var lo := Vector2i(w, h)
	var hi := Vector2i(-1, -1)
	for y in h:
		for x in w:
			if image.get_pixel(x, y).a >= alpha_min:
				lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
				hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	if hi.x < 0:
		return Rect2(0.0, 0.0, 1.0, 1.0)
	return Rect2(float(lo.x) / w, float(lo.y) / h, float(hi.x - lo.x + 1) / w, float(hi.y - lo.y + 1) / h)

# Normalised ink rect of the face at `path` (from the table, else measured from `texture` and cached).
static func ink_rect(path: String, texture: Texture2D) -> Rect2:
	if not _ink_loaded:
		_ink_loaded = true
		if FileAccess.file_exists(INK_PATH):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(INK_PATH))
			if parsed is Dictionary:
				_ink_table = parsed
	if _ink_table.has(path):
		var v = _ink_table[path]
		if v is Array and v.size() == 4:
			return Rect2(float(v[0]), float(v[1]), float(v[2]), float(v[3]))
	var measured := Rect2(0.0, 0.0, 1.0, 1.0)
	if texture != null:
		var image := texture.get_image()
		if image != null and not image.is_empty():
			if image.is_compressed():
				image.decompress()
			measured = ink_rect_of_image(image)
	_ink_table[path] = [measured.position.x, measured.position.y, measured.size.x, measured.size.y]
	return measured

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
