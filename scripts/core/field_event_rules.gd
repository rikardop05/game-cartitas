class_name FieldEventRules
extends RefCounted

# Shared deterministic rules for Gust (vendaval) and Invasion:
# - History-derived card-play counters (Undo moves the counter back but never undoes an event).
# - Gust picks up to K free, non-veiled cards of distinct types (never two blind cards of the
#   same type free at once), seeded by Level seed + gust number.
# - Invasion position is on the Board's quarter-card grid inside the board bounds, on the layer
#   above the highest card it covers, seeded by Level seed + invasion number.

const GUST_SALT := 0x9E3779B9
const INVASION_SALT := 0xBF58476D
const CARD_PLAY_TYPES := ["SELECT_CARD", "SELECT_DECK_CARD", "RETURN_FROM_RESERVE"]

static func rng_for(seed_value: int, event_number: int, salt: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = (int(seed_value) * 1103515245 + int(event_number) * 2654435761 + int(salt)) & 0x7FFFFFFF
	return rng

static func initial_state() -> Dictionary:
	return {
		"effective_card_plays": 0,
		"gust_events": 0,
		"invasion_streak": 0,
		"invasion_events": 0,
		"play_stack": [],
		"next_play_seq": 0,
		"invasion_anchors": [],
	}

# Advances a derived state by one action (history entries append; Undo moves the counters back
# while occurred gust/invasion events stay monotonic).
static func advance_state(state: Dictionary, action: Dictionary, gust_every: int, invasion_every: int) -> void:
	var action_type := str(action.get("type", ""))
	if CARD_PLAY_TYPES.has(action_type):
		var effective := int(state.get("effective_card_plays", 0)) + 1
		state["effective_card_plays"] = effective
		var stack: Array = state.get("play_stack", [])
		if not state.has("play_stack"):
			state["play_stack"] = stack
		var card_id := str(action.get("card_id", ""))
		var seq := int(state.get("next_play_seq", 0))
		state["next_play_seq"] = seq + 1
		stack.append({"id": card_id, "seq": seq, "trio": bool(action.get("trio", false))})
		if gust_every > 0 and effective % gust_every == 0:
			state["gust_events"] = int(state.get("gust_events", 0)) + 1
		if invasion_every > 0:
			if bool(action.get("trio", false)):
				state["invasion_streak"] = 0
			else:
				var streak := int(state.get("invasion_streak", 0)) + 1
				if streak >= invasion_every:
					state["invasion_events"] = int(state.get("invasion_events", 0)) + 1
					var anchors: Array = state.get("invasion_anchors", [])
					if not state.has("invasion_anchors"):
						state["invasion_anchors"] = anchors
					anchors.append(seq)
					streak = 0
				state["invasion_streak"] = streak
	elif action_type == "USE_UNDO":
		var effective := int(state.get("effective_card_plays", 0))
		if effective > 0:
			state["effective_card_plays"] = effective - 1
		var stack: Array = state.get("play_stack", [])
		if invasion_every > 0 and not stack.is_empty():
			var undone_id := str(action.get("undone_card_id", ""))
			var match_index := -1
			for i in range(stack.size() - 1, -1, -1):
				if undone_id == "" or str(stack[i].get("id", "")) == undone_id:
					match_index = i
					break
			if match_index < 0:
				match_index = stack.size() - 1
			stack.remove_at(match_index)
			# Re-derive the sequence instead of restoring the undone entry's old streak: the
			# later plays are still there and their trios/invasions still count.
			state["invasion_streak"] = _streak_from_stack(stack, state.get("invasion_anchors", []))

# Current invasion streak over the remaining plays. Trios reset it, and so does every invasion
# that already occurred: an event is never undone, so its reset stays anchored to the play
# sequence even when the play that fired it is removed from the stack.
static func _streak_from_stack(stack: Array, anchors: Array) -> int:
	var streak := 0
	var anchor_index := 0
	for entry in stack:
		var seq := int(entry.get("seq", -1))
		while anchor_index < anchors.size() and int(anchors[anchor_index]) < seq:
			streak = 0
			anchor_index += 1
		if bool(entry.get("trio", false)):
			streak = 0
		else:
			streak += 1
			if anchor_index < anchors.size() and int(anchors[anchor_index]) == seq:
				streak = 0
				anchor_index += 1
	while anchor_index < anchors.size():
		streak = 0
		anchor_index += 1
	return streak

# Scans the action history and derives:
# effective_card_plays (card plays minus Undo), gust_events (monotonic), gust_fired_last,
# moves_until_gust / gust_next, invasion_events (monotonic), current invasion_streak.
static func history_state(history: Array, gust_every: int, invasion_every: int) -> Dictionary:
	var state := initial_state()
	var gust_fired_last := false
	for raw_action in history:
		if not (raw_action is Dictionary):
			continue
		var action: Dictionary = raw_action
		gust_fired_last = false
		var before_gust := int(state["gust_events"])
		advance_state(state, action, gust_every, invasion_every)
		if int(state["gust_events"]) > before_gust:
			gust_fired_last = true
	var effective := int(state["effective_card_plays"])
	var moves_until_gust := 0
	var gust_next := false
	if gust_every > 0:
		moves_until_gust = gust_every - (effective % gust_every)
		gust_next = moves_until_gust == 1
	return {
		"effective_card_plays": effective,
		"gust_events": int(state["gust_events"]),
		"gust_fired_last": gust_fired_last,
		"moves_until_gust": moves_until_gust,
		"gust_next": gust_next,
		"invasion_streak": int(state["invasion_streak"]),
		"invasion_events": int(state["invasion_events"]),
	}

# Re-veils up to `count` free, non-veiled cards; never picks a type that already has a free
# blind card, nor two cards of the same type in the same gust.
static func pick_gust_cards(cards: Array, count: int, seed_value: int, gust_number: int) -> Array:
	var out: Array = []
	if count <= 0:
		return out
	var used_types := {}
	for raw_card in cards:
		if not (raw_card is Card):
			continue
		var card: Card = raw_card
		if card.is_removed() or card.location != Card.Location.BOARD:
			continue
		if card.blind and card.state == Card.State.AVAILABLE:
			used_types[card.type] = true
	var eligible: Array = []
	for raw_card in cards:
		if not (raw_card is Card):
			continue
		var card: Card = raw_card
		if card.is_removed() or card.location != Card.Location.BOARD:
			continue
		if card.state != Card.State.AVAILABLE or card.veiled:
			continue
		eligible.append(card)
	var rng := rng_for(seed_value, gust_number, GUST_SALT)
	for i in range(eligible.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = eligible[i]
		eligible[i] = eligible[j]
		eligible[j] = tmp
	for raw_card in eligible:
		if out.size() >= count:
			break
		var card: Card = raw_card
		if used_types.has(card.type):
			continue
		used_types[card.type] = true
		out.append(card)
	return out

# Next deck due for an invasion: A, B, A... (fallback to the other when empty; "" when both empty).
static func next_deck(deck_a_count: int, deck_b_count: int, invasion_number: int) -> String:
	var prefer_a := (int(invasion_number) % 2) == 1
	if prefer_a:
		if deck_a_count > 0:
			return "a"
		if deck_b_count > 0:
			return "b"
	else:
		if deck_b_count > 0:
			return "b"
		if deck_a_count > 0:
			return "a"
	return ""

static func invasion_warning_deck(invasion_streak: int, every: int, deck_a_count: int, deck_b_count: int, next_invasion_number: int) -> String:
	if every <= 0:
		return ""
	if invasion_streak < every - 1:
		return ""
	return next_deck(deck_a_count, deck_b_count, next_invasion_number)

static func invasion_placement(board_cards: Array, board_width: float, board_height: float, card_size: float, seed_value: int, invasion_number: int) -> Dictionary:
	var cs := card_size if card_size > 0.0 else 48.0
	var width := board_width
	var height := board_height
	var max_right := 0.0
	var max_bottom := 0.0
	var active_cards: Array = []
	for raw_card in board_cards:
		if not (raw_card is Card):
			continue
		var card: Card = raw_card
		if card.is_removed() or card.location != Card.Location.BOARD:
			continue
		active_cards.append(card)
		max_right = maxf(max_right, card.position.x + cs)
		max_bottom = maxf(max_bottom, card.position.y + cs)
	if width <= 0.0:
		width = max_right if max_right > 0.0 else cs
	if height <= 0.0:
		height = max_bottom if max_bottom > 0.0 else cs
	var max_x := maxf(0.0, width - cs)
	var max_y := maxf(0.0, height - cs)
	var step := cs / 4.0
	var cols := int(floor(max_x / step + 0.00001)) + 1
	var rows := int(floor(max_y / step + 0.00001)) + 1
	var total := maxi(1, cols * rows)
	var rng := rng_for(seed_value, invasion_number, INVASION_SALT)
	var index := rng.randi_range(0, total - 1)
	var col := index % cols
	var row := int(index / cols)
	var position := Vector2(float(col) * step, float(row) * step)
	var new_rect := Rect2(position, Vector2(cs, cs))
	var highest_covered := -1
	for raw_card in active_cards:
		var card: Card = raw_card
		if new_rect.intersects(card.get_display_rect()):
			highest_covered = maxi(highest_covered, card.layer)
	var layer := highest_covered + 1 if highest_covered >= 0 else 0
	return {"position": position, "layer": layer}
