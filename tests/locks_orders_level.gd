extends RefCounted

# In-memory explicit-card Level used by the F4b UI smoke and capture (no file under levels/).
# 6x3 grid (card_size 48): cats x6 (cat6 vine-locked), wolves x3, owls x3, gems x3 (gem3
# stone-locked at 2 trios), mice x3. Orders: cat x2, any_hero x1 within 6, mouse x1 within 1.
# Counts are all multiples of 3, so the level passes LevelValidator.

static func build() -> Dictionary:
	return {
		"id": "23",
		"clearing_capacity": 7,
		"mechanics": {
			"locks": {"vine": 1, "stone": [{"count": 1, "trios": 2}]},
			"orders": [
				{"type": "cat", "trios": 2, "within": 0},
				{"type": "any_hero", "trios": 1, "within": 6},
				{"type": "mouse", "trios": 1, "within": 1},
			],
		},
		"cards": [
			{"id": "cat1", "type": "cat", "x": 0.0, "y": 0.0, "layer": 0},
			{"id": "cat2", "type": "cat", "x": 48.0, "y": 0.0, "layer": 0},
			{"id": "cat3", "type": "cat", "x": 96.0, "y": 0.0, "layer": 0},
			{"id": "cat4", "type": "cat", "x": 144.0, "y": 0.0, "layer": 0},
			{"id": "cat5", "type": "cat", "x": 192.0, "y": 0.0, "layer": 0},
			{"id": "cat6", "type": "cat", "x": 240.0, "y": 0.0, "layer": 0, "lock_kind": "vine"},
			{"id": "wolf1", "type": "wolf", "x": 0.0, "y": 48.0, "layer": 0},
			{"id": "wolf2", "type": "wolf", "x": 48.0, "y": 48.0, "layer": 0},
			{"id": "wolf3", "type": "wolf", "x": 96.0, "y": 48.0, "layer": 0},
			{"id": "owl1", "type": "owl", "x": 144.0, "y": 48.0, "layer": 0},
			{"id": "owl2", "type": "owl", "x": 192.0, "y": 48.0, "layer": 0},
			{"id": "owl3", "type": "owl", "x": 240.0, "y": 48.0, "layer": 0},
			{"id": "gem1", "type": "gem", "x": 0.0, "y": 96.0, "layer": 0},
			{"id": "gem2", "type": "gem", "x": 48.0, "y": 96.0, "layer": 0},
			{"id": "gem3", "type": "gem", "x": 96.0, "y": 96.0, "layer": 0, "lock_kind": "stone", "lock_trios_left": 2},
			{"id": "mouse1", "type": "mouse", "x": 144.0, "y": 96.0, "layer": 0},
			{"id": "mouse2", "type": "mouse", "x": 192.0, "y": 96.0, "layer": 0},
			{"id": "mouse3", "type": "mouse", "x": 240.0, "y": 96.0, "layer": 0},
		],
		"deck_a": [],
		"deck_b": [],
		"time_thresholds": {"three_stars": 60, "two_stars": 120},
		"rewards": [],
		"board_width": 288.0,
		"board_height": 144.0,
		"card_size": 48.0,
	}
