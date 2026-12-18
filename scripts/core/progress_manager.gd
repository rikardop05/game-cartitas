class_name ProgressManager
extends RefCounted

const DEFAULT_INVENTORY := {"hold": 3, "undo": 3, "refresh": 2}
# Endless Mode opens once Level 15 is beaten (decision D-P1). Fixed on purpose: it does NOT
# follow the last shipped Level file, so adding Levels 16-30 preserves existing saves/unlocks.
const ENDLESS_UNLOCK_LEVEL := 15
const MEMORY_TABLE_COUNT := 5

var inventory: Dictionary = {}
var levels: Dictionary = {}
var unlocked_level: int = 1
var endless_best: int = 0
# Rounds cleared in the run that set endless_best.
var endless_best_rounds: int = 0
# Modo Memoria (save v3): {table_id: {completed, best_score, best_attempts, best_time}}.
var memory: Dictionary = {}

# First-run tutorial finished or skipped (save v2; SaveManager.migrate sets it for old players).
var tutorial_done := false
# Hints shown only the first few times: {hint_id: times shown} (e.g. "covered_card").
var hints_seen: Dictionary = {}
# Ids of final arts (data/rewards.json) whose reveal was already shown. The unlock itself comes from the
# medal total (final_art_earned); this list only says the reveal must not play again.
var final_art_unlocked: Array[String] = []

func _init() -> void:
	inventory = DEFAULT_INVENTORY.duplicate()
	levels = {}
	unlocked_level = 1
	endless_best = 0
	endless_best_rounds = 0
	collection = {}
	tutorial_done = false
	hints_seen = {}
	final_art_unlocked = []
	memory = {}

# Hero Card Collection: {card_id: {"level": level_id, "seen": bool}}.
var collection: Dictionary = {}

func get_inventory() -> Dictionary:
	return inventory.duplicate()

func is_level_completed(level_id) -> bool:
	return bool(levels.get(str(level_id), {}).get("completed", false))

func get_stars(level_id) -> int:
	return int(levels.get(str(level_id), {}).get("stars", 0))

func get_unlocked_level() -> int:
	return unlocked_level

func total_stars() -> int:
	var total := 0
	for key in levels:
		total += int(levels[key].get("stars", 0))
	return total

func is_level_unlocked(level_id) -> bool:
	return int(level_id) <= unlocked_level

# Rewards are granted on the first victory only, so replays improve stars but
# cannot farm powers. Returns the rewards actually granted.
func record_victory(level_id, stars: int, rewards: Array) -> Array:
	var key := str(level_id)
	var entry: Dictionary = levels.get(key, {})
	var first_win := not bool(entry.get("completed", false))
	entry["completed"] = true
	entry["stars"] = maxi(int(entry.get("stars", 0)), stars)
	levels[key] = entry
	var granted: Array = []
	if first_win:
		for r in rewards:
			var rtype := str(r.get("type", ""))
			var qty := int(r.get("quantity", 0))
			inventory[rtype] = int(inventory.get(rtype, 0)) + qty
			granted.append(r)
	var next := int(level_id) + 1
	if next > unlocked_level:
		unlocked_level = next
	return granted

# Grants the Level's Hero Card when the win has 3 stars and the card is not owned yet.
# `hero_card` is the Level's {"id","hero","art"} (empty = the Level has none). Returns the
# new card as {"id","hero","art","level"}, or {} when nothing was granted (fewer than
# 3 stars, no card, already owned). Call it only for campaign wins: Endless never grants.
func grant_hero_card(level_id, stars: int, hero_card: Dictionary) -> Dictionary:
	var card_id := str(hero_card.get("id", ""))
	if stars < 3 or card_id == "" or collection.has(card_id):
		return {}
	collection[card_id] = {"level": str(level_id), "seen": false}
	var card := hero_card.duplicate()
	card["level"] = str(level_id)
	return card

# The Level's medal (decision O-7): every Level won with 3 stars gives its medal, the first win included
# (together with the Hero Card). One medal per Level, kept forever. A Level without a hero_card has no
# medal. Returns true when the medal is new.
func grant_medal(level_id, stars: int, hero_card: Dictionary) -> bool:
	var card_id := str(hero_card.get("id", ""))
	if stars < 3 or card_id == "" or has_medal(level_id):
		return false
	var key := str(level_id)
	var entry: Dictionary = levels.get(key, {})
	entry["medal"] = true
	levels[key] = entry
	return true

# Save migration: saves made while the medal needed a repeat win. Every Level already at 3 stars that has a
# Hero Card gets its medal (silently: no result screen, no animation). `cards_by_level` is
# LevelLoader.hero_cards_by_level(). Returns how many medals were added.
func migrate_medals(cards_by_level: Dictionary) -> int:
	var added := 0
	for key in levels.keys():
		if not (levels[key] is Dictionary):
			continue
		var entry: Dictionary = levels[key]
		if int(entry.get("stars", 0)) >= 3 and not bool(entry.get("medal", false)) and cards_by_level.has(str(key)):
			entry["medal"] = true
			levels[key] = entry
			added += 1
	return added

func has_medal(level_id) -> bool:
	return bool(levels.get(str(level_id), {}).get("medal", false))

func medal_count() -> int:
	var total := 0
	for key in levels:
		if levels[key] is Dictionary and bool(levels[key].get("medal", false)):
			total += 1
	return total

# `rule` is data/rewards.json "final_art" ({"id", "medals_required", "art"}). Earned (the Collection shows
# it) when the medal total reached the threshold, or when its reveal was already shown.
# `final_art_unlocked` (save key kept for old saves) records the arts whose REVEAL was shown, not the
# unlock itself: winning the medals unlocks the art even if the reveal never played.
func final_art_earned(rule: Dictionary, default_required: int) -> bool:
	var art_id := str(rule.get("id", ""))
	if art_id == "":
		return false
	if final_art_unlocked.has(art_id):
		return true
	var required := int(rule.get("medals_required", default_required))
	return required > 0 and medal_count() >= required

# True when the art is earned and its reveal was not shown yet (the reveal is pending).
func final_art_ready(rule: Dictionary, default_required: int) -> bool:
	var art_id := str(rule.get("id", ""))
	if art_id == "" or final_art_unlocked.has(art_id):
		return false
	return final_art_earned(rule, default_required)

func mark_final_art_shown(art_id: String) -> void:
	if art_id != "" and not final_art_unlocked.has(art_id):
		final_art_unlocked.append(art_id)

# --- Per-Level records (W4.5; also read by the map/detail, W4.6) -------------------------------

# Best clear time in seconds, or -1.0 when the Level has none yet.
func best_time(level_id) -> float:
	var entry = levels.get(str(level_id), {})
	if entry is Dictionary and entry.has("best_time"):
		return float(entry["best_time"])
	return -1.0

func best_combo(level_id) -> int:
	var entry = levels.get(str(level_id), {})
	return int(entry.get("best_combo", 0)) if entry is Dictionary else 0

func attempts(level_id) -> int:
	var entry = levels.get(str(level_id), {})
	return int(entry.get("attempts", 0)) if entry is Dictionary else 0

func level_bonuses(level_id) -> Array[String]:
	var out: Array[String] = []
	var entry = levels.get(str(level_id), {})
	if entry is Dictionary and entry.get("bonuses") is Array:
		for b in entry["bonuses"]:
			out.append(str(b))
	return out

# A lost or restarted attempt: the "first try" bonus needs this to be 0 at the win.
func record_failed_attempt(level_id) -> void:
	var key := str(level_id)
	var entry: Dictionary = levels.get(key, {})
	entry["attempts"] = int(entry.get("attempts", 0)) + 1
	levels[key] = entry

# Stores the stats of a campaign win. Returns true when `seconds` is a new best time.
func record_result(level_id, seconds: float, combo: int, bonuses: Array) -> bool:
	var key := str(level_id)
	var entry: Dictionary = levels.get(key, {})
	var previous := best_time(level_id)
	var new_best := previous < 0.0 or seconds < previous
	if new_best:
		entry["best_time"] = seconds
	entry["best_combo"] = maxi(int(entry.get("best_combo", 0)), combo)
	var kept: Array = []
	for b in level_bonuses(level_id):
		kept.append(b)
	for b in bonuses:
		if not kept.has(str(b)):
			kept.append(str(b))
	entry["bonuses"] = kept
	levels[key] = entry
	return new_best

# --- Modo Memoria (docs/spec-levels-16-30-memory.md §5.1 / §5.4) ---------------------------------

# Records a finished table. Returns true when `score` is a new score record (the first result always
# is). best_attempts and best_time belong to the run that set the score record; a lower or equal
# score only marks the table completed and keeps the existing record untouched.
func record_memory_result(table: int, score: int, attempts: int, seconds: float) -> bool:
	if table < 1 or table > MEMORY_TABLE_COUNT:
		return false
	var key := str(table)
	var previous: Dictionary = {}
	if memory.get(key) is Dictionary:
		previous = memory[key]
	var new_best := not previous.has("best_score") or score > int(previous.get("best_score", 0))
	var entry := {
		"completed": true,
		"best_score": maxi(0, score),
		"best_attempts": maxi(0, attempts),
		"best_time": maxf(0.0, seconds),
	}
	if not new_best:
		entry = {
			"completed": true,
			"best_score": int(previous.get("best_score", 0)),
			"best_attempts": int(previous.get("best_attempts", 0)),
			"best_time": float(previous.get("best_time", 0.0)),
		}
	memory[key] = entry
	return new_best

# Copy of a table's record; empty defaults when the table was never finished.
func memory_best(table: int) -> Dictionary:
	var entry = memory.get(str(table))
	if entry is Dictionary:
		return {
			"completed": bool(entry.get("completed", false)),
			"best_score": int(entry.get("best_score", 0)),
			"best_attempts": int(entry.get("best_attempts", 0)),
			"best_time": float(entry.get("best_time", 0.0)),
		}
	return {"completed": false, "best_score": 0, "best_attempts": 0, "best_time": 0.0}

func memory_completed(table: int) -> bool:
	var entry = memory.get(str(table))
	return entry is Dictionary and bool(entry.get("completed", false))

# Table 1 is open from the start (D-M1); table N opens when table N-1 was completed.
func is_memory_table_unlocked(table: int) -> bool:
	if table < 1 or table > MEMORY_TABLE_COUNT:
		return false
	return table == 1 or memory_completed(table - 1)

# --- First-time hints ----------------------------------------------------------------------------

func hint_count(hint_id: String) -> int:
	return int(hints_seen.get(hint_id, 0))

func note_hint(hint_id: String) -> void:
	hints_seen[hint_id] = hint_count(hint_id) + 1

func has_hero_card(card_id: String) -> bool:
	return collection.has(card_id)

func collection_count() -> int:
	return collection.size()

func is_card_seen(card_id: String) -> bool:
	return bool(collection.get(card_id, {}).get("seen", false))

func mark_seen(card_id: String) -> void:
	if collection.has(card_id):
		collection[card_id]["seen"] = true

func has_unseen() -> bool:
	for id in collection:
		if not bool(collection[id].get("seen", false)):
			return true
	return false

# Save migration: every Level already at 3 stars whose card is missing receives it as
# unseen (no reveal, only the "new" badge). `cards_by_level` maps level id -> hero_card
# (see LevelLoader.hero_cards_by_level). Returns how many cards were added.
func migrate_collection(cards_by_level: Dictionary) -> int:
	var added := 0
	for level_id in cards_by_level:
		var card_id := str(cards_by_level[level_id].get("id", ""))
		if card_id == "" or collection.has(card_id) or get_stars(level_id) < 3:
			continue
		collection[card_id] = {"level": str(level_id), "seen": false}
		added += 1
	return added

func reset() -> void:
	_init()

# Endless Mode opens once Level 15 is beaten. Fixed constant (not derived from the
# number of Level files), so Levels 16-30 do not move the requirement.
static func endless_unlock_level() -> int:
	return ENDLESS_UNLOCK_LEVEL

func is_endless_unlocked() -> bool:
	return is_level_completed(endless_unlock_level())

# Keeps the best score (and the rounds of that run). Returns true on a new best.
func record_endless_result(score: int, rounds: int) -> bool:
	if score <= endless_best:
		return false
	endless_best = score
	endless_best_rounds = rounds
	return true

func to_dict() -> Dictionary:
	return {
		"inventory": inventory.duplicate(),
		"levels": levels.duplicate(true),
		"unlocked_level": unlocked_level,
		"endless_best": endless_best,
		"endless_best_rounds": endless_best_rounds,
		"collection": collection.duplicate(true),
		"tutorial_done": tutorial_done,
		"hints_seen": hints_seen.duplicate(),
		"final_art_unlocked": final_art_unlocked.duplicate(),
		"memory": memory.duplicate(true),
	}

func from_dict(data: Dictionary) -> void:
	inventory = (data.get("inventory", DEFAULT_INVENTORY)).duplicate()
	levels = (data.get("levels", {})).duplicate(true)
	unlocked_level = int(data.get("unlocked_level", 1))
	endless_best = int(data.get("endless_best", 0))
	endless_best_rounds = int(data.get("endless_best_rounds", 0))
	collection = {}
	var raw_collection = data.get("collection", {})
	if raw_collection is Dictionary:
		for id in raw_collection:
			var entry = raw_collection[id]
			if entry is Dictionary:
				collection[str(id)] = {"level": str(entry.get("level", "")), "seen": bool(entry.get("seen", false))}
	# Save v2 fields. Tolerant: a missing or mistyped value gets its default. The "finished a Level ->
	# tutorial_done" rule lives only in SaveManager.migrate (v1 -> v2), never here.
	tutorial_done = bool(data.get("tutorial_done", false))
	hints_seen = {}
	var raw_hints = data.get("hints_seen", {})
	if raw_hints is Dictionary:
		for id in raw_hints:
			var count = raw_hints[id]
			if count is int or count is float:
				hints_seen[str(id)] = int(count)
	final_art_unlocked = []
	var raw_arts = data.get("final_art_unlocked", [])
	if raw_arts is Array:
		for id in raw_arts:
			final_art_unlocked.append(str(id))
	memory = {}
	var raw_memory = data.get("memory", {})
	if raw_memory is Dictionary:
		for key in raw_memory:
			var key_text := str(key)
			if not key_text.is_valid_int():
				continue
			var table := int(key_text)
			if table < 1 or table > MEMORY_TABLE_COUNT:
				continue
			var entry = raw_memory[key]
			if not (entry is Dictionary):
				continue
			memory[str(table)] = {
				"completed": bool(entry.get("completed", false)),
				"best_score": int(entry.get("best_score", 0)),
				"best_attempts": int(entry.get("best_attempts", 0)),
				"best_time": float(entry.get("best_time", 0.0)),
			}
