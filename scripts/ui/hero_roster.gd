class_name HeroRoster
extends RefCounted

# Data-only hero roster: campaign phase map, Endless rotation and the per-hero expression
# sets (thinking / sequence / bad_choice / defeat). Kept free of Game/Node references so the
# headless test runner can load it (the Mascot class itself is only compiled inside a
# running game with autoloads).

const HEROES := ["cat", "wolf_ranger", "boar", "mouse", "owl", "frog", "knight", "bunny", "wolf_knight"]
# Campaign overrides fill gaps left by the original 9-hero rotation. Whale and duck join the
# campaign at L10/L11; the Endless mode keeps its original 9-hero cycle.
const CAMPAIGN_OVERRIDES := {
	"10": "whale",
	"11": "duck",
	"12": "cat_mage",
	"13": "rhino",
	"14": "sacer",
	"15": "wolf_knight",
	"16": "owl",
	"17": "cat",
	"18": "frog",
	"19": "mouse",
	"20": "whale",
	"21": "boar",
	"22": "knight",
	"23": "rhino",
	"24": "wolf_ranger",
	"25": "duck",
	"26": "sacer",
	"27": "bunny",
	"28": "cat_mage",
	"29": "knight",
	"30": "wolf_knight",
}
const FALLBACK_HERO := "wolf_knight"
const DEFAULT_HERO := FALLBACK_HERO
const BUNNY_LEVEL := 8
# 2:3 full-body portraits (the old NPC mascot box was 46x55).
const BASE_SIZE := Vector2(96.0, 144.0)
const HERO_DIR := "res://assets/ui/heroes/%s.png"

# Additional campaign heroes with delivered sets, excluded from the 9-hero Endless rotation.
const EXTRA_HEROES := ["whale", "duck"]
const EXPRESSION_FILES := ["thinking", "sequence", "bad_choice", "defeat"]

# Every hero with a delivered 4-expression set, indexed by Mascot.Mood
# (0 IDLE -> thinking, 1 HAPPY -> sequence, 2 WORRIED -> bad_choice, 3 SAD -> defeat).
# Bunny reuses the existing cropped game frames (the new folder copies are uncropped and
# carry a faint alpha haze); every other hero uses expressions/<hero_id>/<mood>.png.
const EXPRESSIONS := {
	"cat": [
		"res://assets/ui/heroes/expressions/cat/thinking.png",
		"res://assets/ui/heroes/expressions/cat/sequence.png",
		"res://assets/ui/heroes/expressions/cat/bad_choice.png",
		"res://assets/ui/heroes/expressions/cat/defeat.png",
	],
	"wolf_ranger": [
		"res://assets/ui/heroes/expressions/wolf_ranger/thinking.png",
		"res://assets/ui/heroes/expressions/wolf_ranger/sequence.png",
		"res://assets/ui/heroes/expressions/wolf_ranger/bad_choice.png",
		"res://assets/ui/heroes/expressions/wolf_ranger/defeat.png",
	],
	"boar": [
		"res://assets/ui/heroes/expressions/boar/thinking.png",
		"res://assets/ui/heroes/expressions/boar/sequence.png",
		"res://assets/ui/heroes/expressions/boar/bad_choice.png",
		"res://assets/ui/heroes/expressions/boar/defeat.png",
	],
	"mouse": [
		"res://assets/ui/heroes/expressions/mouse/thinking.png",
		"res://assets/ui/heroes/expressions/mouse/sequence.png",
		"res://assets/ui/heroes/expressions/mouse/bad_choice.png",
		"res://assets/ui/heroes/expressions/mouse/defeat.png",
	],
	"owl": [
		"res://assets/ui/heroes/expressions/owl/thinking.png",
		"res://assets/ui/heroes/expressions/owl/sequence.png",
		"res://assets/ui/heroes/expressions/owl/bad_choice.png",
		"res://assets/ui/heroes/expressions/owl/defeat.png",
	],
	"frog": [
		"res://assets/ui/heroes/expressions/frog/thinking.png",
		"res://assets/ui/heroes/expressions/frog/sequence.png",
		"res://assets/ui/heroes/expressions/frog/bad_choice.png",
		"res://assets/ui/heroes/expressions/frog/defeat.png",
	],
	"knight": [
		"res://assets/ui/heroes/expressions/knight/thinking.png",
		"res://assets/ui/heroes/expressions/knight/sequence.png",
		"res://assets/ui/heroes/expressions/knight/bad_choice.png",
		"res://assets/ui/heroes/expressions/knight/defeat.png",
	],
	"bunny": [
		"res://assets/ui/heroes/hero_bunny_thinking.png",
		"res://assets/ui/heroes/hero_bunny_sequence.png",
		"res://assets/ui/heroes/hero_bunny_bad_choice.png",
		"res://assets/ui/heroes/hero_bunny_defeat.png",
	],
	"wolf_knight": [
		"res://assets/ui/heroes/expressions/wolf_knight/thinking.png",
		"res://assets/ui/heroes/expressions/wolf_knight/sequence.png",
		"res://assets/ui/heroes/expressions/wolf_knight/bad_choice.png",
		"res://assets/ui/heroes/expressions/wolf_knight/defeat.png",
	],
	"cat_mage": [
		"res://assets/ui/heroes/expressions/cat_mage/thinking.png",
		"res://assets/ui/heroes/expressions/cat_mage/sequence.png",
		"res://assets/ui/heroes/expressions/cat_mage/bad_choice.png",
		"res://assets/ui/heroes/expressions/cat_mage/defeat.png",
	],
	"rhino": [
		"res://assets/ui/heroes/expressions/rhino/thinking.png",
		"res://assets/ui/heroes/expressions/rhino/sequence.png",
		"res://assets/ui/heroes/expressions/rhino/bad_choice.png",
		"res://assets/ui/heroes/expressions/rhino/defeat.png",
	],
	"sacer": [
		"res://assets/ui/heroes/expressions/sacer/thinking.png",
		"res://assets/ui/heroes/expressions/sacer/sequence.png",
		"res://assets/ui/heroes/expressions/sacer/bad_choice.png",
		"res://assets/ui/heroes/expressions/sacer/defeat.png",
	],
	"whale": [
		"res://assets/ui/heroes/expressions/whale/thinking.png",
		"res://assets/ui/heroes/expressions/whale/sequence.png",
		"res://assets/ui/heroes/expressions/whale/bad_choice.png",
		"res://assets/ui/heroes/expressions/whale/defeat.png",
	],
	"duck": [
		"res://assets/ui/heroes/expressions/duck/thinking.png",
		"res://assets/ui/heroes/expressions/duck/sequence.png",
		"res://assets/ui/heroes/expressions/duck/bad_choice.png",
		"res://assets/ui/heroes/expressions/duck/defeat.png",
	],
}

# Visible (alpha > 8) bounds of each expression frame, NORMALISED to its texture ({res path: [x, y, w, h]},
# 0..1), written by tools/measure_expression_bounds.gd. Mascot maps them onto the base portrait's drawn
# box so the character keeps the same height and foot line across moods (the base portraits have no
# transparent margin: bbox = full image). Normalised, so they stay valid when the imported size changes
# (higher-resolution art, process/size_limit); expression_bounds() scales them by the loaded texture.
const EXPRESSION_BOUNDS_PATH := "res://data/expression_bounds.json"
static var _expression_bounds_table: Dictionary = {}
static var _expression_bounds_loaded := false
# Pixel size of each base portrait ({res path: [w, h]}, tools/measure_expression_bounds.gd). The Mascot only
# needs the aspect of the portrait to size its figure box, so it can skip loading the large texture.
const PORTRAIT_SIZES_PATH := "res://data/hero_portrait_sizes.json"
static var _portrait_sizes_table: Dictionary = {}
static var _portrait_sizes_loaded := false

# Per-hero framing in the Mascot box. By default every hero stands as tall as the box (the visible
# alpha box of each expression is scaled to the box height and keeps the foot line), whatever the
# aspect of its base portrait: squat heroes (frog, wolf_knight, mouse, owl) used to be fitted by
# width and stood ~20% lower than the tall ones. Optional per-hero tuning, as fractions of the box:
#   "height": visible height / box height (default 1.0); "dx": horizontal shift / box width.
const FRAMING := {}

# Moods mirror Mascot.Mood: IDLE=0, HAPPY=1, WORRIED=2, SAD=3.
const BUNNY_FRAMES := {
	0: "hero_bunny_thinking",
	1: "hero_bunny_sequence",
	2: "hero_bunny_bad_choice",
	3: "hero_bunny_defeat",
}
# Large defeat-screen plates. Everything without a dedicated plate uses the archer;
# the screen falls back to the archer file if the mapped PNG is missing.
const DEFEAT_ART_BY_HERO := {
	"bunny": "defeat_bunny.png",
	"cat": "defeat_cat.png",
	"cat_mage": "defeat_cat.png",
	"sacer": "defeat_sacer.png",
}
const DEFEAT_FALLBACK_ART := "defeat_archer.png"

static func hero_for(level_id: String, endless_round: int = 0) -> String:
	if endless_round > 0:
		return HEROES[posmod(endless_round - 1, HEROES.size())]
	var level := int(level_id) if level_id.is_valid_int() else 0
	if CAMPAIGN_OVERRIDES.has(str(level)):
		return str(CAMPAIGN_OVERRIDES[str(level)])
	if level >= 1 and level <= HEROES.size():
		return HEROES[level - 1]
	return FALLBACK_HERO

static func bunny_expression_for(mood: int) -> String:
	return str(BUNNY_FRAMES.get(mood, BUNNY_FRAMES[0]))

# Every hero id the Mascot may be set to: the 9 original campaign/Endless heroes and
# the campaign overrides, including whale and duck at L10/L11.
static func is_known_hero(hero_id: String) -> bool:
	var id := str(hero_id)
	return HEROES.has(id) or id == FALLBACK_HERO or EXTRA_HEROES.has(id) or CAMPAIGN_OVERRIDES.values().has(id)

static func has_expressions(hero_id: String) -> bool:
	return EXPRESSIONS.has(str(hero_id))

# Path of the frame for a mood (0 IDLE .. 3 SAD), or "" when the hero has no set.
static func expression_for(hero_id: String, mood: int) -> String:
	var frames: Array = EXPRESSIONS.get(str(hero_id), [])
	if frames.is_empty():
		return ""
	return str(frames[clampi(mood, 0, frames.size() - 1)])

# Visible (alpha > 8) bounds of that frame, in the pixels of the texture as it is IMPORTED (the stored
# fractions times the loaded texture size); Rect2i() if unknown.
static func expression_bounds(hero_id: String, mood: int) -> Rect2i:
	var path := expression_for(hero_id, mood)
	if path.is_empty():
		return Rect2i()
	if not _expression_bounds_loaded:
		_expression_bounds_loaded = true
		if FileAccess.file_exists(EXPRESSION_BOUNDS_PATH):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(EXPRESSION_BOUNDS_PATH))
			if parsed is Dictionary:
				_expression_bounds_table = parsed
	var entry = _expression_bounds_table.get(path)
	if not (entry is Array) or entry.size() != 4:
		return Rect2i()
	var texture := load(path) as Texture2D
	if texture == null:
		return Rect2i()
	var size := Vector2(texture.get_size())
	var left := roundi(float(entry[0]) * size.x)
	var top := roundi(float(entry[1]) * size.y)
	var right := roundi((float(entry[0]) + float(entry[2])) * size.x)
	var bottom := roundi((float(entry[1]) + float(entry[3])) * size.y)
	return Rect2i(left, top, maxi(1, right - left), maxi(1, bottom - top))

# Pixel size of the base portrait `hero_or_frame` ("hero_cat"); Vector2.ZERO when the table has no entry.
# Only the aspect is meaningful to callers: the source may be imported at a smaller size (size_limit).
static func portrait_size(hero_or_frame: String) -> Vector2:
	if not _portrait_sizes_loaded:
		_portrait_sizes_loaded = true
		if FileAccess.file_exists(PORTRAIT_SIZES_PATH):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(PORTRAIT_SIZES_PATH))
			if parsed is Dictionary:
				_portrait_sizes_table = parsed
	var entry = _portrait_sizes_table.get(texture_path(hero_or_frame))
	if entry is Array and entry.size() == 2 and float(entry[0]) > 0.0 and float(entry[1]) > 0.0:
		return Vector2(float(entry[0]), float(entry[1]))
	return Vector2.ZERO

# Framing of a hero in the Mascot box: {"height": fraction of the box height, "dx": fraction of its width}.
static func framing(hero_id: String) -> Dictionary:
	var data: Dictionary = FRAMING.get(str(hero_id), {})
	return {"height": float(data.get("height", 1.0)), "dx": float(data.get("dx", 0.0))}

static func defeat_character_file(hero_id: String) -> String:
	return str(DEFEAT_ART_BY_HERO.get(hero_id, DEFEAT_FALLBACK_ART))

static func texture_path(hero_or_frame: String) -> String:
	return HERO_DIR % hero_or_frame
