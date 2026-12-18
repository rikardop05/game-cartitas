class_name AmbientProfile
extends Resource

# Environment of one background painting: which leaves fall, which small particles drift, how
# windy it is. Chosen per ARTWORK (see AmbientProfiles), never per level number (ADR-0001).

@export var id := "none"
# Leaf atlas theme: "summer" | "autumn" | "spring" | "winter" | "fantasy" | "" (no leaves).
@export var leaf_atlas := ""
@export var leaf_tint := Color.WHITE
# 0..1 scales how many leaves are on screen (1.0 = the 6-15 visible leaves of the design).
@export_range(0.0, 1.0) var leaf_density := 0.0
# Small particles: one kind, or several separated by commas, each drawn by its own emitter:
# "petals" | "pollen" | "fireflies" | "embers" | "dust" | "sand" | "spray" | "motes" | "rain" |
# "swamp_mist" | "spores" | "candle_motes" | "".
@export var small := ""
@export_range(0.0, 1.0) var small_density := 0.0
# Base wind strength 0..1 (0 = air does not move: indoor scenes).
@export_range(0.0, 1.0) var wind := 0.0
# Occasional visible gusts (needs wind > 0).
@export var gusts := false
# Opacity multiplier of the gust streaks (1 = the default; the pale desert needs more to read).
@export_range(0.5, 3.0) var gust_opacity := 1.0
# Gust art: "" = the blue wind sheet; "sand" = the painted sand gusts (untinted).
@export var gust_art := ""
# Colour the gust streaks are tinted with (white = as drawn; the desert uses sand ochre).
@export var gust_tint := Color.WHITE
# Indoor: no wind, no gusts, only floating magic.
@export var indoor := false
# Occasional soft lightning glow (storm scenes): a slow, low-alpha flash, never a strobe.
@export var lightning := false

# The kinds listed in `small`, in order, without blanks or repeats.
func small_kinds() -> PackedStringArray:
	var kinds := PackedStringArray()
	for part in small.split(",", false):
		var kind := part.strip_edges()
		if not kind.is_empty() and not kinds.has(kind):
			kinds.append(kind)
	return kinds

func has_leaves() -> bool:
	return leaf_atlas != "" and leaf_density > 0.0

func has_small() -> bool:
	return not small_kinds().is_empty() and small_density > 0.0

func has_gusts() -> bool:
	return gusts and wind > 0.0 and not indoor

func is_empty() -> bool:
	return not has_leaves() and not has_small() and not has_gusts()
