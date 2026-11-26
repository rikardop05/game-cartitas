extends RefCounted

const CARD := {"id": "t01_cat", "hero": "cat", "art": "card_t01_cat"}
const CARD2 := {"id": "t02_wolf", "hero": "wolf_ranger", "art": "card_t02_wolf"}

func test_three_stars_grants_card() -> void:
	var p := ProgressManager.new()
	var card := p.grant_hero_card(1, 3, CARD)
	Assert.equals(card.get("id", ""), "t01_cat", "3 stars grants the card")
	Assert.equals(card.get("level", ""), "1", "granted card carries its level")
	Assert.is_true(p.has_hero_card("t01_cat"), "card is in the collection")
	Assert.is_false(p.is_card_seen("t01_cat"), "new card starts unseen")

func test_fewer_than_three_stars_grants_nothing() -> void:
	var p := ProgressManager.new()
	Assert.is_true(p.grant_hero_card(1, 1, CARD).is_empty(), "1 star grants nothing")
	Assert.is_true(p.grant_hero_card(1, 2, CARD).is_empty(), "2 stars grants nothing")
	Assert.equals(p.collection_count(), 0, "collection stays empty")

func test_replay_does_not_grant_again() -> void:
	var p := ProgressManager.new()
	Assert.is_false(p.grant_hero_card(1, 3, CARD).is_empty(), "first 3 stars grants")
	Assert.is_true(p.grant_hero_card(1, 3, CARD).is_empty(), "replay grants nothing")
	Assert.equals(p.collection_count(), 1, "still one card")

func test_two_stars_then_three_grants_on_second_win() -> void:
	var p := ProgressManager.new()
	p.record_victory(1, 2, [])
	Assert.is_true(p.grant_hero_card(1, 2, CARD).is_empty(), "2 stars: no card")
	p.record_victory(1, 3, [])
	Assert.equals(p.grant_hero_card(1, 3, CARD).get("id", ""), "t01_cat", "3 stars on replay grants")

func test_level_without_hero_card_grants_nothing() -> void:
	var p := ProgressManager.new()
	Assert.is_true(p.grant_hero_card(1, 3, {}).is_empty(), "no hero_card: nothing granted")

func test_mark_seen_and_has_unseen() -> void:
	var p := ProgressManager.new()
	Assert.is_false(p.has_unseen(), "empty collection has nothing unseen")
	p.grant_hero_card(1, 3, CARD)
	p.grant_hero_card(2, 3, CARD2)
	Assert.is_true(p.has_unseen(), "new cards are unseen")
	p.mark_seen("t01_cat")
	Assert.is_true(p.has_unseen(), "one card still unseen")
	p.mark_seen("t02_wolf")
	p.mark_seen("missing")
	Assert.is_false(p.has_unseen(), "all seen")

func test_migration_grants_old_three_star_levels_unseen() -> void:
	var p := ProgressManager.new()
	p.record_victory(1, 3, [])
	p.record_victory(2, 2, [])
	var added := p.migrate_collection({"1": CARD, "2": CARD2})
	Assert.equals(added, 1, "only the 3-star Level migrates")
	Assert.is_true(p.has_hero_card("t01_cat"), "L1 card migrated")
	Assert.is_false(p.has_hero_card("t02_wolf"), "2-star Level gets no card")
	Assert.is_false(p.is_card_seen("t01_cat"), "migrated card is unseen")
	Assert.equals(p.migrate_collection({"1": CARD, "2": CARD2}), 0, "migration is idempotent")

func test_migration_skips_levels_without_card() -> void:
	var p := ProgressManager.new()
	p.record_victory(1, 3, [])
	Assert.equals(p.migrate_collection({}), 0, "no hero_card definitions: nothing migrated")

func test_reset_clears_collection() -> void:
	var p := ProgressManager.new()
	p.record_victory(1, 3, [])
	p.grant_hero_card(1, 3, CARD)
	p.reset()
	Assert.equals(p.collection_count(), 0, "reset empties the collection")
	Assert.equals(p.get_stars(1), 0, "reset also clears levels")

func test_round_trip_and_old_save() -> void:
	var p := ProgressManager.new()
	p.grant_hero_card(1, 3, CARD)
	p.mark_seen("t01_cat")
	p.grant_hero_card(2, 3, CARD2)
	var p2 := ProgressManager.new()
	p2.from_dict(p.to_dict())
	Assert.equals(p2.collection_count(), 2, "collection survives round trip")
	Assert.is_true(p2.is_card_seen("t01_cat"), "seen flag survives")
	Assert.is_false(p2.is_card_seen("t02_wolf"), "unseen flag survives")
	Assert.equals(str(p2.collection["t02_wolf"]["level"]), "2", "level survives")
	var old := ProgressManager.new()
	old.from_dict({"inventory": {"hold": 1, "undo": 1, "refresh": 1}, "levels": {}, "unlocked_level": 4})
	Assert.equals(old.collection_count(), 0, "old save without collection loads empty")

func test_validator_hero_card_rules() -> void:
	var base := {"hero_card": {"id": "x", "hero": "cat", "art": "card_x"}}
	var errors: Array[String] = []
	LevelValidator._validate_hero_card(base, errors)
	Assert.equals(errors.size(), 0, "valid hero_card passes")
	errors = []
	LevelValidator._validate_hero_card({}, errors)
	Assert.equals(errors.size(), 0, "hero_card is optional")
	errors = []
	LevelValidator._validate_hero_card({"hero_card": {"id": "", "hero": "cat", "art": "a"}}, errors)
	Assert.equals(errors.size(), 1, "empty id rejected")
	errors = []
	LevelValidator._validate_hero_card({"hero_card": {"id": "x", "hero": "dragon", "art": "a"}}, errors)
	Assert.equals(errors.size(), 1, "unknown hero rejected")
	errors = []
	LevelValidator._validate_hero_card({"hero_card": {"id": "x", "hero": "cat"}}, errors)
	Assert.equals(errors.size(), 1, "missing art rejected")

func test_duplicate_ids_detected() -> void:
	var ok := LevelValidator.duplicate_hero_card_ids({"1": {"hero_card": CARD}, "2": {"hero_card": CARD2}, "3": {}})
	Assert.equals(ok.size(), 0, "distinct ids pass")
	var bad := LevelValidator.duplicate_hero_card_ids({"1": {"hero_card": CARD}, "2": {"hero_card": CARD}})
	Assert.equals(bad.size(), 1, "duplicate id flagged")

# Depends on the data slice (levels/*.json carry hero_card). Fails until that lands.
func test_shipped_levels_have_unique_valid_hero_cards() -> void:
	var levels := {}
	for id in LevelLoader.load_all_level_ids():
		levels[str(id)] = LevelLoader.read_level_file(id)
	Assert.equals(levels.size(), 15, "15 shipped Levels")
	for id in levels:
		var errors: Array[String] = []
		Assert.is_true(levels[id].has("hero_card"), "Level %s has hero_card" % id)
		LevelValidator._validate_hero_card(levels[id], errors)
		Assert.equals(errors.size(), 0, "Level %s hero_card valid: %s" % [id, str(errors)])
	Assert.equals(LevelValidator.duplicate_hero_card_ids(levels).size(), 0, "hero_card ids unique across Levels")
