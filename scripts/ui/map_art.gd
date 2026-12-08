class_name MapArt
extends RefCounted

# Painted lock rings and "you are here" pins of the level map (assets/ui/map/, cut from the delivered
# sheet by tools/cut_map_ui_atlas.py). The variant follows the level's SCENE (its background painting
# -> AmbientProfile id), never the level number (ADR-0001): a scene added to a new level picks its
# ring by this table alone.

const DIR := "res://assets/ui/map/"
const DEFAULT_THEME := "stone"

# AmbientProfile id -> ring theme. Scenes absent here use the stone ring ("castle / default").
const THEME_BY_SCENE := {
	"meadow": "vine",
	"forest": "vine",
	"sunset_road": "vine",
	"autumn_night": "vine",
	"winter": "ice",
	"cathedral": "arcane",
	"library": "arcane",
}
# The pin has no ice variant yet: the ice scene falls back to the gold pin.
const PIN_BY_THEME := {"stone": "gold", "vine": "vine", "ice": "gold", "arcane": "arcane"}
# Blue core of each pin, in the pin PNG's own pixels (x, y, w, h): the hero face goes inside it.
const PIN_CORE := {
	"gold": Rect2(44.0, 57.0, 152.0, 148.0),
	"vine": Rect2(53.0, 64.0, 150.0, 140.0),
	"arcane": Rect2(50.0, 62.0, 145.0, 142.0),
}
# Face crop per hero on assets/ui/heroes/hero_<id>.png: (centre x, top) as fractions of the image,
# side as a fraction of the image WIDTH (the head sits at the top of those full-body portraits).
const FACE_CROP := {
	"cat": Vector3(0.46, 0.0, 0.50),
	"wolf_ranger": Vector3(0.50, 0.0, 0.48),
	"boar": Vector3(0.42, 0.0, 0.42),
	"mouse": Vector3(0.56, 0.0, 0.50),
	"owl": Vector3(0.46, 0.0, 0.50),
	"frog": Vector3(0.62, 0.0, 0.62),
	"knight": Vector3(0.56, 0.0, 0.52),
	"bunny": Vector3(0.50, 0.0, 0.55),
	"wolf_knight": Vector3(0.48, 0.0, 0.50),
	"whale": Vector3(0.47, 0.0, 0.70),
	"duck": Vector3(0.50, 0.0, 0.70),
	"cat_mage": Vector3(0.38, 0.0, 0.50),
	"rhino": Vector3(0.50, 0.0, 0.48),
	"sacer": Vector3(0.42, 0.0, 0.55),
}
const DEFAULT_CROP := Vector3(0.50, 0.0, 0.55)

static func theme_for_level(level_id: int) -> String:
	var scene := AmbientProfiles.for_path(UiHelpers.background_path(true, level_id)).id
	return str(THEME_BY_SCENE.get(scene, DEFAULT_THEME))

static func lock_path(theme: String) -> String:
	return "%slock_%s.png" % [DIR, theme if THEME_BY_SCENE.values().has(theme) or theme == DEFAULT_THEME else DEFAULT_THEME]

static func lock_texture(theme: String) -> Texture2D:
	return UiHelpers.hires_texture(lock_path(theme))

static func pin_variant(theme: String) -> String:
	return str(PIN_BY_THEME.get(theme, "gold"))

static func pin_texture(theme: String) -> Texture2D:
	return UiHelpers.hires_texture("%spin_%s.png" % [DIR, pin_variant(theme)])

static func pin_core(theme: String) -> Rect2:
	return PIN_CORE[pin_variant(theme)]

# Circular-ready crop of the hero's face (the shader masks it), or null if the portrait is missing.
static func face_texture(hero_id: String) -> Texture2D:
	var path := HeroRoster.texture_path("hero_" + hero_id)
	if not ResourceLoader.exists(path):
		return null
	var source := UiHelpers.hires_texture(path)
	if source == null:
		return null
	var crop: Vector3 = FACE_CROP.get(hero_id, DEFAULT_CROP)
	var width := float(source.get_width())
	var side := minf(width * crop.z, float(source.get_height()))
	var left := clampf(width * crop.x - side * 0.5, 0.0, width - side)
	var top := clampf(float(source.get_height()) * crop.y, 0.0, float(source.get_height()) - side)
	var atlas := AtlasTexture.new()
	atlas.atlas = source
	atlas.region = Rect2(left, top, side, side)
	atlas.filter_clip = true
	return atlas
