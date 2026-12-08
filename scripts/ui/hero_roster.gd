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

# Visible (alpha > 8) bounds of each expression frame, in its own texture pixels. Mascot
# maps them onto the base portrait's drawn box so the character keeps the same height and
# foot line across moods (the base portraits have no transparent margin: bbox = full image).
const EXPRESSION_BOUNDS := {
	"cat": [
		Rect2i(1, 7, 470, 787),
		Rect2i(3, 8, 473, 786),
		Rect2i(12, 8, 479, 787),
		Rect2i(2, 8, 496, 788),
	],
	"wolf_ranger": [
		Rect2i(15, 2, 440, 820),
		Rect2i(4, 4, 493, 818),
		Rect2i(3, 3, 459, 819),
		Rect2i(6, 4, 433, 818),
	],
	"boar": [
		Rect2i(8, 2, 420, 608),
		Rect2i(44, 4, 441, 607),
		Rect2i(6, 10, 422, 605),
		Rect2i(30, 19, 474, 600),
	],
	"mouse": [
		Rect2i(11, 29, 498, 698),
		Rect2i(43, 56, 464, 696),
		Rect2i(50, 70, 451, 700),
		Rect2i(9, 52, 505, 698),
	],
	"owl": [
		Rect2i(27, 2, 443, 747),
		Rect2i(6, 2, 468, 747),
		Rect2i(4, 2, 424, 747),
		Rect2i(12, 2, 532, 747),
	],
	"frog": [
		Rect2i(4, 1, 462, 553),
		Rect2i(2, 24, 441, 576),
		Rect2i(6, 3, 496, 602),
		Rect2i(2, 2, 448, 603),
	],
	"knight": [
		Rect2i(11, 11, 412, 807),
		Rect2i(181, 4, 431, 806),
		Rect2i(64, 13, 414, 804),
		Rect2i(31, 4, 427, 805),
	],
	"bunny": [
		Rect2i(0, 0, 940, 1518),
		Rect2i(0, 0, 1006, 1516),
		Rect2i(0, 0, 962, 1517),
		Rect2i(0, 0, 1012, 1506),
	],
	"wolf_knight": [
		Rect2i(13, 15, 411, 612),
		Rect2i(7, 8, 514, 619),
		Rect2i(42, 14, 427, 610),
		Rect2i(21, 34, 427, 593),
	],
	"cat_mage": [
		Rect2i(12, 5, 447, 781),
		Rect2i(53, 5, 438, 779),
		Rect2i(9, 6, 413, 774),
		Rect2i(3, 3, 492, 781),
	],
	"rhino": [
		Rect2i(9, 4, 452, 627),
		Rect2i(17, 5, 475, 625),
		Rect2i(19, 8, 432, 621),
		Rect2i(22, 5, 454, 626),
	],
	"sacer": [
		Rect2i(0, 0, 303, 689),
		Rect2i(0, 0, 300, 693),
		Rect2i(0, 0, 302, 691),
		Rect2i(0, 0, 284, 692),
	],
	"whale": [
		Rect2i(4, 2, 453, 612),
		Rect2i(3, 2, 423, 617),
		Rect2i(4, 2, 503, 617),
		Rect2i(5, 2, 423, 604),
	],
	"duck": [
		Rect2i(23, 2, 424, 612),
		Rect2i(11, 2, 404, 617),
		Rect2i(10, 2, 443, 616),
		Rect2i(3, 9, 394, 618),
	],
}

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

# Visible (alpha > 8) bounds of that frame, in its own texture pixels; Rect2i() if unknown.
static func expression_bounds(hero_id: String, mood: int) -> Rect2i:
	var bounds: Array = EXPRESSION_BOUNDS.get(str(hero_id), [])
	if bounds.is_empty():
		return Rect2i()
	return bounds[clampi(mood, 0, bounds.size() - 1)]

# Framing of a hero in the Mascot box: {"height": fraction of the box height, "dx": fraction of its width}.
static func framing(hero_id: String) -> Dictionary:
	var data: Dictionary = FRAMING.get(str(hero_id), {})
	return {"height": float(data.get("height", 1.0)), "dx": float(data.get("dx", 0.0))}

static func defeat_character_file(hero_id: String) -> String:
	return str(DEFEAT_ART_BY_HERO.get(hero_id, DEFEAT_FALLBACK_ART))

static func texture_path(hero_or_frame: String) -> String:
	return HERO_DIR % hero_or_frame
