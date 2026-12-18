extends RefCounted

# In-memory explicit-card Level for the F6b tutorial smoke and capture (no file under levels/).
# Starts from the veil/Joker test board (valid counts with one Joker) and replaces the mechanics
# block and clearing capacity per case.

const BaseLevel := preload("res://tests/veil_joker_level.gd")

static func build(mechanics: Dictionary = {}, capacity: int = 7) -> Dictionary:
	var level: Dictionary = BaseLevel.build()
	level["id"] = "27"
	level["clearing_capacity"] = capacity
	# Support Decks are required by the invasion validator; 3 extra owls keep the count multiple of 3.
	level["deck_a"] = ["owl", "owl"]
	level["deck_b"] = ["owl"]
	if mechanics.is_empty():
		level.erase("mechanics")
	else:
		level["mechanics"] = mechanics.duplicate(true)
	return level
