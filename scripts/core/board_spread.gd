class_name BoardSpread
extends RefCounted

# Spreads the clusters of a finished board over a frame without touching a single relation
# between cards. Per axis, the cards are chained into clusters by overlapping projections (two
# cards whose projections on the axis overlap with positive length share a cluster, transitively);
# every cluster moves rigidly and the gaps between consecutive clusters grow by the same amount.
# Cards of different clusters were already separated on that axis and only get further apart, so
# no overlap (blocking / support relation) can appear, and cards inside a cluster keep their
# relative position. Used for landscape Boards with few cards (the card is capped, so the frame
# is covered by spacing the clusters instead of growing the cards).
#
# apply() returns {"cards", "width", "height", "factor": Vector2}; cards keep their ids, types and
# layers, positions are re-cropped to (0, 0). The result is verified: when any pair of cards
# changed its overlap state the original board is returned (factor (1, 1)).

const MAX_CARDS := 400  # the verification is O(n^2)
const EPSILON := 0.00001

# Largest empty axis-aligned rectangle inside the pile's bounding box, as a share of that box
# (cards are the obstacles). 0 = no hole at all; 0.25 = a quarter of the box is one empty block.
# Boards above MAX_HOLE_CARDS (dense, no holes worth measuring) report 0.
const MAX_HOLE_CARDS := 70

static func largest_hole(cards: Array, card: float) -> float:
	var count := cards.size()
	if count == 0 or count > MAX_HOLE_CARDS or card <= 0.0:
		return 0.0
	var box := _bounds(cards, card)
	# A maximal empty rectangle starts at the box edge or a card's right edge and ends at the box
	# edge or a card's left edge.
	var lefts := {box.position.x: true}
	var rights := {box.end.x: true}
	for c in cards:
		lefts[snappedf(float(c["x"]) + card, 0.01)] = true
		rights[snappedf(float(c["x"]), 0.01)] = true
	var best := 0.0
	for left in lefts:
		for right in rights:
			var x1 := float(left)
			var x2 := float(right)
			if x2 - x1 < 0.001:
				continue
			# Cards crossing the vertical strip (x1, x2): their y intervals block it.
			var spans: Array = []
			for c in cards:
				var cx := float(c["x"])
				if cx < x2 - EPSILON and cx + card > x1 + EPSILON:
					spans.append(Vector2(float(c["y"]), float(c["y"]) + card))
			spans.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
			var cursor := box.position.y
			var gap := 0.0
			for s in spans:
				gap = maxf(gap, (s as Vector2).x - cursor)
				cursor = maxf(cursor, (s as Vector2).y)
			gap = maxf(gap, box.end.y - cursor)
			best = maxf(best, (x2 - x1) * gap)
	return best / maxf(1.0, box.size.x * box.size.y)

# Raster resolution of frame_hole: cells per card side.
const HOLE_RASTER := 6

# Largest EMPTY rectangle inside `domain` (the frame the Board must fill, same coordinates as the
# cards), as a share of the domain. Cards are the obstacles; holes in the middle, along the edges
# and beside the pile all count (unlike largest_hole, which only looks inside the pile's box).
# Raster based (1/6 card), so any board size costs the same.
static func frame_hole(cards: Array, card: float, domain: Rect2) -> float:
	if cards.is_empty() or card <= 0.0 or domain.size.x <= 0.0 or domain.size.y <= 0.0:
		return 0.0
	var step := card / float(HOLE_RASTER)
	var cols := maxi(1, int(ceil(domain.size.x / step - 0.001)))
	var rows := maxi(1, int(ceil(domain.size.y / step - 0.001)))
	var covered := PackedByteArray()
	covered.resize(cols * rows)
	for c in cards:
		var x0 := clampi(roundi((float(c["x"]) - domain.position.x) / step), 0, cols)
		var x1 := clampi(roundi((float(c["x"]) + card - domain.position.x) / step), 0, cols)
		var y0 := clampi(roundi((float(c["y"]) - domain.position.y) / step), 0, rows)
		var y1 := clampi(roundi((float(c["y"]) + card - domain.position.y) / step), 0, rows)
		for y in range(y0, y1):
			for x in range(x0, x1):
				covered[y * cols + x] = 1
	var heights := PackedInt32Array()
	heights.resize(cols)
	var best := 0
	for y in rows:
		for x in cols:
			heights[x] = 0 if covered[y * cols + x] != 0 else heights[x] + 1
		best = maxi(best, _largest_in_histogram(heights))
	return float(best) / float(cols * rows)

static func _largest_in_histogram(heights: PackedInt32Array) -> int:
	var best := 0
	var stack: Array = []  # [start, height]
	for x in range(heights.size() + 1):
		var h := heights[x] if x < heights.size() else 0
		var start := x
		while not stack.is_empty() and int(stack[-1][1]) >= h:
			var top: Array = stack.pop_back()
			best = maxi(best, int(top[1]) * (x - int(top[0])))
			start = int(top[0])
		stack.append([start, h])
	return best

# Cards with no other card within `reach` cards (edge to edge, any layer): lone cards floating in the frame.
static func isolated_cards(cards: Array, card: float, reach: float = 0.5) -> int:
	var lone := 0
	for i in cards.size():
		var near := false
		for j in cards.size():
			if i == j:
				continue
			var dx := maxf(0.0, absf(float(cards[i]["x"]) - float(cards[j]["x"])) - card)
			var dy := maxf(0.0, absf(float(cards[i]["y"]) - float(cards[j]["y"])) - card)
			if sqrt(dx * dx + dy * dy) <= reach * card + 0.01:
				near = true
				break
		if not near:
			lone += 1
	return lone

# Uniform layout for sparse boards: the rigid groups of overlapping cards (relations between groups
# do not exist, so they can go anywhere without touching) sit on a regular grid of slots that
# spans `frame`, with equal gaps and a small deterministic jitter. The grid (columns x rows) is the
# one whose gaps stay closest to the neighbour reach (<= 0.4 card) with the fewest empty slots; the
# empty slots are spread out (never a whole row or column). Same return shape as apply(); the original
# board comes back when no grid fits or an invariant (overlap state, uppers inside the base) breaks.
const GRID_REACH := 0.4

static func layout_grid(cards: Array, card: float, frame: Vector2) -> Dictionary:
	var count := cards.size()
	var result := {"cards": cards, "width": 0.0, "height": 0.0, "factor": Vector2.ONE}
	if count < 2 or count > MAX_CARDS or card <= 0.0 or frame.x <= 0.0 or frame.y <= 0.0:
		return result
	var bounds := _bounds(cards, card)
	result["width"] = bounds.size.x
	result["height"] = bounds.size.y
	var group_of := _groups(cards, card)
	var n := 0
	for g in group_of:
		n = maxi(n, int(g) + 1)
	if n < 2:
		return result
	var lows: Array = []
	var highs: Array = []
	for _g in n:
		lows.append(Vector2(INF, INF))
		highs.append(Vector2(-INF, -INF))
	for i in count:
		var g := int(group_of[i])
		var p := Vector2(float(cards[i]["x"]), float(cards[i]["y"]))
		lows[g] = (lows[g] as Vector2).min(p)
		highs[g] = (highs[g] as Vector2).max(p + Vector2(card, card))
	var max_size := Vector2.ZERO
	for g in n:
		max_size = max_size.max((highs[g] as Vector2) - (lows[g] as Vector2))
	# Pick the grid.
	var best_cost := INF
	var best_cols := 0
	var best_rows := 0
	var reach := GRID_REACH * card
	for cols in range(1, 13):
		for rows in range(1, 13):
			var slots := cols * rows
			if slots < n or slots - n > maxi(2, n / 2):
				continue
			var pitch_x := 0.0 if cols == 1 else (frame.x - max_size.x) / float(cols - 1)
			var pitch_y := 0.0 if rows == 1 else (frame.y - max_size.y) / float(rows - 1)
			if max_size.x > frame.x + EPSILON or max_size.y > frame.y + EPSILON:
				continue
			if (cols > 1 and pitch_x < max_size.x - EPSILON) or (rows > 1 and pitch_y < max_size.y - EPSILON):
				continue
			var gap_x := pitch_x - max_size.x if cols > 1 else 0.0
			var gap_y := pitch_y - max_size.y if rows > 1 else 0.0
			var cost := 10.0 * (maxf(0.0, gap_x - reach) + maxf(0.0, gap_y - reach)) / card
			cost += float(slots - n) * 0.3 + absf(gap_x - gap_y) / card * 0.5
			if cols == 1:
				cost += 10.0 * (frame.x - max_size.x) / card
			if rows == 1:
				cost += 10.0 * (frame.y - max_size.y) / card
			if cost < best_cost - 0.0001:
				best_cost = cost
				best_cols = cols
				best_rows = rows
	if best_cols == 0:
		return result
	var grid_cols := best_cols
	var grid_rows := best_rows
	var pitch := Vector2(
		0.0 if grid_cols == 1 else (frame.x - max_size.x) / float(grid_cols - 1),
		0.0 if grid_rows == 1 else (frame.y - max_size.y) / float(grid_rows - 1))
	var empty := _spread_empty_slots(grid_cols, grid_rows, grid_cols * grid_rows - n)
	if empty.size() != grid_cols * grid_rows - n:
		return result  # the empty slots cannot be placed without emptying a row or column
	# Occupied slots, row by row; groups are dealt by their vertical order, then left to right.
	var order: Array = range(n)
	var centres: Array = []
	for g in n:
		centres.append(((lows[g] as Vector2) + (highs[g] as Vector2)) * 0.5)
	order.sort_custom(func(a: int, b: int) -> bool: return (centres[a] as Vector2).y < (centres[b] as Vector2).y)
	var slot_of: Array = []
	slot_of.resize(n)
	var cursor := 0
	for r in grid_rows:
		var row_slots: Array = []
		for c in grid_cols:
			if not empty.has(r * grid_cols + c):
				row_slots.append(c)
		var members: Array = []
		for _k in row_slots.size():
			members.append(order[cursor])
			cursor += 1
		members.sort_custom(func(a: int, b: int) -> bool: return (centres[a] as Vector2).x < (centres[b] as Vector2).x)
		for k in row_slots.size():
			slot_of[members[k]] = Vector2i(int(row_slots[k]), r)
	for jitter_on in [true, false]:
		var moved := _place_on_grid(cards, group_of, lows, highs, slot_of, max_size, pitch, frame, card, jitter_on, n * 7919 + grid_cols * 31 + grid_rows)
		var moved_bounds := _bounds(moved, card)
		for c in moved:
			c["x"] = maxf(0.0, float(c["x"]) - moved_bounds.position.x)
			c["y"] = maxf(0.0, float(c["y"]) - moved_bounds.position.y)
		if _same_overlaps(cards, moved, card) and _uppers_inside_base(moved, card):
			var factor := Vector2(moved_bounds.size.x / bounds.size.x, moved_bounds.size.y / bounds.size.y)
			return {"cards": moved, "width": moved_bounds.size.x, "height": moved_bounds.size.y, "factor": factor}
	return result

# (number of rigid groups, area in card units of the largest group's box): how freely a board can be
# redistributed over a frame (many small groups spread well, one big blob does not).
static func group_stats(cards: Array, card: float) -> Vector2:
	if cards.is_empty() or cards.size() > MAX_CARDS:
		return Vector2.ZERO
	var group_of := _groups(cards, card)
	var n := 0
	for g in group_of:
		n = maxi(n, int(g) + 1)
	var lows: Array = []
	var highs: Array = []
	for _g in n:
		lows.append(Vector2(INF, INF))
		highs.append(Vector2(-INF, -INF))
	for i in cards.size():
		var g := int(group_of[i])
		var p := Vector2(float(cards[i]["x"]), float(cards[i]["y"]))
		lows[g] = (lows[g] as Vector2).min(p)
		highs[g] = (highs[g] as Vector2).max(p + Vector2(card, card))
	var biggest := 0.0
	for g in n:
		var d := ((highs[g] as Vector2) - (lows[g] as Vector2)) / card
		biggest = maxf(biggest, d.x * d.y)
	return Vector2(float(n), biggest)

# Hill climbing over the rigid groups of a laid-out sparse board: a group jumps (or slides) to a
# random spot of the frame when it overlaps no other group there and the frame gets no worse
# (largest empty rectangle + lone cards + uncovered border). Deterministic (seeded by the board).
# Returns {"cards", "width", "height", "factor", "steps"}; the input cards come back (steps 0) when
# nothing improved or an invariant broke.
static func refine(cards: Array, card: float, frame: Vector2, max_steps: int, goal: float) -> Dictionary:
	var count := cards.size()
	var result := {"cards": cards, "width": 0.0, "height": 0.0, "factor": Vector2.ONE, "steps": 0}
	if count < 2 or count > MAX_CARDS or card <= 0.0 or frame.x <= 0.0 or frame.y <= 0.0 or max_steps <= 0:
		return result
	var bounds := _bounds(cards, card)
	result["width"] = bounds.size.x
	result["height"] = bounds.size.y
	var group_of := _groups(cards, card)
	var n := 0
	for g in group_of:
		n = maxi(n, int(g) + 1)
	if n < 2:
		return result
	var lows: Array = []
	var highs: Array = []
	for _g in n:
		lows.append(Vector2(INF, INF))
		highs.append(Vector2(-INF, -INF))
	for i in count:
		var g := int(group_of[i])
		var p := Vector2(float(cards[i]["x"]), float(cards[i]["y"]))
		lows[g] = (lows[g] as Vector2).min(p)
		highs[g] = (highs[g] as Vector2).max(p + Vector2(card, card))
	var sizes: Array = []
	var origins: Array = []
	for g in n:
		sizes.append((highs[g] as Vector2) - (lows[g] as Vector2))
		origins.append((lows[g] as Vector2) - bounds.position)
	var rng := RandomNumberGenerator.new()
	rng.seed = count * 104729 + n * 7919
	var domain := Rect2(Vector2.ZERO, frame)
	var current := _refine_score(cards, group_of, lows, origins, bounds.position, card, frame, domain)
	var steps := 0
	while steps < max_steps and current > goal:
		steps += 1
		var g := rng.randi() % n
		var size: Vector2 = sizes[g]
		var room := (frame - size).max(Vector2.ZERO)
		var proposal: Vector2
		if rng.randf() < 0.5:
			proposal = Vector2(rng.randf() * room.x, rng.randf() * room.y)
		else:
			proposal = (origins[g] as Vector2) + Vector2(rng.randf_range(-1.2, 1.2), rng.randf_range(-1.2, 1.2)) * card
		proposal = proposal.clamp(Vector2.ZERO, room)
		var clash := false
		for h in n:
			if h == g:
				continue
			var other: Vector2 = origins[h]
			var other_size: Vector2 = sizes[h]
			if proposal.x < other.x + other_size.x - EPSILON and other.x < proposal.x + size.x - EPSILON and proposal.y < other.y + other_size.y - EPSILON and other.y < proposal.y + size.y - EPSILON:
				clash = true
				break
		if clash:
			continue
		var previous: Vector2 = origins[g]
		origins[g] = proposal
		var score := _refine_score(cards, group_of, lows, origins, bounds.position, card, frame, domain)
		if score <= current + 0.000001:
			current = score
		else:
			origins[g] = previous
	if steps == 0:
		return result
	result["steps"] = steps
	var moved: Array = []
	for i in count:
		var g := int(group_of[i])
		var c: Dictionary = (cards[i] as Dictionary).duplicate()
		c["x"] = float(c["x"]) - (lows[g] as Vector2).x + bounds.position.x + (origins[g] as Vector2).x - bounds.position.x
		c["y"] = float(c["y"]) - (lows[g] as Vector2).y + bounds.position.y + (origins[g] as Vector2).y - bounds.position.y
		moved.append(c)
	var moved_bounds := _bounds(moved, card)
	for c in moved:
		c["x"] = maxf(0.0, float(c["x"]) - moved_bounds.position.x)
		c["y"] = maxf(0.0, float(c["y"]) - moved_bounds.position.y)
	if not _same_overlaps(cards, moved, card) or not _uppers_inside_base(moved, card):
		return result
	var factor := Vector2(moved_bounds.size.x / bounds.size.x, moved_bounds.size.y / bounds.size.y)
	return {"cards": moved, "width": moved_bounds.size.x, "height": moved_bounds.size.y, "factor": factor, "steps": steps}

static func _refine_score(cards: Array, group_of: PackedInt32Array, lows: Array, origins: Array, offset: Vector2, card: float, frame: Vector2, domain: Rect2) -> float:
	var placed: Array = []
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for i in cards.size():
		var g := int(group_of[i])
		var x := float(cards[i]["x"]) - (lows[g] as Vector2).x + (origins[g] as Vector2).x
		var y := float(cards[i]["y"]) - (lows[g] as Vector2).y + (origins[g] as Vector2).y
		placed.append({"x": x, "y": y})
		low = low.min(Vector2(x, y))
		high = high.max(Vector2(x + card, y + card))
	var short := maxf(0.0, frame.x - (high.x - low.x)) / frame.x + maxf(0.0, frame.y - (high.y - low.y)) / frame.y
	var shifted := Rect2(domain.position + low, domain.size)
	return frame_hole(placed, card, shifted) + 0.05 * float(isolated_cards(placed, card)) + 2.0 * short

static func _place_on_grid(cards: Array, group_of: PackedInt32Array, lows: Array, highs: Array, slot_of: Array, max_size: Vector2, pitch: Vector2, frame: Vector2, card: float, jitter_on: bool, seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var origins: Array = []
	for g in slot_of.size():
		var slot: Vector2i = slot_of[g]
		var size: Vector2 = (highs[g] as Vector2) - (lows[g] as Vector2)
		var centre := Vector2(
			frame.x * 0.5 if pitch.x == 0.0 else max_size.x * 0.5 + float(slot.x) * pitch.x,
			frame.y * 0.5 if pitch.y == 0.0 else max_size.y * 0.5 + float(slot.y) * pitch.y)
		var jitter := Vector2.ZERO
		if jitter_on:
			var gap := Vector2(maxf(0.0, pitch.x - max_size.x), maxf(0.0, pitch.y - max_size.y))
			jitter = Vector2(
				rng.randf_range(-1.0, 1.0) * minf(0.1 * card, gap.x * 0.1),
				rng.randf_range(-1.0, 1.0) * minf(0.1 * card, gap.y * 0.1))
		var origin := centre - size * 0.5 + jitter
		origin = origin.clamp(Vector2.ZERO, (frame - size).max(Vector2.ZERO))
		origins.append(origin)
	var moved: Array = []
	for i in cards.size():
		var g := int(group_of[i])
		var c: Dictionary = (cards[i] as Dictionary).duplicate()
		c["x"] = float(c["x"]) - (lows[g] as Vector2).x + (origins[g] as Vector2).x
		c["y"] = float(c["y"]) - (lows[g] as Vector2).y + (origins[g] as Vector2).y
		moved.append(c)
	return moved

# `count` empty slots (row * cols + col) of a cols x rows grid, as far from one another as possible,
# keeping at least one occupied slot in every row and column.
static func _spread_empty_slots(cols: int, rows: int, count: int) -> Array:
	var empty: Array = []
	for _e in count:
		var best_slot := -1
		var best_score := -1.0
		for r in rows:
			for c in cols:
				var slot := r * cols + c
				if empty.has(slot):
					continue
				var row_left := cols
				var col_left := rows
				for e in empty:
					if int(e) / cols == r:
						row_left -= 1
					if int(e) % cols == c:
						col_left -= 1
				if row_left <= 1 or col_left <= 1:
					continue
				var nearest := 99
				for e in empty:
					nearest = mini(nearest, maxi(absi(int(e) / cols - r), absi(int(e) % cols - c)))
				var neighbours := 0
				for dr in range(-1, 2):
					for dc in range(-1, 2):
						var nr := r + dr
						var nc := c + dc
						if (dr != 0 or dc != 0) and nr >= 0 and nr < rows and nc >= 0 and nc < cols and not empty.has(nr * cols + nc):
							neighbours += 1
				var score := float(nearest) * 10.0 + float(neighbours)
				if score > best_score:
					best_score = score
					best_slot = slot
		if best_slot < 0:
			break
		empty.append(best_slot)
	return empty

# frame: area (design px) the board must cover; card: card size (square).
static func apply(cards: Array, card: float, frame: Vector2) -> Dictionary:
	var count := cards.size()
	var result := {"cards": cards, "width": 0.0, "height": 0.0, "factor": Vector2.ONE}
	if count == 0 or count > MAX_CARDS or card <= 0.0 or frame.x <= 0.0 or frame.y <= 0.0:
		return result
	var bounds := _bounds(cards, card)
	result["width"] = bounds.size.x
	result["height"] = bounds.size.y
	# Rigid group scaling first (spreads interleaved groups); when it breaks an invariant, the
	# monotone gap spread alone.
	var moved := _attempt(cards, card, frame, bounds, true)
	if moved.is_empty():
		moved = _attempt(cards, card, frame, bounds, false)
	if moved.is_empty():
		return result
	var moved_bounds := _bounds(moved, card)
	for c in moved:
		c["x"] = maxf(0.0, float(c["x"]) - moved_bounds.position.x)
		c["y"] = maxf(0.0, float(c["y"]) - moved_bounds.position.y)
	var factor := Vector2(moved_bounds.size.x / bounds.size.x, moved_bounds.size.y / bounds.size.y)
	return {"cards": moved, "width": moved_bounds.size.x, "height": moved_bounds.size.y, "factor": factor}

# Moved cards of one strategy, or [] when nothing moved or an invariant broke (every pair keeps its
# overlap state; upper cards stay inside the base footprint).
static func _attempt(cards: Array, card: float, frame: Vector2, bounds: Rect2, use_scale: bool) -> Array:
	var moved: Array = []
	for c in cards:
		moved.append((c as Dictionary).duplicate())
	var changed := false
	if use_scale:
		var scaled := _scale_groups(cards, card, frame, bounds)
		if not scaled.is_empty():
			moved = scaled
			changed = true
	changed = _spread_axis(moved, card, "x", frame.x) or changed
	changed = _spread_axis(moved, card, "y", frame.y) or changed
	if not changed or not _same_overlaps(cards, moved, card) or not _uppers_inside_base(moved, card):
		return []
	return moved

static func _uppers_inside_base(cards: Array, card: float) -> bool:
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for c in cards:
		if int(c.get("layer", 0)) == 0:
			var p := Vector2(float(c["x"]), float(c["y"]))
			low = low.min(p)
			high = high.max(p)
	for c in cards:
		if int(c.get("layer", 0)) > 0:
			var p := Vector2(float(c["x"]), float(c["y"]))
			if p.x < low.x - 0.01 or p.y < low.y - 0.01 or p.x > high.x + 0.01 or p.y > high.y + 0.01:
				return false
	return true

const MAX_SPREAD := 2.2
const ITERATIONS := 14
const MAX_GROUP_CARDS := 90

# Rigid connected groups, centres scaled away from the pile centre by per-axis factors found by
# bisection (largest factor that keeps the box inside the frame and every relation intact).
# Returns the moved cards, or [] when nothing moved.
static func _scale_groups(cards: Array, card: float, frame: Vector2, bounds: Rect2) -> Array:
	if cards.size() > MAX_GROUP_CARDS:
		return []
	var group_of := _groups(cards, card)
	var group_count := 0
	for g in group_of:
		group_count = maxi(group_count, int(g) + 1)
	if group_count < 2:
		return []
	var sums: Array = []
	var sizes: Array = []
	for _g in group_count:
		sums.append(Vector2.ZERO)
		sizes.append(0)
	for i in cards.size():
		var g := int(group_of[i])
		sums[g] = (sums[g] as Vector2) + Vector2(float(cards[i]["x"]), float(cards[i]["y"]))
		sizes[g] = int(sizes[g]) + 1
	var centres: Array = []
	for g in group_count:
		centres.append((sums[g] as Vector2) / float(sizes[g]))
	var origin := bounds.position + bounds.size * 0.5 - Vector2(card, card) * 0.5
	var factor_x := _solve_axis(cards, card, group_of, centres, origin, frame, Vector2(1.0, 0.0), Vector2.ONE)
	var factor_y := _solve_axis(cards, card, group_of, centres, origin, frame, Vector2(0.0, 1.0), Vector2(factor_x, 1.0))
	var factor := Vector2(factor_x, factor_y)
	if factor.is_equal_approx(Vector2.ONE):
		return []
	var moved := _moved(cards, group_of, centres, origin, factor)
	if not _same_relations(group_of, moved, card):
		return []
	return moved

static func _solve_axis(cards: Array, card: float, group_of: PackedInt32Array, centres: Array, origin: Vector2, frame: Vector2, direction: Vector2, base: Vector2) -> float:
	var low := 1.0
	var high := MAX_SPREAD
	var limit := frame.x if direction.x > 0.0 else frame.y
	for _i in ITERATIONS:
		var mid := (low + high) * 0.5
		var factor := base + direction * (mid - 1.0)
		var moved := _moved(cards, group_of, centres, origin, factor)
		var size := _bounds(moved, card).size
		var extent := size.x if direction.x > 0.0 else size.y
		if extent <= limit and _same_relations(group_of, moved, card):
			low = mid
		else:
			high = mid
	return low

static func _moved(cards: Array, group_of: PackedInt32Array, centres: Array, origin: Vector2, factor: Vector2) -> Array:
	var out: Array = []
	for i in cards.size():
		var c: Dictionary = (cards[i] as Dictionary).duplicate()
		var centre: Vector2 = centres[int(group_of[i])]
		c["x"] = float(c["x"]) + (factor.x - 1.0) * (centre.x - origin.x)
		c["y"] = float(c["y"]) + (factor.y - 1.0) * (centre.y - origin.y)
		out.append(c)
	return out

# Union-find over cards whose rectangles overlap with positive area (any layer).
static func _groups(cards: Array, card: float) -> PackedInt32Array:
	var count := cards.size()
	var parent := PackedInt32Array()
	parent.resize(count)
	for i in count:
		parent[i] = i
	for i in count:
		for j in range(i + 1, count):
			if _overlap(cards[i], cards[j], card):
				var a := _find(parent, i)
				var b := _find(parent, j)
				if a != b:
					parent[b] = a
	var ids := {}
	var out := PackedInt32Array()
	out.resize(count)
	for i in count:
		var root := _find(parent, i)
		if not ids.has(root):
			ids[root] = ids.size()
		out[i] = int(ids[root])
	return out

static func _find(parent: PackedInt32Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i

# Groups move rigidly: only pairs from DIFFERENT groups can change; they must not overlap after.
static func _same_relations(group_of: PackedInt32Array, after: Array, card: float) -> bool:
	var count := after.size()
	for i in count:
		var ax := float(after[i]["x"])
		var ay := float(after[i]["y"])
		for j in range(i + 1, count):
			if group_of[i] == group_of[j]:
				continue
			if absf(ax - float(after[j]["x"])) < card - EPSILON and absf(ay - float(after[j]["y"])) < card - EPSILON:
				return false
	return true

# Grows the extent of the board on one axis ("x" or "y") up to target by opening equal gaps between
# its clusters. Returns false when nothing could be spread (one cluster, or already covering).
static func _spread_axis(cards: Array, card: float, axis: String, target: float) -> bool:
	var order: Array = range(cards.size())
	order.sort_custom(func(a: int, b: int) -> bool: return float(cards[a][axis]) < float(cards[b][axis]))
	var low := float(cards[order[0]][axis])
	var high := low + card
	for i in order:
		high = maxf(high, float(cards[i][axis]) + card)
	var extra := target - (high - low)
	if extra <= EPSILON:
		return false
	# Chain into clusters (sorted sweep): a card starts a new cluster when it begins at or after the
	# end of everything before it.
	var cluster_of: Array = []
	cluster_of.resize(cards.size())
	var clusters := 0
	var reach := -INF
	for i in order:
		var start := float(cards[i][axis])
		if clusters == 0 or start >= reach - EPSILON:
			clusters += 1
			reach = start + card
		else:
			reach = maxf(reach, start + card)
		cluster_of[i] = clusters - 1
	if clusters < 2:
		return false
	var gap := extra / float(clusters - 1)
	for i in cards.size():
		cards[i][axis] = float(cards[i][axis]) + gap * float(int(cluster_of[i]))
	return true

static func _bounds(cards: Array, card: float) -> Rect2:
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for c in cards:
		var p := Vector2(float(c["x"]), float(c["y"]))
		low = low.min(p)
		high = high.max(p)
	return Rect2(low, high - low + Vector2(card, card))

# Safety net: every pair of cards keeps its overlap state.
static func _same_overlaps(before: Array, after: Array, card: float) -> bool:
	var count := before.size()
	for i in count:
		for j in range(i + 1, count):
			if _overlap(before[i], before[j], card) != _overlap(after[i], after[j], card):
				return false
	return true

static func _overlap(a: Dictionary, b: Dictionary, card: float) -> bool:
	return absf(float(a["x"]) - float(b["x"])) < card - EPSILON and absf(float(a["y"]) - float(b["y"])) < card - EPSILON
