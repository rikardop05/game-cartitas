class_name ComboTracker
extends RefCounted

# W4.4 (docs/spec-combos-results.md §2): the combo of a Level by speed. A trio made within
# COMBO_WINDOW_S of the previous one raises the combo; a slower one starts again at x1. The score
# multiplier follows the level up to MAX_MULTIPLIER, while the real sequence keeps counting for
# the "best combo" statistic.
#
# Pure logic, no nodes. The clock is the caller's GAME time (the Level's play clock), never the wall
# clock, so a pause, Help, Settings or the background freeze the window and the tests are exact.
# Powers (Undo, Hold, Refresh) do not touch it: only time breaks a combo.

const COMBO_WINDOW_S := 7.0
const MAX_MULTIPLIER := 5

# Best sequence reached in this Level (the statistic the result screen shows).
var best_level := 0
# Trios made at combo level 2 or more.
var combo_count := 0

var _level := 0
var _last_match_s := -INF

# One trio at `now_s` (game seconds). Returns the combo level it belongs to (1 = a single trio).
func register_match(now_s: float) -> int:
	if _level > 0 and now_s - _last_match_s <= COMBO_WINDOW_S:
		_level += 1
	else:
		_level = 1
	_last_match_s = now_s
	best_level = maxi(best_level, _level)
	if _level >= 2:
		combo_count += 1
	return _level

# The level that is still alive at `now_s`: 0 once the window has passed without a new trio.
func level_at(now_s: float) -> int:
	if _level > 0 and now_s - _last_match_s <= COMBO_WINDOW_S:
		return _level
	return 0

# Score multiplier of the combo in progress (x1 when there is none), capped at x5.
func multiplier() -> int:
	return clampi(_level, 1, MAX_MULTIPLIER)

# Multiplier of a given level (what the trio just registered is worth).
static func multiplier_for(level: int) -> int:
	return clampi(level, 1, MAX_MULTIPLIER)

func reset() -> void:
	_level = 0
	_last_match_s = -INF
	best_level = 0
	combo_count = 0
