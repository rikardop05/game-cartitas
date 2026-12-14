class_name LevelMechanicsApplier
extends RefCounted

# Deterministically applies the F3/F4 mechanics to a generated/explicit board:
# - joker.board: replaces cards with Jokers so the JokerRules count rule holds (board + decks).
# - locks: assigns vine / stone chains fairly (never make a vine type impossible to open).
# - veil: marks buried (blocked cards that reveal when freed) and blind (free cards that stay
#   veiled until they enter the Clearing Zone, distinct types, max 3).
# Same seed + same cards -> same decorated board. Cards without mechanics are left untouched.

const JOKER_SALT := 0x6A09E667
const BURIED_SALT := 0x3C6EF372
const BLIND_SALT := 0x510E527F
const VINE_LOCK_SALT := 0x1F83D9AB
const STONE_LOCK_SALT := 0x5BE0CD19

static func apply(cards: Array, mechanics: LevelMechanics, seed_value: int, deck_pool: Array = [], card_size: float = 48.0) -> Dictionary:
	var out: Array = []
	for card in cards:
		if card is Dictionary:
			out.append((card as Dictionary).duplicate(true))
		else:
			out.append(card)
	if mechanics == null or not (mechanics.has_joker() or mechanics.has_veil() or mechanics.has_locks()):
		return {"ok": true, "cards": out, "reason": "", "joker_count": 0, "veiled_count": 0, "blind_count": 0}
	if mechanics.has_joker():
		var joker_error := _apply_jokers(out, mechanics.joker_board, seed_value, deck_pool, card_size)
		if joker_error != "":
			return {"ok": false, "cards": [], "reason": joker_error, "joker_count": 0, "veiled_count": 0, "blind_count": 0}
	if mechanics.has_locks():
		var lock_error := _apply_locks(out, mechanics, seed_value, deck_pool)
		if lock_error != "":
			return {"ok": false, "cards": [], "reason": lock_error, "joker_count": _count_type(out, CardTypeRegistry.JOKER), "veiled_count": 0, "blind_count": 0}
	if mechanics.has_veil():
		var veil_error := _apply_veil(out, mechanics, seed_value, card_size)
		if veil_error != "":
			return {"ok": false, "cards": [], "reason": veil_error, "joker_count": _count_type(out, CardTypeRegistry.JOKER), "veiled_count": 0, "blind_count": 0}
	var veiled := 0
	var blind := 0
	for card in out:
		if bool(card.get("veiled", false)):
			veiled += 1
		if bool(card.get("blind", false)):
			blind += 1
	return {
		"ok": true,
		"cards": out,
		"reason": "",
		"joker_count": _count_type(out, CardTypeRegistry.JOKER),
		"veiled_count": veiled,
		"blind_count": blind,
	}

static func _count_type(cards: Array, card_type: String) -> int:
	var n := 0
	for card in cards:
		if str(card.get("type", "")) == card_type:
			n += 1
	return n

static func _apply_jokers(cards: Array, target_jokers: int, seed_value: int, deck_pool: Array, card_size: float) -> String:
	var existing := _count_type(cards, CardTypeRegistry.JOKER)
	if existing > target_jokers:
		return "board already has more Jokers than mechanics.joker.board"
	var need_add := target_jokers - existing
	# Normal totals: board cards + Support Decks together.
	var normal_counts := {}
	var indices_by_type := {}
	for i in cards.size():
		var card_type := str(cards[i].get("type", ""))
		if card_type == CardTypeRegistry.JOKER:
			continue
		normal_counts[card_type] = int(normal_counts.get(card_type, 0)) + 1
		if not indices_by_type.has(card_type):
			indices_by_type[card_type] = []
		indices_by_type[card_type].append(i)
	for raw_type in deck_pool:
		var card_type := str(raw_type)
		if card_type == CardTypeRegistry.JOKER:
			continue
		normal_counts[card_type] = int(normal_counts.get(card_type, 0)) + 1
	if need_add > 0:
		var rng := _rng(seed_value, JOKER_SALT)
		var types: Array = indices_by_type.keys()
		types.sort()
		_shuffle(types, rng)
		var result := {"chosen": {}}
		if not _search_replacements(types, 0, need_add, {}, indices_by_type, normal_counts, target_jokers, result):
			return "cannot place %d Joker(s) respecting the Joker count rule" % target_jokers
		var chosen: Dictionary = result["chosen"]
		var free_flags := _free_flags(cards, card_size)
		for raw_type in chosen:
			var card_type := str(raw_type)
			var take := int(chosen[raw_type])
			if take <= 0:
				continue
			var free_indices: Array = []
			var blocked_indices: Array = []
			for index in indices_by_type[card_type]:
				if free_flags[index]:
					free_indices.append(index)
				else:
					blocked_indices.append(index)
			_shuffle(free_indices, rng)
			_shuffle(blocked_indices, rng)
			var pool: Array = []
			pool.append_array(free_indices)
			pool.append_array(blocked_indices)
			for k in mini(take, pool.size()):
				cards[int(pool[k])]["type"] = CardTypeRegistry.JOKER
	# Verify the count rule with the final board + decks.
	var final_counts := {}
	for card in cards:
		var card_type := str(card.get("type", ""))
		if card_type == CardTypeRegistry.JOKER:
			continue
		final_counts[card_type] = int(final_counts.get(card_type, 0)) + 1
	for raw_type in deck_pool:
		var card_type := str(raw_type)
		if card_type == CardTypeRegistry.JOKER:
			continue
		final_counts[card_type] = int(final_counts.get(card_type, 0)) + 1
	if not JokerRules.counts_valid(final_counts, existing + need_add):
		return "Joker count rule is not satisfied after decoration"
	return ""

# Backtracking search for `remaining` board card replacements across types (prefers spreading
# one card per type first, then deeper removals such as 3 from one type for three Jokers).
static func _search_replacements(types: Array, index: int, remaining: int, chosen: Dictionary, indices_by_type: Dictionary, normal_counts: Dictionary, target_jokers: int, result: Dictionary) -> bool:
	if remaining == 0:
		var final_counts := normal_counts.duplicate()
		for raw_type in chosen:
			final_counts[str(raw_type)] = int(final_counts.get(str(raw_type), 0)) - int(chosen[raw_type])
		if JokerRules.counts_valid(final_counts, target_jokers):
			result["chosen"] = chosen.duplicate()
			return true
		return false
	if index >= types.size():
		return false
	var card_type := str(types[index])
	var max_take := mini(remaining, (indices_by_type[card_type] as Array).size())
	var choices: Array = []
	for take in range(1, max_take + 1):
		choices.append(take)
	choices.append(0)
	for take in choices:
		if take > 0:
			chosen[card_type] = take
		else:
			chosen.erase(card_type)
		if _search_replacements(types, index + 1, remaining - take, chosen, indices_by_type, normal_counts, target_jokers, result):
			return true
	chosen.erase(card_type)
	return false

static func _apply_locks(cards: Array, mechanics: LevelMechanics, seed_value: int, deck_pool: Array) -> String:
	for card in cards:
		card["lock_kind"] = ""
		card["lock_trios_left"] = 0
	var candidates: Array = []
	for i in cards.size():
		if str(cards[i].get("type", "")) == CardTypeRegistry.JOKER:
			continue
		candidates.append(i)
	if mechanics.locks_vine > 0:
		if mechanics.locks_vine > candidates.size():
			return "mechanics.locks.vine %d exceeds %d eligible board cards" % [mechanics.locks_vine, candidates.size()]
		var vine_rng := _rng(seed_value, VINE_LOCK_SALT)
		var vine_order := candidates.duplicate()
		_shuffle(vine_order, vine_rng)
		var vine_picked := 0
		for raw_index in vine_order:
			if vine_picked >= mechanics.locks_vine:
				break
			var index := int(raw_index)
			cards[index]["lock_kind"] = LockRules.VINE
			cards[index]["lock_trios_left"] = 0
			if _locks_fair_enough(cards, deck_pool):
				vine_picked += 1
			else:
				cards[index]["lock_kind"] = ""
		if vine_picked < mechanics.locks_vine:
			return "cannot place %d vine lock(s) fairly" % mechanics.locks_vine
	var stone_requests: Array = []
	for entry in mechanics.locks_stone:
		var count := int(entry.get("count", 0))
		var trios := int(entry.get("trios", 1))
		for _i in count:
			stone_requests.append(trios)
	if not stone_requests.is_empty():
		var stone_pool: Array = []
		for raw_index in candidates:
			if str(cards[int(raw_index)].get("lock_kind", "")) == "":
				stone_pool.append(int(raw_index))
		if stone_requests.size() > stone_pool.size():
			return "mechanics.locks need %d stone cards but only %d unlocked cards exist" % [stone_requests.size(), stone_pool.size()]
		var stone_rng := _rng(seed_value, STONE_LOCK_SALT)
		_shuffle(stone_pool, stone_rng)
		for raw_trios in stone_requests:
			var trios := int(raw_trios)
			var chosen_pos := -1
			for pos in stone_pool.size():
				var index := int(stone_pool[pos])
				cards[index]["lock_kind"] = LockRules.STONE
				cards[index]["lock_trios_left"] = trios
				if _locks_fair_enough(cards, deck_pool):
					chosen_pos = pos
					break
				cards[index]["lock_kind"] = ""
				cards[index]["lock_trios_left"] = 0
			if chosen_pos < 0:
				return "cannot place stone lock(s) fairly"
			stone_pool.remove_at(chosen_pos)
	return ""

# Minimum fairness: a vine-locked type needs a trio of its type to open, so there must be at
# least 3 unlocked cards of that type (board + Support Decks) OR 2 unlocked cards + a Joker.
# Also never leave the board with zero unlocked normal cards.
static func _locks_fair_enough(cards: Array, deck_pool: Array) -> bool:
	var total_normal := {}
	var locked_normal := {}
	var vine_locked_types := {}
	var joker_total := 0
	var unlocked_board_normal := 0
	for card in cards:
		var card_type := str(card.get("type", ""))
		if card_type == CardTypeRegistry.JOKER:
			joker_total += 1
			continue
		total_normal[card_type] = int(total_normal.get(card_type, 0)) + 1
		var kind := str(card.get("lock_kind", ""))
		if kind != "":
			locked_normal[card_type] = int(locked_normal.get(card_type, 0)) + 1
			if kind == LockRules.VINE:
				vine_locked_types[card_type] = true
		else:
			unlocked_board_normal += 1
	for raw_type in deck_pool:
		var card_type := str(raw_type)
		if card_type == CardTypeRegistry.JOKER:
			joker_total += 1
			continue
		total_normal[card_type] = int(total_normal.get(card_type, 0)) + 1
	if unlocked_board_normal == 0:
		return false
	for raw_type in vine_locked_types:
		var card_type := str(raw_type)
		var unlocked := int(total_normal.get(card_type, 0)) - int(locked_normal.get(card_type, 0))
		var can_open := unlocked >= 3 or (unlocked >= 2 and joker_total >= 1)
		if not can_open:
			return false
	return true

static func _apply_veil(cards: Array, mechanics: LevelMechanics, seed_value: int, card_size: float) -> String:
	for card in cards:
		card["veiled"] = false
		card["blind"] = false
	var free_flags := _free_flags(cards, card_size)
	var blocked: Array = []
	var free: Array = []
	for i in cards.size():
		if free_flags[i]:
			free.append(i)
		else:
			blocked.append(i)
	if mechanics.veil_buried > 0.0 and not blocked.is_empty():
		var buried_count := clampi(int(round(float(blocked.size()) * mechanics.veil_buried)), 0, blocked.size())
		var buried_rng := _rng(seed_value, BURIED_SALT)
		var shuffled_blocked := blocked.duplicate()
		_shuffle(shuffled_blocked, buried_rng)
		for i in buried_count:
			cards[int(shuffled_blocked[i])]["veiled"] = true
	if mechanics.veil_blind > 0:
		var blind_rng := _rng(seed_value, BLIND_SALT)
		var shuffled_free := free.duplicate()
		_shuffle(shuffled_free, blind_rng)
		var used_types := {}
		var picked := 0
		for index in shuffled_free:
			if picked >= mechanics.veil_blind:
				break
			var card_type := str(cards[int(index)].get("type", ""))
			if used_types.has(card_type):
				continue
			used_types[card_type] = true
			cards[int(index)]["veiled"] = true
			cards[int(index)]["blind"] = true
			picked += 1
		if picked < mechanics.veil_blind:
			return "not enough distinct free card types for %d blind card(s)" % mechanics.veil_blind
	return ""

static func _free_flags(cards: Array, card_size: float) -> Array[bool]:
	var out: Array[bool] = []
	for i in cards.size():
		var covered: Dictionary = cards[i]
		var covered_rect := Rect2(Vector2(float(covered.get("x", 0.0)), float(covered.get("y", 0.0))), Vector2(card_size, card_size))
		var blocked := false
		for j in cards.size():
			if i == j:
				continue
			var covering: Dictionary = cards[j]
			var covering_rect := Rect2(Vector2(float(covering.get("x", 0.0)), float(covering.get("y", 0.0))), Vector2(card_size, card_size))
			if BoardSpatialRules.blocks_with_layers(covered_rect, covering_rect, int(covered.get("layer", 0)), int(covering.get("layer", 0))):
				blocked = true
				break
		out.append(not blocked)
	return out

static func _rng(seed_value: int, salt: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = (int(seed_value) * 1103515245 + salt) & 0x7FFFFFFF
	return rng

static func _shuffle(items: Array, rng: RandomNumberGenerator) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = items[i]
		items[i] = items[j]
		items[j] = tmp
