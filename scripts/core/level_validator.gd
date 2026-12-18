class_name LevelValidator
extends RefCounted

const MAX_OVERLAP := 0.75
const OVERLAP_EPSILON := 0.001

static func validate(level: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	var cards = level.get("cards", [])
	var ids := {}
	var normal_counts := {}
	var joker_cards := 0

	if not (cards is Array) or cards.size() == 0:
		errors.append("level has no cards")

	var card_size := float(level.get("card_size", 48.0))

	for cdata in cards:
		var id := str(cdata.get("id", ""))
		if id == "":
			errors.append("card missing id")
		elif ids.has(id):
			errors.append("duplicate card id: %s" % id)
		else:
			ids[id] = true
		var type := str(cdata.get("type", ""))
		if type == "":
			errors.append("card %s missing type" % id)
		if type == CardTypeRegistry.JOKER:
			joker_cards += 1
		else:
			normal_counts[type] = int(normal_counts.get(type, 0)) + 1
		if cdata is Dictionary and cdata.has("lock_kind"):
			var lock_kind := str(cdata.get("lock_kind", ""))
			if not LockRules.KINDS.has(lock_kind):
				errors.append("card %s lock_kind '%s' must be '', 'vine' or 'stone'" % [id, lock_kind])
			elif lock_kind == LockRules.STONE:
				if not _is_int_value(cdata.get("lock_trios_left", null)) or int(cdata.get("lock_trios_left", 0)) < 1:
					errors.append("card %s stone lock needs lock_trios_left >= 1" % id)
			elif lock_kind == LockRules.VINE and cdata.has("lock_trios_left"):
				if not _is_int_value(cdata.get("lock_trios_left", null)) or int(cdata.get("lock_trios_left", -1)) < 0:
					errors.append("card %s vine lock lock_trios_left must be 0" % id)

	_validate_spatial(level, cards, card_size, errors)
	_validate_available(level, errors)

	for deck in ["deck_a", "deck_b"]:
		var deck_arr = level.get(deck, [])
		if not (deck_arr is Array):
			errors.append("missing %s" % deck)
			continue
		for t in deck_arr:
			var ts := str(t)
			if ts == CardTypeRegistry.JOKER:
				errors.append("%s contains a Joker (Jokers are not allowed in Support Decks)" % deck)
				continue
			normal_counts[ts] = int(normal_counts.get(ts, 0)) + 1

	var mod_pairs := 0
	for t in normal_counts:
		var count := int(normal_counts[t])
		var mod := count % 3
		if mod == 0:
			continue
		if mod == 2:
			mod_pairs += 1
		else:
			errors.append("type '%s' has %d cards total (mod 3 must be 0 or 2 with Jokers)" % [t, count])
	if not JokerRules.counts_valid(normal_counts, joker_cards):
		errors.append("joker count %d does not match %d type(s) with mod 3 == 2 (J - P must be 0 or 3)" % [joker_cards, mod_pairs])

	if int(level.get("clearing_capacity", 0)) <= 0:
		errors.append("clearing_capacity must be > 0")

	var thresholds = level.get("time_thresholds", {})
	if not thresholds.has("three_stars") or not thresholds.has("two_stars"):
		errors.append("missing time_thresholds (three_stars/two_stars)")

	var time_limit = float(level.get("time_limit", 0.0))
	if time_limit > 0.0 and thresholds.has("two_stars") and time_limit <= float(thresholds["two_stars"]):
		errors.append("time_limit must be greater than two_stars")

	for deck in ["deck_a", "deck_b"]:
		if not level.has(deck) or not (level[deck] is Array):
			errors.append("missing %s" % deck)

	_validate_hero_card(level, errors)
	_validate_mechanics(level, errors)
	_validate_locks_and_orders_coherence(level, cards, normal_counts, joker_cards, errors)

	return {"valid": errors.is_empty(), "errors": errors}

# mechanics is optional; when present every block is checked (unknown keys, types and ranges).
# Absent = all mechanics off, so Levels 1-15 are unchanged.
static func _validate_mechanics(level: Dictionary, errors: Array[String]) -> void:
	if not level.has("mechanics"):
		return
	if not (level["mechanics"] is Dictionary):
		errors.append("mechanics must be an object")
		return
	var mechanics: Dictionary = level["mechanics"]
	_check_unknown_keys(mechanics, LevelMechanics.BLOCKS, "mechanics", errors)
	var mechanics_obj := LevelMechanics.from_dict(mechanics)
	if mechanics_obj.has_joker() and mechanics.has("joker") and mechanics["joker"] is Dictionary:
		var actual_jokers := 0
		var cards = level.get("cards", [])
		if cards is Array:
			for cdata in cards:
				if str(cdata.get("type", "")) == CardTypeRegistry.JOKER:
					actual_jokers += 1
		if actual_jokers != mechanics_obj.joker_board:
			errors.append("mechanics.joker.board is %d but level has %d Joker card(s)" % [mechanics_obj.joker_board, actual_jokers])
	if mechanics.has("veil"):
		_validate_mechanics_veil(mechanics["veil"], errors)
	if mechanics.has("joker"):
		_validate_mechanics_joker(mechanics["joker"], errors)
	if mechanics.has("locks"):
		_validate_mechanics_locks(mechanics["locks"], errors)
	if mechanics.has("orders"):
		_validate_mechanics_orders(mechanics["orders"], errors)
	if mechanics.has("gust"):
		_validate_mechanics_gust(mechanics["gust"], errors)
	if mechanics.has("invasion"):
		_validate_mechanics_invasion(mechanics["invasion"], errors)

static func _validate_mechanics_veil(block, errors: Array[String]) -> void:
	if not (block is Dictionary):
		errors.append("mechanics.veil must be an object")
		return
	_check_unknown_keys(block, ["buried", "blind"], "mechanics.veil", errors)
	if block.has("buried"):
		var buried = block["buried"]
		if not _is_number_value(buried) or float(buried) < 0.0 or float(buried) > 1.0:
			errors.append("mechanics.veil.buried must be a number between 0 and 1")
	if block.has("blind"):
		if not _is_int_value(block["blind"]) or int(block["blind"]) < 0 or int(block["blind"]) > LevelMechanics.MAX_BLIND:
			errors.append("mechanics.veil.blind must be an integer between 0 and %d" % LevelMechanics.MAX_BLIND)

static func _validate_mechanics_joker(block, errors: Array[String]) -> void:
	if not (block is Dictionary):
		errors.append("mechanics.joker must be an object")
		return
	_check_unknown_keys(block, ["board"], "mechanics.joker", errors)
	if block.has("board"):
		if not _is_int_value(block["board"]) or int(block["board"]) < 0 or int(block["board"]) > LevelMechanics.MAX_JOKER_BOARD:
			errors.append("mechanics.joker.board must be an integer between 0 and %d" % LevelMechanics.MAX_JOKER_BOARD)

static func _validate_mechanics_locks(block, errors: Array[String]) -> void:
	if not (block is Dictionary):
		errors.append("mechanics.locks must be an object")
		return
	_check_unknown_keys(block, ["vine", "stone"], "mechanics.locks", errors)
	if block.has("vine"):
		if not _is_int_value(block["vine"]) or int(block["vine"]) < 0:
			errors.append("mechanics.locks.vine must be an integer >= 0")
	if block.has("stone"):
		var stone = block["stone"]
		if not (stone is Array):
			errors.append("mechanics.locks.stone must be an array")
			return
		for i in stone.size():
			var entry = stone[i]
			var path := "mechanics.locks.stone[%d]" % i
			if not (entry is Dictionary):
				errors.append("%s must be an object" % path)
				continue
			_check_unknown_keys(entry, ["count", "trios"], path, errors)
			if not _is_int_value(entry.get("count", null)) or int(entry.get("count", -1)) < 1:
				errors.append("%s.count must be an integer >= 1" % path)
			if not _is_int_value(entry.get("trios", null)) or int(entry.get("trios", -1)) < 1:
				errors.append("%s.trios must be an integer >= 1" % path)

static func _validate_mechanics_orders(block, errors: Array[String]) -> void:
	if not (block is Array):
		errors.append("mechanics.orders must be an array")
		return
	if block.size() > LevelMechanics.MAX_ORDERS:
		errors.append("mechanics.orders must have at most %d entries" % LevelMechanics.MAX_ORDERS)
	for i in block.size():
		var entry = block[i]
		var path := "mechanics.orders[%d]" % i
		if not (entry is Dictionary):
			errors.append("%s must be an object" % path)
			continue
		_check_unknown_keys(entry, ["type", "trios", "within"], path, errors)
		var order_type = entry.get("type", null)
		var type_name := str(order_type) if order_type != null else ""
		if not (order_type is String) or type_name == "" or not (CardTypeRegistry.is_normal_type(type_name) or type_name == LevelMechanics.ANY_HERO):
			errors.append("%s.type '%s' is not a Card Type or '%s'" % [path, type_name, LevelMechanics.ANY_HERO])
		if not _is_int_value(entry.get("trios", null)) or int(entry.get("trios", 0)) < 1:
			errors.append("%s.trios must be an integer >= 1" % path)
		if not _is_int_value(entry.get("within", null)) or int(entry.get("within", -1)) < 0:
			errors.append("%s.within must be an integer >= 0" % path)

static func _validate_mechanics_gust(block, errors: Array[String]) -> void:
	if not (block is Dictionary):
		errors.append("mechanics.gust must be an object")
		return
	_check_unknown_keys(block, ["every", "veil"], "mechanics.gust", errors)
	if not _is_int_value(block.get("every", null)) or int(block.get("every", 0)) < 1:
		errors.append("mechanics.gust.every must be an integer >= 1")
	if not _is_int_value(block.get("veil", null)) or int(block.get("veil", 0)) < 1 or int(block.get("veil", 0)) > LevelMechanics.MAX_GUST_VEIL:
		errors.append("mechanics.gust.veil must be an integer between 1 and %d" % LevelMechanics.MAX_GUST_VEIL)

static func _validate_mechanics_invasion(block, errors: Array[String]) -> void:
	if not (block is Dictionary):
		errors.append("mechanics.invasion must be an object")
		return
	_check_unknown_keys(block, ["every"], "mechanics.invasion", errors)
	if not _is_int_value(block.get("every", null)) or int(block.get("every", 0)) < 1:
		errors.append("mechanics.invasion.every must be an integer >= 1")

# Coherence of locks/orders with the explicit board/deck:
# - locks.vine/stone need enough eligible (non-Joker) board cards; when the cards carry explicit
#   lock fields they must match the mechanics block and leave each vine-locked type able to open
#   (3 unlocked cards of the type, or 2 + a Joker).
# - each order type must appear in the Level (cards or Support Decks); "any_hero" needs at
#   least one hero Card Type in the Level.
static func _validate_locks_and_orders_coherence(level: Dictionary, cards, normal_counts: Dictionary, joker_cards: int, errors: Array[String]) -> void:
	var mechanics_obj := LevelMechanics.new()
	if level.has("mechanics") and level["mechanics"] is Dictionary:
		mechanics_obj = LevelMechanics.from_dict(level["mechanics"])
	var has_lock_fields := false
	if cards is Array:
		for cdata in cards:
			if cdata is Dictionary and cdata.has("lock_kind"):
				has_lock_fields = true
				break
	if mechanics_obj.has_locks() and cards is Array:
		var eligible := 0
		for cdata in cards:
			if cdata is Dictionary and str(cdata.get("type", "")) != CardTypeRegistry.JOKER:
				eligible += 1
		if mechanics_obj.locks_vine > eligible:
			errors.append("mechanics.locks.vine %d exceeds %d eligible board cards" % [mechanics_obj.locks_vine, eligible])
		var total_stone := 0
		for entry in mechanics_obj.locks_stone:
			total_stone += int(entry.get("count", 0))
		if mechanics_obj.locks_vine + total_stone > eligible:
			errors.append("mechanics.locks need %d cards but only %d eligible board cards exist" % [mechanics_obj.locks_vine + total_stone, eligible])
	if (mechanics_obj.has_locks() or has_lock_fields) and cards is Array:
		var actual_vine := 0
		var actual_stone_trios: Array = []
		var locked_by_type := {}
		var vine_by_type := {}
		for cdata in cards:
			if not (cdata is Dictionary):
				continue
			var card_type := str(cdata.get("type", ""))
			if card_type == CardTypeRegistry.JOKER:
				continue
			var kind := str(cdata.get("lock_kind", ""))
			if kind == LockRules.VINE:
				actual_vine += 1
				locked_by_type[card_type] = int(locked_by_type.get(card_type, 0)) + 1
				vine_by_type[card_type] = int(vine_by_type.get(card_type, 0)) + 1
			elif kind == LockRules.STONE:
				actual_stone_trios.append(int(cdata.get("lock_trios_left", 0)))
				locked_by_type[card_type] = int(locked_by_type.get(card_type, 0)) + 1
		if mechanics_obj.has_locks() and has_lock_fields:
			if actual_vine != mechanics_obj.locks_vine:
				errors.append("mechanics.locks.vine is %d but level has %d vine-locked card(s)" % [mechanics_obj.locks_vine, actual_vine])
			var expected_stone_trios: Array = []
			for entry in mechanics_obj.locks_stone:
				for _i in int(entry.get("count", 0)):
					expected_stone_trios.append(int(entry.get("trios", 1)))
			expected_stone_trios.sort()
			actual_stone_trios.sort()
			if actual_stone_trios != expected_stone_trios:
				errors.append("mechanics.locks.stone does not match the stone-locked cards")
		for raw_type in vine_by_type:
			var card_type := str(raw_type)
			var total := int(normal_counts.get(card_type, 0))
			var unlocked := total - int(locked_by_type.get(card_type, 0))
			var can_open := unlocked >= 3 or (unlocked >= 2 and joker_cards >= 1)
			if not can_open:
				errors.append("type '%s' has vine locks that can never open (needs 3 unlocked cards or 2 + a Joker)" % card_type)
	if mechanics_obj.has_invasion():
		var support_deck_cards := 0
		if level.get("deck") is Array:
			support_deck_cards += (level["deck"] as Array).size()
		if level.get("deck_a") is Array:
			support_deck_cards += (level["deck_a"] as Array).size()
		if level.get("deck_b") is Array:
			support_deck_cards += (level["deck_b"] as Array).size()
		if support_deck_cards <= 0:
			errors.append("mechanics.invasion requires Support Decks (deck/deck_a/deck_b must not be empty)")
	if mechanics_obj.has_orders():
		for i in mechanics_obj.orders.size():
			var order: Dictionary = mechanics_obj.orders[i]
			var order_type := str(order.get("type", ""))
			if order_type == LevelMechanics.ANY_HERO:
				var has_hero := false
				for raw_type in normal_counts:
					if CardTypeRegistry.is_hero_type(str(raw_type)):
						has_hero = true
						break
				if not has_hero:
					errors.append("mechanics.orders[%d].type 'any_hero' has no hero Card Type in the Level" % i)
			elif not normal_counts.has(order_type):
				errors.append("mechanics.orders[%d].type '%s' does not appear in the Level" % [i, order_type])

static func _check_unknown_keys(block: Dictionary, allowed: Array, path: String, errors: Array[String]) -> void:
	for key in block:
		if not allowed.has(str(key)):
			errors.append("%s: unknown key '%s'" % [path, str(key)])

static func _is_int_value(value) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	if typeof(value) == TYPE_FLOAT:
		return is_finite(value) and value == floorf(value)
	return false

static func _is_number_value(value) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	return typeof(value) == TYPE_FLOAT and is_finite(value)

# hero_card is optional; when present it needs id/hero/art and a hero known to HeroRoster.
static func _validate_hero_card(level: Dictionary, errors: Array[String]) -> void:
	if not level.has("hero_card"):
		return
	if not (level["hero_card"] is Dictionary):
		errors.append("hero_card must be an object")
		return
	var card := LevelLoader.hero_card_of(level)
	for key in ["id", "hero", "art"]:
		if str(card[key]) == "":
			errors.append("hero_card.%s must not be empty" % key)
	if str(card["hero"]) != "" and not HeroRoster.is_known_hero(str(card["hero"])):
		errors.append("hero_card.hero '%s' is not in HeroRoster" % str(card["hero"]))
	if str(card["bg"]) != "" and not LevelLoader.CARD_BACKGROUNDS.has(str(card["bg"])):
		errors.append("hero_card.bg '%s' is not one of %s" % [str(card["bg"]), str(LevelLoader.CARD_BACKGROUNDS)])

# Hero Card ids must be unique across Levels. `levels` maps level id -> level dict (or
# raw JSON). Returns error strings (empty = ok).
static func duplicate_hero_card_ids(levels: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var owner := {}
	for level_id in levels:
		var card_id := str(LevelLoader.hero_card_of(levels[level_id]).get("id", ""))
		if card_id == "":
			continue
		if owner.has(card_id):
			errors.append("hero_card id '%s' used by Levels %s and %s" % [card_id, str(owner[card_id]), str(level_id)])
		else:
			owner[card_id] = level_id
	return errors

static func _validate_spatial(level: Dictionary, cards: Array, card_size: float, errors: Array[String]) -> void:
	var width := float(level.get("board_width", 0.0))
	var height := float(level.get("board_height", 0.0))
	if width > 0.0 and height > 0.0:
		for cdata in cards:
			var id := str(cdata.get("id", ""))
			var x := float(cdata.get("x", -1.0))
			var y := float(cdata.get("y", -1.0))
			if x < 0.0 or x + card_size > width + 0.01:
				errors.append("card %s out of bounds horizontally" % id)
			if y < 0.0 or y + card_size > height + 0.01:
				errors.append("card %s out of bounds vertically" % id)

	var layer0_seen := {}
	for cdata in cards:
		if int(cdata.get("layer", 0)) != 0:
			continue
		var key := "%d,%d" % [int(cdata.get("x", 0)), int(cdata.get("y", 0))]
		if layer0_seen.has(key):
			errors.append("layer-0 cards stacked silently at %s" % key)
		layer0_seen[key] = true

	# Cards of one layer never overlap (the board is grid-aligned).
	for i in cards.size():
		var rect_i := _card_rect(cards[i], card_size)
		for j in range(i + 1, cards.size()):
			if int(cards[i].get("layer", 0)) != int(cards[j].get("layer", 0)):
				continue
			if _rects_overlap(rect_i, _card_rect(cards[j], card_size)):
				errors.append("cards %s and %s overlap on layer %d" % [str(cards[i].get("id", "")), str(cards[j].get("id", "")), int(cards[i].get("layer", 0))])

	# A card must stay recognisable under the layer right above it: no single
	# card of the next layer may hide more than MAX_OVERLAP of it. (Layers two or
	# more apart may line up exactly, as in a stacked pyramid.)
	for i in cards.size():
		var cdata = cards[i]
		var rect := _card_rect(cdata, card_size)
		var cov := 0.0
		for j in cards.size():
			if i == j:
				continue
			var odata = cards[j]
			if int(odata.get("layer", 0)) != int(cdata.get("layer", 0)) + 1:
				continue
			cov = maxf(cov, BoardSpatialRules.coverage(rect, _card_rect(odata, card_size)))
		if cov > MAX_OVERLAP + OVERLAP_EPSILON:
			errors.append("card %s overlaps a covering card by %.2f (max %.2f)" % [str(cdata.get("id", "")), cov, MAX_OVERLAP])

# Free cards are counted with the same blocking rule the runtime uses
# (BoardSpatialRules, shared with BoardManager and BoardPipeline).
static func _validate_available(level: Dictionary, errors: Array[String]) -> void:
	if free_card_count(level) < 1:
		errors.append("level has no available cards")

# Cards not blocked at the start of the level (10%-area rule of BoardSpatialRules).
static func free_card_count(level: Dictionary) -> int:
	var cards: Array = level.get("cards", [])
	var card_size := float(level.get("card_size", 48.0))
	var available := 0
	for i in cards.size():
		var cdata = cards[i]
		var c_rect := _card_rect(cdata, card_size)
		var blocked := false
		for j in cards.size():
			if j == i:
				continue
			var odata = cards[j]
			if BoardSpatialRules.blocks_with_layers(c_rect, _card_rect(odata, card_size), int(cdata.get("layer", 0)), int(odata.get("layer", 0))):
				blocked = true
				break
		if not blocked:
			available += 1
	return available

static func _card_rect(cdata, card_size: float) -> Rect2:
	return Rect2(Vector2(float(cdata.get("x", 0)), float(cdata.get("y", 0))), Vector2(card_size, card_size))

# True overlap with positive area (touching edges do not count).
static func _rects_overlap(a: Rect2, b: Rect2) -> bool:
	return a.position.x + OVERLAP_EPSILON < b.end.x and b.position.x + OVERLAP_EPSILON < a.end.x \
		and a.position.y + OVERLAP_EPSILON < b.end.y and b.position.y + OVERLAP_EPSILON < a.end.y
