class_name HeroOrders
extends RefCounted

# Pure Hero Orders tracker (spec 3.2): one active order at a time, in JSON order, up to 3.
# The controller feeds one on_move(trio_type) per successful move (trio_type = "" when no trio
# closed on that move). within 0 = no move limit; otherwise the order has `within` moves from
# when it became active. Completing/failing has no penalty and advances to the next order.

const EVENT_COMPLETED := "order_completed"
const EVENT_FAILED := "order_failed"
const MAX_ORDERS := 3

var _orders: Array[Dictionary] = []
var _index: int = 0
var _progress: int = 0
var _moves_used: int = 0
var _completed: int = 0

func _init(order_defs: Array = []) -> void:
	for raw in order_defs:
		if _orders.size() >= MAX_ORDERS:
			break
		if not (raw is Dictionary):
			continue
		_orders.append({
			"type": str(raw.get("type", "")),
			"trios": maxi(1, int(raw.get("trios", 1))),
			"within": maxi(0, int(raw.get("within", 0))),
		})

func has_active() -> bool:
	return _index < _orders.size()

func active_order() -> Dictionary:
	if _index >= _orders.size():
		return {}
	var order: Dictionary = _orders[_index]
	var within := int(order["within"])
	var moves_left := 0 if within <= 0 else maxi(0, within - _moves_used)
	return {
		"type": str(order["type"]),
		"trios": int(order["trios"]),
		"progress": _progress,
		"within": within,
		"moves_left": moves_left,
	}

func completed_count() -> int:
	return _completed

func is_finished() -> bool:
	return _index >= _orders.size()

# Feeds one successful move. Returns the events that happened on this move:
# [] | ["order_completed"] | ["order_failed"]. A newly activated next order does NOT use the
# same move for its own move counter.
func on_move(trio_type: String = "") -> Array[String]:
	var events: Array[String] = []
	if _index >= _orders.size():
		return events
	var order: Dictionary = _orders[_index]
	if trio_type != "" and _order_matches(order, trio_type):
		_progress += 1
		if _progress >= int(order["trios"]):
			_completed += 1
			events.append(EVENT_COMPLETED)
			_advance()
			return events
	var within := int(order["within"])
	if within > 0:
		_moves_used += 1
		if _moves_used >= within:
			events.append(EVENT_FAILED)
			_advance()
	return events

func _order_matches(order: Dictionary, trio_type: String) -> bool:
	var order_type := str(order["type"])
	if order_type == LevelMechanics.ANY_HERO:
		return CardTypeRegistry.is_hero_type(trio_type)
	return order_type == trio_type

func _advance() -> void:
	_index += 1
	_progress = 0
	_moves_used = 0
