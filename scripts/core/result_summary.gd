class_name ResultSummary
extends RefCounted

# The pure rules behind the detailed result screen (W4.5, docs/spec-combos-results.md §3): the three
# precision bonuses and the numbers the panel shows. No nodes, no autoloads. The bonuses are statistics
# and seals only: they are not a requirement for the medal or any reward.

const BONUS_NO_POWERS := "no_powers"
const BONUS_FIRST_TRY := "first_try"
const BONUS_ZONE_CALM := "zone_calm"
const BONUS_IDS := [BONUS_NO_POWERS, BONUS_FIRST_TRY, BONUS_ZONE_CALM]
const BONUS_KEYS := {
	BONUS_NO_POWERS: "bonus_no_powers",
	BONUS_FIRST_TRY: "bonus_first_try",
	BONUS_ZONE_CALM: "bonus_zone_calm",
}

# The bonuses earned by one win.
#  powers_used:     powers spent during the attempt (any of Hold / Undo / Refresh).
#  attempts_before: losses and restarts of this Level saved before this win.
#  zone_peak:       the most cards the Clearing Zone held at once.
#  zone_capacity:   its capacity; the warning starts at capacity - 1 (6 of 7).
static func bonuses(powers_used: int, attempts_before: int, zone_peak: int, zone_capacity: int) -> Array[String]:
	var out: Array[String] = []
	if powers_used <= 0:
		out.append(BONUS_NO_POWERS)
	if attempts_before <= 0:
		out.append(BONUS_FIRST_TRY)
	if zone_peak < zone_capacity - 1:
		out.append(BONUS_ZONE_CALM)
	return out

# "00:42" style (minutes may pass 99).
static func format_time(seconds: float) -> String:
	var total := maxi(0, int(floorf(seconds)))
	return "%02d:%02d" % [total / 60, total % 60]

# True when `seconds` beats a saved best time (previous < 0 = no record yet, which is not a "new record").
static func is_new_record(previous_best: float, seconds: float) -> bool:
	return previous_best >= 0.0 and seconds < previous_best

# The medal is only for repeating a 3-star win while already owning the Level's Hero Card; the
# progress manager decides it (grant_medal). This only picks what the panel says about it.
#  "earned": won now, "owned": won before, "none": no medal to show.
static func medal_state(earned_now: bool, owned: bool) -> String:
	if earned_now:
		return "earned"
	return "owned" if owned else "none"
