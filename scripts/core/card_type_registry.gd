class_name CardTypeRegistry
extends RefCounted

# Special Card Type: never drawn by the normal type lottery and never a Hero for "any_hero".
const JOKER := "joker"
const SPECIAL_TYPES := {
	"joker": {"symbol": "🃏", "color": "#d9b84a"},
}
# Card Types that represent a Hero (used by "any_hero" orders). leaf/heart/gem are items and
# joker is the special wild card, so they are not heroes.
const HERO_TYPES := ["cat", "mouse", "boar", "owl", "wolf", "duck", "frog", "whale", "cat_mage", "rhino", "sacer"]
const TYPES := {
	"cat": {"symbol": "🐱", "color": "#c9564f"},
	"mouse": {"symbol": "🐭", "color": "#b8a46a"},
	"boar": {"symbol": "🐗", "color": "#b0713c"},
	"owl": {"symbol": "🦉", "color": "#7a6bc9"},
	"wolf": {"symbol": "🐺", "color": "#8fa3b8"},
	"duck": {"symbol": "🦆", "color": "#d9a441"},
	"frog": {"symbol": "🐸", "color": "#7fae4a"},
	"whale": {"symbol": "🐋", "color": "#4f7fc9"},
	"leaf": {"symbol": "🍀", "color": "#6bc98a"},
	"heart": {"symbol": "❤️", "color": "#e06a6a"},
	"gem": {"symbol": "💎", "color": "#6ac9d9"},
	"cat_mage": {"symbol": "🧙", "color": "#b06ac9"},
	"rhino": {"symbol": "🦏", "color": "#9a8f7a"},
	"sacer": {"symbol": "🕯️", "color": "#e0d06a"},
}

# Normal drawable Card Types (the Joker is special and stays out of this list).
static func all_types() -> Array:
	return TYPES.keys()

static func has_type(type: String) -> bool:
	return TYPES.has(type) or SPECIAL_TYPES.has(type)

static func is_normal_type(type: String) -> bool:
	return TYPES.has(type)

static func is_joker(type: String) -> bool:
	return type == JOKER

static func is_hero_type(type: String) -> bool:
	return HERO_TYPES.has(type)

static func symbol(type: String) -> String:
	if SPECIAL_TYPES.has(type):
		return str(SPECIAL_TYPES[type].get("symbol", "❔"))
	return str(TYPES.get(type, {}).get("symbol", "❔"))

static func color(type: String) -> Color:
	var hex: String = str(SPECIAL_TYPES.get(type, TYPES.get(type, {})).get("color", "#888888"))
	return Color.html(hex)
