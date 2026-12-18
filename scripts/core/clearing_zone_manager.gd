class_name ClearingZoneManager
extends RefCounted

var cards: Array[Card] = []
var capacity: int = 7

var _add_seq: Dictionary = {}
var _next_add_seq: int = 0
var _joker_count: int = 0
# Metadata of the last resolve_matches() call (Joker chameleon effect).
var last_joker_id: String = ""
var last_joker_as_type: String = ""

func _init(p_capacity: int = 7) -> void:
	capacity = p_capacity

func size() -> int:
	return cards.size()

func is_full() -> bool:
	return cards.size() >= capacity

func insertion_index_for(card_type: String) -> int:
	var index := cards.size()
	for i in cards.size():
		if cards[i].type == card_type:
			index = i + 1
	return index

func add(card: Card) -> int:
	var index := insertion_index_for(card.type)
	cards.insert(index, card)
	card.location = Card.Location.CLEARING_ZONE
	card.state = Card.State.SELECTED
	_next_add_seq += 1
	_add_seq[card.id] = _next_add_seq
	if card.type == CardTypeRegistry.JOKER:
		_joker_count += 1
	return index

func count_of_type(card_type: String) -> int:
	var n := 0
	for c in cards:
		if c.type == card_type:
			n += 1
	return n

func joker_count() -> int:
	return _joker_count

func resolve_matches(card_type: String, remaining_counts: Dictionary = {}) -> Array[Card]:
	# Hot path without Jokers: single shared plain-trio pass, no info dictionary.
	if card_type != CardTypeRegistry.JOKER and _joker_count == 0:
		last_joker_id = ""
		last_joker_as_type = ""
		return _resolve_plain_match(card_type)
	var info := resolve_matches_with_info(card_type, remaining_counts)
	last_joker_id = str(info.get("joker_id", ""))
	last_joker_as_type = str(info.get("joker_as_type", ""))
	var out: Array[Card] = []
	for c in info.get("matched", []):
		out.append(c)
	return out

# Plain normal trio (no Joker involved). Shared by resolve_matches and resolve_matches_with_info.
func _resolve_plain_match(card_type: String) -> Array[Card]:
	var matched: Array[Card] = []
	var kept: Array[Card] = []
	for c in cards:
		if c.type == card_type and matched.size() < 3:
			matched.append(c)
		else:
			kept.append(c)
	if matched.size() < 3:
		return []
	cards = kept
	for c in matched:
		c.state = Card.State.REMOVED
	return matched

# Resolves one trio using the shared JokerRules: normal trio, first eligible pair + Joker, or
# three Jokers. `remaining_counts` is what is still outside the zone (J-1 reads it to decide
# whether a pair really needs the Joker). Returns {"matched": Array[Card], "joker_id": String,
# "joker_as_type": String, "kind": String}. For a pair completed by the Joker, joker_id names the
# Joker card that was used and joker_as_type is the type card it assumed (UI chameleon effect).
func resolve_matches_with_info(card_type: String, remaining_counts: Dictionary = {}) -> Dictionary:
	# Hot path without Jokers: same algorithm as before, no dictionary allocations beyond the result.
	var has_joker := card_type == CardTypeRegistry.JOKER or _joker_count > 0
	if not has_joker:
		last_joker_id = ""
		last_joker_as_type = ""
		var plain_matched := _resolve_plain_match(card_type)
		return {
			"matched": plain_matched,
			"joker_id": "",
			"joker_as_type": "",
			"kind": "trio" if not plain_matched.is_empty() else "",
		}
	var counts := {}
	var type_order: Array = []
	for c in cards:
		if not counts.has(c.type):
			type_order.append(c.type)
		counts[c.type] = int(counts.get(c.type, 0)) + 1
	var decision := JokerRules.resolve_after_add(counts, card_type, type_order, remaining_counts)
	var removes: Dictionary = decision.get("removes", {})
	if removes.is_empty():
		last_joker_id = ""
		last_joker_as_type = ""
		return {"matched": [], "joker_id": "", "joker_as_type": "", "kind": ""}
	var left := {}
	for t in removes:
		left[str(t)] = int(removes[t])
	var matched: Array[Card] = []
	var kept: Array[Card] = []
	var joker_id := ""
	for c in cards:
		if int(left.get(c.type, 0)) > 0:
			left[c.type] = int(left[c.type]) - 1
			matched.append(c)
			if c.type == CardTypeRegistry.JOKER and decision["joker_used"] and joker_id == "":
				joker_id = c.id
		else:
			kept.append(c)
	cards = kept
	_joker_count = 0
	for c in cards:
		if c.type == CardTypeRegistry.JOKER:
			_joker_count += 1
	for c in matched:
		c.state = Card.State.REMOVED
	var assumed := str(decision["type"]) if decision["joker_used"] else ""
	last_joker_id = joker_id
	last_joker_as_type = assumed
	return {
		"matched": matched,
		"joker_id": joker_id,
		"joker_as_type": assumed,
		"kind": str(decision["kind"]),
	}

func take_last(count: int) -> Array[Card]:
	count = mini(count, cards.size())
	if count <= 0:
		return []
	var start: int = cards.size() - count
	var taken: Array[Card] = cards.slice(start)
	cards = cards.slice(0, start)
	for c in taken:
		if c.type == CardTypeRegistry.JOKER:
			_joker_count = maxi(0, _joker_count - 1)
	return taken

func take_first(count: int) -> Array[Card]:
	count = mini(count, cards.size())
	if count <= 0:
		return []
	var taken: Array[Card] = cards.slice(0, count)
	cards = cards.slice(count)
	for c in taken:
		if c.type == CardTypeRegistry.JOKER:
			_joker_count = maxi(0, _joker_count - 1)
	return taken

func remove_last() -> Card:
	if cards.is_empty():
		return null
	var removed: Card = cards.pop_back()
	if removed.type == CardTypeRegistry.JOKER:
		_joker_count = maxi(0, _joker_count - 1)
	return removed

func remove_most_recent() -> Card:
	if cards.is_empty():
		return null
	var newest: Card = cards[0]
	var best := int(_add_seq.get(newest.id, -1))
	for i in range(1, cards.size()):
		var seq := int(_add_seq.get(cards[i].id, -1))
		if seq > best:
			best = seq
			newest = cards[i]
	cards.erase(newest)
	_add_seq.erase(newest.id)
	if newest.type == CardTypeRegistry.JOKER:
		_joker_count = maxi(0, _joker_count - 1)
	return newest
