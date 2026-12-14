# LevelConfig / DifficultyProfile Schema

`LevelConfig` (`scripts/core/level_config.gd`) is the explicit, validated
configuration for one parametric level. `DifficultyProfile`
(`scripts/core/difficulty_profile.gd`) is the progression table: one row per
difficulty. Adding a level 16+ is just adding a row to `DifficultyProfile.LEVELS`.

Boards for every parametric Level and every Endless round are built by
`BoardPipeline` through `LevelBoardGenerator` (`scripts/core/level_board_generator.gd`):
full-card base, scattered quarter-card upper layers, pyramidal counts, one shared
blocking rule. `LayoutGenerator` is legacy and
only serves hand-written `layout` levels (no shipped level uses it).

## Level JSON format (shipped levels)

```json
{
  "id": "1",
  "difficulty": 1,
  "clearing_capacity": 7,
  "deck": ["cat", "cat", "wolf", "wolf", "owl", "owl", "mouse", "mouse", "gem", "gem", "crystal", "crystal"],
  "time_thresholds": { "three_stars": 45, "two_stars": 75 },
  "rewards": [{ "type": "hold", "quantity": 1 }],
  "hero_card": { "id": "l01_cat", "hero": "cat", "art": "card_l01_cat" }
}
```

- `hero_card` (optional) — the Hero Card granted on the first 3★ win
  (`docs/spec-hero-cards.md`). `id` is the stable save key (unique across Levels,
  checked by `LevelValidator.duplicate_hero_card_ids`), `hero` a `HeroRoster` id,
  `art` the file stem under `assets/ui/hero_cards/` (the hero portrait is the
  placeholder until it exists). Name and lore come from the Localizer keys
  `hero_card_<id>_name` / `hero_card_<id>_lore`. Absent = no card for that Level.

- `mechanics` (optional) — per-Level mechanics. Every block is optional and
  absent = off, so Levels 1–15 are unchanged. `LevelValidator` rejects unknown
  keys, non-object blocks and out-of-range values; `LevelMechanics.from_dict`
  parses the validated block and `GameController.get_mechanics()` exposes it
  (an empty `LevelMechanics` when absent). `LevelLoader.resolve` passes the
  block through unchanged.
  ```json
  "mechanics": {
    "veil": { "buried": 0.6, "blind": 3 },
    "joker": { "board": 1 },
    "locks": { "vine": 4, "stone": [{ "count": 2, "trios": 3 }] },
    "orders": [{ "type": "owl", "trios": 2, "within": 0 }],
    "gust": { "every": 8, "veil": 2 },
    "invasion": { "every": 5 }
  }
  ```
  - `veil.buried` (float 0..1), `veil.blind` (int 0..3).
  - `joker.board` (int 0..3).
  - `locks.vine` (int >= 0), `locks.stone` (array of `{ "count": int >= 1, "trios": int >= 1 }`).
  - `orders` (array, max 3) of `{ "type": Card Type or "any_hero", "trios": int >= 1, "within": int >= 0 }` (`within` 0 = no move limit).
  - `gust.every` (int >= 1), `gust.veil` (int 1..3); `invasion.every` (int >= 1).
  - Gust re-veils `veil` free, non-veiled cards of distinct types every `every` card plays
    (card plays are select/deck/return-from-reserve; powers do not count). Re-veiled cards are
    `veiled = true, blind = true` (I-9), reveal when entering the Clearing Zone and Undo returns
    them revealed. The counter is derived from the card-play history: Undo moves the counter
    back one but never undoes a gust that already occurred.
  - Invasion drops the top card of a Support Deck (alternating A/B, falling back to the other
    deck, never occurring when both are empty) every `every` card plays without a trio onto the
    Board's quarter-card grid, above the highest card it covers. It requires non-empty Support
    Decks (`deck`/`deck_a`/`deck_b`); an explicit Level with empty decks is rejected. Invasion
    cards become normal Board cards (`source = BOARD`); Undo does not undo an occurred invasion.

- `difficulty` — row index into `DifficultyProfile.LEVELS`; the board is
  generated from the profile. Optional overrides:
  - `max_generation_attempts` (int) — attempt budget (default 60).
  - `randomize_per_attempt` (bool, default `true`) — draw a fresh base seed on
    every load so each retry shows a new (still solvable) board. `false` keeps
    the profile's fixed `seed`. Tests and tools force the fixed seed for every
    level with `LevelLoader.deterministic = true`.
- `deck` — card types drawn from during play. At most **2 cards per type** (so a deck
  can never close a trio); every deck type must appear on the board, and board+deck per
  type must be a multiple of 3. Shipped decks: **12** (L1–L4), **18** (L5–L6), **24**
  (L7–L12), **27** (L13) and **30** (L14–L15).

`LevelLoader.resolve` resolves `difficulty` via the profile (campaign JSONs and
`EndlessRun.build_round_level` both go through it) and attaches: `cards`,
`board_width`, `board_height` (the occupied size of the delivered board),
`card_size`, `deck_a`, `deck_b`, `generation_metrics` (see below). It never
returns an unsolvable level: if no solvable board is found within the budget it
retries (x1..x4) and then errors instead of falling back.

## DifficultyProfile row

Fields of one `DifficultyProfile.LEVELS` row (see the header comment of the file):

| field | meaning |
|---|---|
| `board_types` | distinct card types placed on the board |
| `board_cards` | board card total (multiple of 3); per-type counts are derived from the Support Deck pool so board+deck per type stays a multiple of 3 and the deck never holds 3 of a type. Without it the total is `board_types.size() × count_per_type` |
| `board_counts` | optional explicit per-type board counts; empty = derived from `board_cards` and the deck pool |
| `count_per_type` | board copies per type (multiple of 3); used only when `board_cards` is absent |
| `columns`, `rows` | **no longer set by the shipped rows.** The base grid is derived from the Board Envelope (see "Board Envelope geometry" below). A row that still declares them gets a fixed grid (`auto_geometry = false`), used by tests |
| `layers` | **floor** of the pyramid height; the envelope may raise it up to `MAX_LAYERS = 6` |
| `layer_ratio` | optional, default 0.5: **starting point** of the share each upper layer holds of the layer below; the envelope may raise it up to `RATIO_CAP = 0.6`; lower = more cards free at the start |
| `aspect_min`, `aspect_target`, `aspect_max` | **no longer set by the shipped rows.** Derived from the envelope's grid proportion (`target = columns / rows`, min = 0.65 × target, max = 1.5 × target + 0.2); portrait bases may be taller than wide |
| `free_ratio` | target share of free (not blocked) cards at the start |
| `free_ratio_min`, `free_ratio_max` | preferred band for `free_ratio` (default target ∓ 0.15) |
| `complexity` | informative 1..15 rating |
| `seed` | base seed |
| `card_size`, `max_attempts` | optional: card size (default 48) and attempt budget (default 60) |

Shipped progression (deterministic seeds; the base is the occupied layer-0 box, rendered
card = fitted to the envelope, never above `MAX_BOARD_CARD_PX = 96`; "rendered px" is the
current probe value, the base / cards-per-layer columns are the OLD fixed-grid values: the
Board Envelope table below is the current truth). The card-type ids are
the current registry (`cat`, `mouse`, `boar`, `owl`, `wolf`, `duck`, `frog`, `whale`, `leaf`,
`heart`, `gem`, `crystal`, `cat_mage`, `rhino`, `sacer`); the older `dog`, `bird`, `fish`,
`flower`, `moon`, `star` and `sun` ids no longer exist:

| level | types | board | deck | total | base (cols × rows) | cards per layer | free at start | 3★ / 2★ | time_limit | rendered px (landscape / portrait) |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 6 | 15 | 12 | 27 | 5 × 3 | 10 / 5 | 9 | 45 / 75 | - | 60 / 60 |
| 2 | 6 | 30 | 12 | 42 | 7 × 3 | 20 / 10 | 13 | 65 / 110 | - | 55.9 / 60 |
| 3 | 7 | 36 | 12 | 48 | 7 × 3 | 21 / 10 / 5 | 14 | 75 / 125 | - | 55.9 / 60 |
| 4 | 8 | 45 | 12 | 57 | 7 × 4 | 26 / 13 / 6 | 16 | 90 / 150 | - | 52.5 / 60 |
| 5 | 9 | 60 | 18 | 78 | 9 × 4 | 34 / 17 / 9 | 21 | 120 / 205 | - | 42 / 47.9 |
| 6 | 9 | 69 | 18 | 87 | 9 × 5 | 38 / 20 / 11 | 25 | 135 / 230 | - | 42 / 47.9 |
| 7 | 12 | 81 | 24 | 105 | 9 × 5 | 44 / 24 / 13 | 27 | 160 / 275 | - | 42 / 45.1 |
| 8 | 12 | 81 | 24 | 105 | 8 × 5 | 40 / 22 / 12 / 7 | 24 | 160 / 275 | - | 42 / 45.1 |
| 9 | 12 | 126 | 24 | 150 | 12 × 6 | 67 / 34 / 17 / 8 | 41 | 225 / 390 | - | 35 / 37.2 |
| 10 | 12 | 132 | 24 | 156 | 12 × 6 | 70 / 35 / 18 / 9 | 38 | 235 / 410 | 900 | 35 / 37.2 |
| 11 | 12 | 144 | 24 | 168 | 11 × 6 | 66 / 40 / 24 / 14 | 38 | 235 / 440 | 1080 | 35 / 37.2 |
| 12 | 13 | 150 | 24 | 174 | 13 × 7 | 80 / 40 / 20 / 10 | 48 | 265 / 455 | - | 30 / 35.1 |
| 13 | 14 | 156 | 27 | 183 | 13 × 7 | 83 / 42 / 21 / 10 | 50 | 275 / 480 | - | 30 / 35.1 |
| 14 | 15 | 162 | 30 | 192 | 13 × 7 | 86 / 43 / 22 / 11 | 53 | 290 / 500 | 900 | 30 / 33.5 |
| 15 | 15 | 168 | 30 | 198 | 13 × 7 | 90 / 45 / 22 / 11 | 50 | 300 / 515 | 1080 | 30 / 33.5 |

The Support Deck is capped at **2 cards per type** (max **30 cards = 2 × 15 types**):
L1–L4 ship 12, L5–L6 18, L7–L12 24, L13 27 and L14–L15 30. Every deck type also
appears on the board and each type's board+deck total is a multiple of 3, so a deck alone
can never close a trio.

The deterministic probes (`tests/probe_generation.gd`, `tests/probe_portrait_envelopes.gd`)
generate all 15 levels (budget **4000 ms** for the first); the rendered card sizes per envelope
are in the Board Envelope table below, all above `MIN_CARD_SIZE_PX = 24`.

Obsolete keys of the scattered generator (`occupancy_h/v`, `overlap*`, `pitch_ratio`,
`slot_*`, `anchor_*`) were removed from `LevelConfig`; `LevelConfig.create` ignores
them if an old row still carries them.

Levels 1–15 ship in `DifficultyProfile.LEVELS` (16+ = add a row; see
`docs/adr/0001-post-l10-envelope-strategy.md`). Level 15 is config-only inside
the envelope, proving the extension path.

## Board Envelope geometry

The Board's geometry is chosen when the Level starts, from the **real space the Board has on
screen**, not from constants of the row. `LevelLayout.compute(viewport)["rects"]["board_inner"]`
(Design Size px) is passed as `board_size` to `LevelLoader.load_level(id, board_size,
orientation_hint)` / `resolve(...)`; `DifficultyProfile.for_level(n, envelope)` then calls
`LevelConfig.apply_envelope(BoardEnvelope)`, which fills `columns`, `rows`, `layers`,
`layer_ratio`, the aspect band and the seed. `Vector2.ZERO` = the canonical landscape envelope.

- **Card target:** the largest card up to `min(MAX_CARD_PX = 96, short side / MIN_SIDE_CELLS = 3)`
  that holds `board_cards` with the fewest layers (a card down to 82% of the best is accepted when
  it saves a layer). The base may fill `BASE_FILL = 0.85` of `floor(w / card) × floor(h / card)`.
  Why: the first Levels have few cards and must fill the Board (the art is 957 px, so there is no
  resolution limit); the short side always keeps ≥ 3 cards so a pyramid base fits. Above 60 px
  (`SAME_LAYERS_ABOVE_PX`) a card is only accepted with the row's own layer count: a bigger card
  never costs an extra layer (tight bases generate in seconds). L9–L15 are unchanged (they are
  limited by their card count, not by the cap). `LevelConfig.MAX_BOARD_CARD_PX` (= 96) is also the
  renderer's cap.
- **Minimum card:** 44 design px in portrait, 24 in landscape (`meets_min_card`); the hard floor
  is 24 px. If even the floor cannot hold the cards the best effort is returned with
  `feasible = false`.
- **`orientation_hint`:** `1` portrait, `0` landscape, `-1` infer from the shape. The portrait
  `board_inner` is nearly square, so callers that know the orientation should pass it. It only
  changes the minimum-card target, not the geometry.
- **Canonical envelopes:** portrait **316×335** (viewport 360×640: `board_inner` 320×339 minus the
  4 px card frame LevelScreen measures), landscape **387×238** (viewport 640×360: `board_inner`
  391×242 minus the same 4 px frame; 740×360 → 465×238; 640×480 → 387×358), measured from `LevelLayout`
  (`BoardEnvelope.measured` / `canonical_*`). The envelope must be the container LevelScreen really
  measures, or the grid is derived for a slightly different box than the one that renders it.
- **Determinism:** the envelope is snapped down to 4 px steps (`signature()`, e.g.
  `portrait:320x304`); the same signature always yields the same board. Tests and
  `LevelLoader.deterministic` use the canonical envelopes.
- **Fallback:** when a SMALLER envelope's derivation hits its limit (infeasible, hard-floor card, or more layers than the canonical envelope of the same orientation needs) `LevelConfig.apply_envelope` reuses the CANONICAL geometry and seed (`derived["fallback"]`, metric `geometry_fallback`) and the renderer scales the Board to fit; e.g. 480×360 L12–L15 render at 20–24 px. An envelope at least as big as the canonical one in both dimensions (wide phones 720–840×360, tall portrait) never falls back on the layers rule: it keeps its own geometry (more columns), so there are no empty bands beside the Board.
- **Unchanged:** the `free_ratio_min` / `free_ratio_max` gate, `SolvabilityChecker`, Card Types,
  quantities, Support Decks and star times.

Rendered card px per Level and envelope (canonical landscape / portrait 360x640 / portrait
360x800, from `tests/probe_portrait_envelopes.gd`):

Canonical envelopes (probe, 2026-12): landscape 391×210, portrait 360×640 = **316×335**
(`board_inner` 320×339 minus the 4 px card frame), portrait 360×800 = **316×495**. `*` = under
the 44 px portrait target. Layers / per layer / free = portrait 360×640 (`free` = `free_ratio`
at start, always inside the row's band); ms = generation time. Every board is solvable.

| level | board_cards | landscape 640×360 | portrait 360×640 | portrait 360×800 | layers | per layer | free | ms (portrait / landscape) |
|---|---|---|---|---|---|---|---|---|
| 1 | 15 | 70.0 (was 60) | 83.8 (was 60) | 96.0 (was 60) | 2 | 10 / 5 | 0.47 | 9 / 6 |
| 2 | 30 | 55.9 | 63.2 (was 60) | 79.0 (was 60) | 2 | 20 / 10 | 0.50 | 23 / 20 |
| 3 | 36 | 55.9 | 63.2 (was 60) | 79.0 (was 60) | 3 | 21 / 10 / 5 | 0.36 | 24 / 31 |
| 4 | 45 | 52.5 | 63.2 (was 60) | 70.7 (was 60) | 3 | 25 / 13 / 7 | 0.36 | 33 / 31 |
| 5 | 60 | 42.0 | 47.9 | 63.2 (was 60) | 3 | 34 / 17 / 9 | 0.37 | 50 / 42 |
| 6 | 69 | 42.0 | 47.9 | 61.9 (was 60) | 3 | 35 / 21 / 13 | 0.33 | 76 / 40 |
| 7 | 84 | 42.0 | 45.1 | 45.1 | 4 | 41 / 23 / 13 / 7 | 0.32 | 124 / 91 |
| 8 | 84 | 42.0 | 45.1 | 45.1 | 4 | 41 / 23 / 13 / 7 | 0.30 | 53 / 57 |
| 9 | 129 | 35.0 | 37.2* | 45.1 | 4 | 60 / 35 / 21 / 13 | 0.26 | 105 / 94 |
| 10 | 135 | 35.0 | 37.2* | 45.0 | 4 | 60 / 36 / 24 / 15 | 0.28 | 121 / 88 |
| 11 | 147 | 35.0 | 37.2* | 45.1 | 4 | 60 / 38 / 29 / 20 | 0.25 | 273 / 132 |
| 12 | 150 | 30.0 | 35.1* | 45.0 | 4 | 75 / 41 / 22 / 12 | 0.33 | 159 / 129 |
| 13 | 159 | 30.0 | 35.1* | 39.5* | 4 | 75 / 44 / 25 / 15 | 0.33 | 542 / 131 |
| 14 | 165 | 30.0 | 33.5* | 41.3* | 4 | 83 / 45 / 24 / 13 | 0.31 | 175 / 165 |
| 15 | 171 | 30.0 | 33.5* | 39.5* | 4 | 83 / 47 / 26 / 15 | 0.30 | 188 / 331 |

Reading: portrait guarantees **44 px up to L8** (60 px in L1–L4); L9–L15 land at **~33–37 px** in
360×640 (39–45 px in 360×800). Landscape 16:9 L15 is 30 px (the old fixed grid gave 27.6).
Slowest canonical board: 542 ms (L13 portrait). The 4:3 landscape envelope (480×360) is not a
shipped target and takes 3.7 s for L15 (6 layers, 26 px, at its geometry limit); a cache by
envelope signature is the answer if it ever matters.

**Landscape, true rendered card px** (generated for the real container, pile bounding box fitted
into container − 2×`BOARD_PAD`; `tests/probe_portrait_envelopes.gd` lists the 720/740/840×360 and
1024×768 windows too). Before → after the landscape layout gave the Board +32 px of height
(container 206 → 238 px; 4:3 326 → 358 px). `↓` marks the few Levels that got smaller by pixel
quantization (a different row count fits the new height; the old value was a lucky narrower pile):

| level | 640×360 | 740×360 (~20.5:9 phone) | 640×480 (4:3) |
|---|---|---|---|
| 1 | 67.3 → **78.0** | 67.3 → **78.0** | 95.8 |
| 2 | 54.7 → **58.5** | 65.9 | 64.4 → **76.6** |
| 3 | 54.7 → **58.5** | 65.9 | 64.4 → **70.8** |
| 4 | 50.5 → **54.7** | 57.7 → 58.5 | 64.4 → **70.8** |
| 5 | 40.4 → **46.8** | 50.5 → **58.5** | 54.7 |
| 6 | 40.4 → **46.8** | 50.5 → 46.8 ↓ | 54.7 |
| 7 | 40.4 → 42.6 | 46.1 → 46.8 | 53.7 → 50.6 ↓ |
| 8 | 40.4 → 42.6 | 46.1 → 46.8 | 47.9 → **50.6** |
| 9 | 33.7 → 33.4 ↓ | 38.4 → 39.0 | 42.6 |
| 10 | 33.7 → 33.4 ↓ | 38.4 → 39.0 | 42.6 |
| 11 | 33.7 → 33.4 ↓ | 33.7 → **39.0** | 42.6 |
| 12 | 28.9 → **33.4** | 33.7 → 33.4 ↓ | 35.8 → **39.3** |
| 13 | 28.9 → 29.5 | 30.7 → **33.4** | 35.8 → **39.3** |
| 14 | 28.9 → 29.5 | 30.7 → **33.4** | 34.8 → **38.3** |
| 15 | 28.9 → 29.5 | 28.9 → **33.4** | 34.8 → 35.4 |

Landscape stays under 44 px from L7 (L5–L6 now 47–58 px) because 44 px cards mean 5 rows and
`layer_ratio ≤ 0.6` cannot bring the deep Levels' base low enough. `derive` now keeps scanning
inside a card window for the FLATTEST stack: `CARD_TOLERANCE` 0.88 of the largest card, widened to
`CARD_TOLERANCE_TIGHT` 0.82 when the largest card leaves a tight base (> `TIGHT_FILL` 0.80 of the
grid) for a board of ≥ `TIGHT_CARDS` 80 cards (the slow case; it also keeps L8 at the row's 4
layers so the layer progression never shrinks). By card count and geometry, never
by Level number. Worst board 0.28 s at the three envelopes above; sweep 640–890×360: ≤ 0.85 s
(L14 at 790–830 px), everything else ≤ 0.6 s.

**Open gap (orchestrator decision):** 740×360 L6 (50.5 → 46.8, −3.7 px) and 640×480 L7
(53.7 → 50.6, −3.1 px) trade card size for the row's own layer count. A 0.92 window keeps the
bigger card (57.7 / 54.7 px) but then L4–L9 in the canonical 640×360 get 4–6 layers instead of the
row's 3–4, which breaks `test_progression`, `test_board_scatter` and `test_difficulty_profile`
(layer contract) and slows L8/L14 (up to 1.6 s). The two drops are −0.3 px roundings elsewhere
(640×360 L9–L11, 740×360 L12).

**Frame fill, card cap and spread (both orientations; decision "Limitar e espalhar").** The Board
covers its whole frame (container = board_inner − 4 px) on both axes:
- `BoardEnvelope.card_cap()` = `MAX_CARD_PX_LANDSCAPE` 60 design px in landscape (the Clearing Zone
  card is 46..51 px; few-card Levels spread instead of growing). Portrait has no extra cap
  (`MAX_CARD_PX` 96: L1 keeps ~78-96 px and covers the tall frame).
- No Level renders smaller than the derivation without frame fill: `derive` keeps the plain scan's
  grid when it gives a bigger card, `LevelBoardGenerator` generates a plain board first (baseline
  card), spans only while the rendered card stays within `CARD_SHORTFALL_MAX` 2 % of it, and
  `BoardSpread` spreads the pile to the frame at the card the unspread pile renders at.
- No big holes: `BoardSpread.largest_hole` (largest empty rectangle, share of the pile box) must be
  ≤ `HOLE_MAX` 0.08; the generator keeps the best of up to `FILL_TRIES_SMALL` 30 / `FILL_TRIES` 6
  boards by `fill − 2·hole − 4·card shortfall`. Metric `largest_hole` (boards ≤ 70 cards).
- `derive` first runs the *fill scan* (a grid only counts when its card, stretched to the largest
  size at which the grid fits, covers `GRID_FILL_MIN` 0.92 of the frame on both axes; the portrait
  scan accepts bases up to `FILL_BASE_FILL` 0.93 of the cells, landscape keeps `BASE_FILL` 0.85),
  then `_sweep_capped` (few-card Levels: card = cap on the biggest grid whose base keeps
  `SPAN_BASE_DENSITY` 0.55, spread by at most `SPREAD_NEED_MAX` 2.2 per axis), and only then the
  plain scan. `BoardEnvelope.fill_enabled = false` restores the previous derivation (probe baseline).
- `LevelConfig.span` makes `BoardPipeline` steer growth to touch the four sides of the grid
  (`SPAN_WEIGHT` 30) for the first `SPAN_ATTEMPTS` 20 attempts.
- `LevelBoardGenerator` retries valid boards whose frame fill is < `FILL_GATE` 0.93 (6 tries,
  `FILL_TRIES_SMALL` 10 for ≤ 60 cards), keeps the best, then `BoardSpread.apply` opens gaps:
  connected groups move rigidly away from the pile centre, then equal gaps between the clusters
  of each axis. Every pair keeps its overlap state (blocking / support relations, solvability,
  `free_ratio` and the 10 % rule are unchanged) and upper cards stay inside the base footprint.
  Spread boards leave the base lattice across clusters (tests skip `off_grid` when
  `generation_metrics.spread_factor != (1, 1)`). Metrics: `frame_fill`, `spread_factor`.
- Probe: `tests/probe_landscape_fill.gd [-- --fast | --portrait | --nofill]` (fill table, exits 1
  when a non-capped Level covers < 0.90).

**Dense stacking (experimental, OFF):** `BoardEnvelope.DENSE_ENABLED = false`. The mode (upper
layers on shifted full-card lattices, `BoardSpec.dense`) took L15 portrait from 30.6 to 38.3 px
in the previous 320×306 envelope but never reached 44 px for L9–L15 (a 44 px base holds ~42
cards and ~30 per upper layer, so `free_ratio` hits its floor) and made several boards stop
generating. It is kept inactive in the code; no test depends on it.

## LevelConfig fields

| field | meaning |
|---|---|
| `board_types` | distinct card types placed on the board |
| `board_cards` / `count_per_type` | board card total (multiple of 3, 0 = unset) / copies per type (multiple of 3, used when the total is unset); `board_count(type)` is the per-type board count |
| `board_counts` | optional explicit per-type board counts; empty = derived from the deck pool so board+deck per type is a multiple of 3 |
| `columns`, `rows` | base grid in cards (`board_width() = columns × card_size`, `board_height() = rows × card_size`) |
| `layers` | stacking depth |
| `layer_ratio` | fraction of the lower layer held by each upper layer |
| `aspect_target`, `aspect_min`, `aspect_max` | base aspect steering and acceptance band (defaults 2.0, 1.15, 2.4) |
| `free_ratio` | target free cards; `free_ratio_min`/`free_ratio_max` = preferred band per profile |
| `complexity` | 1..15 difficulty rating |
| `card_size` | logical card size (48) |
| `seed`, `max_attempts` | base seed and attempt budget |
| `available_card_types` | the 15 registry types (read-only) |
| `types_used_in_level` | board ∪ deck types actually used |
| `deck_types` | deck multiset (set via `with_deck`) |

Derived helpers: `board_cards()`, `deck_card_count()`, `total_cards()`,
`layer_targets()` (cards per layer, base first), `envelope_card_size(envelope, size)`,
`fits_portrait()`, `fits_landscape()`, `build_spec(geometry_seed, symbol_seed)`,
`generate(board_size)` (delegates to `LevelBoardGenerator`), `metrics()`.

## Profile → BoardSpec mapping

`LevelConfig.build_spec(geometry_seed, symbol_seed)` turns a row into the
`BoardSpec` (`scripts/core/board_spec.gd`) consumed by `BoardPipeline`:

| BoardSpec | from |
|---|---|
| `card_count` | `board_cards()` = `board_cards` or `board_types.size() × count_per_type` |
| `card_size` | `card_size` |
| `board_width`, `board_height` | `columns × card_size`, `rows × card_size` (largest area the base may take) |
| `layers`, `layer_ratio` | same names |
| `aspect_target`, `aspect_min`, `aspect_max` | same names (base aspect steering and gate) |
| `geometry_seed` | `seed_used` of the attempt (`config.seed + attempt`) |
| `symbol_seed` | `LevelBoardGenerator.symbol_seed_for(seed_used)` |
| `card_types` | `board_types` |
| `type_counts` | `board_counts` (per-type board copies derived from the deck pool) |

`BoardSpec.validate()` rejects: `layer_ratio` outside (0, 1), `layers > card_count`,
a `card_count` below the triangular minimum `layers × (layers + 1) / 2`, non-unique or
empty `card_types`, a `card_count` that is not a multiple of 3 when types are given,
and a full-card lattice (`floor(board_width/card_size) × floor(board_height/card_size)`)
too small for the base layer.

## Layers and geometry

`BoardPipeline.layer_targets(card_count, layers, layer_ratio)` gives the cards per
layer: geometric weights `layer_ratio^k`, every layer non-empty and strictly smaller
than the one below, exact total (surplus goes to the base). Falls back to the
triangular staircase (`layers … 1`, surplus on the base) when the weights cannot
satisfy that.

- **Base layer (0):** connected, on a full-card lattice (coordinates flush with the
  board's left/top edge), grown compactly inside `columns × rows`.
- **Upper layers (k > 0):** scattered, like the front cards of a shuffled pile. Every
  card of the board stores its position in **quarter-card steps** (`grid_x` / `grid_y`;
  base cards sit on multiples of 4, so `x = grid_x × card_size / 4`; at the 46 px render
  cap a quarter card is 11.5 px). Candidates are all quarter-card positions inside
  the base footprint (its bounding box) where the card
  - overlaps **at least two** cards of layer k-1 at or above the shared blocking threshold
    (it rests on the pile; `support_ids` lists every card it rests on), and
  - hides no card of layer k-1 by more than 75% (`LevelValidator.MAX_OVERLAP`).

  Cards of one layer never overlap. A seeded greedy scatter takes the cheapest candidate
  `layer_targets` times (pyramid counts are unchanged; higher layers may be sparser). Cost
  grows with: a same-layer card exactly side by side on the same row/column (strong) or
  merely in line within three cards; crowding by same-layer neighbours; the fractional x /
  y offset (relative to the base grid) and the left/centre/right x top/bottom region
  the layer already uses; and burying lower cards that are still free (a stack on cards the
  layer already covers is cheaper, so starts stay fair). A layer too dense for the full
  spacing relaxes the spread costs step by step (`SCATTER_RELAX`). Ten percent of every
  big layer (8+ cards, below the top) is **reserved**: no card above may block those cards,
  which are spread over the layer by farthest-point sampling, so no layer starts buried.
- **No same-layer overlap:** cards of one layer never overlap (hard gate). No random
  coordinates anywhere.

## Guardrails (explicit, enforced by `LevelConfig.validate`)

> Envelope policy for levels 11+ is governed by `docs/adr/0001-post-l10-envelope-strategy.md`.
> Configs stay inside these guardrails; structural expansion requires an explicit
> `BoardEnvelopeProfile`, never a per-level conditional.

Canonical mode is **portrait** (360x640): the validation envelope is **336x177**, drawn inside
a **339x196** kit board window whose inner hole is **327x185** (board container **323x181** after
padding). The portrait frame is the new `panel_board_frame_portrait.png`, baked to the window
size; landscape (640x360) keeps the **448x193** envelope inside the 464x208 window (inner hole
454x193).

- `MAX_COLUMNS = 14`, `MAX_ROWS = 7` — base grid in cards.
- `MAX_LAYERS = 5` (shipped levels use 4)
- `MAX_BOARD_CARDS = 168`
- `MAX_BOARD_CARD_PX = 46` — the renderer never draws a board card larger than this (both orientations); small boards stay centered at that size and `envelope_card_size` reports the capped size.
- `MIN_CARD_SIZE_PX = 24` — minimum rendered card size in an envelope (the renderer floors the board scale at `MIN_CARD_SCALE = 0.5`, i.e. 24 px).
- `PORTRAIT_BOARD_ENVELOPE = (336, 177)`, `LANDSCAPE_BOARD_ENVELOPE = (448, 193)`
- `free_ratio_min ≤ free_ratio ≤ free_ratio_max`, all inside [0, 1].

`validate()` **rejects** configs that: have no board types or counts that are not
multiples of 3 (per type, board and total); exceed the grid/layer/card guardrails;
produce an invalid `BoardSpec`; need a base layer (`layer_targets()[0]`) larger than
`columns × rows`; do not fit the canonical portrait envelope; declare an
inconsistent `free_ratio` band; carry a deck type that is absent from the board; or
put more than 2 cards of one type in the deck. Configs that do not fit the landscape board envelope
are **marked** (`fits_landscape = false`) and surfaced as a visible layout warning in
the level screen — they are not silently hidden. All shipped levels (1–15) fit both
envelopes.

## Generation pipeline

`LevelBoardGenerator.generate(config, board_size)` runs, for attempt *i* (geometry
seed `config.seed + i`, up to `max_attempts`):

1. **Spec** — `build_spec` → `BoardSpec.validate()`.
2. **Base layer** — compact growth on the full-card lattice; gates: no large holes
   (≤ 4 half-cells), no narrow bridges, density ≥ 0.55, aspect within the spec's
   `[aspect_min, aspect_max]` (pipeline defaults 1.15..2.25; shipped rows steer toward 2.0 and
   ask L3+ for 1.5-1.6 up to 2.4) (the shape
   gates are waived for tiny bases and for the triangular-minimum pyramid).
3. **Upper layers** — scattered on the quarter-card lattice over supports (above).
4. **Layer and scatter gates** — no same-layer overlap, every upper card supported by at
   least 2 cards below, blocking graph computed with `BoardSpatialRules`; and, for
   layered boards, no tidy rows (at most 50% of the upper cards with a same-layer card
   exactly side by side, no run of more than 3; layers of 5+ cards), varied offsets (a
   layer of 5+ cards uses at least 2 distinct fractional x and y offsets, 8+ cards at
   least 3), spread (a layer of 6+ cards has cards in all three horizontal thirds and both
   vertical halves of the base footprint) and no starved layer (a reserved layer keeps at
   least 7% of its cards free). `BoardPipeline` itself tries up to `MAX_ATTEMPTS = 64`
   internal variants per geometry seed and fails with `SPEC_INVALID`,
   `BUDGET_EXHAUSTED`, `COMPACTNESS_REJECTED` or `UPPER_LAYER_REJECTED`.
5. **Symbols** — assigned only after all geometry gates pass (shuffled trios, seeded by
   `symbol_seed`).
6. **Export** — cards cropped so the occupied box touches (0, 0) (whole-card shift, the
   quarter-card lattice is kept); `board_width`/`board_height` = occupied size.
7. **Free-ratio band** — boards whose free share is inside
   `[free_ratio_min, free_ratio_max]` are returned immediately; otherwise the closest
   solvable board to `free_ratio` is kept as fallback (`free_ratio_ok = false`).
8. **Solvability** — `SolvabilityChecker.is_solvable` with the level's Support Decks
   (`LevelBoardGenerator.split_decks`, seeded by `seed_used`) and a power stock. An
   unsolvable board is never returned.

Failures propagate to `LevelLoader`, which logs and retries with a larger budget
(x1..x4), then errors. `board_size` (the UI's available area) never changes the
geometry — one seed gives the same board in every orientation — it only feeds the
fit metrics.

## One blocking rule

`BoardSpatialRules` (`scripts/core/board_spatial_rules.gd`) is the single
implementation of blocking: a card on a higher layer blocks a card below it when it
covers 10% or more of its area (`BLOCK_THRESHOLD = 0.10`); cards of the same layer
never block each other. It is used by `BoardManager` at runtime, `BoardPipeline` and
`LevelBoardGenerator` during generation and metrics, and `LevelValidator`.

`LevelValidator` additionally checks: unique ids, bounds, no stacked layer-0 cards, an
**error on same-layer overlap**, `MAX_OVERLAP = 0.75` (a single card of the layer
**directly above** may not hide more than 75% of a card; layers two or more apart may
line up exactly), at least one free card (`LevelValidator.free_card_count`), and deck
and time-threshold consistency.

## generation_metrics

Built from `LevelConfig.metrics()`, then extended by `LevelBoardGenerator` and
`LevelLoader`.

- **Profile** (`LevelConfig.metrics`): `difficulty`, `board_cards`, `board_counts`,
  `deck_cards`, `types`, `types_used_in_level`, `available_card_types`, `columns`, `rows`,
  `layers`, `layer_ratio`, `layer_targets`, `free_ratio_target`, `free_ratio_min`,
  `free_ratio_max`, `complexity`, `card_size`, `seed`. `columns`, `rows`, `layers` and
  `layer_ratio` are the **derived** values (see "Board Envelope geometry").
- **Envelope** (`LevelBoardGenerator`): `envelope_size` (the snapped envelope),
  `envelope_orientation` (`"portrait"` / `"landscape"`), `envelope_signature`,
  `envelope_card_px` (card of the derived grid) and `meets_min_card` (that card reaches the
  orientation's minimum).
- **Result** (`LevelBoardGenerator`): `status` (`"ok"`), `solvable`, `generator`
  (`"board_pipeline"`), `attempts`, `seed_used`, `geometry_seed_used`,
  `symbol_seed_used`, `pipeline_attempts`, `free_ratio` (actual), `free_ratio_ok`,
  `free_cards`, `blocked_cards`, `cards_per_layer`, `layer_count`, `base_card_count`,
  `max_coverage`, `same_layer_overlaps`, `support_edge_count`, `blocking_edge_count`,
  `free_per_layer` (free cards per layer at the start, base first), `run_ratio` and
  `longest_run` (straightness of the upper layers), `occupied_width`, `occupied_height`.
- **Fit** (for the occupied board, not the largest allowed one): `fits_portrait`,
  `fits_landscape`, `min_card_px_portrait`, `min_card_px_landscape`; and, when a
  `board_size` is given, `available_board_size` and `fit_scale`.
- **Loader** (`LevelLoader`): `generation_time_ms`, `clearing_capacity`.

On failure the generator returns only `{status: "failed", attempts, difficulty}`.

## Central visual metrics

`LevelConfig` consts used by the renderer: `CARD_LOGICAL_SIZE=48`,
`MIN_CARD_SCALE=0.5` (24 px), `MAX_BOARD_CARD_PX=46`, `BOARD_PADDING=8`,
`HEADER_HEIGHT=40`, `INSTRUCTION_HEIGHT=18`, `BOARD_MIN_HEIGHT=200`,
`MAX_VISIBLE_LAYERS=4` (`RESERVE_CARD_SCALE=0.80` is still declared but the screen no longer
uses it). The level screen consumes the level's `card_size` and clamps the board scale between
`MIN_CARD_SCALE` and the `MAX_BOARD_CARD_PX` cap (`BoardLayout.compute` `scale_limited`). The
level screen draws a **339x196 portrait window** (inner hole **327x185**, board container
**323x181**) with the baked `panel_board_frame_portrait.png`, and a **464x208 landscape window**
(inner hole 454x193). The `LevelConfig` validation envelopes remain **336x177 (portrait)** and
**448x193 (landscape)**; the portrait window's drawn hole is 327x185.

Renderer card sizes outside the board (`level_screen.gd`): Clearing Zone **46 px landscape /
42 px portrait**, Support Decks **42 px**, Reserve grid shrinking from **34 px landscape /
42 px portrait** down to an **18 px** minimum as the field fills. Card faces are square
**native 882–957 px** images, hard-cropped at the frame edge (the alpha touches all four
sides, no transparent margin) and kept at that resolution with runtime mipmaps.

Painted kit pieces used by the screen: Clearing Zone bar `bar_zone.png` **2162x314**
(alpha-cropped 9-slice), Reserve stone field `panel_reserve_field.png` **1829x741**
(the stone centre is part of the art; no header), powers board `panel_powers_board.png`
**751x1453** used vertically in both orientations (no rotation), and the deck table
`card_available_frame.png` **1160x1077** under each Support Deck pile.

## Render scale (single source)

Positions are generated in **logical space** (`LevelBoardGenerator` ignores the
container). `BoardLayout.compute` (`scripts/core/board_layout.gd`) maps logical
positions onto the container with one uniform scale; the renderer
(`level_screen._board_layout`) applies it exactly — no snapping to a fixed pitch and
no per-layer visual offset. After scaling, the renderer measures the final bbox
(scaled position + rendered card size) and re-centres/clamps the offset inside the
container; L14/L15 render with `clip=0` in every view. Deck split is deterministic from
the layout seed actually used (`seed_used`).
