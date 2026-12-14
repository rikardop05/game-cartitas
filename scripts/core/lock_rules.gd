class_name LockRules
extends RefCounted

# Shared lock (chain) rules used by runtime (GameController) and both solvers:
# - vine: opens when a trio OF THE SAME TYPE as the locked card closes (a Joker pair counts as
#   the pair's type).
# - stone: loses 1 for every trio closed (any type, including pair+Joker and three Jokers) and
#   opens when its counter reaches 0.

const VINE := "vine"
const STONE := "stone"
const KINDS := ["", VINE, STONE]

static func is_lock_kind(kind: String) -> bool:
	return kind == VINE or kind == STONE

static func vine_unlocks_for_trio(lock_kind: String, locked_type: String, trio_type: String) -> bool:
	return lock_kind == VINE and locked_type == trio_type

static func vine_is_open(locked_type: String, opened_types: Dictionary) -> bool:
	return opened_types.has(locked_type)

static func stone_left_after_trio(left: int) -> int:
	return maxi(0, left - 1)

static func stone_is_open(initial_trios: int, trios_closed: int) -> bool:
	return trios_closed >= initial_trios
