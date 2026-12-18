extends RefCounted

# In-memory explicit-card Level used by the F5b UI smoke, capture and board-pick-order cases
# (no file under levels/). 4x3 filled grid (card_size 48): cats x3, wolves x3, owls x3, gems x3.
# Decks: A = [owl, owl], B = [owl] -> owls total 6 (multiple of 3). Mechanics: gust every 4 moves
# (re-veils 2 free cards) and invasion every 2 non-trio card plays, alternating Support Decks.

static func build() -> Dictionary:
	return {
		"id": "28",
		"seed": 28,
		"clearing_capacity": 7,
		"mechanics": {
			"gust": {"every": 4, "veil": 2},
			"invasion": {"every": 2},
		},
		"cards": [
			{"id": "cat1", "type": "cat", "x": 0.0, "y": 0.0, "layer": 0},
			{"id": "cat2", "type": "cat", "x": 48.0, "y": 0.0, "layer": 0},
			{"id": "cat3", "type": "cat", "x": 96.0, "y": 0.0, "layer": 0},
			{"id": "wolf1", "type": "wolf", "x": 144.0, "y": 0.0, "layer": 0},
			{"id": "wolf2", "type": "wolf", "x": 0.0, "y": 48.0, "layer": 0},
			{"id": "wolf3", "type": "wolf", "x": 48.0, "y": 48.0, "layer": 0},
			{"id": "owl1", "type": "owl", "x": 96.0, "y": 48.0, "layer": 0},
			{"id": "owl2", "type": "owl", "x": 144.0, "y": 48.0, "layer": 0},
			{"id": "owl3", "type": "owl", "x": 0.0, "y": 96.0, "layer": 0},
			{"id": "gem1", "type": "gem", "x": 48.0, "y": 96.0, "layer": 0},
			{"id": "gem2", "type": "gem", "x": 96.0, "y": 96.0, "layer": 0},
			{"id": "gem3", "type": "gem", "x": 144.0, "y": 96.0, "layer": 0},
		],
		"deck_a": ["owl", "owl"],
		"deck_b": ["owl"],
		"time_thresholds": {"three_stars": 60, "two_stars": 120},
		"rewards": [],
		"board_width": 192.0,
		"board_height": 144.0,
		"card_size": 48.0,
	}
