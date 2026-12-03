class_name DifficultyProfile
extends RefCounted

# Parametric progression for the shipped levels. Each row is a full
# LevelConfig for a difficulty. Future levels (12+) are added by appending a
# row here - no code changes required anywhere else.
# The Board geometry (base grid, layers, layer_ratio, aspect band) is NOT in the rows: it is
# DERIVED from board_cards + the row's layer preferences + the real board area (BoardEnvelope),
# so one row gives a wide board in landscape and a tall, deeper one in portrait.
# The renderer caps a board card at LevelConfig.MAX_BOARD_CARD_PX.
# Row fields: board_types = the symbols on the board; board_cards = the board card total
# (a multiple of 3); the per-type board counts are derived from the Support Deck pool
# (LevelConfig._derive_board_counts) so every type's board+deck total stays a multiple
# of 3 while the deck itself never holds 3 of one type;
# layers = FLOOR of the pyramid height (the envelope may raise it, up to LevelConfig.MAX_LAYERS);
# layer_ratio (optional, default 0.5) = share each upper layer holds of the layer
# below (BoardPipeline.layer_targets), the envelope may raise it up to BoardEnvelope.RATIO_CAP;
# layer_counts (optional) = explicit cards per layer, kept while they fit the envelope;
# free_ratio[_min/_max] = wanted share of free cards
# at the start; complexity = informative 1..15 rating; seed = base seed.
const LEVELS := {
	1: {
		"board_types": ["cat", "wolf", "owl", "mouse", "gem", "heart"],
		"board_cards": 15,
		"layers": 2,
		"layer_ratio": 0.5,
		"free_ratio": 0.52,
		"free_ratio_min": 0.40,
		"free_ratio_max": 0.65,
		"complexity": 1.0,
		"seed": 1001,
	},
	2: {
		"board_types": ["cat", "wolf", "owl", "whale", "mouse", "gem"],
		"board_cards": 30,
		"layers": 2,
		"layer_ratio": 0.5,
		"free_ratio": 0.48,
		"free_ratio_min": 0.35,
		"free_ratio_max": 0.60,
		"complexity": 2.0,
		"seed": 2001,
	},
	3: {
		"board_types": ["cat", "wolf", "owl", "whale", "mouse", "frog", "boar"],
		"board_cards": 36,
		"layers": 3,
		"layer_ratio": 0.5,
		"free_ratio": 0.36,
		"free_ratio_min": 0.25,
		"free_ratio_max": 0.48,
		"complexity": 3.0,
		"seed": 3001,
	},
	4: {
		"board_types": ["cat", "wolf", "owl", "whale", "mouse", "frog", "boar", "duck"],
		"board_cards": 45,
		"layers": 3,
		"layer_ratio": 0.5,
		"free_ratio": 0.35,
		"free_ratio_min": 0.25,
		"free_ratio_max": 0.48,
		"complexity": 4.0,
		"seed": 4001,
	},
	5: {
		"board_types": ["cat", "wolf", "owl", "whale", "mouse", "frog", "boar", "duck", "leaf"],
		"board_cards": 60,
		"layers": 3,
		"layer_ratio": 0.5,
		"free_ratio": 0.33,
		"free_ratio_min": 0.22,
		"free_ratio_max": 0.46,
		"complexity": 5.0,
		"seed": 5012,
	},
	6: {
		"board_types": ["cat", "wolf", "owl", "whale", "mouse", "frog", "boar", "duck", "leaf"],
		"board_cards": 69,
		"layers": 3,
		"layer_ratio": 0.55,
		"free_ratio": 0.32,
		"free_ratio_min": 0.21,
		"free_ratio_max": 0.45,
		"complexity": 6.0,
		"seed": 6001,
	},
	7: {
		"board_types": ["cat", "wolf", "owl", "whale", "mouse", "frog", "boar", "duck", "leaf", "heart", "gem"],
		"board_cards": 84,
		"layers": 3,
		"layer_ratio": 0.55,
		"free_ratio": 0.31,
		"free_ratio_min": 0.20,
		"free_ratio_max": 0.44,
		"complexity": 7.0,
		"seed": 7001,
	},
	8: {
		"board_types": ["cat", "wolf", "owl", "whale", "mouse", "frog", "boar", "duck", "leaf", "heart", "gem"],
		"board_cards": 84,
		"layers": 4,
		"layer_ratio": 0.55,
		"free_ratio": 0.29,
		"free_ratio_min": 0.18,
		"free_ratio_max": 0.42,
		"complexity": 8.0,
		"seed": 8001,
	},
	9: {
		"board_types": ["cat", "wolf", "owl", "whale", "mouse", "frog", "boar", "duck", "leaf", "heart", "gem"],
		"board_cards": 129,
		"layers": 4,
		"layer_ratio": 0.5,
		"layer_counts": [60, 35, 21, 13],
		"free_ratio": 0.24,
		"free_ratio_min": 0.15,
		"free_ratio_max": 0.35,
		"complexity": 9.0,
		"seed": 9003,
	},
	10: {
		"board_types": ["cat", "wolf", "owl", "whale", "mouse", "frog", "boar", "duck", "leaf", "heart", "gem"],
		"board_cards": 135,
		"layers": 4,
		"layer_ratio": 0.5,
		"layer_counts": [60, 36, 24, 15],
		"free_ratio": 0.23,
		"free_ratio_min": 0.14,
		"free_ratio_max": 0.34,
		"complexity": 10.0,
		"seed": 10002,
	},
	11: {
		"board_types": ["cat", "wolf", "owl", "whale", "mouse", "frog", "boar", "duck", "leaf", "heart", "gem"],
		"board_cards": 147,
		"layers": 4,
		"layer_ratio": 0.5,
		"layer_counts": [60, 38, 29, 20],
		"free_ratio": 0.22,
		"free_ratio_min": 0.13,
		"free_ratio_max": 0.33,
		"complexity": 11.0,
		"seed": 11026,
	},
	12: {
		"board_types": ["cat", "wolf", "owl", "whale", "mouse", "frog", "boar", "duck", "leaf", "heart", "gem", "cat_mage"],
		"board_cards": 150,
		"layers": 4,
		"layer_ratio": 0.5,
		"free_ratio": 0.24,
		"free_ratio_min": 0.18,
		"free_ratio_max": 0.42,
		"complexity": 12.0,
		"seed": 12003,
	},
	13: {
		"board_types": ["cat", "wolf", "owl", "whale", "mouse", "frog", "boar", "duck", "leaf", "heart", "gem", "cat_mage", "rhino"],
		"board_cards": 159,
		"layers": 4,
		"layer_ratio": 0.5,
		"free_ratio": 0.23,
		"free_ratio_min": 0.17,
		"free_ratio_max": 0.41,
		"complexity": 13.0,
		"seed": 13001,
	},
	14: {
		"board_types": ["cat", "wolf", "owl", "whale", "mouse", "frog", "boar", "duck", "leaf", "heart", "gem", "cat_mage", "rhino", "sacer"],
		"board_cards": 165,
		"layers": 4,
		"layer_ratio": 0.5,
		"free_ratio": 0.22,
		"free_ratio_min": 0.16,
		"free_ratio_max": 0.40,
		"complexity": 14.0,
		"seed": 14002,
	},
	15: {
		"board_types": ["cat", "wolf", "owl", "whale", "mouse", "frog", "boar", "duck", "leaf", "heart", "gem", "cat_mage", "rhino", "sacer"],
		"board_cards": 171,
		"layers": 4,
		"layer_ratio": 0.5,
		"free_ratio": 0.21,
		"free_ratio_min": 0.16,
		"free_ratio_max": 0.40,
		"complexity": 15.0,
		"seed": 15002,
	},
}

static func max_level() -> int:
	return LEVELS.size()

# The config of Level `n` with its Board geometry derived from `envelope` (BoardEnvelope). Without
# one, the canonical landscape envelope (640x360) is used: the geometry every test/tool sees.
static func for_level(n: int, envelope: BoardEnvelope = null) -> LevelConfig:
	var params: Dictionary = LEVELS.get(int(n), {})
	if params.is_empty():
		return null
	var cfg := LevelConfig.create(params)
	cfg.apply_envelope(envelope if envelope != null else BoardEnvelope.canonical_landscape())
	return cfg
