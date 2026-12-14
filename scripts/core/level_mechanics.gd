class_name LevelMechanics
extends RefCounted

# Validated representation of the optional `mechanics` block of a Level JSON.
# Every mechanic defaults to off, so a Level without `mechanics` (Levels 1-15)
# keeps behaving exactly as before.

const MAX_BLIND := 3
const MAX_GUST_VEIL := 3
const MAX_JOKER_BOARD := 3
const MAX_ORDERS := 3
const ANY_HERO := "any_hero"

const BLOCKS := ["veil", "joker", "locks", "orders", "gust", "invasion"]

var veil_buried: float = 0.0
var veil_blind: int = 0
var joker_board: int = 0
var locks_vine: int = 0
var locks_stone: Array[Dictionary] = []
var orders: Array[Dictionary] = []
var gust_every: int = 0
var gust_veil: int = 0
var invasion_every: int = 0

static func from_dict(d: Dictionary) -> LevelMechanics:
	var m := LevelMechanics.new()
	if d.is_empty():
		return m
	var veil = d.get("veil", null)
	if veil is Dictionary:
		m.veil_buried = float(veil.get("buried", 0.0))
		m.veil_blind = int(veil.get("blind", 0))
	var joker = d.get("joker", null)
	if joker is Dictionary:
		m.joker_board = int(joker.get("board", 0))
	var locks = d.get("locks", null)
	if locks is Dictionary:
		m.locks_vine = int(locks.get("vine", 0))
		var stone = locks.get("stone", [])
		if stone is Array:
			for entry in stone:
				if not (entry is Dictionary):
					continue
				m.locks_stone.append({
					"count": int(entry.get("count", 1)),
					"trios": int(entry.get("trios", 1)),
				})
	var raw_orders = d.get("orders", [])
	if raw_orders is Array:
		for entry in raw_orders:
			if not (entry is Dictionary):
				continue
			m.orders.append({
				"type": str(entry.get("type", "")),
				"trios": int(entry.get("trios", 1)),
				"within": int(entry.get("within", 0)),
			})
	var gust = d.get("gust", null)
	if gust is Dictionary:
		m.gust_every = int(gust.get("every", 0))
		m.gust_veil = int(gust.get("veil", 0))
	var invasion = d.get("invasion", null)
	if invasion is Dictionary:
		m.invasion_every = int(invasion.get("every", 0))
	return m

func to_dict() -> Dictionary:
	var out := {}
	if has_veil():
		out["veil"] = {"buried": veil_buried, "blind": veil_blind}
	if has_joker():
		out["joker"] = {"board": joker_board}
	if has_locks():
		out["locks"] = {"vine": locks_vine, "stone": locks_stone.duplicate(true)}
	if has_orders():
		out["orders"] = orders.duplicate(true)
	if has_gust():
		out["gust"] = {"every": gust_every, "veil": gust_veil}
	if has_invasion():
		out["invasion"] = {"every": invasion_every}
	return out

func has_veil() -> bool:
	return veil_buried > 0.0 or veil_blind > 0

func has_joker() -> bool:
	return joker_board > 0

func has_locks() -> bool:
	return locks_vine > 0 or not locks_stone.is_empty()

func has_orders() -> bool:
	return not orders.is_empty()

func has_gust() -> bool:
	return gust_every > 0

func has_invasion() -> bool:
	return invasion_every > 0

func is_empty() -> bool:
	return not (has_veil() or has_joker() or has_locks() or has_orders() or has_gust() or has_invasion())
