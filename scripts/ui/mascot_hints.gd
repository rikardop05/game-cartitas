class_name MascotHints
extends RefCounted

# When and which hint the mascot gives (W4.3, docs/spec-tutorial.md §4). Pure logic, no nodes: the
# caller feeds it the play clock and the game state, and gets back a Localizer key or "". It replaces
# the old 10-14 s random timer, which spoke even while the player was busy.
#
# Rules (all measured on the PLAY clock, so pause / Help / Settings freeze them):
#  - Idle: after IDLE_SECONDS without a player action (tap, power, deck), once; the next idle hint needs
#    AFTER_HINT_IDLE_SECONDS of stillness counted from the previous hint.
#  - Error: a tap on a covered card (the first COVERED_LIMIT times ever, kept in progress.hints_seen) and a
#    tap on an empty deck (once per Level).
#  - Anti-spam, for both kinds together: at most one hint per MIN_GAP_SECONDS, MAX_PER_LEVEL per Level or
#    round, and none in the first OPENING_QUIET_SECONDS (the opening instruction owns that time).
#  - The caller blocks it while the tutorial, a pause, Help or Settings are on, and after the end.

const IDLE_SECONDS := 8.0
const AFTER_HINT_IDLE_SECONDS := 16.0
const MIN_GAP_SECONDS := 12.0
const MAX_PER_LEVEL := 6
const OPENING_QUIET_SECONDS := 3.0
const COVERED_LIMIT := 3
const COVERED_KEY := "covered_card"  # the progress.hints_seen counter

const KEY_COVERED := "hint_covered"
const KEY_DECK_EMPTY := "hint_deck_empty"
const KEY_PAIR := "mascot_tip_9"       # two of a kind in the Zone, the third is free: find it
const KEY_CLOG := "mascot_tip_7"       # the Zone is filling up
const KEY_DECKS := "mascot_tip_1"      # stuck: the Support Decks
const POWER_KEYS := {"hold": "mascot_tip_2", "undo": "mascot_tip_4", "refresh": "mascot_tip_5"}
const CLOG_ZONE_SIZE := 5

var hints_given := 0
var _last_hint_at := -1000.0
var _last_action_at := 0.0
var _last_was_idle := false
var _deck_empty_said := false
var _level_start := 0.0

# A fresh Level or Endless round.
func reset(now: float) -> void:
	hints_given = 0
	_last_hint_at = -1000.0
	_last_action_at = now
	_last_was_idle = false
	_deck_empty_said = false
	_level_start = now

# Any player action (accepted or refused tap, power, deck) restarts the stillness counter.
func note_action(now: float) -> void:
	_last_action_at = now
	_last_was_idle = false

# Idle hint: "" when it is not time. `state` is read by choose_idle; an empty result there means "use the
# generic tip bag", which the caller does, so this returns GENERIC_KEY then.
const GENERIC_KEY := "@bag"

func tick(now: float, state: Dictionary, blocked: bool) -> String:
	if blocked or not _allowed(now):
		return ""
	var reference := _last_hint_at if _last_was_idle and _last_hint_at > _last_action_at else _last_action_at
	var need := AFTER_HINT_IDLE_SECONDS if _last_was_idle else IDLE_SECONDS
	if now - reference < need:
		return ""
	var key := choose_idle(state)
	if key == "":
		key = GENERIC_KEY
	_commit(now, true)
	return key

# Error hint. `kind`: "covered" or "deck_empty". `seen` is progress.hints_seen (updated in place for the
# persisted counter). Returns the key or "".
func on_error(kind: String, now: float, seen: Dictionary, blocked: bool) -> String:
	if blocked:
		return ""
	match kind:
		"covered":
			if int(seen.get(COVERED_KEY, 0)) >= COVERED_LIMIT or not _allowed(now):
				return ""
			seen[COVERED_KEY] = int(seen.get(COVERED_KEY, 0)) + 1
			_commit(now, false)
			return KEY_COVERED
		"deck_empty":
			if _deck_empty_said or not _allowed(now):
				return ""
			_deck_empty_said = true
			_commit(now, false)
			return KEY_DECK_EMPTY
	return ""

func _allowed(now: float) -> bool:
	return hints_given < MAX_PER_LEVEL \
		and now - _level_start >= OPENING_QUIET_SECONDS \
		and now - _last_hint_at >= MIN_GAP_SECONDS

func _commit(now: float, idle: bool) -> void:
	hints_given += 1
	_last_hint_at = now
	_last_was_idle = idle

# The hint that fits the board, in the spec's order; "" = nothing specific (the generic bag).
# state: zone_size, pair_third_free (bool), trio_reachable (bool), deck_cards (int), powers
# ({"hold": n, "undo": n, "refresh": n}).
static func choose_idle(state: Dictionary) -> String:
	if bool(state.get("pair_third_free", false)):
		return KEY_PAIR
	if int(state.get("zone_size", 0)) >= CLOG_ZONE_SIZE:
		return KEY_CLOG
	if not bool(state.get("trio_reachable", true)):
		if int(state.get("deck_cards", 0)) > 0:
			return KEY_DECKS
		var powers: Dictionary = state.get("powers", {})
		for power in ["refresh", "hold", "undo"]:
			if int(powers.get(power, 0)) > 0:
				return str(POWER_KEYS[power])
	return ""
