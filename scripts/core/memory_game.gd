class_name MemoryGame
extends RefCounted

# Modo Memoria (docs/spec-levels-16-30-memory.md §5): pure pair-matching domain.
# No nodes, no autoloads, no wall clock: the UI reads the state and sends taps,
# and every random choice comes from the seed handed to _init.
#
# A "tentativa" (attempt) is one pair of taps: the second card of a turn
# (whether it matches or not) increments `attempts`. The first tap of a turn
# does not, and ignored taps never do.

enum CardState { DOWN, UP, MATCHED }

const JOKER_TYPE := "joker"
const MATCH_POINTS := 100
const MISS_PENALTY := 10
const MAX_MULTIPLIER := 5

# Five tables from §5.1, index 0 = Mesa 1.
#   portrait  -> Vector2i(columns, rows) in portrait
#   landscape -> Vector2i(columns, rows) in landscape
#   pairs     -> number of matching pairs (2 cards each)
#   jokers    -> number of wild joker cards (joker + any card closes that card's pair;
#                two jokers close each other and request a peek)
const TABLES := [
	{"portrait": Vector2i(3, 4), "landscape": Vector2i(4, 3), "pairs": 6, "jokers": 0},
	{"portrait": Vector2i(4, 4), "landscape": Vector2i(4, 4), "pairs": 8, "jokers": 0},
	{"portrait": Vector2i(4, 5), "landscape": Vector2i(5, 4), "pairs": 10, "jokers": 0},
	{"portrait": Vector2i(4, 6), "landscape": Vector2i(6, 4), "pairs": 12, "jokers": 0},
	{"portrait": Vector2i(5, 6), "landscape": Vector2i(6, 5), "pairs": 14, "jokers": 2},
]

# Current score (starts at 0, never below 0).
var score: int = 0
# Number of completed turns (each pair of taps, match or mismatch).
var attempts: int = 0
# Score multiplier of the current combo, x1..x5. A miss zeroes the chain, so
# this returns to x1 for the next pair.
var combo_multiplier: int = 1
# Highest multiplier reached in this game (0 before the first match, capped at x5).
var max_combo: int = 0
# Consecutive misses; resets on any match (used by the hero's bad_choice reaction).
var misses_in_a_row: int = 0
# Set to true when two jokers match. The UI plays the 1 s peek and calls consume_peek().
var peek_requested: bool = false

var _table: int = 1
var _types: Array[String] = []
var _states: Array[int] = []
var _matched_count: int = 0
var _first_up: int = -1
var _pending: Array[int] = []
var _combo_streak: int = 0

# Caller contract: card_types holds at least `pairs` distinct card types (the 14 types with art).
# Same seed -> same pair selection and same grid placement.
func _init(table: int, seed_value: int, card_types: Array[String]) -> void:
	_table = clampi(table, 1, TABLES.size())
	var def: Dictionary = TABLES[_table - 1]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pool: Array[String] = card_types.duplicate()
	_shuffle_strings(pool, rng)
	var pairs := mini(int(def["pairs"]), pool.size())
	var deck: Array[String] = []
	for i in pairs:
		deck.append(pool[i])
		deck.append(pool[i])
	for i in int(def["jokers"]):
		deck.append(JOKER_TYPE)
	_shuffle_strings(deck, rng)
	_types = deck
	_states.resize(deck.size())
	for i in deck.size():
		_states[i] = CardState.DOWN

func card_count() -> int:
	return _types.size()

func card_type(index: int) -> String:
	if index < 0 or index >= _types.size():
		return ""
	return _types[index]

func card_state(index: int) -> int:
	if index < 0 or index >= _states.size():
		return -1
	return _states[index]

func is_finished() -> bool:
	return not _types.is_empty() and _matched_count == _types.size()

# Table number this game was built for (1..5).
func table_number() -> int:
	return _table

# Turns the two pending mismatch cards back DOWN. Called by the UI after 0,8 s,
# or by flip() itself when a third tap arrives during the pending window.
# Returns true when there was a pending pair to resolve.
func resolve_pending() -> bool:
	if _pending.is_empty():
		return false
	for idx in _pending:
		if _states[idx] == CardState.UP:
			_states[idx] = CardState.DOWN
	_pending.clear()
	return true

# Returns true once if a peek was requested, clearing the flag.
func consume_peek() -> bool:
	var requested := peek_requested
	peek_requested = false
	return requested

# Tap on card `index`. Returns {"event", "indices", "points", "auto_matched"} where event is
# one of "first", "match", "mismatch", "joker_match", "joker_pair", "ignored", points is the
# score delta applied by this call and auto_matched lists any lone jokers closed for free
# after the match (empty list when none). When a third tap resolves a pending mismatch,
# "resolved" carries the two indices that were flipped back.
func flip(index: int) -> Dictionary:
	if index < 0 or index >= _types.size():
		return _result("ignored", [index], 0)
	if not _pending.is_empty():
		var resolved: Array[int] = _pending.duplicate()
		resolve_pending()
		var after_pending := _open_or_resolve(index)
		after_pending["resolved"] = resolved
		return after_pending
	return _open_or_resolve(index)

func _open_or_resolve(index: int) -> Dictionary:
	if _states[index] != CardState.DOWN:
		return _result("ignored", [index], 0)
	if _first_up < 0:
		_states[index] = CardState.UP
		_first_up = index
		return _result("first", [index], 0)
	var first := _first_up
	_first_up = -1
	var first_type := _types[first]
	var second_type := _types[index]
	_states[index] = CardState.UP
	attempts += 1
	if first_type == JOKER_TYPE and second_type == JOKER_TYPE:
		peek_requested = true
		return _apply_match([first, index], "joker_pair")
	if first_type == JOKER_TYPE or second_type == JOKER_TYPE:
		var other_index := index if first_type == JOKER_TYPE else first
		var other_type := _types[other_index]
		var indices: Array[int] = [first, index]
		var partner := _find_other_unmatched(other_type, other_index)
		if partner >= 0:
			indices.append(partner)
		return _apply_match(indices, "joker_match")
	if first_type == second_type:
		return _apply_match([first, index], "match")
	# Mismatch: both stay UP until resolve_pending() (or a third tap).
	_combo_streak = 0
	combo_multiplier = 1
	misses_in_a_row += 1
	_pending = [first, index]
	var before := score
	score = maxi(0, score - MISS_PENALTY)
	return _result("mismatch", [first, index], score - before)

func _apply_match(indices: Array[int], event: String) -> Dictionary:
	for idx in indices:
		if _states[idx] != CardState.MATCHED:
			_states[idx] = CardState.MATCHED
			_matched_count += 1
	_combo_streak += 1
	combo_multiplier = clampi(_combo_streak, 1, MAX_MULTIPLIER)
	max_combo = maxi(max_combo, combo_multiplier)
	misses_in_a_row = 0
	var points := MATCH_POINTS * combo_multiplier
	score += points
	var auto_matched := _auto_match_lone_jokers()
	var result := _result(event, indices, points)
	result["auto_matched"] = auto_matched
	return result

# A joker left as the only non-MATCHED card(s) after a match has nothing to pair with:
# close it for free (no extra points, no peek) so the table can always finish.
func _auto_match_lone_jokers() -> Array[int]:
	var unmatched: Array[int] = []
	for i in _types.size():
		if _states[i] != CardState.MATCHED:
			unmatched.append(i)
	if unmatched.is_empty():
		return []
	var auto_matched: Array[int] = []
	for idx in unmatched:
		if _types[idx] != JOKER_TYPE:
			return []
	for idx in unmatched:
		_states[idx] = CardState.MATCHED
		_matched_count += 1
		auto_matched.append(idx)
	return auto_matched

func _find_other_unmatched(card_type: String, exclude_index: int) -> int:
	for i in _types.size():
		if i != exclude_index and _types[i] == card_type and _states[i] != CardState.MATCHED:
			return i
	return -1

static func _result(event: String, indices: Array, points: int) -> Dictionary:
	return {"event": event, "indices": indices, "points": points, "auto_matched": []}

static func table_definition(table: int) -> Dictionary:
	if table < 1 or table > TABLES.size():
		return {}
	return TABLES[table - 1]

static func grid_size(table: int, landscape: bool) -> Vector2i:
	var def := table_definition(table)
	if def.is_empty():
		return Vector2i.ZERO
	var grid: Vector2i = def["landscape"] if landscape else def["portrait"]
	return grid

static func _shuffle_strings(items: Array[String], rng: RandomNumberGenerator) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: String = items[i]
		items[i] = items[j]
		items[j] = tmp
