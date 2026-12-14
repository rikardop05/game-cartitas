class_name MoveResult
extends RefCounted

enum Reason {
	OK,
	NOT_PLAYING,
	CARD_NOT_FOUND,
	CARD_NOT_AVAILABLE,
	ZONE_OVERFLOW,
	ZONE_FULL,
	DECK_INVALID,
	DECK_EMPTY,
	NO_POWER,
	ZONE_EMPTY,
	NOT_IN_RESERVE,
	NOTHING_TO_UNDO,
	LOCKED,
}

const LEGACY_MESSAGES := {
	Reason.OK: "",
	Reason.NOT_PLAYING: "not_playing",
	Reason.CARD_NOT_FOUND: "card_not_found",
	Reason.CARD_NOT_AVAILABLE: "card_not_available",
	Reason.ZONE_OVERFLOW: "clearing_zone_full",
	Reason.ZONE_FULL: "zone_full",
	Reason.DECK_INVALID: "invalid_deck",
	Reason.DECK_EMPTY: "deck_empty",
	Reason.NO_POWER: "no_power",
	Reason.ZONE_EMPTY: "zone_empty",
	Reason.NOT_IN_RESERVE: "card_not_in_reserve",
	Reason.NOTHING_TO_UNDO: "nothing_to_undo",
	Reason.LOCKED: "locked",
}

var ok: bool = false
var reason: Reason = Reason.OK
var defeat: bool = false
var matched_ids: Array[String] = []
var status: int = 0
var zone_index: int = -1
# Phase S1: only a Refresh fills this (state BEFORE the redistribution, for the level screen
# animation): {"board_before": {id: {position, layer, type}}, "deck_a_before": int,
# "deck_b_before": int}. The after-state is simply the controller's own state.
var refresh: Dictionary = {}
# Veil: board cards revealed during this move (ids), for the flip animation.
var revealed_ids: Array[String] = []
# Joker chameleon effect: the Joker used in the match and the type it assumed (empty otherwise).
var joker_id: String = ""
var joker_as_type: String = ""
# Chains: ids unlocked by the trio closed this move, and {stone_card_id: new lock_trios_left}
# after this move (0 when the stone opened).
var unlocked_ids: Array[String] = []
var lock_counters: Dictionary = {}
# Hero Orders: events on this move ("order_completed"/"order_failed"), total completed so far and
# the active order after the move {type, trios, progress, within, moves_left} ({} when finished).
var order_events: Array[String] = []
var orders_completed: int = 0
var active_order: Dictionary = {}
# Gust (vendaval): fired this move, ids re-veiled, HUD counter after the move and next-move flag.
var gust_fired: bool = false
var gust_veiled_ids: Array[String] = []
var moves_until_gust: int = 0
var gust_next: bool = false
# Invasion: {id, type, position, layer, deck} of the invader this move ({} if none) and the deck
# that will be used if the next no-trio card play triggers ("a"/"b"/"").
var invasion: Dictionary = {}
var invasion_warning_deck: String = ""

func _init(p_ok: bool = false, p_reason: Reason = Reason.OK, p_status: int = 0, p_defeat: bool = false) -> void:
	ok = p_ok
	reason = p_reason
	status = p_status
	defeat = p_defeat

func message() -> String:
	return LEGACY_MESSAGES[reason]

func to_dict() -> Dictionary:
	var out := {
		"ok": ok,
		"message": message(),
		"defeat": defeat,
		"matched_ids": matched_ids,
		"status": status,
		"zone_index": zone_index,
	}
	# Refresh payload is kept out of other moves so the solver's hot path never allocates it.
	if not refresh.is_empty():
		out["refresh"] = refresh
	out["revealed_ids"] = revealed_ids
	out["joker_id"] = joker_id
	out["joker_as_type"] = joker_as_type
	out["unlocked_ids"] = unlocked_ids
	out["lock_counters"] = lock_counters
	out["order_events"] = order_events
	out["orders_completed"] = orders_completed
	out["active_order"] = active_order
	out["gust_fired"] = gust_fired
	out["gust_veiled_ids"] = gust_veiled_ids
	out["moves_until_gust"] = moves_until_gust
	out["gust_next"] = gust_next
	out["invasion"] = invasion
	out["invasion_warning_deck"] = invasion_warning_deck
	return out