class_name LevelConfig
extends RefCounted

const DEFAULT_CARD_SIZE := 48.0

# Central visual metrics (Lumen spec). Single source of truth shared by the
# generator (logical space) and the renderer (level_screen / BoardLayout).
const CARD_LOGICAL_SIZE := 48.0
# Smallest rendered board card = MIN_CARD_SCALE x CARD_LOGICAL_SIZE (30 px, a touch target).
const MIN_CARD_SCALE := 0.5
const RESERVE_CARD_SCALE := 0.80
const BOARD_PADDING := 8.0
const HEADER_HEIGHT := 40.0
const INSTRUCTION_HEIGHT := 18.0
const BOARD_MIN_HEIGHT := 200.0
const MAX_VISIBLE_LAYERS := 4

# Board envelope guardrails. The Board's geometry (columns x rows, layers, layer_ratio, aspect band)
# is DERIVED from the real board area, see BoardEnvelope: apply_envelope() fills it in for the
# parametric Levels. The canonical envelopes (portrait 360x640, landscape 640x360) are measured
# from LevelLayout (board_inner) and are what validate() checks against; a config that cannot
# keep MIN_CARD_SIZE_PX in the canonical portrait envelope is rejected (landscape is only MARKED,
# fits_landscape=false). Guardrails: sizes below, 6 layers, 180 board cards.
# The renderer never draws a board card larger than MAX_BOARD_CARD_PX (small boards stay centered).
const MAX_BOARD_CARD_PX := BoardEnvelope.MAX_CARD_PX
const MIN_CARD_SIZE_PX := BoardEnvelope.HARD_MIN_CARD_PX
const MAX_COLUMNS := 20
const MAX_ROWS := 20
const MAX_LAYERS := BoardEnvelope.MAX_LAYERS
const MAX_BOARD_CARDS := 180

var difficulty: int = 1
var board_types: Array[String] = []
var count_per_type: int = 3
# Optional explicit board card total (a multiple of 3). 0 = board_types x count_per_type.
# Trios are dealt to the board types in turn (as BoardPipeline assigns symbols), so
# some types hold one trio more than others while every type stays a multiple of 3.
var board_card_total: int = 0
# Optional explicit per-type board counts (type -> copies). Empty = derived from the
# board total / deck pool (see _derive_board_counts) or dealt as whole trios.
var board_counts: Dictionary = {}
var deck_types: Array[String] = []
# Largest base-layer grid, in whole cards: BoardPipeline grows the base inside
# columns x rows and the delivered board is cropped to what it really occupies.
var columns: int = 5
var rows: int = 5
var layers: int = 2
# Fraction of the lower layer held by each upper layer (see BoardPipeline.layer_targets).
var layer_ratio: float = BoardPipeline.LAYER_RATIO
# Optional explicit cards per layer (base first); empty = geometric layer_ratio.
var layer_counts: Array[int] = []
# Base layer aspect (width / height): wide ~2:1 boards (many small cards, like the
# reference). The pipeline steers growth toward aspect_target and rejects bases
# outside [aspect_min, aspect_max] (bases of up to 3 cards are exempt); rows raise
# aspect_min (L3+) so the base cannot come out squarish.
const DEFAULT_ASPECT_TARGET := 2.0
const DEFAULT_ASPECT_MIN := 1.15
const DEFAULT_ASPECT_MAX := 2.4
var aspect_target: float = DEFAULT_ASPECT_TARGET
var aspect_min: float = DEFAULT_ASPECT_MIN
var aspect_max: float = DEFAULT_ASPECT_MAX
# Share of cards free (not blocked) at the start. The generator prefers boards
# inside [free_ratio_min, free_ratio_max] and otherwise the closest to the target.
var free_ratio: float = 0.55
var free_ratio_min: float = 0.40
var free_ratio_max: float = 0.70
var complexity: float = 1.0
var card_size: float = DEFAULT_CARD_SIZE
var seed: int = 1001
var max_attempts: int = 60
# True when the row declares no columns/rows: the base grid, layers, layer_ratio and aspect band are
# derived from a BoardEnvelope (apply_envelope). `envelope` / `derived` hold the last derivation.
var auto_geometry := false
var envelope: BoardEnvelope = null
var derived: Dictionary = {}
# Dense stacking for the upper layers (BoardPipeline); set by apply_envelope when the envelope needs it.
var dense := false
# Span steering (BoardPipeline): landscape Boards must cover their frame, see BoardSpec.span.
var span := false
var _pref_layers := 2
var _pref_ratio := BoardPipeline.LAYER_RATIO
var _pref_counts: Array[int] = []
var _base_seed := 1001

var available_card_types: Array[String] = []
var types_used_in_level: Array[String] = []

func _init() -> void:
	available_card_types = []
	for t in CardTypeRegistry.all_types():
		available_card_types.append(str(t))

# Obsolete scatter-generator keys (occupancy_h/v, overlap*, pitch_ratio) in old
# rows or JSON are ignored: BoardPipeline fills the base on the full-card lattice and
# scatters the upper layers on a quarter-card lattice.
static func create(params: Dictionary) -> LevelConfig:
	var cfg := LevelConfig.new()
	cfg.difficulty = int(params.get("difficulty", 1))
	cfg.board_types = []
	for t in params.get("board_types", []):
		cfg.board_types.append(str(t))
	cfg.count_per_type = int(params.get("count_per_type", 3))
	cfg.board_card_total = int(params.get("board_cards", 0))
	cfg.board_counts = {}
	var raw_counts = params.get("board_counts", {})
	if raw_counts is Dictionary:
		for key in raw_counts:
			cfg.board_counts[str(key)] = int(raw_counts[key])
	cfg.columns = int(params.get("columns", 5))
	cfg.rows = int(params.get("rows", 5))
	cfg.layers = int(params.get("layers", 2))
	cfg.layer_ratio = float(params.get("layer_ratio", BoardPipeline.LAYER_RATIO))
	cfg.layer_counts = []
	for raw_layer_count in params.get("layer_counts", []):
		cfg.layer_counts.append(int(raw_layer_count))
	cfg.aspect_target = float(params.get("aspect_target", DEFAULT_ASPECT_TARGET))
	cfg.aspect_min = float(params.get("aspect_min", DEFAULT_ASPECT_MIN))
	cfg.aspect_max = float(params.get("aspect_max", DEFAULT_ASPECT_MAX))
	cfg.free_ratio = float(params.get("free_ratio", 0.55))
	cfg.free_ratio_min = float(params.get("free_ratio_min", cfg.free_ratio - 0.15))
	cfg.free_ratio_max = float(params.get("free_ratio_max", cfg.free_ratio + 0.15))
	cfg.complexity = float(params.get("complexity", 1.0))
	cfg.card_size = float(params.get("card_size", DEFAULT_CARD_SIZE))
	cfg.seed = int(params.get("seed", 1001))
	cfg.max_attempts = int(params.get("max_attempts", 60))
	cfg.auto_geometry = not params.has("columns") and not params.has("rows")
	cfg._pref_layers = cfg.layers
	cfg._pref_ratio = cfg.layer_ratio
	cfg._pref_counts = cfg.layer_counts.duplicate()
	cfg._base_seed = cfg.seed
	return cfg

static func canonical_portrait_envelope() -> Vector2:
	return BoardEnvelope.canonical_portrait().size

static func canonical_landscape_envelope() -> Vector2:
	return BoardEnvelope.canonical_landscape().size

# Derives the base grid, layers, layer_ratio, aspect band and the seed from the envelope (see
# BoardEnvelope). The seed mixes the row's seed with the derived geometry (whole cards), so the
# same envelope always gives the same board and different envelopes give different boards.
func apply_envelope(env: BoardEnvelope) -> void:
	envelope = env
	derived = env.derive(board_cards(), _pref_layers, _pref_ratio, _pref_counts, free_ratio_min)
	derived["fallback"] = false
	# Deterministic fallback: an envelope whose derivation hits its limit (infeasible, hard-floor card,
	# or a deeper stack than the canonical envelope of the same orientation needs) reuses the
	# CANONICAL geometry and seed; the renderer scales the Board to fit. Same board, no extra cost.
	var canonical := BoardEnvelope.canonical_portrait() if env.is_portrait() else BoardEnvelope.canonical_landscape()
	if canonical.signature() != env.signature():
		var base := canonical.derive(board_cards(), _pref_layers, _pref_ratio, _pref_counts, free_ratio_min)
		# An envelope at least as big as the canonical one in both dimensions (wide phones, tall
		# portrait) keeps its own geometry even with a deeper stack: it has the room, and reusing the
		# canonical geometry would leave empty bands beside the Board.
		var roomy := env.snapped_size().x >= canonical.snapped_size().x and env.snapped_size().y >= canonical.snapped_size().y
		var at_limit: bool = not bool(derived["feasible"]) or float(derived["card_px"]) <= BoardEnvelope.HARD_MIN_CARD_PX + 0.01 \
			or (not roomy and int(derived["layers"]) > int(base["layers"]))
		if at_limit:
			derived = base
			derived["fallback"] = true
	auto_geometry = true
	dense = bool(derived.get("dense", false))
	span = BoardEnvelope.fill_enabled
	columns = int(derived["columns"])
	rows = int(derived["rows"])
	layers = int(derived["layers"])
	layer_ratio = float(derived["layer_ratio"])
	layer_counts = []
	for n in derived["layer_counts"]:
		layer_counts.append(int(n))
	aspect_target = float(derived["aspect_target"])
	aspect_min = float(derived["aspect_min"])
	aspect_max = float(derived["aspect_max"])
	seed = (_base_seed * 31 + columns * 100003 + rows * 1009 + layers * 17 + int(derived["card_px"])) & 0x3FFFFFFF
	if seed < 1:
		seed = 1

func with_deck(pool: Array) -> void:
	deck_types = []
	for t in pool:
		deck_types.append(str(t))
	_derive_board_counts()
	_recompute_types_used()

# Support decks hold at most 2 cards of a type, so a deck on its own can never complete a
# trio. The board must therefore supply the missing remainder: a type with 1 deck card
# gets board_count % 3 == 2, with 2 deck cards it gets % 3 == 1. This spreads the board
# total as evenly as that rule allows (counts stay within 3 of each other) and keeps the
# board total intact. An explicit board_counts map wins over the derivation.
func _derive_board_counts() -> void:
	if not board_counts.is_empty():
		return
	if board_card_total <= 0 or board_types.is_empty():
		return
	var deck_counts := {}
	for t in deck_types:
		if board_types.has(t):
			deck_counts[t] = int(deck_counts.get(t, 0)) + 1
	if deck_counts.is_empty():
		return
	var n := board_types.size()
	var total := board_cards()
	var base := total / n
	var extra := total % n
	var counts: Array[int] = []
	for i in n:
		counts.append(base + (1 if i < extra else 0))
	for i in n:
		var need := (3 - int(deck_counts.get(board_types[i], 0)) % 3) % 3
		var best := counts[i]
		var best_dist := 99
		for delta in [-2, -1, 0, 1, 2]:
			var step := int(delta)
			var candidate: int = counts[i] + step
			if candidate < 0 or candidate % 3 != need:
				continue
			var distance := absi(step)
			if distance < best_dist:
				best_dist = distance
				best = candidate
		counts[i] = best
	var sum := 0
	for c in counts:
		sum += c
	while sum > total:
		var largest := -1
		for i in n:
			if counts[i] >= 4 and (largest < 0 or counts[i] > counts[largest]):
				largest = i
		counts[largest] -= 3
		sum -= 3
	while sum < total:
		var smallest := 0
		for i in range(1, n):
			if counts[i] < counts[smallest]:
				smallest = i
		counts[smallest] += 3
		sum += 3
	board_counts = {}
	for i in n:
		board_counts[board_types[i]] = counts[i]

func _recompute_types_used() -> void:
	types_used_in_level = []
	for t in board_types:
		if not types_used_in_level.has(t):
			types_used_in_level.append(t)
	for t in deck_types:
		if not types_used_in_level.has(t):
			types_used_in_level.append(t)

func board_cards() -> int:
	if board_card_total > 0:
		return board_card_total
	return board_types.size() * count_per_type

func deck_card_count() -> int:
	return deck_types.size()

func total_cards() -> int:
	return board_cards() + deck_card_count()

func board_count(type_name: String) -> int:
	var index := board_types.find(type_name)
	if index < 0:
		return 0
	if board_counts.has(type_name):
		return int(board_counts[type_name])
	if board_card_total <= 0:
		return count_per_type
	# Trio t goes to type t % types: the first (trios % types) types hold one more.
	var trios := board_card_total / 3
	return 3 * (trios / board_types.size() + (1 if index < trios % board_types.size() else 0))

func deck_count(type_name: String) -> int:
	var n := 0
	for t in deck_types:
		if t == type_name:
			n += 1
	return n

# Largest area the base grid may take (logical px); also the BoardSpec board size.
func board_width() -> float:
	return maxf(card_size, columns * card_size)

func board_height() -> float:
	return maxf(card_size, rows * card_size)

# Cards per layer, base first (explicit layer_counts win over the geometric split).
func layer_targets() -> Array:
	if not layer_counts.is_empty():
		return layer_counts.duplicate()
	return BoardPipeline.layer_targets(board_cards(), layers, layer_ratio)

# Rendered card size (px) when a board of the given size (default: the largest
# allowed board) is fitted into the envelope (never above MAX_BOARD_CARD_PX).
func envelope_card_size(envelope: Vector2, size: Vector2 = Vector2.ZERO) -> float:
	var extent := size if size.x > 0.0 and size.y > 0.0 else Vector2(board_width(), board_height())
	if envelope.x <= 0.0 or envelope.y <= 0.0:
		return INF
	var scale := minf(envelope.x / extent.x, envelope.y / extent.y)
	return minf(card_size * scale, MAX_BOARD_CARD_PX)

func fits_portrait() -> bool:
	if auto_geometry:
		return bool(BoardEnvelope.canonical_portrait().derive(board_cards(), _pref_layers, _pref_ratio, _pref_counts, free_ratio_min)["feasible"])
	return envelope_card_size(canonical_portrait_envelope()) >= MIN_CARD_SIZE_PX

func fits_landscape() -> bool:
	if auto_geometry:
		return bool(BoardEnvelope.canonical_landscape().derive(board_cards(), _pref_layers, _pref_ratio, _pref_counts, free_ratio_min)["feasible"])
	return envelope_card_size(canonical_landscape_envelope()) >= MIN_CARD_SIZE_PX

# Card px of the geometry this config would get in `env` (derived, independent of the applied one).
func derived_card_px(env: BoardEnvelope) -> float:
	return float(env.derive(board_cards(), _pref_layers, _pref_ratio, _pref_counts, free_ratio_min)["card_px"])

func build_spec(geometry_seed: int, symbol_seed: int) -> BoardSpec:
	return BoardSpec.create({
		"card_count": board_cards(),
		"card_size": card_size,
		"board_width": board_width(),
		"board_height": board_height(),
		"layers": layers,
		"layer_ratio": layer_ratio,
		"layer_counts": layer_counts,
		"aspect_target": aspect_target,
		"aspect_min": aspect_min,
		"aspect_max": aspect_max,
		"dense": dense,
		"span": span,
		"geometry_seed": geometry_seed,
		"symbol_seed": symbol_seed,
		"card_types": board_types,
		"type_counts": board_counts,
	})

func validate() -> Dictionary:
	var errors: Array[String] = []
	if board_types.is_empty():
		errors.append("no board types configured")
	if board_card_total <= 0 and count_per_type % 3 != 0:
		errors.append("count_per_type %d is not a multiple of 3" % count_per_type)
	if board_cards() % 3 != 0:
		errors.append("board cards %d is not a multiple of 3" % board_cards())
	if total_cards() % 3 != 0:
		errors.append("total cards %d is not a multiple of 3" % total_cards())
	if not board_counts.is_empty():
		var counted := 0
		for t in board_types:
			if not board_counts.has(t):
				errors.append("board_counts is missing type '%s'" % t)
				continue
			var n := int(board_counts[t])
			if n < 0:
				errors.append("board_counts for '%s' must be >= 0" % t)
			counted += n
		for key in board_counts:
			if not board_types.has(str(key)):
				errors.append("board_counts has unknown type '%s'" % str(key))
		if counted != board_cards():
			errors.append("board_counts add up to %d, not the board total %d" % [counted, board_cards()])
	if layers < 1:
		errors.append("layers must be >= 1")
	if columns < 1 or rows < 1:
		errors.append("columns and rows must be >= 1")
	if columns > MAX_COLUMNS or rows > MAX_ROWS:
		errors.append("base grid %dx%d exceeds guardrail %dx%d" % [columns, rows, MAX_COLUMNS, MAX_ROWS])
	if layers > MAX_LAYERS:
		errors.append("layers %d exceeds guardrail %d" % [layers, MAX_LAYERS])
	if board_cards() > MAX_BOARD_CARDS:
		errors.append("board cards %d exceed guardrail %d" % [board_cards(), MAX_BOARD_CARDS])
	var geometry_pending := auto_geometry and envelope == null
	if not geometry_pending and not board_types.is_empty() and layers >= 1 and columns >= 1 and rows >= 1:
		var spec_check := build_spec(seed, seed).validate()
		if not bool(spec_check["valid"]):
			for e in spec_check["errors"]:
				errors.append("board spec: %s" % str(e))
		else:
			var targets := layer_targets()
			if not targets.is_empty() and int(targets[0]) > columns * rows:
				errors.append("base layer needs %d cards but the %dx%d grid holds %d" % [int(targets[0]), columns, rows, columns * rows])
	if auto_geometry:
		# Derived geometry: check it against the canonical portrait envelope (never below the hard floor).
		var portrait_fit := BoardEnvelope.canonical_portrait().derive(board_cards(), _pref_layers, _pref_ratio, _pref_counts, free_ratio_min)
		if not bool(portrait_fit["feasible"]):
			errors.append("config does not fit the canonical portrait envelope (even %dpx cards cannot hold %d board cards)" % [int(MIN_CARD_SIZE_PX), board_cards()])
	elif not fits_portrait():
		errors.append("config does not fit the canonical portrait envelope (rendered card %.1fpx < %dpx)" % [envelope_card_size(canonical_portrait_envelope()), int(MIN_CARD_SIZE_PX)])
	if free_ratio_min > free_ratio or free_ratio_max < free_ratio:
		errors.append("free_ratio target %.2f outside declared range [%.2f, %.2f]" % [free_ratio, free_ratio_min, free_ratio_max])
	if free_ratio_min < 0.0 or free_ratio_max > 1.0:
		errors.append("free_ratio range must lie within [0, 1]")
	var deck_per_type := {}
	for t in deck_types:
		deck_per_type[t] = int(deck_per_type.get(t, 0)) + 1
		if not board_types.has(t):
			errors.append("deck type '%s' does not appear on the board" % t)
		if int(deck_per_type[t]) > 2:
			errors.append("deck has %d cards of type '%s' (max 2 so a deck can never close a trio)" % [int(deck_per_type[t]), t])
	for t in types_used_in_level:
		var total := board_count(t) + deck_count(t)
		if total % 3 != 0:
			errors.append("type '%s' has %d total cards (not a multiple of 3)" % [t, total])
	return {"valid": errors.is_empty(), "errors": errors}

# {"cards", "metrics", "ok", "board_width", "board_height"}; see LevelBoardGenerator.
func generate(board_size: Vector2 = Vector2.ZERO, mechanics: LevelMechanics = null, clearing_capacity: int = 7) -> Dictionary:
	return LevelBoardGenerator.generate(self, board_size, mechanics, clearing_capacity)

func metrics() -> Dictionary:
	return {
		"difficulty": difficulty,
		"board_cards": board_cards(),
		"board_counts": board_counts.duplicate(),
		"deck_cards": deck_card_count(),
		"types": board_types.size(),
		"types_used_in_level": types_used_in_level.duplicate(),
		"available_card_types": available_card_types.duplicate(),
		"columns": columns,
		"rows": rows,
		"layers": layers,
		"layer_ratio": layer_ratio,
		"aspect_target": aspect_target,
		"aspect_min": aspect_min,
		"aspect_max": aspect_max,
		"layer_targets": layer_targets(),
		"free_ratio_target": free_ratio,
		"free_ratio_min": free_ratio_min,
		"free_ratio_max": free_ratio_max,
		"complexity": complexity,
		"card_size": card_size,
		"seed": seed,
		"fits_portrait": fits_portrait(),
		"fits_landscape": fits_landscape(),
		"min_card_px_portrait": envelope_card_size(canonical_portrait_envelope()),
		"min_card_px_landscape": envelope_card_size(canonical_landscape_envelope()),
	}
