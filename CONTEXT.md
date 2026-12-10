# Cartitas Infinity

A card-matching puzzle game built in Godot. The player clears a board by selecting cards into a limited Clearing Zone, where three of the same type are removed automatically.

## Language

Code and docs use the English terms below. Player-facing text goes through `Localizer` (`scripts/ui/localizer.gd`): the English strings keep these names, and the Portuguese strings use the **PT (UI)** name given under each term (glossary D2 of `docs/plan-qa-report-2026-12.md`). No English term appears in a PT string, except proper names and the game title.

**Level**:
A playable stage with its own board layout, support decks, time thresholds, and first-win rewards. The campaign ships 15 Levels.
**PT (UI)**: Nível
_Avoid_: Stage, Phase, "fase" (in code)

**Board**:
The physical layout of cards in a level: a grid-aligned layered pyramid (upper layers sit on quarter-card offsets over the layer below), so cards overlap across layers but never within one.

**Board Envelope**:
The real space the Board has on screen (the `board_inner` rect of `LevelLayout`, in Design Size px) plus its orientation and minimum card size. When a Level starts, the Board's base grid, layers and `layer_ratio` are derived from it (`BoardEnvelope`), so the same Level is wider in landscape and taller, with more layers, in portrait. The canonical envelopes (portrait 320×306, landscape 391×210) are what tests and deterministic loads use. The orientation stays locked while a Level lasts; changing it restarts the Level.
_Avoid_: Board size, screen size, board area (alone), viewport

**Design Size**:
The logical UI coordinate space (360×640 portrait, 640×360 landscape) used for layout rects and control sizes; the `canvas_items` stretch scales it to the real window. Touch targets are checked in design px.
_Avoid_: screen size, resolution, window pixels

**Oversample**:
The factor (1–4, in half steps) between one design pixel and a real screen pixel. 9-slice panels are baked at design size × oversample and drawn back at 1/oversample so painted corners stay sharp on 2× windows.
_Avoid_: upscale factor (the old design-size bake), zoom, DPI

**Card**:
A single playable tile on the board. Has a unique id, a type, a position, a layer, a state, and a source (board or support deck).

**Card Type**:
The identity that determines matching. Two cards match if and only if they share the same Card Type. The game ships 15 Card Types (14 with painted art; `crystal` is still a placeholder).
_Avoid_: typeId (that is a field, not the concept)

**Card State**:
The lifecycle of a card: `HIDDEN`, `AVAILABLE`, `SELECTED`, `MATCHED`, `REMOVED`.

**Blocked**:
A card that cannot be selected because at least one active higher-layer card covers 10% or more of its area.

**Clearing Zone**:
The limited temporary area that holds selected cards. Three cards of the same type are removed automatically.
**PT (UI)**: Zona de Limpeza
_Avoid_: hand, tray

**Support Deck**:
An auxiliary finite pile of cards the player can draw from into the Clearing Zone. Each level has two; a Card Type appears at most twice per deck, and every deck type also appears on the board.
**PT (UI)**: Baralho de Apoio (plural: Baralhos de Apoio)
_Avoid_: deck (alone)

**Power**:
A limited-use special ability: `Hold`, `Undo`, `Refresh`.
**PT (UI)**: Poder (plural: Poderes)

**Hold**:
A power that moves the 3 oldest cards (the leftmost) of the Clearing Zone into the Reserve, freeing space.
**PT (UI)**: Segurar
_Avoid_: Remove (misleading — cards are not removed from the game)

**Undo**:
A power that returns the last card sent to the Clearing Zone to where it came from.
**PT (UI)**: Desfazer

**Refresh**:
A power that reshuffles the cards on the Board.
**PT (UI)**: Embaralhar

**Reserve**:
A temporary per-level area that holds cards moved out of the Clearing Zone. Cards here can be returned to the Clearing Zone.
**PT (UI)**: Reserva

**Inventory**:
The persistent stock of powers owned by the player.

**Endless Mode**:
A post-campaign mode, unlocked by winning the last campaign Level, made of consecutive Rounds with rising difficulty, a Score and a local best.
**PT (UI)**: Infinito (the mode button and the "Infinito · Rodada N" title)

**Round**:
One generated board inside an Endless Mode run. Clearing it leads to the next Round; losing ends the run.
_Avoid_: Level (inside Endless Mode), stage

**Score**:
Endless Mode points: per matched card plus a bonus per cleared Round. The campaign has no Score, only stars.

**Hero**:
The character drawn beside the board who says the instruction, tips and reactions (it replaced the single mascot "Ace"). One Hero is always visible per Level or Endless Round; every Hero speaks with the same neutral "hero" line family.
_Avoid_: Mascot (the old single host), NPC

**Hero Portrait**:
The full-body painted image that represents a Hero (`assets/ui/heroes/hero_<id>.png`). Campaign Levels 1–14 use all delivered portraits: `whale` at Level 10, `duck` at Level 11, then `cat_mage`, `rhino` and `sacer`; Level 15 reuses `wolf_knight`. Endless Mode rotates the nine original heroes each Round (the five additional campaign heroes stay campaign-only).
_Avoid_: Mascot sprite, avatar

**Hero Expression**:
An alternate Hero Portrait chosen by mood: thinking (idle), sequence (happy), bad choice (worried), defeat (sad). Every hero with a delivered set swaps frames — cat, wolf_ranger, boar, mouse, owl, frog, knight, bunny, wolf_knight, cat_mage, rhino, sacer (whale is used at L10 and duck at L11). The bunny keeps its idle rig while the mood is IDLE; all active heroes have a full expression set. Frames are normalised by their alpha bounds to the base portrait's height and foot line.
_Avoid_: Frame (ambiguous with animation frames)

**Hero Card**:
A collectible illustration of a Level's Hero, framed as a card, unlocked the first time the player wins that Level with 3 stars. Purely cosmetic: it never enters a Board. One per Level (keyed by Level, so the L9 and L15 wolf_knight cards differ). Spec: `docs/spec-hero-cards.md`.
**PT (UI)**: Carta de Herói
_Avoid_: Card (alone — that is a playable tile), reward (that means first-win Powers)

**Collection**:
The menu screen and saved set of the Hero Cards the player owns; unseen ones carry a "new" badge.
_Avoid_: Album, gallery

**Logo**:
The painted Claw & Crown wordmark (`assets/ui/branding/logo_claw_and_crown.png`) shown in the menu in place of the title text. "Cartitas Infinity" stays the internal project name.
_Avoid_: Title (the text fallback used when the logo art is missing)

**Action**:
A single player interaction: select a card, draw a deck card, or use a power.
