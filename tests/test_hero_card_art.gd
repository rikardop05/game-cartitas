extends RefCounted

const LEVEL_COUNT := 15

func _cards() -> Array:
	var cards: Array = []
	for i in range(1, LEVEL_COUNT + 1):
		var file := FileAccess.open("res://levels/level_%d.json" % i, FileAccess.READ)
		var data = JSON.parse_string(file.get_as_text())
		Assert.is_true(data is Dictionary and data.has("hero_card"), "level %d has hero_card" % i)
		if data is Dictionary and data.has("hero_card"):
			cards.append(data["hero_card"])
	return cards

func test_level_json_hero_cards_are_consistent() -> void:
	var ids := {}
	var cards := _cards()
	Assert.equals(cards.size(), LEVEL_COUNT, "all levels carry a hero_card")
	for i in cards.size():
		var card: Dictionary = cards[i]
		var id := str(card.get("id", ""))
		Assert.is_true(id != "" and not ids.has(id), "level %d card id is unique" % (i + 1))
		ids[id] = true
		Assert.is_true(HeroRoster.is_known_hero(str(card.get("hero", ""))), "%s hero is in the roster" % id)
		Assert.equals(str(card.get("art", "")), "card_" + id, "%s art name" % id)
		Assert.equals(str(card.get("hero", "")), HeroRoster.hero_for(str(i + 1)), "%s hero matches the Level map" % id)

func test_localizer_has_name_and_lore_for_every_card() -> void:
	for card in _cards():
		for suffix in ["name", "lore"]:
			var key := "hero_card_%s_%s" % [card["id"], suffix]
			Assert.is_true(Localizer.STRINGS.has(key), key + " exists")
			for lang in ["en", "pt"]:
				Assert.is_true(str(Localizer.STRINGS.get(key, {}).get(lang, "")) != "", "%s has %s" % [key, lang])
	for key in ["hero_card_new_title", "hero_card_continue", "hero_card_view_collection", "collection_title", "collection_count", "collection_locked", "collection_new", "menu_collection"]:
		Assert.is_true(Localizer.STRINGS.has(key), key + " exists")
	Assert.equals(str(Localizer.STRINGS["collection_count"]["en"]) % [3, 15], "3/15", "collection_count formats two ints")

func test_missing_card_art_falls_back_to_hero_portrait() -> void:
	var face := HeroCardArt.resolve_face("card_does_not_exist", "cat")
	Assert.is_true(face["is_placeholder"], "missing art is flagged as placeholder")
	Assert.is_true(face["texture"] != null, "portrait fallback texture loads")
	Assert.is_false(HeroCardArt.has_final_art("card_does_not_exist"), "no final art")
	Assert.is_true(HeroCardArt.is_placeholder("", "wolf_knight"), "empty art name is placeholder")

func test_unknown_hero_and_missing_chrome_are_null_safe() -> void:
	var face := HeroCardArt.resolve_face("card_does_not_exist", "no_such_hero")
	Assert.is_true(face["is_placeholder"] and face["texture"] == null, "unknown hero gives a null placeholder")
	Assert.equals(HeroCardArt.art_path("card_x"), "res://assets/ui/hero_cards/card_x.png", "art path")
	if not ResourceLoader.exists(HeroCardArt.FRAME_PATH):
		Assert.is_true(HeroCardArt.frame_texture() == null, "missing frame is null")
	if not ResourceLoader.exists(HeroCardArt.BACK_PATH):
		Assert.is_true(HeroCardArt.back_texture() == null, "missing back is null")
	if not ResourceLoader.exists(HeroCardArt.NEW_BADGE_PATH):
		Assert.is_true(HeroCardArt.new_badge_texture() == null, "missing badge is null")
