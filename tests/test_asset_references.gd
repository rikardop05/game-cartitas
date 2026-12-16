extends RefCounted

# Guard against deleting or renaming art that the game still asks for. Two checks:
# 1. every concrete "res://assets/....(png|ogg|wav|mp3|ttf)" literal in the game
#    scripts/scenes must load through ResourceLoader;
# 2. the dynamic families (card_<type>, hero_<id>, stars_1..3, icon_power_*) must
#    still have every file their registries/rosters can ask for.
# Dynamic format strings (".../card_%s.png") are intentionally skipped by the literal
# scan and covered by the family tests below.

# Art commissioned in spec §6 that is still drawn in code until it is delivered (decision I-10).
# The literal references stay audited: each path is skipped here only while absent, and
# test_pending_art_is_listed fails as soon as the file arrives so the entry is removed.
# F7 part 1 delivered the F1/F1b/F4b/F5b set (Memory/veil/joker/back art, the map Memory button,
# the locks/orders art and the gust/invasion HUD art), so the list is empty; new pending art
# goes here with its exact path.
const PENDING_ART := []

func test_literal_asset_paths_exist() -> void:
	var regex := RegEx.new()
	regex.compile("res://assets/[^\"'\\r\\n%]+\\.(?:png|ogg|wav|mp3|ttf)")
	var found := {}
	for file_path in _files_under("res://scripts", ".gd") + _files_under("res://scenes", ".tscn"):
		var file := FileAccess.open(file_path, FileAccess.READ)
		if file == null:
			Assert.is_true(false, "could not read %s" % file_path)
			continue
		var text := file.get_as_text()
		for hit in regex.search_all(text):
			var asset_path := hit.get_string()
			if found.has(asset_path):
				continue
			var line := text.substr(0, hit.get_start()).count("\n") + 1
			found[asset_path] = "%s:%d" % [file_path, line]
	# The scan must have found the known anchors, otherwise the regex silently broke.
	Assert.is_true(found.has("res://assets/ui/branding/logo_claw_and_crown.png"),
		"literal scan found the logo path")
	Assert.is_true(found.has("res://assets/audio/music/beyond_the_walls.ogg"),
		"literal scan found an audio track path")
	Assert.is_true(found.size() >= 20, "literal scan found the expected asset references (got %d)" % found.size())
	for asset_path in found:
		if PENDING_ART.has(asset_path):
			continue
		Assert.is_true(ResourceLoader.exists(asset_path),
			"%s references missing asset %s" % [found[asset_path], asset_path])

func test_pending_art_is_listed() -> void:
	for asset_path in PENDING_ART:
		Assert.is_false(ResourceLoader.exists(asset_path),
			"%s now exists: remove it from PENDING_ART (F7)" % asset_path)

func test_card_art_family_exists() -> void:
	# Every type the registry offers is a claim that assets/cards/card_<type>.png exists.
	for type in CardTypeRegistry.all_types():
		var path := "res://assets/cards/card_%s.png" % type
		Assert.is_true(ResourceLoader.exists(path), "card art exists: %s" % path)

# The combo burst sheet and its metadata must stay in sync: the flipbook grid and the frame
# count are read from combo_burst.json, so the PNG has to be exactly grid x cell_size.
func test_combo_burst_sheet_matches_its_json() -> void:
	var texture: Texture2D = UiHelpers.hires_texture("res://assets/ui/fx/combo_burst/combo_burst.png")
	Assert.is_true(texture != null, "combo burst sheet exists")
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(UiHelpers.COMBO_BURST_JSON))
	Assert.is_true(parsed is Dictionary, "combo burst JSON parses")
	var info := UiHelpers.combo_burst_info()
	Assert.is_true(int(info["frame_count"]) <= int(info["hframes"]) * int(info["vframes"]),
		"frame count fits the grid")
	Assert.is_true(float(info["peak_span"]) > 0.0 and float(info["peak_span"]) <= 1.0,
		"peak span is a fraction of the cell")
	if texture == null or not (parsed is Dictionary):
		return
	Assert.equals(int(info["hframes"]), int(parsed.get("hframes", -1)), "hframes read from the JSON")
	Assert.equals(int(info["vframes"]), int(parsed.get("vframes", -1)), "vframes read from the JSON")
	Assert.equals(int(info["frame_count"]), int(parsed.get("frame_count", -1)), "frame_count read from the JSON")
	Assert.is_true(is_equal_approx(float(info["peak_span"]), float(parsed.get("peak_span", -1.0))),
		"peak_span read from the JSON")
	var cell_size: Array = parsed.get("cell_size", [])
	if cell_size.size() == 2:
		Assert.equals(Vector2i(texture.get_size()),
			Vector2i(int(cell_size[0]) * int(info["hframes"]), int(cell_size[1]) * int(info["vframes"])),
			"the sheet texture is the JSON grid times its cell size")

func test_hero_portrait_family_exists() -> void:
	for hero in HeroRoster.HEROES:
		var path := "res://assets/ui/heroes/hero_%s.png" % hero
		Assert.is_true(ResourceLoader.exists(path), "hero portrait exists: %s" % path)
	for hero in HeroRoster.CAMPAIGN_OVERRIDES.values():
		var path := "res://assets/ui/heroes/hero_%s.png" % hero
		Assert.is_true(ResourceLoader.exists(path), "campaign hero portrait exists: %s" % path)
	var fallback := "res://assets/ui/heroes/hero_%s.png" % HeroRoster.FALLBACK_HERO
	Assert.is_true(ResourceLoader.exists(fallback), "fallback hero portrait exists: %s" % fallback)
	for expression in HeroRoster.BUNNY_FRAMES.values():
		var path := "res://assets/ui/heroes/%s.png" % expression
		Assert.is_true(ResourceLoader.exists(path), "bunny expression exists: %s" % path)

func test_hud_and_power_icons_exist() -> void:
	for count in range(1, 4):
		var path := "res://assets/ui/hud/stars_%d.png" % count
		Assert.is_true(ResourceLoader.exists(path), "star plaque exists: %s" % path)
	Assert.is_true(ResourceLoader.exists("res://assets/ui/hud/icon_stopwatch.png"),
		"stopwatch badge exists")
	for power in PowerManager.POWERS:
		var path := "res://assets/ui/icons/icon_power_%s.png" % power
		Assert.is_true(ResourceLoader.exists(path), "power icon exists: %s" % path)

# Recursive DirAccess walk for the referenced extension (res:// paths).
func _files_under(dir_path: String, extension: String) -> Array:
	var files: Array = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return files
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if not entry.begins_with("."):
			var full := dir_path.path_join(entry)
			if dir.current_is_dir():
				files.append_array(_files_under(full, extension))
			elif entry.ends_with(extension):
				files.append(full)
		entry = dir.get_next()
	dir.list_dir_end()
	return files

# Art under assets/cards and assets/ui is drawn through UiHelpers.hires_texture, which samples
# it with LINEAR_WITH_MIPMAPS: a texture imported without mipmaps aliases badly as soon as it is
# drawn smaller than its source (the F7 plates are 768-1024 px drawn at 100-300 px on device).
# New art must import with mipmaps/generate=true; these are the older imports that still do not,
# kept explicit so a NEW one fails the test instead of slipping in. Pixel art, flipbook atlases
# and full-screen paintings stay here on purpose.
const NO_MIPMAP_ALLOWED := [
	# Card3D reads this alpha image on the CPU to bake a 512 px feathered mask; only the generated
	# mask reaches the paper shader, which samples that output with filter_linear and no mipmaps.
	"res://assets/cards/3d/moldura_3d.png",
	# Full-screen backgrounds: stretched to the screen, never minified.
	"res://assets/ui/background.png",
	"res://assets/ui/background_autumn.png",
	"res://assets/ui/background_castle.png",
	"res://assets/ui/background_castle_portrait.png",
	"res://assets/ui/background_menu.png",
	"res://assets/ui/background_portrait.png",
	"res://assets/ui/backgrounds/level_07.png",
	"res://assets/ui/backgrounds/level_07_portrait.png",
	"res://assets/ui/backgrounds/level_08.png",
	"res://assets/ui/backgrounds/level_08_portrait.png",
	"res://assets/ui/backgrounds/level_09.png",
	"res://assets/ui/backgrounds/level_09_portrait.png",
	"res://assets/ui/backgrounds/level_10.png",
	"res://assets/ui/backgrounds/level_10_portrait.png",
	"res://assets/ui/backgrounds/level_11.png",
	"res://assets/ui/backgrounds/level_11_portrait.png",
	"res://assets/ui/backgrounds/level_12.png",
	"res://assets/ui/backgrounds/level_12_portrait.png",
	"res://assets/ui/backgrounds/level_13.png",
	"res://assets/ui/backgrounds/level_13_portrait.png",
	"res://assets/ui/backgrounds/level_14.png",
	"res://assets/ui/backgrounds/level_14_portrait.png",
	"res://assets/ui/backgrounds/level_15.png",
	"res://assets/ui/backgrounds/level_15_portrait.png",
	# Menu paintings and the loading screen art (full screen too).
	"res://assets/ui/menu_backgrounds/menu_bg_castle.png",
	"res://assets/ui/menu_backgrounds/menu_bg_cathedral.png",
	"res://assets/ui/menu_backgrounds/menu_bg_forest.png",
	"res://assets/ui/menu_backgrounds/menu_bg_harbor.png",
	"res://assets/ui/menu_backgrounds/menu_bg_library.png",
	"res://assets/ui/menu_backgrounds/menu_bg_training.png",
	"res://assets/ui/loading/loading_bg_council.png",
	"res://assets/ui/loading/loading_bg_tavern.png",
	"res://assets/ui/loading/loading_sheet.png",
	"res://assets/ui/loading/loading_sheet2.png",
	# Pixel-art kit bits (small icons).
	"res://assets/ui/kit/icon_accept.png",
	"res://assets/ui/kit/slot_48.png",
	# The world map is drawn full-bleed and the final art is a full-screen showcase.
	"res://assets/ui/map/world_map_tall.png",
	"res://assets/ui/rewards/final_art_1.png",
]

func test_drawn_pngs_import_with_mipmaps() -> void:
	var offenders: Array = []
	for dir_path in ["res://assets/cards", "res://assets/ui"]:
		for file_path in _files_under(dir_path, ".png"):
			var import_path: String = str(file_path) + ".import"
			if not FileAccess.file_exists(import_path):
				continue
			if NO_MIPMAP_ALLOWED.has(file_path):
				continue
			if FileAccess.get_file_as_string(import_path).contains("mipmaps/generate=false"):
				offenders.append(file_path)
	Assert.is_true(offenders.is_empty(),
		"these PNGs are drawn with mipmap filtering but import without mipmaps: %s" % str(offenders))
	# The allowlist cannot rot: every entry still exists and still has no mipmaps.
	for path in NO_MIPMAP_ALLOWED:
		var import_path: String = str(path) + ".import"
		Assert.is_true(FileAccess.file_exists(import_path), "allowlisted PNG exists: %s" % path)
		Assert.is_true(FileAccess.get_file_as_string(import_path).contains("mipmaps/generate=false"),
			"%s imports with mipmaps now: remove it from NO_MIPMAP_ALLOWED" % path)
