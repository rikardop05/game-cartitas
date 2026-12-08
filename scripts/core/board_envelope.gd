class_name BoardEnvelope
extends RefCounted

## The real space the Board has on screen (the LevelLayout `board_inner` rect, in Design Size px)
## and the geometry derived from it. The base grid (columns x rows), the number of layers, the
## layer_ratio and the aspect band of a Level are NOT constants of the difficulty row: they are
## derived here from the row's `board_cards` (+ its layer preferences) and the envelope.
## ADR-0001: the expansion comes from this explicit capability, never from a per-Level condition.
##
## Derivation (largest card first): for each card size from min(MAX_CARD_PX, short side / MIN_SIDE_CELLS) down to the hard floor,
## the grid is floor(w / card) x floor(h / card); the base may fill BASE_FILL of it; the fewest
## layers (from the row's own, up to MAX_LAYERS) whose geometric stack holds `board_cards` win,
## raising layer_ratio up to RATIO_CAP when needed. RATIO_CAP is what BoardPipeline can place
## reliably (see docs/spec-portrait-board.md and tests/probe_portrait_envelopes.gd): above ~0.6 the
## scatter/tidy gates reject the upper layers.

## Largest card a Board may use. Small Boards (the first Levels) should fill the Board, so the cap is
## generous: the card art is 957 px (crisp up to ~3x this size) and the real limit per envelope is
## MIN_SIDE_CELLS below (the short side always holds at least that many cards, so a pyramid base fits).
const MAX_CARD_PX := 96.0
const MIN_SIDE_CELLS := 3.0
## Above this card size (the former cap) the derivation only accepts the row's own layer count:
## a bigger card is welcome, but never at the price of a deeper stack on a tight base.
const SAME_LAYERS_ABOVE_PX := 60.0
## Target minimum card in portrait (touch target). The derivation reports `meets_min_card`;
## the HARD floor below is the only thing a Level may never go under.
const MIN_CARD_PX_PORTRAIT := 44.0
const MIN_CARD_PX_LANDSCAPE := 24.0
const HARD_MIN_CARD_PX := 24.0
const MAX_LAYERS := 6
const BASE_FILL := 0.85
const RATIO_CAP := 0.6
const RATIO_STEP := 0.02
## EXPERIMENTAL / OFF: DENSE_ENABLED below is false; no test depends on dense stacking.
## Dense stacking (BoardPipeline `dense`, see BoardSpec): layers on shifted full-card lattices.
## Calibrated with tests/probe_portrait_envelopes.gd: the base may fill DENSE_BASE_FILL of the
## grid and an upper layer at most DENSE_LAYER_FILL of the (columns-1) x (rows-1) diamond lattice;
## the free cards of a dense board are its top layer, so free_ratio ~ top / cards + DENSE_FREE_BONUS.
## Time-box result: dense stacking is implemented in BoardPipeline but DISABLED here. With it on, L9-L15
## portrait still land at 38-44 px (free_ratio / lattice capacity bind first) and L7/L8/L13 (portrait) and
## L12 (landscape) stop generating (240 attempts, minutes of retries). See the slice 1 report.
const DENSE_ENABLED := false
const DENSE_RATIO_CAP := 0.84
const DENSE_BASE_FILL := 0.95
const DENSE_LAYER_FILL := 0.97
const DENSE_FREE_BONUS := 0.01
## A slightly smaller card is accepted when it saves layers (flatter boards play better).
const CARD_TOLERANCE := 0.88
## When the largest card leaves a tight base (base / grid above TIGHT_FILL) generation is slow, so
## the window widens to CARD_TOLERANCE_TIGHT: a slightly smaller card with a roomier base is taken.
const CARD_TOLERANCE_TIGHT := 0.82
const TIGHT_FILL := 0.80
const TIGHT_CARDS := 80# generation cost grows with the card count: small boards can afford a tight base
## Without an explicit orientation, a board envelope this close to square (h / w) or taller reads as portrait.
const PORTRAIT_SHAPE := 0.9
const SNAP := 4.0
const PORTRAIT_FRAME_PX := 4.0
const CARD_STEP := 0.5
## Landscape: a grid counts only when its card (stretched to the largest size that still fits the
## grid) covers GRID_FILL_MIN of the frame on both axes; the stretched card snaps down to FILL_STEP.
const GRID_FILL_MIN := 0.92
const FILL_STEP := 0.25
## A base that spans the whole grid needs at least this share of the grid cells (pipeline density gate).
const SPAN_BASE_DENSITY := 0.55
## Landscape card cap (design px): the Clearing Zone card (46..51 px) stays >= ~85% of the Board card.
const MAX_CARD_PX_LANDSCAPE := 59.0  # the Clearing Zone card (~50.3 px at 640x360) stays >= 85% of it
## Densest base (share of the grid cells) the PORTRAIT fill scan accepts (landscape keeps BASE_FILL:
## its wide dense bases generate too slowly); span steering packs it compactly.
const FILL_BASE_FILL := 0.93
## Tuning/probe switch: false = the old derivation (no frame fill, no span, no spread) for before/after tables.
static var fill_enabled := true
## Portrait has no extra cap (the renderer's MAX_CARD_PX): few-card Levels keep their big cards
## (L1 ~95 px) and still cover the tall frame.
const MAX_CARD_PX_PORTRAIT := MAX_CARD_PX
## A grid at the cap card covering less than 1 of the frame is accepted down to SPREAD_FILL_MIN (the
## groups are spread over the rest); the sweep for compact bases allows SPREAD_NEED_MAX per axis.
const SPREAD_FILL_MIN := 0.85
const SPREAD_NEED_MAX := 2.2
const ASPECT_LOW := 0.65
const ASPECT_HIGH := 1.5
const CANONICAL_PORTRAIT_VIEWPORT := Vector2(360.0, 640.0)
const CANONICAL_LANDSCAPE_VIEWPORT := Vector2(640.0, 360.0)

var size: Vector2 = Vector2.ZERO
var portrait := false
var min_card_px: float = MIN_CARD_PX_LANDSCAPE

## orientation_hint: 1 portrait, 0 landscape, -1 infer from the shape (the Board area of a portrait
## phone is nearly square, so callers that know the orientation should say it).
func _init(envelope_size: Vector2 = Vector2.ZERO, orientation_hint: int = -1, minimum_card_px: float = -1.0) -> void:
	size = envelope_size
	if orientation_hint >= 0:
		portrait = orientation_hint == 1
	else:
		portrait = size.x > 0.0 and size.y >= size.x * PORTRAIT_SHAPE
	if minimum_card_px > 0.0:
		min_card_px = minimum_card_px
	else:
		min_card_px = MIN_CARD_PX_PORTRAIT if portrait else MIN_CARD_PX_LANDSCAPE

func is_portrait() -> bool:
	return portrait

func orientation() -> String:
	return "portrait" if is_portrait() else "landscape"

## Envelope size rounded DOWN to SNAP px, so a 1 px difference never makes a different board.
func snapped_size() -> Vector2:
	return Vector2(floorf(size.x / SNAP) * SNAP, floorf(size.y / SNAP) * SNAP)

## Stable text key of the (snapped) envelope; the same signature always yields the same geometry.
func signature() -> String:
	var s := snapped_size()
	return "%s:%dx%d" % [orientation(), int(s.x), int(s.y)]

func is_valid() -> bool:
	return size.x >= HARD_MIN_CARD_PX and size.y >= HARD_MIN_CARD_PX

## board_inner of LevelLayout for a viewport (Design Size px).
static func measured(viewport: Vector2) -> BoardEnvelope:
	var layout := LevelLayout.compute(viewport)
	var inner: Rect2 = layout["rects"]["board_inner"]
	var is_portrait_viewport := viewport.y > viewport.x
	# The card container LevelScreen measures is board_inner minus a 4 px frame (2 per side), in both
	# orientations (640x360: 387.2x206; 740x360: 465.2x206).
	var frame := Vector2(PORTRAIT_FRAME_PX, PORTRAIT_FRAME_PX)
	return BoardEnvelope.new(inner.size - frame, 1 if is_portrait_viewport else 0)

static func canonical_portrait() -> BoardEnvelope:
	return measured(CANONICAL_PORTRAIT_VIEWPORT)

static func canonical_landscape() -> BoardEnvelope:
	return measured(CANONICAL_LANDSCAPE_VIEWPORT)

## The envelope a `board_size` argument stands for: Vector2.ZERO (tests, tools, deterministic
## loads) = the canonical landscape one; otherwise the real size, orientation read from its shape.
static func from_board_size(board_size: Vector2, orientation_hint: int = -1) -> BoardEnvelope:
	if board_size.x <= 0.0 or board_size.y <= 0.0:
		return canonical_landscape()
	return BoardEnvelope.new(board_size, orientation_hint)

## Geometry for `board_cards` cards in this envelope. `pref_layers` / `pref_ratio` /
## `pref_counts` are the difficulty row's own preferences (layers is a floor, ratio the start of
## the search, explicit counts are kept while they fit). Returns:
##  columns, rows, card_px (card size of the grid), layers, layer_ratio, layer_counts,
##  aspect_target/min/max, base_target, feasible (false = even the hard floor card could not hold
##  the cards; the best-effort geometry is returned), meets_min_card.
func derive(board_cards: int, pref_layers: int, pref_ratio: float, pref_counts: Array = [], min_free_ratio: float = 0.0) -> Dictionary:
	var area := snapped_size()
	var cap := card_cap()
	var top := floorf(minf(cap, minf(area.x, area.y) / MIN_SIDE_CELLS) / CARD_STEP) * CARD_STEP
	# Landscape: only grids whose card (the largest one that fits the whole grid) covers the frame
	# on both axes (a card at the cap may leave room: the groups are spread over it, see
	# BoardSpread); when no grid does, a compact base at the cap card is spread, and only then the
	# plain scan below runs.
	# A stack more than one layer deeper than the row's own (L7: 6 layers instead of 3) is only accepted
	# when no shallower geometry exists at all: first tier = the row's layers + 1.
	var best := {}
	for layer_limit in [maxi(1, pref_layers) + 1, MAX_LAYERS]:
		if fill_enabled:
			best = _scan(area, top, cap, board_cards, pref_layers, pref_ratio, pref_counts, min_free_ratio, true, layer_limit)
			if best.is_empty():
				best = _sweep_capped(area, cap, board_cards, pref_layers, pref_ratio, pref_counts)
		var plain := _scan(area, top, cap, board_cards, pref_layers, pref_ratio, pref_counts, min_free_ratio, false, layer_limit)
		if best.is_empty():
			best = plain
		elif not plain.is_empty() and float(plain["card"]) > float(best["card"]) + 0.25:
			# A Level never gets a smaller card than the frame-agnostic scan gives (no regression): when
			# covering the frame by grid shape would cost card size, the plain grid is kept and the
			# span steering / spread cover the frame instead.
			best = plain
		if not best.is_empty():
			break
	if not best.is_empty():
		return _result(int(best["columns"]), int(best["rows"]), float(best["card"]), best["fit"], true)
	# Nothing fits: best effort at the hard floor with the deepest stack the pipeline accepts.
	var floor_columns := maxi(1, floori(area.x / HARD_MIN_CARD_PX))
	var floor_rows := maxi(1, floori(area.y / HARD_MIN_CARD_PX))
	var last := {"layers": MAX_LAYERS, "ratio": RATIO_CAP, "counts": []}
	return _result(floor_columns, floor_rows, HARD_MIN_CARD_PX, last, false)

# The card scan of `derive`. With `require_fill` (landscape) a candidate grid only counts when its
# card, stretched to the largest size at which the grid still fits, covers GRID_FILL_MIN of the
# area on both axes (no empty band); its card is that stretched size.
func _scan(area: Vector2, top: float, cap: float, board_cards: int, pref_layers: int, pref_ratio: float, pref_counts: Array, min_free_ratio: float, require_fill: bool, max_layers: int = MAX_LAYERS) -> Dictionary:
	var step := top
	var best: Dictionary = {}
	var anchor := 0.0  # the largest feasible card: the tolerance window hangs from it
	var tolerance := CARD_TOLERANCE
	var fewest := maxi(1, pref_layers)
	var last_grid := Vector2i.ZERO
	while step >= HARD_MIN_CARD_PX:
		var columns := floori(area.x / step)
		var rows := floori(area.y / step)
		var grid := Vector2i(columns, rows)
		var card := step
		step -= CARD_STEP
		if grid == last_grid or columns < 1 or rows < 1:
			continue  # same grid as the larger card before it: never better
		last_grid = grid
		if require_fill:
			card = minf(cap, floorf(minf(area.x / columns, area.y / rows) / FILL_STEP) * FILL_STEP)
			var grid_fill := minf(float(columns) * card / area.x, float(rows) * card / area.y)
			if grid_fill < GRID_FILL_MIN and not (card >= cap - 0.01 and grid_fill >= SPREAD_FILL_MIN):
				continue
		if not best.is_empty() and card < ceilf(anchor * tolerance):
			break
		var base_cap := floori((FILL_BASE_FILL if require_fill and portrait else BASE_FILL) * float(columns * rows))
		var fit := _fit(board_cards, base_cap, pref_layers, pref_ratio, pref_counts)
		if fit.is_empty() and DENSE_ENABLED:
			fit = _fit_dense(board_cards, columns, rows, pref_layers, pref_ratio, min_free_ratio)
		if not fit.is_empty() and (card > SAME_LAYERS_ABOVE_PX or card >= cap - 0.01) and int(fit["layers"]) > maxi(1, pref_layers):
			fit = {}  # a card above the classic size must not cost an extra layer (tight bases generate slowly)
		if not fit.is_empty() and int(fit["layers"]) > max_layers:
			fit = {}
		if fit.is_empty():
			continue
		if require_fill:
			# A base that must span the whole grid needs enough cards to stay compact (the pipeline's
			# density gate): sparse bases (few-card Levels) cannot cover a big grid.
			var base_cards := BoardPipeline.layer_targets(board_cards, int(fit["layers"]), float(fit["ratio"]))
			var pref_base: int = int(pref_counts[0]) if pref_counts.size() == int(fit["layers"]) else (int(base_cards[0]) if not base_cards.is_empty() else 0)
			if float(pref_base) < SPAN_BASE_DENSITY * float(columns * rows):
				continue
		if best.is_empty():
			best = {"columns": columns, "rows": rows, "card": card, "fit": fit}
			anchor = card
			var targets := BoardPipeline.layer_targets(board_cards, int(fit["layers"]), float(fit["ratio"]))
			var tight := not targets.is_empty() and board_cards >= TIGHT_CARDS \
				and float(targets[0]) > TIGHT_FILL * float(columns * rows)
			tolerance = CARD_TOLERANCE_TIGHT if tight else CARD_TOLERANCE
		elif int(fit["layers"]) < int(best["fit"]["layers"]):
			# A flatter stack inside the tolerance beats the larger card (the flattest one wins).
			best = {"columns": columns, "rows": rows, "card": card, "fit": fit}
		if int(best["fit"]["layers"]) <= fewest:
			break  # cannot get flatter than the row's own layers
	return best

# Few-card Levels: the card is at the cap and no grid at that size covers the frame. A compact
# base (density >= SPAN_BASE_DENSITY) on a smaller grid is spread over the frame instead: the
# groups of cards are spaced by at most SPREAD_NEED_MAX per axis. Most compact base wins.
func _sweep_capped(area: Vector2, cap: float, board_cards: int, pref_layers: int, pref_ratio: float, pref_counts: Array) -> Dictionary:
	var best := {}
	var best_key := Vector2(-1.0, 0.0)
	for rows in range(1, 13):
		for columns in range(1, 25):
			var need := Vector2(area.x / (float(columns) * cap), area.y / (float(rows) * cap))
			if need.x < 1.0 or need.y < 1.0 or maxf(need.x, need.y) > SPREAD_NEED_MAX:
				continue
			var fit := _fit(board_cards, floori(BASE_FILL * float(columns * rows)), pref_layers, pref_ratio, pref_counts)
			if fit.is_empty() or int(fit["layers"]) > maxi(1, pref_layers):
				continue
			var targets := BoardPipeline.layer_targets(board_cards, int(fit["layers"]), float(fit["ratio"]))
			var base := int(pref_counts[0]) if pref_counts.size() == int(fit["layers"]) else (int(targets[0]) if not targets.is_empty() else 0)
			var density := float(base) / float(columns * rows)
			if density < SPAN_BASE_DENSITY:
				continue
			# Least spreading first (a big grid at density >= SPAN_BASE_DENSITY), then the densest base.
			var key := Vector2(-maxf(need.x, need.y), density)
			if best.is_empty() or key.x > best_key.x + 0.0001 or (absf(key.x - best_key.x) <= 0.0001 and key.y > best_key.y):
				best = {"columns": columns, "rows": rows, "card": cap, "fit": fit}
				best_key = key
	return best

## The card a Board of this orientation may show at most (design px); fewer-card Levels spread
## their groups over the frame instead of growing the card past it.
func card_cap() -> float:
	return MAX_CARD_PX_PORTRAIT if is_portrait() else MAX_CARD_PX_LANDSCAPE

func _result(columns: int, rows: int, card: float, fit: Dictionary, feasible: bool) -> Dictionary:
	var target := float(columns) / float(rows)
	var counts: Array = fit["counts"]
	return {
		"columns": columns,
		"rows": rows,
		"card_px": card,
		"layers": int(fit["layers"]),
		"layer_ratio": float(fit["ratio"]),
		"layer_counts": counts,
		"dense": bool(fit.get("dense", false)),
		"aspect_target": target,
		"aspect_min": maxf(0.3, target * ASPECT_LOW),
		"aspect_max": target * ASPECT_HIGH + 0.2,
		"feasible": feasible,
		"meets_min_card": feasible and card >= min_card_px,
	}

# Fewest layers (from the row's own) whose stack puts at most `base_cap` cards on the base.
static func _fit(board_cards: int, base_cap: int, pref_layers: int, pref_ratio: float, pref_counts: Array) -> Dictionary:
	if base_cap < 1:
		return {}
	var start_ratio := clampf(pref_ratio, 0.1, 0.95)
	for layers in range(maxi(1, pref_layers), MAX_LAYERS + 1):
		if pref_counts.size() == layers and int(pref_counts[0]) <= base_cap and _counts_valid(board_cards, pref_counts):
			return {"layers": layers, "ratio": start_ratio, "counts": pref_counts.duplicate()}
		var ratio := start_ratio
		while true:
			var targets := BoardPipeline.layer_targets(board_cards, layers, ratio)
			if not targets.is_empty() and targets[0] <= base_cap:
				return {"layers": layers, "ratio": ratio, "counts": []}
			if ratio >= RATIO_CAP - 0.0001:
				break
			ratio = minf(RATIO_CAP, ratio + RATIO_STEP)
	return {}

# Dense stacking: the fewest layers whose geometric stack (ratio above the scatter cap, up to
# DENSE_RATIO_CAP) fits the lattice capacity and keeps enough free cards (top layer share).
static func _fit_dense(board_cards: int, columns: int, rows: int, pref_layers: int, pref_ratio: float, min_free_ratio: float) -> Dictionary:
	var base_cap := floori(DENSE_BASE_FILL * float(columns * rows))
	var upper_cap := floori(DENSE_LAYER_FILL * float(maxi(0, columns - 1) * maxi(0, rows - 1)))
	if base_cap < 1 or upper_cap < 1:
		return {}
	for layers in range(maxi(2, pref_layers), MAX_LAYERS + 1):
		var ratio := maxf(clampf(pref_ratio, 0.1, 0.95), RATIO_CAP) + RATIO_STEP
		while ratio <= DENSE_RATIO_CAP + 0.0001:
			var targets := BoardPipeline.layer_targets(board_cards, layers, ratio)
			if not targets.is_empty() and targets[0] <= base_cap:
				var fits := true
				for k in range(1, targets.size()):
					if targets[k] > upper_cap:
						fits = false
						break
				var free_estimate := float(targets[targets.size() - 1]) / float(board_cards) + DENSE_FREE_BONUS
				if fits and free_estimate >= min_free_ratio:
					return {"layers": layers, "ratio": ratio, "counts": [], "dense": true}
			ratio += RATIO_STEP
	return {}

static func _counts_valid(board_cards: int, counts: Array) -> bool:
	var sum := 0
	for i in counts.size():
		sum += int(counts[i])
		if i > 0 and int(counts[i]) >= int(counts[i - 1]):
			return false
	return sum == board_cards
