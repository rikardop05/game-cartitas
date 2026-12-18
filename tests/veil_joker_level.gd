extends RefCounted

# In-memory explicit-card Level used by the F3b UI smoke and capture (no file under levels/).
# Board (card_size 48, 4x3 grid, one layer-1 cover over owl_buried):
#   gems x3, wolves x3 (one blind), owls x3 (one buried veiled + cover), cats x2 + joker.
# Counts: cats 2 (mod 2), joker 1 -> J - P = 0; every other type is a multiple of 3.

static func build() -> Dictionary:
	return {
		"id": "16",
		"clearing_capacity": 7,
		"cards": [
			{"id": "gem1", "type": "gem", "x": 0.0, "y": 0.0, "layer": 0},
			{"id": "cat1", "type": "cat", "x": 48.0, "y": 0.0, "layer": 0},
			{"id": "wolf_blind", "type": "wolf", "x": 96.0, "y": 0.0, "layer": 0, "veiled": true, "blind": true},
			{"id": "gem2", "type": "gem", "x": 144.0, "y": 0.0, "layer": 0},
			{"id": "owl_buried", "type": "owl", "x": 0.0, "y": 48.0, "layer": 0, "veiled": true, "blind": false},
			{"id": "cat2", "type": "cat", "x": 48.0, "y": 48.0, "layer": 0},
			{"id": "joker", "type": "joker", "x": 96.0, "y": 48.0, "layer": 0},
			{"id": "wolf2", "type": "wolf", "x": 144.0, "y": 48.0, "layer": 0},
			{"id": "gem3", "type": "gem", "x": 0.0, "y": 96.0, "layer": 0},
			{"id": "wolf3", "type": "wolf", "x": 48.0, "y": 96.0, "layer": 0},
			{"id": "owl_other", "type": "owl", "x": 96.0, "y": 96.0, "layer": 0},
			{"id": "owl_cover", "type": "owl", "x": 12.0, "y": 60.0, "layer": 1},
		],
		"deck_a": [],
		"deck_b": [],
		"time_thresholds": {"three_stars": 60, "two_stars": 120},
		"rewards": [],
		"board_width": 192.0,
		"board_height": 144.0,
		"card_size": 48.0,
	}
