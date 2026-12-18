class_name JokerRules
extends RefCounted

# Shared rules for the Joker card (decisions I-4 and J-1):
# - Clearing Zone: a Joker completes the first ELIGIBLE pair in zone order (2 same-type cards +
#   Joker), where a pair is eligible only when its type cannot close without it (the type's whole
#   remaining total is 2 mod 3); three Jokers form a trio among themselves. A Joker with no
#   eligible pair waits; a pair that becomes eligible later completes with it immediately.
# - Count rule for a Level (board + Support Decks together): every normal type has count
#   mod 3 in {0, 2}; with P = number of types with mod 3 == 2 and J = Jokers (0..3),
#   J - P must be 0 or 3 (3 = three Jokers forming a trio among themselves).

const MAX_JOKERS := 3

static func counts_valid(normal_counts: Dictionary, joker_count: int) -> bool:
	if joker_count < 0 or joker_count > MAX_JOKERS:
		return false
	var pairs := 0
	for raw_type in normal_counts:
		var card_type := str(raw_type)
		if card_type == CardTypeRegistry.JOKER:
			continue
		var count := int(normal_counts[raw_type])
		if count < 0:
			return false
		var mod := count % 3
		if mod == 0:
			continue
		if mod == 2:
			pairs += 1
		else:
			return false
	var extra := joker_count - pairs
	return extra == 0 or extra == 3

# Decision after one card of `added_type` enters a zone whose counts (including that card)
# are in `counts`. `type_order` is the zone's insertion order (first occurrences) used to
# pick the first eligible pair in zone order. `remaining_counts` is what is still outside the
# zone (board + Support Decks + Reserve): J-1, the Joker only completes a pair whose type
# cannot close without it, i.e. the type's whole remaining total is 2 mod 3. Empty means the
# outside is unknown, and then any pair is eligible. Returns {"kind", "type", "joker_used",
# "removes"}: kind = "" | "trio" | "pair_joker" | "joker_trio".
static func resolve_after_add(counts: Dictionary, added_type: String, type_order: Array = [], remaining_counts: Dictionary = {}) -> Dictionary:
	var joker_type := CardTypeRegistry.JOKER
	var joker_count := int(counts.get(joker_type, 0))
	if added_type == joker_type:
		for raw_type in _ordered_types(counts, type_order):
			var pair_type := str(raw_type)
			if pair_type == joker_type or int(counts.get(pair_type, 0)) != 2:
				continue
			if _needs_joker(pair_type, counts, remaining_counts):
				return _pair_joker(pair_type)
		if joker_count >= 3:
			return _joker_trio()
		return _no_match()
	var count := int(counts.get(added_type, 0))
	if count >= 3:
		return _trio(added_type)
	if count == 2 and joker_count >= 1 and _needs_joker(added_type, counts, remaining_counts):
		return _pair_joker(added_type)
	if joker_count >= 1:
		for raw_type in _ordered_types(counts, type_order):
			var pair_type := str(raw_type)
			if pair_type == joker_type or pair_type == added_type or int(counts.get(pair_type, 0)) != 2:
				continue
			if _needs_joker(pair_type, counts, remaining_counts):
				return _pair_joker(pair_type)
	return _no_match()

# J-1: the Joker is only spent on a type that cannot close by itself, i.e. its whole remaining
# total (zone + outside) is 2 mod 3. A type whose total is a multiple of 3 does not consume it.
static func _needs_joker(card_type: String, counts: Dictionary, remaining_counts: Dictionary) -> bool:
	if remaining_counts.is_empty():
		return true
	var total := int(counts.get(card_type, 0)) + int(remaining_counts.get(card_type, 0))
	return total % 3 == 2

static func _ordered_types(counts: Dictionary, type_order: Array) -> Array:
	var out: Array = []
	var seen := {}
	for raw_type in type_order:
		var card_type := str(raw_type)
		if counts.has(card_type) and int(counts[card_type]) > 0 and not seen.has(card_type):
			seen[card_type] = true
			out.append(card_type)
	var rest: Array = []
	for raw_type in counts:
		var card_type := str(raw_type)
		if int(counts[raw_type]) > 0 and not seen.has(card_type):
			rest.append(card_type)
	rest.sort()
	out.append_array(rest)
	return out

static func _no_match() -> Dictionary:
	return {"kind": "", "type": "", "joker_used": false, "removes": {}}

static func _trio(card_type: String) -> Dictionary:
	var removes := {}
	removes[card_type] = 3
	return {"kind": "trio", "type": card_type, "joker_used": false, "removes": removes}

static func _pair_joker(card_type: String) -> Dictionary:
	var removes := {}
	removes[card_type] = 2
	removes[CardTypeRegistry.JOKER] = 1
	return {"kind": "pair_joker", "type": card_type, "joker_used": true, "removes": removes}

static func _joker_trio() -> Dictionary:
	var removes := {}
	removes[CardTypeRegistry.JOKER] = 3
	return {"kind": "joker_trio", "type": CardTypeRegistry.JOKER, "joker_used": false, "removes": removes}

# Removes the first `quota` occurrences of every type in `order` (the zone's card order).
static func remove_from_order(order: Array, removes: Dictionary) -> Array[String]:
	var left := {}
	for raw_type in removes:
		left[str(raw_type)] = int(removes[raw_type])
	var out: Array[String] = []
	for raw_type in order:
		var card_type := str(raw_type)
		if int(left.get(card_type, 0)) > 0:
			left[card_type] = int(left[card_type]) - 1
		else:
			out.append(card_type)
	return out
