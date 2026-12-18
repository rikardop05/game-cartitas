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
var _has_gust: bool = false
var _has_invasion: bool = false
var _level_seed: int = 1
var _explicit_seed: int = 0
var _explicit_seed_set: bool = false
var _gust_events_done: int = 0
var _invasion_events_done: int = 0
var _moves_until_gust: int = 0
var _gust_next: bool = false
var _invasion_warning_deck: String = ""
var _field_state: Dictionary = {}
var _field_processed: int = 0

var _id_counter: int = 0

func _init() -> void:
	rng = RandomNumberGenerator.new()
	rng.randomize()
	timer = TimerManager.new()
	powers = PowerManager.new()

func get_mechanics() -> LevelMechanics:
	return _mechanics

# True when the level uses mechanics that change the solvability search. Levels 1-15 (no
# mechanics) keep the original greedy order byte-for-byte; mechanics levels use the extra
# Joker/veil heuristics in SolvabilityChecker.
func has_solver_mechanics() -> bool:
	return solver_mechanics

var solver_mechanics: bool = false
# SolvabilityChecker fast path: the solver ignores MoveResult payloads, so reuse one scratch
# result and skip action-history entries unless gust/invasion need them.
var solver_fast: bool = false
var _scratch_result = null

func get_active_order() -> Dictionary:
	return _orders.active_order() if _has_orders else {}

func get_orders_completed() -> int:
	return _orders.completed_count() if _has_orders else 0

func set_seed(seed_value: int) -> void:
	rng.seed = seed_value
	_explicit_seed = seed_value
	_explicit_seed_set = true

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
	_has_gust = _mechanics.has_gust()
	_has_invasion = _mechanics.has_invasion()
	solver_mechanics = _mechanics.has_joker() or _mechanics.has_veil() or _mechanics.has_locks() or _mechanics.has_gust() or _mechanics.has_invasion()
	var seed_found := false
	if level_data.has("seed"):
		_level_seed = int(level_data["seed"])
		seed_found = true
	if generation_metrics.has("seed_used"):
		_level_seed = int(generation_metrics["seed_used"])
		seed_found = true
	if not seed_found:
		if _explicit_seed_set:
			_level_seed = _explicit_seed
		elif level_id.is_valid_int():
			_level_seed = int(level_id)
		else:
			_level_seed = 1
	_gust_events_done = 0
	_invasion_events_done = 0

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
	if _veiled_count > 0:
		_reveal_free_veils()

	zone = ClearingZoneManager.new(clearing_capacity)
	deck_a = DeckManager.new(level_data.get("deck_a", []))
	deck_b = DeckManager.new(level_data.get("deck_b", []))
	reserve.clear()
	powers = PowerManager.new(inventory)
	stars = 0
	loss_reason = LossReason.NONE
	action_history.clear()
	_field_state = FieldEventRules.initial_state()
	_field_processed = 0
	if _has_gust or _has_invasion:
		_refresh_field_state()
	else:
		_moves_until_gust = 0
		_gust_next = false
		_invasion_warning_deck = ""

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
	_record_action({"type": "SELECT_DECK_CARD", "deck": deck_id, "card_id": card.id})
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
	var card: Card = zone.remove_most_recent()
	_record_action({"type": "USE_UNDO", "undone_card_id": card.id if card != null else ""})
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
	# Undo moves the derived counter back but never undoes an occurred gust/invasion.
	_refresh_field_state()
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
# still reach (available board cards, both deck remainders, the Reserve and the zone). A locked
# card is not playable (its chain still has to open), so it counts in neither.
func _refresh_is_playable() -> bool:
	var reachable := {}
	var available := 0
	for c in board.cards:
		if c.location != Card.Location.BOARD or c.is_removed():
			continue
		if c.state != Card.State.AVAILABLE or c.is_locked():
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
	var jokers := int(reachable.get(CardTypeRegistry.JOKER, 0))
	for t in reachable:
		if str(t) == CardTypeRegistry.JOKER:
			continue
		var count := int(reachable[t])
		# J-1 shares the same view: a pair plus a reachable Joker is a move too.
		if count >= 3 or (count == 2 and jokers >= 1):
			return true
	return jokers >= 3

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
		"moves_until_gust": _moves_until_gust,
		"gust_next": _gust_next,
		"invasion_warning_deck": _invasion_warning_deck,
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
	snap.moves_until_gust = _moves_until_gust
	snap.gust_next = _gust_next
	snap.invasion_warning_deck = _invasion_warning_deck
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

# What is still outside the Clearing Zone (board + both Support Decks + Reserve), by type:
# JokerRules reads it to decide whether a pair really needs the Joker (J-1).
func _remaining_outside_zone() -> Dictionary:
	var counts := {}
	for c in board.cards:
		if c.location != Card.Location.BOARD or c.is_removed():
			continue
		counts[c.type] = int(counts.get(c.type, 0)) + 1
	for deck in [deck_a, deck_b]:
		for t in deck.card_types.slice(deck.current_index):
			counts[str(t)] = int(counts.get(str(t), 0)) + 1
	for c in reserve:
		counts[c.type] = int(counts.get(c.type, 0)) + 1
	return counts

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

func _refresh_field_state() -> Dictionary:
	if not (_has_gust or _has_invasion):
		_moves_until_gust = 0
		_gust_next = false
		_invasion_warning_deck = ""
		return {}
	var gust_every := _mechanics.gust_every if _has_gust else 0
	var invasion_every := _mechanics.invasion_every if _has_invasion else 0
	if _field_state.is_empty():
		_field_state = FieldEventRules.initial_state()
		_field_processed = 0
	while _field_processed < action_history.size():
		var action = action_history[_field_processed]
		if action is Dictionary:
			FieldEventRules.advance_state(_field_state, action, gust_every, invasion_every)
		_field_processed += 1
	var effective := int(_field_state.get("effective_card_plays", 0))
	var state := {
		"effective_card_plays": effective,
		"gust_events": int(_field_state.get("gust_events", 0)),
		"invasion_streak": int(_field_state.get("invasion_streak", 0)),
		"invasion_events": int(_field_state.get("invasion_events", 0)),
	}
	if gust_every > 0:
		_moves_until_gust = gust_every - (effective % gust_every)
		_gust_next = _moves_until_gust == 1
	else:
		_moves_until_gust = 0
		_gust_next = false
	if _has_invasion:
		_invasion_warning_deck = FieldEventRules.invasion_warning_deck(
			int(state["invasion_streak"]), invasion_every,
			deck_a.remaining_count(), deck_b.remaining_count(), _invasion_events_done + 1)
	else:
		_invasion_warning_deck = ""
	return state

func _fire_gust(gust_number: int) -> Array[String]:
	var ids: Array[String] = []
	var picked := FieldEventRules.pick_gust_cards(board.cards, _mechanics.gust_veil, _level_seed, gust_number)
	for raw_card in picked:
		var card: Card = raw_card
		if not card.veiled:
			card.veiled = true
			card.blind = true
			_veiled_count += 1
			ids.append(card.id)
	return ids

func _fire_invasion(invasion_number: int) -> Dictionary:
	var deck_choice := FieldEventRules.next_deck(deck_a.remaining_count(), deck_b.remaining_count(), invasion_number)
	if deck_choice == "":
		return {}
	var deck := deck_a if deck_choice == "a" else deck_b
	var drawn := deck.draw_type()
	var card := Card.new("invasion_%d" % invasion_number, drawn)
	card.source = Card.Source.BOARD
	card.location = Card.Location.BOARD
	var cs := card_size if card_size > 0.0 else Card.DISPLAY_SIZE.x
	var placement := FieldEventRules.invasion_placement(board.cards, board_width, board_height, cs, _level_seed, invasion_number)
	card.position = placement["position"]
	card.layer = int(placement["layer"])
	board.add_card(card)
	return {
		"id": card.id,
		"type": card.type,
		"position": card.position,
		"layer": card.layer,
		"deck": deck_choice,
	}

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
	# J-1 needs to know what is still outside the zone to decide if a pair really needs the Joker.
	var remaining := _remaining_outside_zone() if card_type == CardTypeRegistry.JOKER or zone.joker_count() > 0 else {}
	var matched: Array[Card] = zone.resolve_matches(card_type, remaining)
	# Mark the card-play history entry with whether it closed a trio (invasion rule).
	if _has_invasion and not action_history.is_empty() and action_history[-1] is Dictionary:
		var last_action: Dictionary = action_history[-1]
		if FieldEventRules.CARD_PLAY_TYPES.has(str(last_action.get("type", ""))):
			last_action["trio"] = not matched.is_empty()
	if board_change != null:
		board.recalculate_availability(board_change)
	var free_revealed = null
	if board_change != null and _veiled_count > 0:
		free_revealed = _reveal_free_veils()
	if not (_has_locks or _has_orders or _has_gust or _has_invasion):
		# Fast path for Levels without F4/F5 mechanics (Levels 1-15): no extra allocations.
		_check_end()
		var fast_ids: Array = [] if solver_fast else matched.map(_card_id)
		var fast_result := _make_result(true, MoveResult.Reason.OK, false, fast_ids)
		if solver_fast:
			return fast_result
		fast_result.zone_index = zone_index
		if revealed != null:
			for id in revealed:
				fast_result.revealed_ids.append(str(id))
		if free_revealed != null:
			for id in free_revealed:
				fast_result.revealed_ids.append(str(id))
		if zone.last_joker_id != "":
			fast_result.joker_id = zone.last_joker_id
			fast_result.joker_as_type = zone.last_joker_as_type
		return fast_result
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
	var gust_fired := false
	var gust_veiled: Array[String] = []
	var invasion_data := {}
	if _has_gust or _has_invasion:
		var field_state := _refresh_field_state()
		if _has_gust:
			var target_gust := int(field_state.get("gust_events", 0))
			while _gust_events_done < target_gust:
				_gust_events_done += 1
				var fired_ids := _fire_gust(_gust_events_done)
				gust_fired = true
				for id in fired_ids:
					gust_veiled.append(id)
		if _has_invasion:
			var target_invasion := int(field_state.get("invasion_events", 0))
			while _invasion_events_done < target_invasion:
				_invasion_events_done += 1
				var inv := _fire_invasion(_invasion_events_done)
				if not inv.is_empty():
					invasion_data = inv
		_refresh_field_state()
	_check_end()
	var matched_ids: Array = [] if solver_fast else matched.map(_card_id)
	var result := _make_result(true, MoveResult.Reason.OK, false, matched_ids)
	if solver_fast:
		return result
	result.zone_index = zone_index
	if revealed != null:
		for id in revealed:
			result.revealed_ids.append(str(id))
	if free_revealed != null:
		for id in free_revealed:
			result.revealed_ids.append(str(id))
	if zone.last_joker_id != "":
		result.joker_id = zone.last_joker_id
		result.joker_as_type = zone.last_joker_as_type
	if not lock_info.is_empty():
		for id in lock_info.get("unlocked_ids", []):
			result.unlocked_ids.append(str(id))
		result.lock_counters = lock_info.get("counters", {})
	if gust_fired:
		result.gust_fired = true
		for id in gust_veiled:
			result.gust_veiled_ids.append(id)
	if not invasion_data.is_empty():
		result.invasion = invasion_data
	if not events.is_empty():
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
	if solver_fast and not (_has_gust or _has_invasion):
		return
	action_history.append(action)

func _unique_id() -> String:
	_id_counter += 1
	return "deck_%d" % _id_counter

func _make_result(ok: bool, reason: MoveResultType.Reason = MoveResultType.Reason.OK, defeat: bool = false, matched_ids: Array = []) -> MoveResultType:
	if solver_fast:
		if _scratch_result == null:
			_scratch_result = MoveResultType.new(ok, reason, status, defeat)
		else:
			_scratch_result.ok = ok
			_scratch_result.reason = reason
			_scratch_result.defeat = defeat
			_scratch_result.status = status
		return _scratch_result
	var result := MoveResultType.new(ok, reason, status, defeat)
	for id in matched_ids:
		result.matched_ids.append(String(id))
	if _has_orders:
		result.orders_completed = _orders.completed_count()
		result.active_order = _orders.active_order()
	if _has_gust or _has_invasion:
		result.moves_until_gust = _moves_until_gust
		result.gust_next = _gust_next
		result.invasion_warning_deck = _invasion_warning_deck
	return result
