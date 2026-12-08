extends SceneTree

# Hero Cards through the real Game autoload: complete_level exposes last_hero_card on a
# 3-star first win only, a 3-star replay grants nothing, and load_save migrates old 3-star
# Levels as unseen. Runs against a throwaway save; the real save and Game state are restored.

const THROWAWAY_SAVE := "user://smoke_hero_cards_game_save.json"

var _errors: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _check(cond: bool, msg: String) -> void:
	if not cond:
		_errors.append(msg)

func _run() -> void:
	var game = root.get_node_or_null("Game")
	if game == null:
		printerr("SMOKE HERO CARDS GAME FAIL: Game autoload missing")
		quit(1)
		return
	var saved_path: String = game.save_path
	var saved_progress = game.progress
	var saved_level: String = game.current_level_id
	var saved_card: Dictionary = game.last_hero_card
	game.save_path = THROWAWAY_SAVE
	game.progress = ProgressManager.new()

	var card := LevelLoader.hero_card_for_level("1")
	_check(not card.is_empty(), "Level 1 defines a hero_card")
	game.current_level_id = "1"

	game.complete_level(1, [])
	_check(game.last_hero_card.is_empty(), "1 star: last_hero_card is empty")
	_check(game.progress.collection_count() == 0, "1 star: collection stays empty")

	game.complete_level(3, [])
	_check(str(game.last_hero_card.get("id", "")) == str(card.get("id", "x")), "3 stars: last_hero_card is the Level's card")
	_check(str(game.last_hero_card.get("level", "")) == "1", "3 stars: card carries the Level id")
	_check(game.progress.has_hero_card(str(card.get("id", ""))), "3 stars: card is in the collection")
	_check(game.progress.has_unseen(), "3 stars: new card is unseen")

	game.complete_level(3, [])
	_check(game.last_hero_card.is_empty(), "second 3-star win grants nothing")
	_check(game.progress.collection_count() == 1, "second 3-star win keeps one card")

	# The save written by complete_level carries the collection through load_save.
	game.progress = ProgressManager.new()
	game.load_save()
	_check(game.progress.collection_count() == 1, "collection survives save/load")

	# Old save: Levels at 3 stars, no collection field -> migrated unseen on load.
	var old := ProgressManager.new()
	old.record_victory(1, 3, [])
	old.record_victory(2, 2, [])
	var old_dict := old.to_dict()
	old_dict.erase("collection")
	_check(SaveManager.save({"progress": old_dict, "settings": {}}, THROWAWAY_SAVE), "old-style save written")
	game.progress = ProgressManager.new()
	game.load_save()
	_check(game.progress.has_hero_card(str(card.get("id", ""))), "load_save migrates the 3-star Level's card")
	_check(not game.progress.is_card_seen(str(card.get("id", ""))), "migrated card is unseen")
	_check(game.progress.collection_count() == 1, "2-star Level is not migrated")

	game.save_path = saved_path
	game.progress = saved_progress
	game.current_level_id = saved_level
	game.last_hero_card = saved_card
	game.apply_orientation()
	var abs_path := ProjectSettings.globalize_path(THROWAWAY_SAVE)
	if FileAccess.file_exists(THROWAWAY_SAVE):
		DirAccess.remove_absolute(abs_path)

	if _errors.is_empty():
		print("SMOKE HERO CARDS GAME PASS")
		quit(0)
		return
	for e in _errors:
		printerr("SMOKE HERO CARDS GAME FAIL: " + e)
	quit(1)
