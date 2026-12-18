extends RefCounted

# F6b: Localizer completeness (every key in both pt and en), the Hero Card texts of Levels 16-30
# against the shipped JSON ids, the mechanic tutorial keys and the Collection pagination keys.

func test_every_localizer_key_has_pt_and_en() -> void:
	Assert.is_true(Localizer.STRINGS.size() > 0, "Localizer has strings")
	for raw_key in Localizer.STRINGS:
		var key := str(raw_key)
		var entry = Localizer.STRINGS[raw_key]
		Assert.is_true(entry is Dictionary, "%s maps to a language dictionary" % key)
		if not (entry is Dictionary):
			continue
		for lang in ["pt", "en"]:
			Assert.is_true((entry as Dictionary).has(lang), "%s has %s" % [key, lang])
			Assert.is_true(str((entry as Dictionary).get(lang, "")) != "", "%s has non-empty %s" % [key, lang])

func test_hero_cards_16_to_30_match_level_ids() -> void:
	for level_number in range(16, 31):
		var path := "res://levels/level_%d.json" % level_number
		Assert.is_true(FileAccess.file_exists(path), "level %d JSON exists" % level_number)
		if not FileAccess.file_exists(path):
			continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		Assert.is_true(data is Dictionary and data.has("hero_card"), "level %d has hero_card" % level_number)
		if not (data is Dictionary) or not data.has("hero_card"):
			continue
		var card: Dictionary = data["hero_card"]
		var id := str(card.get("id", ""))
		Assert.is_true(id != "", "level %d hero_card id is not empty" % level_number)
		for suffix in ["name", "lore"]:
			var key := "hero_card_%s_%s" % [id, suffix]
			Assert.is_true(Localizer.STRINGS.has(key), "%s exists" % key)
			for lang in ["pt", "en"]:
				Assert.is_true(str(Localizer.STRINGS.get(key, {}).get(lang, "")) != "",
					"%s has non-empty %s" % [key, lang])

func test_mechanic_tutorial_keys_exist_in_both_languages() -> void:
	for key in [
		"tut_veil_buried", "tut_veil_blind", "tut_joker", "tut_lock_vine", "tut_lock_stone",
		"tut_order", "tut_gust", "tut_invasion", "tut_small_zone",
	]:
		Assert.is_true(Localizer.STRINGS.has(key), "%s exists" % key)
		for lang in ["pt", "en"]:
			Assert.is_true(str(Localizer.STRINGS.get(key, {}).get(lang, "")) != "",
				"%s has non-empty %s" % [key, lang])

func test_collection_pagination_keys_exist_in_both_languages() -> void:
	for key in ["collection_page", "collection_prev_page", "collection_next_page"]:
		Assert.is_true(Localizer.STRINGS.has(key), "%s exists" % key)
		for lang in ["pt", "en"]:
			Assert.is_true(str(Localizer.STRINGS.get(key, {}).get(lang, "")) != "",
				"%s has non-empty %s" % [key, lang])
	Assert.equals(str(Localizer.STRINGS["collection_page"]["pt"]) % [1, 2], "1/2", "collection_page formats two ints (pt)")
	Assert.equals(str(Localizer.STRINGS["collection_page"]["en"]) % [1, 2], "1/2", "collection_page formats two ints (en)")
