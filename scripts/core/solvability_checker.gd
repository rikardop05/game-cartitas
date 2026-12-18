class_name SolvabilityChecker
extends RefCounted

static func is_solvable(level: Dictionary) -> bool:
	var g := GameController.new()
	g.solver_fast = true
	g.set_seed(12345)
	# Phase S1: the generator was validated against the pre-S1 positional shuffle, so the solver
	# keeps simulating exactly that (see GameController.REFRESH_POSITION_SHUFFLE). Changing it
	# here would rewrite every generated board.
	g.refresh_rule = GameController.REFRESH_POSITION_SHUFFLE
	g.start_level(level, {"hold": 5, "undo": 5, "refresh": 5})
	play_until_end(g, 800)
	return g.status == GameController.Status.WON

static func play_until_end(g: GameController, max_steps: int) -> void:
	# Phase S1: the solver keeps simulating the pre-S1 positional shuffle (see is_solvable), so
	# every caller of the solver sees exactly the behaviour the generator was tuned against.
	g.refresh_rule = GameController.REFRESH_POSITION_SHUFFLE
	var steps := 0
	while g.status == GameController.Status.PLAYING and steps < max_steps:
		steps += 1
		if not step(g):
			break

static func _zone_counts(g: GameController) -> Dictionary:
	var counts := {}
	for card in g.zone.cards:
		counts[card.type] = int(counts.get(card.type, 0)) + 1
	return counts

static func step(g: GameController) -> bool:
	# Mirrors GameController.get_legal_actions() order exactly, but without building a
	# Dictionary per card: the solver runs up to 800 steps on every generated board.
	# One scan of the board collects every selectable candidate the step may need.
	if not g.zone.is_full():
		var special := g.has_solver_mechanics()
		if special:
			if _apply_joker_completion(g):
				return true
		var zone_counts := _zone_counts(g)
		var zone_size := g.zone.size()
		var blind_allowed := g.clearing_capacity - zone_size >= 2
		var available_counts := {}
		var selectable: Array[Card] = []
		var selectable_counts := {}
		var trio_card: Card = null
		var blind_card: Card = null
		for card in g.board.cards:
			if card.state != Card.State.AVAILABLE or card.location != Card.Location.BOARD or card.lock_kind != "":
				continue
			var card_type := card.type
			available_counts[card_type] = int(available_counts.get(card_type, 0)) + 1
			if card.veiled and card.blind and not blind_allowed:
				continue
			selectable.append(card)
			selectable_counts[card_type] = int(selectable_counts.get(card_type, 0)) + 1
			var in_zone := int(zone_counts.get(card_type, 0))
			if trio_card == null and in_zone == 2:
				trio_card = card
			if special and blind_card == null and card.veiled and card.blind:
				blind_card = card
		# 1) Complete a trio in the zone: board (board order), deck a, deck b, Reserve.
		if trio_card != null:
			g.select_card_typed(trio_card.id)
			return true
		if not g.deck_a.is_empty() and int(zone_counts.get(g.deck_a.current_type(), 0)) == 2:
			g.use_deck_typed("a")
			return true
		if not g.deck_b.is_empty() and int(zone_counts.get(g.deck_b.current_type(), 0)) == 2:
			g.use_deck_typed("b")
			return true
		for card in g.reserve:
			if int(zone_counts.get(card.type, 0)) == 2:
				g.return_from_reserve_typed(card.id)
				return true
		# 2) Pair a card in the zone: board, deck a, deck b, Reserve.
		var joker_waiting := special and int(zone_counts.get(CardTypeRegistry.JOKER, 0)) > 0
		for card in selectable:
			if int(zone_counts.get(card.type, 0)) != 1:
				continue
			if joker_waiting and (card.type == CardTypeRegistry.JOKER or _remaining_count_of_type(g, card.type) % 3 != 2):
				continue
			g.select_card_typed(card.id)
			return true
		if not g.deck_a.is_empty() and int(zone_counts.get(g.deck_a.current_type(), 0)) == 1:
			var type_a := g.deck_a.current_type()
			if not joker_waiting or (type_a != CardTypeRegistry.JOKER and _remaining_count_of_type(g, type_a) % 3 == 2):
				g.use_deck_typed("a")
				return true
		if not g.deck_b.is_empty() and int(zone_counts.get(g.deck_b.current_type(), 0)) == 1:
			var type_b := g.deck_b.current_type()
			if not joker_waiting or (type_b != CardTypeRegistry.JOKER and _remaining_count_of_type(g, type_b) % 3 == 2):
				g.use_deck_typed("b")
				return true
		for card in g.reserve:
			if int(zone_counts.get(card.type, 0)) == 1:
				if joker_waiting and (card.type == CardTypeRegistry.JOKER or _remaining_count_of_type(g, card.type) % 3 != 2):
					continue
				g.return_from_reserve_typed(card.id)
				return true
		# 3) Mechanics levels: pick a blind card early while the zone still has room.
		if special and blind_card != null:
			g.select_card_typed(blind_card.id)
			return true
		# 4) Start a trio with a Support Deck card only when the zone can hold the two cards
		# still needed (board + the second deck card) and that type's board card is available.
		if zone_size + 3 <= g.clearing_capacity:
			if not g.deck_a.is_empty():
				var type_a2 := g.deck_a.current_type()
				if int(zone_counts.get(type_a2, 0)) == 0 and int(selectable_counts.get(type_a2, 0)) > 0:
					g.use_deck_typed("a")
					return true
			if not g.deck_b.is_empty():
				var type_b2 := g.deck_b.current_type()
				if int(zone_counts.get(type_b2, 0)) == 0 and int(selectable_counts.get(type_b2, 0)) > 0:
					g.use_deck_typed("b")
					return true
		# 5) Most available type among the selectable board cards.
		var best: Card = null
		var best_count := -1
		var joker_extra := -1
		for card in selectable:
			if special and card.type == CardTypeRegistry.JOKER:
				if joker_extra < 0:
					joker_extra = 1 if _joker_has_extra_trio(g) else 0
				if joker_extra == 0:
					continue
			var n := int(available_counts.get(card.type, 0))
			if n > best_count:
				best_count = n
				best = card
		if best != null:
			g.select_card_typed(best.id)
			return true
		# 6) Fall back to the first Support Deck card, then the Reserve.
		if not g.deck_a.is_empty():
			g.use_deck_typed("a")
			return true
		if not g.deck_b.is_empty():
			g.use_deck_typed("b")
			return true
		if not g.reserve.is_empty():
			g.return_from_reserve_typed(g.reserve[0].id)
			return true
	for power in ["refresh", "undo", "hold"]:
		if g.powers.has(power) and (power == "refresh" or g.zone.size() > 0):
			_apply_power(g, power)
			return true
	return false

static func _is_board_available(card: Card) -> bool:
	return card.state == Card.State.AVAILABLE and card.location == Card.Location.BOARD and not card.is_removed()

# Fairness rule for blind veiled cards: the solver only picks a blind card when the zone still
# has at least 2 free spaces at that moment. (Runtime still lets the player take it freely.)
static func _can_select_board(g: GameController, card: Card) -> bool:
	if card.state != Card.State.AVAILABLE or card.location != Card.Location.BOARD or card.is_removed():
		return false
	if card.lock_kind != "":
		return false
	if card.veiled and card.blind and g.clearing_capacity - g.zone.size() < 2:
		return false
	return true

# Remaining copies of one type across board, zone, reserve and both Support Decks.
static func _remaining_count_of_type(g: GameController, card_type: String) -> int:
	var n := 0
	for card in g.board.cards:
		if card.location == Card.Location.BOARD and not card.is_removed() and card.type == card_type:
			n += 1
	for card in g.zone.cards:
		if card.type == card_type:
			n += 1
	for card in g.reserve:
		if card.type == card_type:
			n += 1
	for t in g.deck_a.card_types.slice(g.deck_a.current_index):
		if str(t) == card_type:
			n += 1
	for t in g.deck_b.card_types.slice(g.deck_b.current_index):
		if str(t) == card_type:
			n += 1
	return n

# Mechanics levels only: take a Joker only when the first pair in zone order is a type that
# truly needs it (remaining count mod 3 == 2). Using the Joker on another pair would leave the
# mod-2 type impossible to clear.
static func _apply_joker_completion(g: GameController) -> bool:
	var counts := {}
	for card in g.zone.cards:
		counts[card.type] = int(counts.get(card.type, 0)) + 1
	var pair_type := ""
	for card in g.zone.cards:
		if card.type != CardTypeRegistry.JOKER and int(counts.get(card.type, 0)) == 2:
			pair_type = card.type
			break
	if pair_type == "":
		return false
	if _remaining_count_of_type(g, pair_type) % 3 != 2:
		return false
	for card in g.board.cards:
		if card.type == CardTypeRegistry.JOKER and _can_select_board(g, card):
			g.select_card_typed(card.id)
			return true
	if not g.deck_a.is_empty() and g.deck_a.current_type() == CardTypeRegistry.JOKER:
		g.use_deck_typed("a")
		return true
	if not g.deck_b.is_empty() and g.deck_b.current_type() == CardTypeRegistry.JOKER:
		g.use_deck_typed("b")
		return true
	for card in g.reserve:
		if card.type == CardTypeRegistry.JOKER:
			g.return_from_reserve_typed(card.id)
			return true
	return false

static func _joker_has_extra_trio(g: GameController) -> bool:
	var jokers := _remaining_count_of_type(g, CardTypeRegistry.JOKER)
	if jokers < 3:
		return false
	var counts := {}
	for card in g.board.cards:
		if card.location == Card.Location.BOARD and not card.is_removed() and card.type != CardTypeRegistry.JOKER:
			counts[card.type] = int(counts.get(card.type, 0)) + 1
	for card in g.zone.cards:
		if card.type != CardTypeRegistry.JOKER:
			counts[card.type] = int(counts.get(card.type, 0)) + 1
	for card in g.reserve:
		if card.type != CardTypeRegistry.JOKER:
			counts[card.type] = int(counts.get(card.type, 0)) + 1
	for t in g.deck_a.card_types.slice(g.deck_a.current_index):
		if str(t) != CardTypeRegistry.JOKER:
			counts[str(t)] = int(counts.get(str(t), 0)) + 1
	for t in g.deck_b.card_types.slice(g.deck_b.current_index):
		if str(t) != CardTypeRegistry.JOKER:
			counts[str(t)] = int(counts.get(str(t), 0)) + 1
	var pairs := 0
	for t in counts:
		if int(counts[t]) % 3 == 2:
			pairs += 1
	return jokers - pairs >= 3

static func _apply_power(g: GameController, power: String) -> void:
	match power:
		"refresh":
			g.use_refresh_typed()
		"undo":
			g.use_undo_typed()
		"hold":
			g.use_hold_typed()
