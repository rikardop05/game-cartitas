class_name AmbientProfiles
extends RefCounted

# Background artwork -> AmbientProfile. The key is the painting's file name without extension
# and without the "_portrait" crop suffix, so every crop of one scene shares one environment.
# The scene decides the weather, not the level number (ADR-0001): L9's desert is windy because
# it is a desert, and would stay so if it moved to another level.

const GOLD := Color(1.0, 0.86, 0.55)
const DRY := Color(0.95, 0.78, 0.45)

static var _cache: Dictionary = {}

static func _make(id: String, leaf: String, leaf_tint: Color, leaf_density: float, small: String,
		small_density: float, wind: float, gusts: bool, indoor := false) -> AmbientProfile:
	var profile := AmbientProfile.new()
	profile.id = id
	profile.leaf_atlas = leaf
	profile.leaf_tint = leaf_tint
	profile.leaf_density = leaf_density
	profile.small = small
	profile.small_density = small_density
	profile.wind = wind
	profile.gusts = gusts
	profile.indoor = indoor
	return profile

# The desert is the windy scene: strong wind, frequent grains, and gusts twice as opaque (the pale
# streaks barely read on the dunes otherwise).
static func _desert() -> AmbientProfile:
	var profile := _make("desert", "", Color.WHITE, 0.0, "sand", 0.9, 0.95, true)
	profile.gust_opacity = 2.0
	profile.gust_art = "sand"
	return profile

# Levels 16-30 (one painting per block of five) and the Memory table: the swamp keeps a light
# breeze with low mist over the water, the dungeon and the tavern are closed rooms (no wind), and
# the storm at sea blows hard with soft lightning.
static func _swamp() -> AmbientProfile:
	return _make("swamp", "fantasy", Color(0.82, 0.95, 0.72), 0.3, "fireflies_glow,spores,swamp_mist", 1.5, 0.3, true)

static func _dungeon() -> AmbientProfile:
	return _make("dungeon", "", Color.WHITE, 0.0, "embers_rise,dust", 1.6, 0.0, false, true)

static func _storm_sea() -> AmbientProfile:
	var profile := _make("storm_sea", "", Color.WHITE, 0.0, "spray,rain", 1.0, 0.95, true)
	profile.lightning = true
	profile.gust_opacity = 1.3
	return profile

static func _tavern() -> AmbientProfile:
	return _make("tavern", "", Color.WHITE, 0.0, "candle_motes", 1.1, 0.0, false, true)

static func _table() -> Dictionary:
	if not _cache.is_empty():
		return _cache
	var meadow := _make("meadow", "summer", Color.WHITE, 0.7, "petals", 0.5, 0.35, true)
	var forest := _make("forest", "summer", Color.WHITE, 0.6, "pollen", 0.5, 0.3, true)
	var yard := _make("training_yard", "autumn", DRY, 0.5, "dust", 0.5, 0.5, true)
	var castle := _make("castle_walls", "autumn", DRY, 0.5, "dust", 0.5, 0.65, true)
	var harbor := _make("harbor", "", Color.WHITE, 0.0, "spray", 0.6, 0.5, true)
	_cache = {
		# Menu paintings.
		"menu_bg_harbor": harbor,
		"menu_bg_training": yard,
		"menu_bg_cathedral": _make("cathedral", "", Color.WHITE, 0.0, "motes", 0.6, 0.0, false, true),
		"menu_bg_library": _make("library", "", Color.WHITE, 0.0, "dust", 0.5, 0.0, false, true),
		"menu_bg_castle": castle,
		"menu_bg_forest": forest,
		"background_menu": meadow,
		# Level paintings.
		"background": meadow,
		"background_autumn": _make("autumn_night", "autumn", Color.WHITE, 1.0, "embers", 0.6, 0.5, true),
		"background_castle": castle,
		"level_07": forest,
		"level_08": yard,
		"level_09": _desert(),
		"level_10": _make("sunset_road", "autumn", GOLD, 0.5, "pollen", 0.5, 0.4, true),
		"level_11": yard,
		"level_12": harbor,
		"level_13": castle,
		"level_14": _make("cathedral", "", Color.WHITE, 0.0, "motes", 0.6, 0.0, false, true),
		"level_15": _make("library", "", Color.WHITE, 0.0, "dust", 0.5, 0.0, false, true),
		# Levels 16-30 share one painting per block of five (UiHelpers.background_path).
		"level_16": _swamp(),
		"level_21": _dungeon(),
		"level_26": _storm_sea(),
		# Memory mode: the tavern table, a closed room lit by candles.
		"memory_table": _tavern(),
	}
	return _cache

static func key_for_path(path: String) -> String:
	var name := path.get_file().get_basename()
	if name.ends_with("_portrait"):
		name = name.trim_suffix("_portrait")
	return name

# Profile for a background painting; unknown art gets the empty profile (no effect).
static func for_path(path: String) -> AmbientProfile:
	var table := _table()
	var key := key_for_path(path)
	if table.has(key):
		return table[key]
	var none := AmbientProfile.new()
	none.id = "none"
	return none

static func known_keys() -> Array:
	return _table().keys()
