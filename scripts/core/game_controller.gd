class_name GameController
extends RefCounted

const MoveResultType = preload("res://scripts/core/move_result.gd")
const LevelSnapshotType = preload("res://scripts/core/level_snapshot.gd")
const MoveResult = MoveResultType

enum Status { READY, PLAYING, PAUSED, WON, LOST }
enum LossReason { NONE, ZONE_FULL, TIMEOUT }

const HOLD_COUNT := 3

var status: int = Status.READY
var level_id: String = ""
var clearing_capacity: int = 7

var board: BoardManager
var zone: ClearingZoneManager
var deck_a: DeckManager
var deck_b: DeckManager
var reserve: Array[Card] = []
var powers: PowerManager
var timer: TimerManager
var rng: RandomNumberGenerator

var time_thresholds: Dictionary = {}
var time_limit: float = 0.0
var rewards: Array = []
var stars: int = 0
var loss_reason: int = LossReason.NONE
var action_history: Array = []

# Geometry the Board was generated with (the Board Envelope's result). Kept so a snapshot can carry
# it: restoring a Level never regenerates the Board, it re-places the saved cards.
var board_width: float = 0.0
var board_height: float = 0.0
var card_size: float = 0.0
var generation_metrics: Dictionary = {}

var _mechanics: LevelMechanics = LevelMechanics.new()
var _veiled_count: int = 0
var _has_locks: bool = false
var _orders: HeroOrders = HeroOrders.new()
var _has_orders: bool = false

var _id_counter: int = 0

func _init() -> void:
	rng = RandomNumberGenerator.new()
	rng.randomize()
	timer = TimerManager.new()
	powers = PowerManager.new()

func get_mechanics() -> LevelMechanics:
	return _mechanics

func get_active_order() -> Dictionary:
	return _orders.active_order() if _has_orders else {}

func get_orders_completed() -> int:
	return _orders.completed_count() if _has_orders else 0

func set_seed(seed_value: int) -> void:
	rng.seed = seed_value

func start_level(level_data: Dictionary, inventory: Dictionary = {}) -> void:
	level_id = str(level_data.get("id", ""))
	clearing_capacity = int(level_data.get("clearing_capacity", 7))
	time_thresholds = (level_data.get("time_thresholds", {})).duplicate()
	time_limit = float(level_data.get("time_limit", 0.0))
	rewards = (level_data.get("rewards", [])).duplicate()
	board_width = float(level_data.get("board_width", 0.0))
	board_height = float(level_data.get("board_height", 0.0))
	card_size = float(level_data.get("card_size", 0.0))
	generation_metrics = (level_data.get("generation_metrics", {})).duplicate(true)
	var raw_mechanics = level_data.get("mechanics", {})
	_mechanics = LevelMechanics.from_dict(raw_mechanics) if raw_mechanics is Dictionary else LevelMechanics.new()
	_has_orders = _mechanics.has_orders()
	_orders = HeroOrders.new(_mechanics.orders if _has_orders else [])

	var board_cards: Array[Card] = []
	_veiled_count = 0
	_has_locks = false
	for cdata in level_data.get("cards", []):
		var c := Card.new(
			str(cdata.get("id", "")),
			str(cdata.get("type", "")),
			Vector2(float(cdata.get("x", 0)), float(cdata.get("y", 0))),
			int(cdata.get("layer", 0))
		)
		c.source = Card.Source.BOARD
		c.location = Card.Location.BOARD
		c.veiled = bool(cdata.get("veiled", false))
		c.blind = bool(cdata.get("blind", false))
		if c.blind:
			c.veiled = true
		if c.veiled:
			_veiled_count += 1
		c.lock_kind = str(cdata.get("lock_kind", ""))
		c.lock_trios_left = int(cdata.get("lock_trios_left", 0))
		if not LockRules.is_lock_kind(c.lock_kind):
			c.lock_kind = ""
			c.lock_trios_left = 0
		elif c.lock_kind == LockRules.STONE and c.lock_trios_left <= 0:
			c.lock_kind = ""
			c.lock_trios_left = 0
		elif c.lock_kind == LockRules.VINE:
			c.lock_trios_left = 0
		if c.lock_kind != "":
			_has_locks = true
		board_cards.append(c)
	board = BoardManager.new(board_cards)
	board.recalculate_availability()
	_reveal_free_veils()

	zone = ClearingZoneManager.new(clearing_capacity)
	deck_a = DeckManager.new(level_data.get("deck_a", []))
	deck_b = DeckManager.new(level_data.get("deck_b", []))
	reserve.clear()
	powers = PowerManager.new(inventory)
	stars = 0
	loss_reason = LossReason.NONE
	action_history.clear()

	status = Status.PLAYING
	timer.start()

func select_card(card_id: String) -> Dictionary:
	return select_card_typed(card_id).to_dict()

func select_card_typed(card_id: String) -> MoveResultType:
	if status != Status.PLAYING:
		return _make_result(false, MoveResult.Reason.NOT_PLAYING)
	var card: Card = board.get_card(card_id)
	if card == null or card.is_removed():
		return _make_result(false, MoveResult.Reason.CARD_NOT_FOUND)
	if card.state != Card.State.AVAILABLE:
		return _make_result(false, MoveResult.Reason.CARD_NOT_AVAILABLE)
	if card.is_locked():
		# A locked tap costs nothing: no move, no history entry, no power.
		return _make_result(false, MoveResult.Reason.LOCKED)
	if _would_overflow(card.type):
		_lose()
		return _make_result(false, MoveResult.Reason.ZONE_OVERFLOW, true)
	_record_action({"type": "SELECT_CARD", "card_id": card_id})
	var revealed = null
	# A blind (or otherwise veiled) card reveals its type when it enters the Clearing Zone.
	if card.veiled:
		card.veiled = false
		card.blind = false
		_veiled_count = maxi(0, _veiled_count - 1)
		var revealed_list: Array[String] = [card.id]
		revealed = revealed_list
	var zone_index: int = zone.add(card)
	return _resolve_and_check(card.type, zone_index, card, revealed)

func use_deck(deck_id: String) -> Dictionary:
	return use_deck_typed(deck_id).to_dict()

func use_deck_typed(deck_id: String) -> MoveResultType:
	if status != Status.PLAYING:
		return _make_result(false, MoveResult.Reason.NOT_PLAYING)
	var deck: DeckManager = _get_deck(deck_id)
	if deck == null:
		return _make_result(false, MoveResult.Reason.DECK_INVALID)
	if deck.is_empty():
		return _make_result(false, MoveResult.Reason.DECK_EMPTY)
	var card_type: String = deck.current_type()
	if _would_overflow(card_type):
		_lose()
		return _make_result(false, MoveResult.Reason.ZONE_OVERFLOW, true)
	var drawn: String = deck.draw_type()
	var card := Card.new(_unique_id(), drawn)
	card.source = Card.Source.DECK_A if deck_id == "a" else Card.Source.DECK_B
	card.location = Card.Location.CLEARING_ZONE
	card.state = Card.State.SELECTED
	_record_action({"type": "SELECT_DECK_CARD", "deck": deck_id})
	var zone_index: int = zone.add(card)
	return _resolve_and_check(drawn, zone_index)

func use_hold() -> Dictionary:
	return use_hold_typed().to_dict()

func use_hold_typed() -> MoveResultType:
	if status != Status.PLAYING:
		return _make_result(false, MoveResult.Reason.NOT_PLAYING)
	if not powers.has("hold"):
		return _make_result(false, MoveResult.Reason.NO_POWER)
	if zone.size() == 0:
		return _make_result(false, MoveResult.Reason.ZONE_EMPTY)
	powers.consume("hold")
	_record_action({"type": "USE_HOLD"})
	var taken: Array[Card] = zone.take_first(HOLD_COUNT)
	for card in taken:
		card.location = Card.Location.RESERVE
		reserve.append(card)
	# Decision I-8: powers are not card plays and do not tick Hero Orders.
	return _make_result(true)

func return_from_reserve(card_id: String) -> Dictionary:
	return return_from_reserve_typed(card_id).to_dict()

func return_from_reserve_typed(card_id: String) -> MoveResultType:
	if status != Status.PLAYING:
		return _make_result(false, MoveResult.Reason.NOT_PLAYING)
	var idx := -1
	for i in reserve.size():
		if reserve[i].id == card_id:
			idx = i
			break
	if idx == -1:
		return _make_result(false, MoveResult.Reason.NOT_IN_RESERVE)
	var card: Card = reserve[idx]
	if _would_overflow(card.type):
		return _make_result(false, MoveResult.Reason.ZONE_FULL)
	reserve.remove_at(idx)
	_record_action({"type": "RETURN_FROM_RESERVE", "card_id": card_id})
	var revealed = null
	if card.veiled:
		card.veiled = false
		card.blind = false
		_veiled_count = maxi(0, _veiled_count - 1)
		var revealed_list: Array[String] = [card.id]
		revealed = revealed_list
	var zone_index: int = zone.add(card)
	return _resolve_and_check(card.type, zone_index, null, revealed)

func use_undo() -> Dictionary:
	return use_undo_typed().to_dict()

func use_undo_typed() -> MoveResultType:
	if status != Status.PLAYING:
		return _make_result(false, MoveResult.Reason.NOT_PLAYING)
	if not powers.has("undo"):
		return _make_result(false, MoveResult.Reason.NO_POWER)
	if zone.size() == 0:
		return _make_result(false, MoveResult.Reason.NOTHING_TO_UNDO)
	powers.consume("undo")
	_record_action({"type": "USE_UNDO"})
	var card: Card = zone.remove_most_recent()
	var revealed: Array[String] = []
	if card.source == Card.Source.BOARD:
		card.location = Card.Location.BOARD
		card.state = Card.State.HIDDEN
		board.recalculate_availability()
	else:
		if card.source == Card.Source.DECK_A:
			deck_a.return_type(card.type)
		else:
			deck_b.return_type(card.type)
		card.state = Card.State.REMOVED
	if _veiled_count > 0:
		revealed.append_array(_reveal_free_veils())
	_check_end()
	var result := _make_result(true)
	for id in revealed:
		result.revealed_ids.append(id)
	return result

func use_refresh() -> Dictionary:
	return use_refresh_typed().to_dict()

# How use_refresh() rearranges the board. The level screen uses REFRESH_REDISTRIBUTE (Phase S1:
# cards really leave their place, change layer and type, and the Support Decks are refilled from
# the same pool). REFRESH_POSITION_SHUFFLE is the pre-S1 behaviour, kept ONLY for
# SolvabilityChecker: the level generator was validated against that simulation, so switching it
# would rewrite every generated board (all probe_determinism hashes). It is also the more
# conservative model - a redistribution can bring new types/layers, which the old simulation
# never assumes - so keeping it there never lets an unsolvable board through by optimism.
const REFRESH_REDISTRIBUTE := "redistribute"
const REFRESH_POSITION_SHUFFLE := "position_shuffle"
var refresh_rule := REFRESH_REDISTRIBUTE

func use_refresh_typed() -> MoveResultType:
	if status != Status.PLAYING:
		return _make_result(false, MoveResult.Reason.NOT_PLAYING)
	if not powers.has("refresh"):
		return _make_result(false, MoveResult.Reason.NO_POWER)
	powers.consume("refresh")
	_record_action({"type": "USE_REFRESH"})
	if refresh_rule == REFRESH_POSITION_SHUFFLE:
		board.shuffle_positions(rng)
		deck_a.shuffle_remaining(rng)
		deck_b.shuffle_remaining(rng)
		board.recalculate_availability()
		var revealed: Array[String] = []
		if _veiled_count > 0:
			revealed = _reveal_free_veils()
		var shuffle_result := _make_result(true)
		for id in revealed:
			shuffle_result.revealed_ids.append(id)
		return shuffle_result
	var before := _refresh_payload()
	board.redistribute(rng, deck_a, deck_b, _refresh_is_playable)
	board.recalculate_availability()
	var revealed: Array[String] = []
	if _veiled_count > 0:
		revealed = _reveal_free_veils()
	var result := _make_result(true)
	result.refresh = before
	for id in revealed:
		result.revealed_ids.append(id)
	return result

# State BEFORE the redistribution, for the animation: every active board card with its old slot
# and type, plus the two deck counts.
func _refresh_payload() -> Dictionary:
	var board_before := {}
	for c in board.cards:
		if c.location != Card.Location.BOARD or c.is_removed():
			continue
		board_before[c.id] = {
			"position": c.position, "layer": c.layer, "type": c.type,
			"veiled": c.veiled, "blind": c.blind,
			"lock_kind": c.lock_kind, "lock_trios_left": c.lock_trios_left,
		}
	return {
		"board_before": board_before,
		"deck_a_before": deck_a.remaining_count(),
		"deck_b_before": deck_b.remaining_count(),
	}

# Cheap "the player is not stuck" test used to pick between redistribution candidates: at least
# one card must be playable and some type must have three copies among the cards the player can
# still reach (available board cards, both deck remainders, the Reserve and the zone).
func _refresh_is_playable() -> bool:
	var reachable := {}
	var available := 0
	for c in board.cards:
		if c.location != Card.Location.BOARD or c.is_removed():
			continue
		if c.state != Card.State.AVAILABLE:
			continue
		available += 1
		reachable[c.type] = int(reachable.get(c.type, 0)) + 1
	if available == 0:
		return false
	for t in deck_a.card_types.slice(deck_a.current_index):
		reachable[str(t)] = int(reachable.get(str(t), 0)) + 1
	for t in deck_b.card_types.slice(deck_b.current_index):
		reachable[str(t)] = int(reachable.get(str(t), 0)) + 1
	for c in reserve:
		reachable[c.type] = int(reachable.get(c.type, 0)) + 1
	for c in zone.cards:
		reachable[c.type] = int(reachable.get(c.type, 0)) + 1
	for t in reachable:
		if int(reachable[t]) >= 3:
			return true
	return false

func check_victory() -> bool:
	return board.remaining_count() == 0 \
		and deck_a.is_empty() \
		and deck_b.is_empty() \
		and zone.size() == 0 \
		and reserve.size() == 0

func check_defeat() -> bool:
	return status == Status.LOST

func check_timeout() -> void:
	if status == Status.PLAYING and time_limit > 0.0 and timer.elapsed_seconds() > time_limit:
		_lose(LossReason.TIMEOUT)

func time_remaining() -> float:
	if time_limit <= 0.0:
		return INF
	return maxf(0.0, time_limit - timer.elapsed_seconds())

# Whole seconds, matching the MM:SS clock the player sees: 01:00 still earns
# the 60 s threshold.
func calculate_stars(elapsed: float) -> int:
	var three: float = float(time_thresholds.get("three_stars", INF))
	var two: float = float(time_thresholds.get("two_stars", INF))
	var seconds := floorf(elapsed)
	if _has_orders:
		# Decision D-O1/I-6: each completed Hero Order is a 10 s bonus inside the star clock,
		# never below zero; it does not touch the inventory or the save.
		seconds = floorf(maxf(0.0, elapsed - 10.0 * float(_orders.completed_count())))
	if seconds <= three:
		return 3
	if seconds <= two:
		return 2
	return 1

func pause() -> void:
	if status == Status.PLAYING:
		status = Status.PAUSED
		timer.pause()

func resume() -> void:
	if status == Status.PAUSED:
		status = Status.PLAYING
		timer.resume()

func get_game_state() -> Dictionary:
	var available: Array = []
	var hidden: Array = []
	for c in board.cards:
		if c.is_removed() or c.location != Card.Location.BOARD:
			continue
		if c.state == Card.State.AVAILABLE:
			available.append(c.id)
		elif c.state == Card.State.HIDDEN:
			hidden.append(c.id)
	var zone_ids: Array = []
	for c in zone.cards:
		zone_ids.append(c.id)
	var reserve_ids: Array = []
	for c in reserve:
		reserve_ids.append(c.id)
	var veiled_ids: Array = []
	var blind_ids: Array = []
	var board_veil := {}
	var locked_ids: Array = []
	var board_locks := {}
	for c in board.cards:
		if c.is_removed() or c.location != Card.Location.BOARD:
			continue
		board_veil[c.id] = {"veiled": c.veiled, "blind": c.blind}
		if c.veiled:
			veiled_ids.append(c.id)
		if c.blind:
			blind_ids.append(c.id)
		board_locks[c.id] = {"kind": c.lock_kind, "trios_left": c.lock_trios_left}
		if c.is_locked():
			locked_ids.append(c.id)
	# NOTE: card types of veiled cards are still present in the domain state; the UI is responsible
	# for not showing a veiled card's face/type. The domain keeps the real type for game rules.
	return {
		"status": status,
		"level_id": level_id,
		"available_cards": available,
		"hidden_cards": hidden,
		"clearing_zone": zone_ids,
		"reserve": reserve_ids,
		"veiled_cards": veiled_ids,
		"blind_cards": blind_ids,
		"board_veil": board_veil,
		"locked_cards": locked_ids,
		"board_locks": board_locks,
		"active_order": get_active_order(),
		"orders_completed": get_orders_completed(),
		"deck_a": {"current": deck_a.current_type(), "remaining": deck_a.remaining_count()},
		"deck_b": {"current": deck_b.current_type(), "remaining": deck_b.remaining_count()},
		"powers": powers.counts.duplicate(),
		"elapsed_time": timer.elapsed_seconds(),
		"time_limit": time_limit,
		"time_remaining": maxf(0.0, time_limit - timer.elapsed_seconds()) if time_limit > 0.0 else INF,
		"stars": stars,
		"legal_actions": get_legal_actions(),
	}

func snapshot() -> LevelSnapshotType:
	var snap := LevelSnapshotType.new()
	snap.status = status
	snap.level_id = level_id
	snap.board_cards = _active_board_cards()
	snap.clearing_capacity = clearing_capacity
	snap.zone_cards = zone.cards.duplicate()
	snap.reserve_cards = reserve.duplicate()
	snap.deck_a_type = deck_a.current_type()
	snap.deck_a_remaining = deck_a.remaining_count()
	snap.deck_b_type = deck_b.current_type()
	snap.deck_b_remaining = deck_b.remaining_count()
	snap.power_counts = powers.counts.duplicate()
	snap.elapsed_seconds = timer.elapsed_seconds()
	snap.time_limit = time_limit
	snap.time_remaining = time_remaining()
	snap.stars = stars
	snap.current_stars = calculate_stars(timer.elapsed_seconds())
	snap.legal_actions = get_legal_actions()
	snap.board_width = board_width
	snap.board_height = board_height
	snap.card_size = card_size
	snap.generation_metrics = generation_metrics.duplicate(true)
	snap.active_order = get_active_order()
	snap.orders_completed = get_orders_completed()
	# Veil/lock flags are also present on the Card objects; these dictionaries make them explicit per card.
	for c in _active_board_cards():
		snap.board_veil[c.id] = {"veiled": c.veiled, "blind": c.blind}
		snap.board_locks[c.id] = {"kind": c.lock_kind, "trios_left": c.lock_trios_left}
	return snap

func _active_board_cards() -> Array[Card]:
	var out: Array[Card] = []
	for c in board.cards:
		if c.location == Card.Location.BOARD and not c.is_removed():
			out.append(c)
	return out

func get_legal_actions() -> Array:
	var actions: Array = []
	if status != Status.PLAYING:
		return actions
	if not zone.is_full():
		for c in board.cards:
			if c.state == Card.State.AVAILABLE and c.location == Card.Location.BOARD and not c.is_removed() and not c.is_locked():
				actions.append({"action": "select_card", "card_id": c.id})
		if not deck_a.is_empty():
			actions.append({"action": "use_deck", "deck": "a"})
		if not deck_b.is_empty():
			actions.append({"action": "use_deck", "deck": "b"})
		for r in reserve:
			actions.append({"action": "return_from_reserve", "card_id": r.id})
	if powers.has("hold") and zone.size() > 0:
		actions.append({"action": "use_hold"})
	if powers.has("undo") and zone.size() > 0:
		actions.append({"action": "use_undo"})
	if powers.has("refresh"):
		actions.append({"action": "use_refresh"})
	return actions

func _would_overflow(_card_type: String) -> bool:
	return zone.is_full()

func _reveal_free_veils() -> Array[String]:
	var revealed: Array[String] = []
	if _veiled_count <= 0:
		return revealed
	for c in board.cards:
		if c.location != Card.Location.BOARD or c.is_removed():
			continue
		if c.veiled and not c.blind and c.state == Card.State.AVAILABLE:
			c.veiled = false
			_veiled_count = maxi(0, _veiled_count - 1)
			revealed.append(c.id)
	return revealed

func _order_events_for_move(trio_type: String) -> Array[String]:
	if not _has_orders:
		return []
	return _orders.on_move(trio_type)

func _attach_order_events(result: MoveResultType, events: Array[String]) -> void:
	for event in events:
		result.order_events.append(event)

# Opens vine locks of the trio's type and decrements every stone lock by 1. Returns
# {"unlocked_ids": Array[String], "counters": {stone_card_id: new left}} for this move.
# Undo does not call this (closed trios are never undone; stone counters never go back up).
func _apply_lock_progress(match_type: String) -> Dictionary:
	var unlocked: Array[String] = []
	var counters := {}
	for c in board.cards:
		if c.is_removed():
			continue
		if c.lock_kind == LockRules.STONE:
			c.lock_trios_left = LockRules.stone_left_after_trio(c.lock_trios_left)
			if c.lock_trios_left <= 0:
				c.lock_kind = ""
				c.lock_trios_left = 0
				unlocked.append(c.id)
			counters[c.id] = c.lock_trios_left
		elif LockRules.vine_unlocks_for_trio(c.lock_kind, c.type, match_type):
			c.lock_kind = ""
			c.lock_trios_left = 0
			unlocked.append(c.id)
	return {"unlocked_ids": unlocked, "counters": counters}

func _resolve_and_check(card_type: String, zone_index: int = -1, board_change: Card = null, revealed = null) -> MoveResultType:
	var matched: Array[Card] = zone.resolve_matches(card_type)
	if board_change != null:
		board.recalculate_availability(board_change)
	var match_type := ""
	if not matched.is_empty():
		if zone.last_joker_as_type != "":
			match_type = zone.last_joker_as_type
		elif card_type == CardTypeRegistry.JOKER:
			match_type = CardTypeRegistry.JOKER
		else:
			match_type = card_type
	var lock_info := {}
	if match_type != "" and _has_locks:
		lock_info = _apply_lock_progress(match_type)
	var events := _order_events_for_move(match_type)
	_check_end()
	var result := _make_result(true, MoveResult.Reason.OK, false, matched.map(_card_id))
	result.zone_index = zone_index
	if revealed != null:
		for id in revealed:
			result.revealed_ids.append(str(id))
	if board_change != null and _veiled_count > 0:
		for id in _reveal_free_veils():
			result.revealed_ids.append(str(id))
	result.joker_id = zone.last_joker_id
	result.joker_as_type = zone.last_joker_as_type
	if not lock_info.is_empty():
		for id in lock_info.get("unlocked_ids", []):
			result.unlocked_ids.append(str(id))
		result.lock_counters = lock_info.get("counters", {})
	_attach_order_events(result, events)
	return result

func _card_id(c: Card) -> String:
	return c.id

func _check_end() -> void:
	if check_victory():
		status = Status.WON
		timer.stop()
		stars = calculate_stars(timer.elapsed_seconds())
	elif zone.is_full() and not powers.has("hold") and not powers.has("undo"):
		# Nothing can free a slot any more, so every remaining action would
		# overflow: end the level now instead of waiting for a doomed tap.
		_lose()

func _lose(reason: int = LossReason.ZONE_FULL) -> void:
	status = Status.LOST
	loss_reason = reason
	timer.stop()

func _get_deck(deck_id: String) -> DeckManager:
	if deck_id == "a":
		return deck_a
	if deck_id == "b":
		return deck_b
	return null

func _record_action(action: Dictionary) -> void:
	action_history.append(action)

func _unique_id() -> String:
	_id_counter += 1
	return "deck_%d" % _id_counter

func _make_result(ok: bool, reason: MoveResultType.Reason = MoveResultType.Reason.OK, defeat: bool = false, matched_ids: Array = []) -> MoveResultType:
	var result := MoveResultType.new(ok, reason, status, defeat)
	for id in matched_ids:
		result.matched_ids.append(String(id))
	if _has_orders:
		result.orders_completed = _orders.completed_count()
		result.active_order = _orders.active_order()
	return result
