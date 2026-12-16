extends RefCounted

# Audio assets and mix: the menu and all gameplay tracks plus one-shot effects ship with the build,
# load as the expected AudioStream type, and stay inside the gain the mix gives them. The
# volume/mute mapping (Game.volume / Game.sound_enabled) is pure, so this suite needs no
# audio device nor the registered Audio autoload.

const TRACKS := [
	"res://assets/audio/music/beyond_the_walls.ogg",
	"res://assets/audio/music/castle_eudora.ogg",
	"res://assets/audio/music/magikal_dreamers.ogg",
	"res://assets/audio/music/dinasty_oro.ogg",
	"res://assets/audio/music/honor_and_glory.ogg",
	"res://assets/audio/music/welcome_my_friends.ogg",
	"res://assets/audio/music/the_great_journey.ogg",
	"res://assets/audio/music/sweet_tavern.ogg",
	"res://assets/audio/music/the_goblins_garden.ogg",
]

func test_tracks_exist_on_disk() -> void:
	for path in TRACKS:
		Assert.is_true(FileAccess.file_exists(path), "%s exists" % path)

func test_menu_track_loops_and_gameplay_tracks_are_one_shots() -> void:
	var menu := load(AudioManager.MENU_TRACK) as AudioStream
	Assert.is_true(menu != null, "menu track loads as an AudioStream")
	if menu != null:
		AudioManager.ensure_loop(menu)
		Assert.is_true(AudioManager.stream_loops(menu), "menu track loops forever")
		Assert.is_true(menu.get_length() > 60.0, "menu track is a full track (%.1f s)" % menu.get_length())
	for path in AudioManager.GAMEPLAY_TRACKS:
		var stream := load(path) as AudioStream
		Assert.is_true(stream != null, "%s loads as an AudioStream" % path)
		if stream == null:
			continue
		Assert.is_false(AudioManager.stream_loops(stream), "%s plays once to signal track completion" % path)
		Assert.is_true(stream.get_length() > 30.0, "%s is a full gameplay track, not a stub (%.1f s)" % [path, stream.get_length()])

func test_menu_and_gameplay_use_separate_track_sets() -> void:
	Assert.equals(AudioManager.MENU_TRACK, TRACKS[0], "menu uses Beyond the Walls")
	Assert.is_true(AudioManager.GAMEPLAY_TRACKS.has(AudioManager.GAME_TRACK), "Castle Eudora is one gameplay option")
	Assert.not_equals(AudioManager.MENU_TRACK, AudioManager.GAME_TRACK, "menu and gameplay use different tracks")

func test_music_volume_follows_game_volume_without_clipping() -> void:
	Assert.is_true(absf(AudioManager.bus_db(1.0, true)) < 0.01, "full volume is unity gain (0 dB)")
	Assert.is_true(AudioManager.bus_db(0.5, true) < -5.0 and AudioManager.bus_db(0.5, true) > -7.0, "half volume is about -6 dB")
	Assert.is_true(AudioManager.bus_db(0.0, true) <= AudioManager.SILENT_DB, "zero volume is silence")
	Assert.is_true(AudioManager.bus_db(1.0, false) <= AudioManager.SILENT_DB, "mute is silence even at full volume")
	Assert.is_true(AudioManager.bus_db(-0.5, true) <= AudioManager.SILENT_DB, "a negative volume cannot raise the gain")
	Assert.is_true(AudioManager.bus_db(2.0, true) <= 0.01, "a volume above 1 is clamped, never amplified")
	Assert.is_true(AudioManager.TRACK_PEAK_DB < 0.0, "tracks keep headroom so the crossfade never clips")

func test_sfx_output_is_reduced_by_twenty_percent() -> void:
	for base_gain_db in _sfx_gains().values():
		var adjusted_db := AudioManager.sfx_output_gain_db(float(base_gain_db))
		var output_scale := db_to_linear(adjusted_db) / db_to_linear(float(base_gain_db))
		Assert.is_true(absf(output_scale - 0.8) < 0.001,
			"every one-shot effect has 0.8x output level (got %.3f)" % [output_scale])

# --- One-shot effects -------------------------------------------------------------------

func _sfx_gains() -> Dictionary:
	return {
		AudioManager.CARD_SELECT_SFX: AudioManager.CARD_SELECT_DB,
		AudioManager.DECK_DRAW_SFX: AudioManager.DECK_DRAW_DB,
		AudioManager.LEVEL_START_SFX: AudioManager.LEVEL_START_DB,
		AudioManager.TRIPLE_MATCH_SFX: AudioManager.TRIPLE_MATCH_DB,
		AudioManager.COMBO_MATCH_SFX[2]: AudioManager.COMBO_MATCH_DB,
		AudioManager.COMBO_MATCH_SFX[3]: AudioManager.COMBO_MATCH_DB,
		AudioManager.COMBO_MATCH_SFX[4]: AudioManager.COMBO_MATCH_DB,
		AudioManager.COMBO_MATCH_SFX[5]: AudioManager.COMBO_MATCH_DB,
		AudioManager.LEVEL_COMPLETE_SFX: AudioManager.LEVEL_COMPLETE_DB,
		AudioManager.LEVEL_FAILED_SFX: AudioManager.LEVEL_FAILED_DB,
		AudioManager.POWER_HOLD_SFX: AudioManager.POWER_HOLD_DB,
		AudioManager.POWER_UNDO_SFX: AudioManager.POWER_UNDO_DB,
		AudioManager.POWER_REFRESH_SFX: AudioManager.POWER_REFRESH_DB,
		AudioManager.UI_CLICK_SFX: AudioManager.UI_CLICK_DB,
		AudioManager.UI_SETTING_SFX: AudioManager.UI_SETTING_DB,
	}

func test_sfx_exist_and_load_as_one_shots() -> void:
	for path in _sfx_gains():
		Assert.is_true(FileAccess.file_exists(path), "%s exists" % path)
		var stream := load(path) as AudioStream
		Assert.is_true(stream != null, "%s loads as an AudioStream" % path)
		if stream == null:
			continue
		Assert.is_true(stream is AudioStreamWAV, "%s is a plain WAV effect" % path)
		var length := stream.get_length()
		Assert.is_true(length > 0.2 and length < 6.0, "%s is a short effect (%.2f s)" % [path, length])
		if stream is AudioStreamWAV:
			Assert.equals((stream as AudioStreamWAV).loop_mode, AudioStreamWAV.LOOP_DISABLED, "%s does not loop" % path)

func test_sfx_peak_plus_its_gain_keeps_headroom() -> void:
	for path in _sfx_gains():
		var wav := load(path) as AudioStreamWAV
		if wav == null or wav.format != AudioStreamWAV.FORMAT_16_BITS:
			continue
		var peak_db := _peak_db(wav) + AudioManager.sfx_output_gain_db(float(_sfx_gains()[path]))
		Assert.is_true(peak_db < -3.0, "%s peaks at %.1f dB with its gain (never clips)" % [path, peak_db])

# W4.4 sounds: x1 has only the trio, x2..x5 have their own sting and anything above the cap
# repeats x5 (the ComboTracker multiplier never goes past 5).
func test_combo_match_sound_per_level() -> void:
	Assert.equals(AudioManager.combo_match_sfx(1), "", "x1 keeps only the trio sound")
	Assert.equals(AudioManager.combo_match_sfx(0), "", "level 0 is treated as x1")
	for level in range(2, ComboTracker.MAX_MULTIPLIER + 1):
		Assert.equals(AudioManager.combo_match_sfx(level), AudioManager.COMBO_MATCH_SFX[level],
			"x%d plays its own combo sound" % level)
	Assert.equals(AudioManager.combo_match_sfx(ComboTracker.MAX_MULTIPLIER + 1),
		AudioManager.combo_match_sfx(ComboTracker.MAX_MULTIPLIER), "x6 falls back to the x5 sound")
	Assert.equals(AudioManager.combo_match_sfx(99), AudioManager.combo_match_sfx(5),
		"far above the cap still repeats x5")

func test_trio_and_combo_together_keep_headroom() -> void:
	var trio := load(AudioManager.TRIPLE_MATCH_SFX) as AudioStreamWAV
	Assert.is_true(trio != null, "the trio sound loads")
	if trio == null:
		return
	var trio_peak := db_to_linear(_peak_db(trio) + AudioManager.sfx_output_gain_db(AudioManager.TRIPLE_MATCH_DB))
	var worst := trio_peak
	for level in range(2, ComboTracker.MAX_MULTIPLIER + 1):
		var combo := load(AudioManager.combo_match_sfx(level)) as AudioStreamWAV
		if combo == null:
			continue
		var combo_peak := db_to_linear(_peak_db(combo) + AudioManager.sfx_output_gain_db(AudioManager.COMBO_MATCH_DB))
		worst = maxf(worst, trio_peak + combo_peak)
	Assert.is_true(linear_to_db(worst) < -3.0,
		"trio + combo peak at %.1f dBFS (below -3)" % linear_to_db(worst))

func _peak_db(wav: AudioStreamWAV) -> float:
	var peak := 0
	var data := wav.data
	for i in range(0, data.size() - 1, 2):
		peak = maxi(peak, absi(int(data.decode_s16(i))))
	if peak == 0:
		return -INF
	return linear_to_db(float(peak) / 32768.0)

# --- Campaign/Endless music rotation -------------------------------------------------------

func test_gameplay_rotation_has_eight_distinct_tracks() -> void:
	Assert.equals(AudioManager.GAMEPLAY_TRACKS.size(), 8, "the rotation has eight tracks")
	Assert.is_false(AudioManager.GAMEPLAY_TRACKS.has(AudioManager.MENU_TRACK), "Beyond the Walls stays menu-only")
	var seen := {}
	for path in AudioManager.GAMEPLAY_TRACKS:
		Assert.is_true(FileAccess.file_exists(path), "%s exists" % path)
		Assert.is_false(seen.has(path), "%s appears once" % path)
		seen[path] = true

func test_shuffle_bag_uses_every_track_once_before_refill_and_no_boundary_repeat() -> void:
	var bag := AudioManager.build_shuffle_bag(AudioManager.GAMEPLAY_TRACKS, 77123)
	Assert.equals(bag.size(), AudioManager.GAMEPLAY_TRACKS.size(), "first shuffle bag contains eight tracks")
	var seen := {}
	for path in bag:
		Assert.is_true(AudioManager.GAMEPLAY_TRACKS.has(path), "%s belongs to the gameplay set" % path)
		Assert.is_false(seen.has(path), "%s appears only once in a bag" % path)
		seen[path] = true
	Assert.equals(seen.size(), AudioManager.GAMEPLAY_TRACKS.size(), "all eight tracks play before the bag refills")
	var next_bag := AudioManager.build_shuffle_bag(AudioManager.GAMEPLAY_TRACKS, 9917, bag.back())
	Assert.not_equals(next_bag.front(), bag.back(), "a refill never starts with the previous bag's last track")
	Assert.equals(next_bag.size(), AudioManager.GAMEPLAY_TRACKS.size(), "refill still contains every gameplay track")

func test_shuffle_bag_is_deterministic_with_a_seeded_rng() -> void:
	var previous := AudioManager.GAMEPLAY_TRACKS[3]
	var bag_a := AudioManager.build_shuffle_bag(AudioManager.GAMEPLAY_TRACKS, 20261102, previous)
	var bag_b := AudioManager.build_shuffle_bag(AudioManager.GAMEPLAY_TRACKS, 20261102, previous)
	Assert.equals(bag_a, bag_b, "the same seed and previous track reproduce the same bag")
	Assert.not_equals(bag_a[0], previous, "seeded bag still avoids an immediate repeat")

func test_first_shuffle_pick_is_not_fixed_to_one_level_one_track() -> void:
	var first_tracks := {}
	for seed_value in range(1, 80):
		var bag := AudioManager.build_shuffle_bag(AudioManager.GAMEPLAY_TRACKS, seed_value)
		if not bag.is_empty():
			first_tracks[bag[0]] = true
	Assert.is_true(first_tracks.size() > 1, "different seeds allow Level 1 to start with different gameplay tracks")

func test_gameplay_tracks_end_so_the_rotation_can_advance() -> void:
	var menu := load(AudioManager.MENU_TRACK) as AudioStream
	Assert.is_true(AudioManager.stream_loops(menu), "the menu track loops forever")
	for path in AudioManager.GAMEPLAY_TRACKS:
		var stream := load(path) as AudioStream
		Assert.is_true(stream != null, "%s loads" % path)
		Assert.is_false(AudioManager.stream_loops(stream), "%s plays once so the rotation advances on finished" % path)

# Phase P: consecutive gameplay tracks overlap instead of leaving a silent gap.
func test_track_crossfade_window_is_bounded_by_a_third_of_the_track() -> void:
	Assert.is_true(AudioManager.TRACK_CROSSFADE_SECONDS >= 2.0,
		"the gameplay overlap is long enough to be heard (%.1f s)" % AudioManager.TRACK_CROSSFADE_SECONDS)
	Assert.is_true(AudioManager.TRACK_CROSSFADE_SECONDS > AudioManager.FADE_SECONDS,
		"the track overlap is longer than a menu/game crossfade")
	Assert.is_true(AudioManager.crossfade_window(120.0) == AudioManager.TRACK_CROSSFADE_SECONDS,
		"a full-length track gets the whole overlap")
	Assert.is_true(absf(AudioManager.crossfade_window(6.0) - 2.0) < 0.001,
		"a 6 s track is overlapped for a third of its length (got %.3f)" % AudioManager.crossfade_window(6.0))
	Assert.is_true(absf(AudioManager.crossfade_window(9.0) - 3.0) < 0.001, "a 9 s track overlaps for 3 s")
	Assert.is_true(AudioManager.crossfade_window(0.0) == 0.0, "an empty stream has no overlap")
	Assert.is_true(AudioManager.crossfade_window(-4.0) == 0.0, "a negative length has no overlap")
	Assert.is_true(AudioManager.crossfade_window(120.0, 0.0) == 0.0, "an overlap of 0 is respected")

# Phase P2: every music fade (menu<->game and gameplay overlaps) uses one equal-power curve.
func test_crossfade_gains_are_equal_power_and_never_dip() -> void:
	var start := AudioManager.crossfade_gains(0.0)
	Assert.is_true(start.x < 0.001, "the incoming track starts silent")
	Assert.is_true(absf(start.y - 1.0) < 0.001, "the outgoing track starts at full level")
	var end := AudioManager.crossfade_gains(1.0)
	Assert.is_true(absf(end.x - 1.0) < 0.001, "the incoming track ends at full level")
	Assert.is_true(end.y < 0.001, "the outgoing track ends silent")
	var middle := AudioManager.crossfade_gains(0.5)
	Assert.is_true(absf(middle.x - middle.y) < 0.001, "the middle of a fade is symmetric")
	Assert.is_true(middle.x > 0.69 and middle.y > 0.69,
		"both tracks stay clearly audible in the middle (%.2f / %.2f)" % [middle.x, middle.y])
	var previous := -1.0
	for step in 11:
		var t := step / 10.0
		var gains := AudioManager.crossfade_gains(t)
		Assert.is_true(absf(gains.x * gains.x + gains.y * gains.y - 1.0) < 0.001,
			"constant power at t=%.1f (no dip, %.3f)" % [t, gains.x * gains.x + gains.y * gains.y])
		Assert.is_true(gains.x >= previous - 0.0001, "the incoming gain never goes backwards at t=%.1f" % t)
		Assert.is_true(gains.x + gains.y >= 0.999, "the summed gain never sags inside the fade at t=%.1f" % t)
		previous = gains.x
	# A fade that interrupts another one must start from the levels the tracks already have.
	var partial := AudioManager.crossfade_gains(0.0, 0.4, 0.6)
	Assert.is_true(absf(partial.x - 0.4) < 0.001 and absf(partial.y - 0.6) < 0.001,
		"an interrupted fade resumes from the current gains instead of jumping")
	Assert.is_true(absf(AudioManager.crossfade_gains(2.0).x - 1.0) < 0.001, "t is clamped above 1")
	Assert.is_true(AudioManager.crossfade_gains(-1.0).x < 0.001, "t is clamped below 0")

func test_every_shipped_track_keeps_a_third_audible_before_the_overlap() -> void:	for path in AudioManager.GAMEPLAY_TRACKS:
		var stream := load(path) as AudioStream
		if stream == null:
			continue
		var length := stream.get_length()
		var window := AudioManager.crossfade_window(length)
		Assert.is_true(window > 0.0, "%s gets a real overlap (%.2f s)" % [path, window])
		Assert.is_true(window <= length / 3.0 + 0.001,
			"%s is never overlapped for more than a third (%.2f of %.2f s)" % [path, window, length])
		Assert.is_true(length - window > window,
			"%s plays more than half of itself alone (%.2f s)" % [path, length - window])

# --- Phase S1: Refresh sounds --------------------------------------------------------------

# The refresh plays a one-shot "activation" and a longer "pouring dominoes" shuffle underneath
# the animation; end_refresh_sound() fades the shuffle out when the cards have landed.
func test_refresh_sounds_exist_and_are_one_shots() -> void:
	for path in [AudioManager.POWER_ACTIVATE_SFX, AudioManager.REFRESH_SHUFFLE_SFX]:
		Assert.is_true(FileAccess.file_exists(path), "%s exists" % path)
		var stream := load(path) as AudioStreamWAV
		Assert.is_true(stream != null, "%s loads as a plain WAV effect" % path)
		if stream == null:
			continue
		Assert.equals(stream.loop_mode, AudioStreamWAV.LOOP_DISABLED, "%s does not loop" % path)
		var length := stream.get_length()
		if path == AudioManager.POWER_ACTIVATE_SFX:
			Assert.is_true(length > 0.5 and length < 2.5, "the activation is a short one-shot (%.2f s)" % length)
		else:
			Assert.is_true(length > 3.0, "the shuffle is long enough to run under the animation (%.2f s)" % length)

func test_refresh_sound_gains_are_balanced_and_never_clip() -> void:
	# Both are plain 16-bit one-shots like the rest of the mix, so their peaks are measurable.
	var activate := load(AudioManager.POWER_ACTIVATE_SFX) as AudioStreamWAV
	var shuffle := load(AudioManager.REFRESH_SHUFFLE_SFX) as AudioStreamWAV
	Assert.is_true(activate != null and activate.format == AudioStreamWAV.FORMAT_16_BITS,
		"the activation imports as 16-bit PCM (measurable peak, same as the other effects)")
	Assert.is_true(shuffle != null and shuffle.format == AudioStreamWAV.FORMAT_16_BITS,
		"the shuffle imports as 16-bit PCM (measurable peak, same as the other effects)")
	if activate == null or shuffle == null:
		return
	var activate_peak := _peak_db(activate) + AudioManager.sfx_output_gain_db(AudioManager.POWER_ACTIVATE_DB)
	var shuffle_peak := _peak_db(shuffle) + AudioManager.sfx_output_gain_db(AudioManager.REFRESH_SHUFFLE_DB)
	Assert.is_true(activate_peak < -3.0, "the activation peaks at %.1f dB with its gain (never clips)" % activate_peak)
	Assert.is_true(shuffle_peak < -3.0, "the shuffle peaks at %.1f dB with its gain (never clips)" % shuffle_peak)
	Assert.is_true(shuffle_peak < activate_peak - 6.0,
		"the shuffle stays a bed under the activation (%.1f vs %.1f dB)" % [shuffle_peak, activate_peak])
