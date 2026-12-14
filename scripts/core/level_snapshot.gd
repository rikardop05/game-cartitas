class_name LevelSnapshot
extends RefCounted

var status: int = 0
var level_id: String = ""
var board_cards: Array[Card] = []
var clearing_capacity: int = 0
var zone_cards: Array[Card] = []
var reserve_cards: Array[Card] = []
var deck_a_type: String = ""
var deck_a_remaining: int = 0
var deck_b_type: String = ""
var deck_b_remaining: int = 0
var power_counts: Dictionary = {}
var elapsed_seconds: float = 0.0
var time_limit: float = 0.0
var time_remaining: float = INF
var stars: int = 0
var current_stars: int = 0
var legal_actions: Array = []
# Generated Board geometry (px of design) and metrics: a restore keeps it instead of regenerating.
var board_width: float = 0.0
var board_height: float = 0.0
var card_size: float = 0.0
var generation_metrics: Dictionary = {}
# {card_id: {"veiled": bool, "blind": bool}} for every active board card (Card objects also carry
# `veiled`/`blind`). Card types are not hidden in the domain; the UI decides whether to show faces.
var board_veil: Dictionary = {}
# {card_id: {"kind": "vine"|"stone", "trios_left": int}} for every active board card (locked or
# empty kind). Card objects also carry lock_kind/lock_trios_left directly.
var board_locks: Dictionary = {}
# Hero Orders state: active order {type, trios, progress, within, moves_left} ({} when none) and
# total orders completed in the Level.
var active_order: Dictionary = {}
var orders_completed: int = 0
# Gust/invasion HUD state derived from the card-play history.
var moves_until_gust: int = 0
var gust_next: bool = false
var invasion_warning_deck: String = ""