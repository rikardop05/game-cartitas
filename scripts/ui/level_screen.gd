extends Control

const KeyFocus := preload("res://scripts/ui/key_focus.gd")
const SafeArea := preload("res://scripts/ui/safe_area.gd")
const CardBackArt := preload("res://scripts/ui/card_back_art.gd")
const MechanicArt := preload("res://scripts/ui/mechanic_art.gd")
const UiTypography := preload("res://scripts/ui/ui_typography.gd")
const CARD_DISPLAY_SIZE := Card.DISPLAY_SIZE
const RESERVE_MIN_CARD_PX := 18.0
const TEXT_PRIMARY := Color("#fff1d2")
const TEXT_MUTED := Color("#f0c98e")
const INK := Color("#3a2410")
const GOLD := Color("#ffe36e")
const BOARD_CARD_SCALE := 1.0
const BOARD_X_COMPRESSION := 1.0
const BOARD_Y_COMPRESSION := 1.0
# The background inside the board window, darkened so the cards read.
const BOARD_SHADE := Color(0.0, 0.0, 0.0, 0.5)
# Extend the shade underneath the painted bevel so transparent edge antialiasing never
# leaves a bright seam between the board interior and the frame.
const BOARD_SHADE_OVERDRAW := 0.0
# The cards sit this many px inside the window's drawn frame.
const BOARD_PAD := 2.0
# Portrait board frame: inset (left, top, right, bottom as Rect2 position/size) of the painted hole.
const BOARD_HOLE_INSET := Rect2(6.4, 8.4, 6.4, 6.4)
# Landscape board frame: the painted hole sits 7 px inside the frame on every side, at any aspect.
const BOARD_HOLE_INSET_LANDSCAPE := Rect2(7.0, 7.0, 7.0, 7.0)
# Thickest painted border drawn around the board, in logical px. The frame PNG is
# alpha-cropped to its visible box and 9-sliced; capping the border keeps the thick
# painted bevel from eating the play area. Drop the cleaned art's 9-slice margin here
# once the Atelie delivers it.
const BOARD_FRAME_BORDER_MAX := 12.0
# The portrait window has its own painted frame (near-square art). It is baked once to the
# exact 339x196 window with the border squeezed into the same 6/5 px band the landscape frame
# shows, so the play hole stays Luna's 327x185 (board 323x181).
const BOARD_FRAME_PORTRAIT_ART := "res://assets/ui/kit/panel_board_frame_portrait.png"
# Painted UI pieces delivered by the Atelie. Margins are fractions of the cropped
# texture and keep the carved corners/ornaments from being cut by the 9-slice.
const RESERVE_FIELD_ART := "res://assets/ui/kit/panel_reserve_field.png"
const RESERVE_FIELD_MARGINS := Rect2(0.07, 0.11, 0.07, 0.11)
# Dedicated art per mode (assets/ui/kit/v2). The landscape strips are cut into horizontal slices
# [src_x0, src_x1, fixed] in source px: end caps and carved diamonds stay at the native scale
# (target height / art height), only the plain wood / stone between them stretches.
const ZONE_LANDSCAPE_ART := "res://assets/ui/kit/v2/clearing_zone_landscape_2000x208.png"
const ZONE_LANDSCAPE_SLICES := LevelLayout.ZONE_LANDSCAPE_SLICES  # defined in LevelLayout (no autoload deps)
const RESERVE_LANDSCAPE_ART := "res://assets/ui/kit/v2/reserve_landscape_880x208.png"
const RESERVE_LANDSCAPE_SLICES := LevelLayout.RESERVE_LANDSCAPE_SLICES
const RESERVE_LANDSCAPE_CAP_SRC := 118.0
const RESERVE_LANDSCAPE_ART_TRIM_HEIGHT := 139.0  # visible rows of the 208 px tall art
const ZONE_PORTRAIT_ART := "res://assets/ui/kit/v2/clearing_zone_portrait_1008x480.png"
const RESERVE_PORTRAIT_ART := "res://assets/ui/kit/v2/reserve_portrait_1829x741.png"
## Cards live inside the Reserve's body, ~12% in from its border (portrait: fractions of the whole drawer box).
const RESERVE_PORTRAIT_INNER := Rect2(0.09, 0.18, 0.82, 0.64)
const RESERVE_LANDSCAPE_INNER_Y := 0.12
## W2.4: an empty Clearing Zone slot is the Collection's open gold card frame (corners kept, sides
## stretched to the square slot), dimmed so it reads as a socket under the cards, not as a card.
const ZONE_SLOT_FRAME_ART := "res://assets/ui/collection/generated/card_frame_standard_open.png"
const ZONE_SLOT_FRAME_MARGINS := Rect2(0.14, 0.09, 0.14, 0.09)
const ZONE_SLOT_TINT := Color(1.0, 0.92, 0.78, 0.55)
## Landscape bar: the wood between the rims' carved diamonds is ~52% of the bar height (art rows 56..150 of
## the 16..190 painted ones); the socket keeps inside it, a little narrower than the card.
const ZONE_SLOT_LANDSCAPE_BAND := 0.5
const ZONE_SLOT_LANDSCAPE_INSET := 3.0
const POWERS_BOARD_ART := "res://assets/ui/kit/panel_powers_board.png"
const POWERS_BOARD_MARGINS := Rect2(0.09, 0.05, 0.09, 0.05)
# The square wooden plate is the table under each Support Deck's pile.
const DECK_TABLE_ART := "res://assets/ui/kit/v2/card_available_frame.png"
const MATCH_BURST_ART := "res://assets/ui/fx/match_burst.png"
const MATCH_SMOKE_ART := "res://assets/ui/fx/match_smoke.png"
# Match explosion flipbook (gold ring -> burst of light and leaves -> dust): one square cell per
# frame, every cell centred on the explosion (tools/clean_combo_burst.py). Played by
# ComboBurstFx, which reads the grid, the frame count and the peak span from combo_burst.json.
const COMBO_BURST_ART := "res://assets/ui/fx/combo_burst/combo_burst.png"
# W4.4 combo plate (asset A-3, 1499x384). The label goes in its dark stone centre (fractions of the plate).
const COMBO_PLATE_ART := "res://assets/ui/fx/combo_plate.png"
const COMBO_PLATE_TEXT_RECT := Rect2(0.18, 0.32, 0.64, 0.46)
const COMBO_PLATE_WIDTH_LANDSCAPE := 120.0
const COMBO_PLATE_WIDTH_PORTRAIT := 110.0
const COMBO_POPUP_SECONDS := 0.8
# From which combo level the mascot speaks its own line and the vibration is the longer one.
const COMBO_SPEECH_FROM := 3
const COMBO_HAPTIC_FROM := 3
const MATCH_FX_CARD_SPAN := 2.0
const MATCH_FX_SECONDS := 0.34
# The Clearing Zone bar's painted body inside its file (the file has wide transparent margins)
# and the share of the width its carved end caps take when 9-sliced.
const ZONE_BAR_ART := "res://assets/ui/kit/v2/bar_zone.png"
# Portrait keeps the prior slice. Landscape cuts just outside the metal end bevel so
# the same continuous wood grain runs through the stretched centre without a seam.
const ZONE_BAR_MARGINS := Rect2(0.08, 0.10, 0.08, 0.10)
const ZONE_BAR_MARGINS_LANDSCAPE := Rect2(0.055, 0.10, 0.055, 0.10)
const MATCH_FX_VISUAL_SCALE := 0.5
# Endless uses the autumn background like the later Levels.
const ENDLESS_BACKGROUND_LEVEL := 999
# Frame thickness (source px) when a kit panel is 9-sliced: border plus its shadow line.
const FRAME_MARGIN := 7
# v2 art kit. Both board frames, the zone bar, deck table, HUD icons and settings header
# use imported full-resolution art with mipmaps; decorative frames are oversampled 9-slices.
const V2_KIT_DIR := "res://assets/ui/kit/v2/"
const V2_BOARD_FRAME_ART := V2_KIT_DIR + "panel_board_frame.png"
const BOARD_FRAME_HQ_ART := V2_KIT_DIR + "board_frame_hq.png"
## Portrait header icons are drawn this far inside their 44 px touch areas (44 - 2*11 = 22 px, ~6% of the width).
const PORTRAIT_HEADER_ICON_INSET := 11.0
## The speaker art moves this far towards Pause inside its untouched 44 px touch box (landscape).
const SOUND_ICON_LEFT_NUDGE := 8.0
const V2_ZONE_BAR_ART := V2_KIT_DIR + "bar_zone.png"
const V2_DECK_TABLE_ART := V2_KIT_DIR + "card_available_frame.png"
const V2_GEAR_ART := V2_KIT_DIR + "Config_Icon.png"
const PAUSE_ICON_ART := "res://assets/ui/hud/icon_pause.png"
const V2_HELP_ART := V2_KIT_DIR + "interrog.png"
const V2_SETTINGS_TITLE_ART := {"pt": "config_2.png", "en": "Configu.png"}
const V2_CONFIG_ROW_ART := [
	V2_KIT_DIR + "config_row_1.png",
	V2_KIT_DIR + "config_row_2.png",
	V2_KIT_DIR + "config_row_3.png",
]
const V2_ACCEPT_ART := V2_KIT_DIR + "icon_accept_v2.png"
const V2_CLOSE_ART := V2_KIT_DIR + "icon_close_v2.png"


const LOGO_ART := "res://assets/ui/branding/logo_claw_and_crown.png"
const BACK_ARROW_ART := "res://assets/ui/hud/icon_back.png"
const CLOCK_PLANK_ART := "res://assets/ui/hud/clock_plank.png"
# Painted wood plate behind the Endless score (640x251): the star + number sit in its centre.
const ENDLESS_SCORE_PLATE_ART := "res://assets/ui/hud/endless_score_plate.png"
const ENDLESS_SCORE_PLATE_MARGINS := Rect2i(75, 41, 62, 43)
# Where the three stars sit on the plaque art (fractions of its width / height).
const PLAQUE_STAR_X := [0.235, 0.5, 0.765]
const PLAQUE_STAR_Y := 0.52
const STARS_PATH_FORMAT := "stars_%d"
const STAR_PUFF_COUNT := 7
# End panel: the plaque of the earned stars (the art is 1024x409).
const END_PLAQUE_LANDSCAPE := Vector2(140, 56)
const END_PLAQUE_PORTRAIT := Vector2(230, 92)
# The plaque hangs over the result panel's top edge by this share of its height. Landscape is
# tight on 360 px, so there it tucks in further behind the panel.
const END_STARS_OVERLAP_LANDSCAPE := 0.22
const END_STARS_OVERLAP_PORTRAIT := 0.2
# The v2 plates replace the old text buttons on the end panel. The v2 kit only has an
# English "EXIT"/"NEW GAME" pair, so PT keeps the matching v2 menu plates (SAIR/INICIAR)
# instead of showing English over a Portuguese result.
const END_CONTINUE_ART := {"pt": "Continuar_.png", "en": "Layer 2.png"}
const END_NEW_GAME_ART := {"pt": "Iniciar).png", "en": "Layer 3.png"}
const END_EXIT_ART := {"pt": "sair_.png", "en": "Layer 1.png"}
# Defeat screen: a full-screen result composition. The stone window is nearly square; the
# character is drawn behind it, large enough to read around its edges without covering the
# two localised plates. Both rects are logical px (360x640 portrait / 640x360 landscape).
const DEFEAT_DIR := "res://assets/ui/defeat/"
const DEFEAT_PANEL_ART := DEFEAT_DIR + "defeat_panel.png"
const DEFEAT_TITLE_ART := {"pt": "defeat_title_pt.png", "en": "defeat_title_en.png"}
const DEFEAT_RETRY_ART := {"pt": "defeat_retry_pt.png", "en": "defeat_retry_en.png"}
const DEFEAT_QUIT_ART := {"pt": "defeat_quit_pt.png", "en": "defeat_quit_en.png"}
const DEFEAT_PANEL_LANDSCAPE := Rect2(348, 48, 268, 275)
const DEFEAT_PANEL_PORTRAIT := Rect2(45, 180, 270, 276)
# Portrait defeat composition: gap under the stone window, how far the hero's legs go behind it,
# and the top of her head (below the header strip).
const DEFEAT_PORTRAIT_BOTTOM_GAP := 20.0
const DEFEAT_PORTRAIT_LEG_OVERLAP := 60.0
# Title plaque: width as a fraction of the panel width, its height/width ratio and the gap above
# the panel.
const DEFEAT_TITLE_WIDTH := 1.04
const DEFEAT_TITLE_RATIO := 0.37
const DEFEAT_TITLE_GAP := 4.0
const DEFEAT_PORTRAIT_TOP := 56.0
# Defeat paintings whose left edge is a hard crop (checked on the alpha channel).
const DEFEAT_CLIPPED_LEFT := ["defeat_cat.png"]
# The result overlay sits above the whole stage, HUD included, so the shade dims everything.
const DEFEAT_OVERLAY_Z := 1100
const VICTORY_DIR := "res://assets/ui/victory/"
const VICTORY_BOARD_ART := VICTORY_DIR + "victory_board.png"
const VICTORY_BUNNY_ART := VICTORY_DIR + "victory_bunny.png"
const VICTORY_TITLE_ART := {"pt": "victory_title_pt.png", "en": "victory_title_en.png"}
const VICTORY_RETRY_ART := {"pt": "victory_retry_pt.png", "en": "victory_retry_en.png"}
# The zone row fills the whole bar: 7 large slots with a computed step. The cards float
# slightly above the painted surface; when 7 do not fit, the step is negative (overlap).
const LANDSCAPE_RESERVE_CARD_SIZE := Vector2(48.0, 48.0)
const PORTRAIT_RESERVE_CARD_SIZE := Vector2(42.0, 42.0)
const DECK_CARD_SIZE := Vector2(42.0, 42.0)
# The 71 px table's inset bevel limits the safe pile width. 1.15x grows the full
# 54 px stack to 62.1 px, approximately halving its former 8.5 px side margins.
const LANDSCAPE_DECK_CARD_SCALE := 1.15
# A Support Deck is a pile: one face-up card plus up to PILE_MAX_EDGES card edges.
# Portrait remains 42 + 3*4 = 54; landscape scales to 48.3 + 3*4.6 = 62.1 inside
# the 71 px table, retaining a small even margin and a top-face-only hit target.
const PILE_EDGE_STEP := 4.0
const PILE_MAX_EDGES := 3
# The hero portraits are 2:3 and replace the old 46x55 NPCs: 64x96 landscape keeps a
# free band for the bubble above the hero; portrait has room for a bigger figure.
const MASCOT_SCALE_PORTRAIT := 1.8
const INSTRUCTION_SECONDS := 4.0
# Card moves are applied to the controller the instant they are tapped; these timings only
# drive the overlay visuals (flying ghost, match flash) that catch up with the state.
const FLIGHT_SECONDS := 0.3
# The flight is a drop: it arcs up a little and accelerates into the slot (impact = its end).
const FLIGHT_ARC_RATIO := 0.3
# Initial deal: board cards fall into place bottom layer first; the whole deal fits DEAL_TOTAL_SECONDS.
# Input policy: a card ignores the pointer until it has landed (programmatic taps settle it first);
# the gameplay timer is paused while the cards fall and starts when the deal ends.
const DEAL_TOTAL_SECONDS := 1.4
const DEAL_FALL_SECONDS := 0.28
const DEAL_DROP_RATIO := 1.4
# At most this many cards of a deal get the full effect (ring, sparks, flash); the rest a dust puff.
const DEAL_FULL_FX_MAX := 12
# Deal: only this many cards get the green halo/ring/flash (spread over the cascade).
const DEAL_HERO_FX_MAX := 4
# Refresh moves many cards at once: keep full particle bursts to the most exposed landings.
const REFRESH_FULL_FX_MAX := 10
const REFRESH_LIFT_SECONDS := 0.18
const REFRESH_FLIGHT_SECONDS := 0.42
const REFRESH_LAND_SECONDS := 0.18
const REFRESH_LAND_STAGGER := 0.003
const POWER_LIFT_SECONDS := 0.13
const POWER_FLIGHT_SECONDS := 0.26
const POWER_FLIP_HALF_SECONDS := 0.045
const POWER_LAND_SECONDS := 0.16
# After the squash the zone ghost holds this long (glow behind it) before the real card shows.
const IMPACT_HOLD_SECONDS := 0.2
const FLIGHT_TILT := 0.07
const FLIGHT_START_SCALE := 1.08
const MATCH_FADE_SECONDS := 0.25
const MATCH_FLASH_SECONDS := 0.45
# Veil reveal: short horizontal-axis flip (back -> face) on freed board cards and blind cards.
const REVEAL_FLIP_IN_SECONDS := 0.11
const REVEAL_FLIP_OUT_SECONDS := 0.14
# Joker chameleon effect: assumes the paired type's face before the normal match burst.
const CHAMELEON_HOLD_SECONDS := 0.5
# Chains: a tap on a locked card shakes the lock badge for this long.
const LOCK_SHAKE_SECONDS := 0.3
const LOCK_SHAKE_PX := 3.0
# Hero Orders plate (small parchment near the hero) and the brief "+10 s" bonus popup.
const ORDER_PLATE_Z := 9
const ORDER_PLATE_ASPECT := 2.0
const ORDER_PLATE_MAX_WIDTH := 86.0
const ORDER_PLATE_HEIGHT := 46.0
# Parchment window of the painted order plate (fractions of the 512x256 art, measured on its
# bright inner area): the text block is centred in it, right of the emblem/mini card.
const ORDER_PLATE_INNER := Rect2(0.041, 0.047, 0.918, 0.883)
const ORDER_REQUEST_DELAY_SECONDS := 2.2
const ORDER_BONUS_POPUP_SECONDS := 0.9
# F6b: first-time mechanic tutorial order (the Localizer key is also the progress.hints_seen id).
const MECHANIC_TUTORIAL_ORDER: Array[String] = [
	"tut_veil_buried", "tut_veil_blind", "tut_joker", "tut_lock_vine", "tut_lock_stone",
	"tut_order", "tut_gust", "tut_invasion", "tut_small_zone",
]
# Vendaval (gust) HUD counter + invasion warning / card drop.
# Minimum 32 design px diameter (the counter texture fills ~97% of the box).
const GUST_COUNTER_SIDE := 36.0
const GUST_EFFECT_SECONDS := 0.95
const INVASION_WARNING_SIZE := 24.0
const INVASION_WARNING_SHAKE_SECONDS := 0.42
const INVASION_DROP_SECONDS := 0.44
# A card entering the zone lands beside its kind: the cards right of the gap slide over while
# it flies. After a match, the survivors hop back into the freed slots once the flash has played.
const ZONE_SHIFT_SECONDS := 0.18
const ZONE_HOP_SECONDS := 0.26
# The hop lifts the card by this fraction of its own height before it drops into the slot.
const ZONE_HOP_LIFT_RATIO := 0.35
const ZONE_HOP_DELAY := 0.1
# The end panel waits for in-flight visuals, but never longer than this.
const END_WAIT_MAX_MSEC := 1200
# Blocked cards darken with their depth under reachable cards: 1 = directly under an
# available card, 2 = under a blocked card, 3+ = deeper still. Index 0 (available) is untouched.
const DEPTH_BRIGHTNESS := [1.0, 0.45, 0.32, 0.22, 0.17, 0.13]
const DEPTH_SATURATION := [1.0, 0.80, 0.68, 0.58, 0.5, 0.42]
# Painted card faces are busier than a flat placeholder, so blocked ones are dimmed less to
# stay recognisable. Never brighter than 0.5 and still strictly darker with depth, which
# repro_hud_bounds checks.
const ART_DEPTH_BRIGHTNESS := [1.0, 0.5, 0.38, 0.28, 0.22, 0.18]
const ART_DEPTH_SATURATION := [1.0, 0.9, 0.8, 0.7, 0.62, 0.55]
const DIM_SHADER_CODE := """
shader_type canvas_item;
uniform float brightness = 1.0;
uniform float saturation = 1.0;
void fragment() {
	float grey = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	COLOR.rgb = mix(vec3(grey), COLOR.rgb, saturation) * brightness;
}
"""

# Card juice (Balatro-style, shader scripts/ui/card_juice.gdshader; credits in docs/CREDITS.md).
# Board + deck cards: perspective tilt following the pointer, a small scale pop and a shine
# sweep, on the ONE card under the pointer/finger. Clearing Zone cards: idle sway + foil shine.
const JUICE_SHADER := preload("res://scripts/ui/card_juice.gdshader")
const JUICE_MAX_TILT_DEG := 14.0      # tilt at the card edge
const JUICE_HOVER_SCALE := 1.06
const JUICE_SHINE := 1.0              # 0 = off
const JUICE_FOV := 50.0
const ZONE_JUICE_FOV := 10.0          # best measured 2D match to a 4-degree live 3D sway
const JUICE_POP_SECONDS := 0.14
const JUICE_RETURN_SECONDS := 0.30
const JUICE_SHADOW_SHIFT := 2.5       # px the shadow slides opposite to the tilt
const ZONE_SWAY_DEG := 4.0            # idle wobble amplitude
const ZONE_SWAY_SPEED := 1.4          # matcher of card_juice.gdshader's sway_speed default
const ZONE_HOLO := 0.0                # 2D Zone foil disabled to match the approved 3D appearance
const ZONE_PAPER_HOLO_STRENGTH := 1.0  # foil strength on paper only
const ZONE_PAPER_HOLO_BAND_SPEED := 0.45
# Shine/foil at 30% on the card's art window and 100% on the metal frame (frame in front,
# character recessed); tweak here. The rect is the baked frame's inner edge in card UV (0..1),
# measured on assets/cards/card_*.png (~957px: left 17.5%, top 18.5%, right 82.5%, bottom 81.5%).
const JUICE_INNER_RECT := Rect2(0.175, 0.185, 0.65, 0.63)
const JUICE_INNER_STRENGTH := 0.3
const JUICE_INNER_FEATHER := 0.025    # soft edge, UV units

static var _dim_shader: Shader
static var _dim_materials := {}
# Test seam (UI smokes/captures): an already-resolved in-memory Level dictionary used instead of
# res://levels/level_<id>.json. Empty in normal play.
static var test_level_override: Dictionary = {}
# Reveal ids still drawn as the back while their horizontal flip is in its first half.
var _reveal_flip_pending: Dictionary = {}
# Observable Joker chameleon state (UI smoke/captures): history plus the type assumed while held.
var chameleon_effects: Array[Dictionary] = []
var chameleon_active_type := ""
# Observable lock/order state used by the F4b smoke and captures.
var locked_taps := 0
var lock_shakes: Array[Dictionary] = []
var last_lock_shake: Dictionary = {}
var lock_breaks: Array[Dictionary] = []
var hero_bad_choice_reactions := 0
var order_speech_log: Array[String] = []
var last_order_speech := ""
var order_announcements: Array[Dictionary] = []
var order_plate_flashes := 0
var order_bonus_popups := 0
var last_order_bonus_text := ""
var _order_announced_signature := ""
var _order_announce_token := 0
var _order_plate: Control
var _order_plate_art: TextureRect
var _order_progress_label: Label
var _order_moves_label: Label
var _order_mini: Control
var _order_plate_last_order: Dictionary = {}
var _order_plate_pending_hide := false
# F6b first-time mechanic tutorials (one hero bubble at a time, after the initial deal).
var mechanic_tutorials_pending: Array[String] = []
var mechanic_tutorials_spoken: Array[String] = []
var last_mechanic_tutorial := ""
var mechanic_tutorials_active := false
var _mechanic_tutorial_current := ""
# F5b observable state: gust counter/effect and invasion warning/drop.
var gust_counter_pulses := 0
var gust_effects_played := 0
var invasion_warning_deck := ""
var invasion_warning_shakes := 0
var invasion_warning_events: Array[Dictionary] = []
var invasion_drops_started := 0
var invasion_landings := 0
var _gust_counter: Control
var _gust_counter_signature := ""
var _gust_counter_was_next := false
var _invasion_warning_node: Control
var _invasion_warning_slot: Control
var _invasion_warning_shake_tween: Tween
var _veil_flip_pending: Dictionary = {}
# Visible (alpha bbox) rect of each painted FX inside its texture, in texture px.
static var _fx_optical_cache := {}
var _layout: Dictionary = {}

# The three cards of one match, flashed together once the last of them has landed.
class MatchGroup extends RefCounted:
	var pending := 0
	var nodes: Array = []
	var rects: Array = []
	var card_ids: Array[String] = []
	var shifts: Array = []
	var combo_level := 1
	var joker_id := ""
	var joker_as_type := ""

# One card of the zone drawn on its way to the slot it now owns: the insertion slides the
# cards after the gap to the right, a match hops the survivors to the left.
class ZoneShift extends RefCounted:
	var card_id := ""
	var ghost: Control
	var from := Rect2()
	var to := Rect2()
	var lift := 0.0

# One card in the air: its ghost node and where it is heading.
class Flight extends RefCounted:
	var card_id := ""
	var card_type := ""
	var ghost: Control
	var target := Rect2()
	# The ghost re-bases its path from where it is when the target slot moves under it.
	var origin_pos := Vector2.ZERO
	var origin_scale := Vector2.ONE
	var origin_progress := 0.0
	var lift := 0.0
	var last_progress := 0.0
	var base_scale_now := Vector2.ONE
	var starts_veiled := false
	var flip_swapped := true
	var group: MatchGroup
	var warn := false

var controller: GameController
var board_container: Control
var zone_container: HFlowContainer
var reserve_container: Control
# Portrait Reserve drawer: the painted box (_reserve_panel) slides up over the Clearing Zone from
# a thin footer tab (_reserve_tab: card icon + count). Landscape keeps the fixed box.
const RESERVE_AUTO_CLOSE_SECONDS := 1.5
var _reserve_panel: Control
var _reserve_tab: Control
var _reserve_tab_count: Label
var _reserve_open := false
var _reserve_token := 0
var _reserve_tween: Tween
var deck_a_btn: Button
var deck_b_btn: Button
var power_buttons: Dictionary = {}
var timer_label: Label
var _timer_display_second := -1
var _timer_warning_applied := false
# Live stars: the stars plaque (campaign only; null in Endless). Its base picture shows the stars
# kept so far; the star at stake turns to stone gradually (an overlay of the next-lower picture
# fades in) and puffs away once its threshold passes. The first star never turns to stone (a
# win earns at least one). stars_row is the "StarsPill" node itself.
var stars_row: Control
var stars_base: TextureRect
var stars_overlay: TextureRect
# Stars still gold on the plaque (3, 2 or 1), -1 until the first sync after a (re)build.
var stars_shown := -1
var _star_overlay_index := -1
var _star_burn_state := -1
var score_label: Label
var _score_value_label: Label
var level_label: Label
var _sound_icon: TextureRect
var _mascot_area: Control
var _instruction_bubble: PanelContainer
# The guided first run (W4.1, Level data mode "tutorial"): veil, pointer and its own speech plate.
# Kept across layout rebuilds (it holds the step), null on every other board.
var _tutorial: TutorialDirector = null
var _is_landscape := true
var _ended := false
var _help_shown := false
# The in-game settings overlay is open (the clock is paused; a rebuild re-creates the overlay).
var _settings_open := false
# W2.1: the gear panel shows its Sound page (volume per category) instead of the main rows.
var _settings_sound_page := false
# W2.10 (PC only): the gear panel shows its Display page.
var _settings_display_page := false
var _level_id: String = ""
var _card_size: float = 48.0
var _zone_card_boost := 0.0
const ZONE_CARD_BOARD_RATIO := 0.85
var _fits_landscape := true
var _scale_limited := false
var _layout_warning: Label
var mascot: Mascot
# Overlay layer for everything that animates a move (ghosts, flashes, bursts). It never
# takes input; it is empty exactly when the visuals have caught up with the controller.
var _fx_layer: Control
# Cards still flying toward the zone, by card id; their zone slot stays hidden until they land.
var _flights: Dictionary = {}
var _hidden_cards: Dictionary = {}
var _shifts: Array = []
# Board cards still falling in the deal, by card id -> {node, tween, final}.
var _deal_nodes: Dictionary = {}
var _dealing := false
var _power_animation_active := false
var _refresh_animation_active := false
var _refresh_end_sound_called := false
var _power_landing_count := 0
# True once the initial deal is over (or there was nothing to deal): the board is then at its
# final geometry. Tests await it (is_dealing() / deal_finished) before measuring the board.
var deal_complete := false
var deal_started := false
var prewarm_only := false
var prewarm_complete := false
signal deal_finished
# Overlay for deal FX: a sibling right above the board container (never a child of it, so the
# container holds exactly the card nodes).
var _deal_fx: Control
var _end_wait_started_msec := -1
var _layout_cache: Dictionary = {}
var _layout_cache_size := Vector2.ZERO
var _board_nodes: Dictionary = {}
var _zone_nodes: Dictionary = {}
var _reserve_nodes: Dictionary = {}
var _blocker_cache: Dictionary = {}
var _blocker_cache_signature := ""
# Matches whose flash has played (the rapid-tap smoke asserts on it).
var match_flashes := 0
# Combo trauma shake on the level content (scripts/ui/fx/screen_shake.gd).
var _shake: ScreenShake
# W4.4: combo by speed, counted in game time (_play_clock). The result screen reads best_level.
var _combo := ComboTracker.new()
# The "COMBO xN" plate on screen (a new one replaces it, never stacks).
var _combo_popup: Control = null
# The Endless run being played, or null for a campaign Level.
var _endless: EndlessRun

func _ready() -> void:
	DeviceTiltService.availability_changed.connect(_on_device_tilt_availability_changed)
	# Autoloads are reached by their global name: an absolute /root/Audio node lookup logs "absolute
	# paths from outside the active scene tree" whenever it runs on a node that is detached.
	var audio := Audio
	if audio != null and not prewarm_only:
		audio.play_gameplay(self)
	_level_id = Game.current_level_id
	_endless = Game.endless_run
	# On a handheld the orientation stays fixed while the Level lasts (the Board geometry is
	# generated for it); _exit_tree hands it back to the sensor once no Level is on screen.
	Game.lock_orientation()
	CardImpactFx.warm()
	_build_ui()
	resized.connect(_on_resized)
	await get_tree().process_frame
	var attempts := 0
	while board_container != null and board_container.size.x <= 0.0 and attempts < 10:
		await get_tree().process_frame
		attempts += 1
	# The Board Envelope: the real card area of the board window (LevelLayout "board_inner" minus
	# the card padding), in design px. Level start, retry and every Endless Round measure it
	# fresh; a window resize mid-Level never regenerates the Board (see _on_resized).
	var board_size := board_envelope()
	last_envelope = board_size
	# The portrait board window is nearly square, so the shape can't tell the orientation: the
	# viewport does (1 = portrait, 0 = landscape).
	var orientation_hint := 0 if _viewport_is_landscape() else 1
	var level: Dictionary
	if _endless != null:
		level = _endless.build_round_level(board_size, orientation_hint)
	elif Game.tutorial_active:
		level = TutorialDirector.load_board(board_size, orientation_hint)
	elif not test_level_override.is_empty():
		level = test_level_override.duplicate(true)
	else:
		level = LevelLoader.load_level(_level_id, board_size, orientation_hint)
	if level.has("error"):
		_show_error(str(level["error"]))
		return
	var validation := LevelValidator.validate(level)
	if not validation["valid"]:
		_show_error("%s\n%s" % [Localizer.t("invalid_level"), "\n".join(validation["errors"])])
		return
	_card_size = float(level.get("card_size", Card.DISPLAY_SIZE.x))
	_fits_landscape = bool(level.get("generation_metrics", {}).get("fits_landscape", true))
	controller = GameController.new()
	# Endless rounds draw on the run's own power stock, never the persistent Inventory. The tutorial
	# board brings its own stock too (a free Undo), so the campaign Inventory never changes there.
	var stock: Dictionary = Game.progress.inventory
	if _endless != null:
		stock = _endless.power_stock
	elif str(level.get("mode", "")) == "tutorial":
		stock = (level.get("power_stock", {}) as Dictionary).duplicate()
	controller.start_level(level, stock)
	# Only the loading screen's prewarm instance spreads the shadow warm-up over frames (it waits
	# for prewarm_complete): the real level must finish mounting synchronously in this frame.
	if prewarm_only:
		await _prewarm_level_shadows(true)
	else:
		_prewarm_level_shadows(false)
	var layout_node := get_node_or_null("Layout") as Control
	if layout_node != null:
		_build_order_plate(layout_node)
		_build_gust_counter(layout_node)
	render()
	if str(level.get("mode", "")) == "tutorial":
		_setup_tutorial(level)
	if prewarm_only:
		prewarm_complete = true
		return
	_play_deal()
	_play_intro()

# The envelope handed to the generator for this Level / Round (tests read it).
var last_envelope := Vector2.ZERO

# Real Board Envelope in design px (the card area of the board window).
func board_envelope() -> Vector2:
	if board_container != null and board_container.size.x > 0.0 and board_container.size.y > 0.0:
		return board_container.size
	return Vector2(280.0, 360.0)

# Size of the Board the Level was generated for (the generated geometry, not the live window).
func generated_board_size() -> Vector2:
	if controller == null:
		return Vector2.ZERO
	return Vector2(controller.board_width, controller.board_height)

func finish_prewarm() -> void:
	if not prewarm_only or not prewarm_complete:
		return
	prewarm_only = false
	var audio := Audio
	if audio != null:
		audio.play_gameplay(self)
	_play_deal()
	_play_intro()

# Gameplay music keeps playing while the next scene loads; the menu (or the next Level)
# crossfades over it. release() only mutes it if no scene has claimed the audio since.
func _exit_tree() -> void:
	Game.unlock_orientation_when_idle()
	_set_pause_duck(false)
	var audio := Audio
	if audio != null:
		audio.release(self)

func _notification(what: int) -> void:
	match what:
		# Closing the window mid-run still counts: record the best score.
		NOTIFICATION_WM_CLOSE_REQUEST:
			if _endless != null and not _endless.is_over:
				_finish_endless_run()
			return
		# W1.2: the Android back is the same "back" as Esc / B (quit_on_go_back is off).
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_on_go_back()
			return
	if controller == null:
		return
	match what:
		# W1.3: going to the background (or losing the window focus on PC) opens the pause; coming
		# back does not resume by itself, the player picks Continue.
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			if what == NOTIFICATION_APPLICATION_PAUSED:
				_checkpoint_endless_best()
			# The OS notification travels down the tree while this node is still "setting up its
			# children": add_child() fails there (Note9 crash, SIGSEGV on the way back). The clock
			# stops now; the overlay is built on the next idle frame.
			if deal_complete and _can_pause():
				controller.pause()
			_auto_pause.call_deferred()
			_left_in_background = true
		# Note9 (W1.3): the pause opened while the app was in the background was not on screen when the
		# player came back, and the frame stayed frozen until the first touch. On the way back make sure
		# the pause is open (retry it if it could not open then) and that the overlay is really drawn.
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			if _left_in_background:
				_left_in_background = false
				_restore_pause_after_background.call_deferred()

# True between going to the background (or losing focus) and coming back.
var _left_in_background := false

func _restore_pause_after_background() -> void:
	if controller == null or not is_inside_tree():
		return
	_auto_pause()
	if _pause_open:
		var overlay := get_node_or_null("PauseOverlay")
		if overlay == null:
			_build_pause_overlay()
	# Two redraws: the surface Android gives back after a pause starts empty, and nothing else
	# asks the engine to paint until the first touch.
	for i in 2:
		queue_redraw()
		RenderingServer.force_draw(false)
		await get_tree().process_frame
		if not is_inside_tree():
			return

func _process(delta: float) -> void:
	if controller == null:
		return
	_update_gyro_card_material()
	if controller.status == GameController.Status.PLAYING:
		_play_clock += delta
		_zone_peak = maxi(_zone_peak, controller.zone.size())
		_hint_tick()
		controller.check_timeout()
		var shown_second := floori(controller.time_remaining()) if controller.time_limit > 0.0 else floori(controller.timer.elapsed_seconds())
		if shown_second != _timer_display_second and timer_label != null:
			timer_label.text = _timer_text()
			_timer_display_second = shown_second
		_timer_warning(controller.time_remaining())
	_update_live_stars()
	_update_rim_hints()
	if controller.status != GameController.Status.PLAYING and not _ended:
		_check_end()

func _timer_text() -> String:
	if controller.time_limit > 0.0:
		return _format_time(maxf(0.0, controller.time_remaining()))
	return _format_time(controller.timer.elapsed_seconds())

func _timer_warning(remaining: float) -> void:
	if timer_label == null:
		return
	var warning := controller.time_limit > 0.0 and remaining <= 10.0
	if warning == _timer_warning_applied:
		return
	_timer_warning_applied = warning
	timer_label.add_theme_color_override(
		"font_color", Color("#ff6b5e") if warning else TEXT_PRIMARY)

func _on_resized() -> void:
	if controller == null or _ended or _orientation_restarting:
		return
	# `expand` can change the viewport dimensions without changing orientation. Rebuild all
	# computed rects after the new expanded viewport has settled, preserving controller state.
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_build_ui()
	await get_tree().process_frame
	if not is_inside_tree() or controller == null:
		return
	render()
	if _tutorial != null:
		_tutorial.relayout()
	# A rebuild in the middle of the deal drops the deal tweens (their nodes are gone). The board
	# is already at its final geometry, so close the deal — otherwise the held clock (Phase R)
	# would never start.
	if not prewarm_only and not deal_complete:
		_end_deal()

func _build_ui() -> void:
	_is_landscape = _viewport_is_landscape()
	# W2.5: the layout lives inside the safe area (camera cutout / notch); the background stays full-bleed.
	_safe_insets = SafeArea.insets(get_viewport())
	_layout = LevelLayout.compute(SafeArea.rect(get_viewport()).size)
	_prewarm_layout_frames()
	# The rebuild frees the help overlay too, so undo the pause it applied (unless the pause menu
	# or the settings still hold the clock).
	if _help_shown and controller != null and not _pause_open and not _settings_open:
		controller.resume()
	_help_shown = false
	power_buttons.clear()
	_board_nodes.clear()
	_zone_nodes.clear()
	_reserve_nodes.clear()
	_reserve_panel = null
	_reserve_tab = null
	_reserve_tab_count = null
	_reserve_open = false
	_reserve_token += 1
	if _reserve_tween != null and _reserve_tween.is_valid():
		_reserve_tween.kill()
	_mascot_area = null
	_instruction_bubble = null
	_sound_icon = null
	# The rebuild frees every child, ghosts included; render() re-syncs the zone afterwards.
	_fx_layer = null
	_deal_fx = null
	_flights.clear()
	_deal_nodes.clear()
	_hidden_cards.clear()
	_reveal_flip_pending.clear()
	_veil_flip_pending.clear()
	_layout_cache = {}
	_timer_display_second = -1
	_timer_warning_applied = false
	stars_shown = -1
	_star_overlay_index = -1
	_star_burn_state = -1
	for child in get_children():
		if child == _tutorial:
			continue
		remove_child(child)
		child.queue_free()
	# Any node held across rebuilds is gone now.
	_layout_warning = null
	_order_plate = null
	_order_plate_art = null
	_order_progress_label = null
	_order_moves_label = null
	_order_mini = null
	_order_plate_pending_hide = false
	_gust_counter = null
	_gust_counter_signature = ""
	_gust_counter_was_next = false
	_invasion_warning_node = null
	_invasion_warning_slot = null
	_invasion_warning_shake_tween = null
	invasion_warning_deck = ""

	var background := UiHelpers.make_background(_is_landscape, _background_level())
	add_child(background)
	_attach_ambient(background)

	# Every piece is positioned from the expanded logical viewport returned by LevelLayout.
	var layout := Control.new()
	layout.name = "Layout"
	layout.z_index = 0
	layout.set_anchors_preset(Control.PRESET_FULL_RECT)
	layout.offset_left = _safe_insets.position.x
	layout.offset_top = _safe_insets.position.y
	layout.offset_right = -_safe_insets.size.x
	layout.offset_bottom = -_safe_insets.size.y
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layout)
	_shake = ScreenShake.attach(self, layout)
	_build_hud(layout)
	_build_board_frame(layout)
	_build_deck_slot(layout, "a")
	_build_deck_slot(layout, "b")
	_build_reserve_panel(layout)
	_build_zone_panel(layout)
	_build_controls(layout)
	_raise_reserve_drawer(layout)
	# Ace's free space; it is a plain spacer so the mascot and bubble have a known area.
	_mascot_area = Control.new()
	_mascot_area.name = "MascotArea"
	_mascot_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_mascot_area, _rect("mascot_area"))
	layout.add_child(_mascot_area)
	_build_mascot()
	if controller != null:
		_build_order_plate(layout)
		_build_gust_counter(layout)
	_fx()
	# The settings overlay survives a rebuild (language, orientation, mascot): it is rebuilt on
	# top of the new screen and the clock stays paused underneath.
	if _settings_open:
		_build_settings_overlay()
	# The pause menu survives too (hidden while Options are on top of it).
	if _pause_open:
		_build_pause_overlay()
	if _tutorial != null:
		_tutorial_hud()

func _prewarm_layout_frames() -> void:
	# Decode, crop and bake every layout-dependent painted panel before the first game render.
	UiHelpers.hires_texture(BOARD_FRAME_HQ_ART)
	_reserve_art_node(_rect("reserve")).free()
	_zone_art_node(_rect("zone")).free()
	var powers_texture := UiHelpers.hires_texture(POWERS_BOARD_ART)
	var powers_margins := POWERS_BOARD_MARGINS
	if not _is_landscape:
		powers_texture = UiHelpers.rotated_texture(POWERS_BOARD_ART)
		powers_margins = Rect2(
			POWERS_BOARD_MARGINS.position.y, POWERS_BOARD_MARGINS.position.x,
			POWERS_BOARD_MARGINS.size.y, POWERS_BOARD_MARGINS.size.x)
	UiHelpers.trimmed_nine_patch(
		powers_texture, _rect("powers").size, powers_margins)

# The three shadow strengths the screens draw: Board (1.5), Reserve (2.4) and Clearing Zone (3.4).
const SHADOW_PREWARM_VARIANTS := [[1.5, 0.30], [2.4, 0.42], [3.4, 0.62]]

func _prewarm_level_shadows(spread: bool = false) -> void:
	# Card PNG decoding and every alpha blur used by the Board, Reserve and Clearing Zone are paid
	# during level load, never on the first tap/landing. In the loading path (spread) it yields
	# between shadows so the animation keeps running: one frame spends at most ~12 ms there.
	var frame_start := Time.get_ticks_usec()
	var card_types: Dictionary = {}
	for card in controller.board.cards:
		if card.source == Card.Source.BOARD:
			card_types[card.type] = true
	for card_type in controller.deck_a.card_types:
		card_types[str(card_type)] = true
	for card_type in controller.deck_b.card_types:
		card_types[str(card_type)] = true
	for card_type in card_types:
		var texture := UiHelpers.card_texture(str(card_type))
		if texture == null:
			continue
		for variant in SHADOW_PREWARM_VARIANTS:
			UiHelpers.shadow_texture(texture, float(variant[0]), float(variant[1]))
			if spread and Time.get_ticks_usec() - frame_start > 12000 and is_inside_tree():
				await get_tree().process_frame
				frame_start = Time.get_ticks_usec()

# Campaign Levels 1-3 use the meadow, later ones (and Endless) the autumn town.
func _background_level() -> int:
	return ENDLESS_BACKGROUND_LEVEL if _endless != null else _level_id.to_int()

# Ambient weather of this scene (leaves, wind, small particles): its own node, right after the
# background so it draws behind the Layout (Board, frame, HUD). It freezes with the game: an open
# overlay (Settings, help) or a paused controller. The app going to the background is handled by
# the layer itself.
func _attach_ambient(background: Node) -> void:
	var path := UiHelpers.background_path(_is_landscape, _background_level())
	var layer := AmbientLayer.attach(self, path, background)
	if layer != null:
		layer.pause_source = func() -> bool:
			return _pause_open or _settings_open or _help_shown \
				or (controller != null and controller.status == GameController.Status.PAUSED)

# The big hero lives inside BoardFrame so the layer order is frame < hero < cards.
# It may overflow the frame (the frame does not clip); foreground panels (z>=8) and
# the HUD cover the parts that would hurt reading/taps. Its bubble is foreground.
func _build_mascot() -> void:
	mascot = null
	if not Game.mascot_enabled():
		return
	mascot = Mascot.new()
	mascot.name = "Mascot"
	mascot.z_index = LevelLayout.HERO_Z
	mascot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mascot.visible = false  # shown by _place_mascot once the layout is known
	mascot.cover_check = _bubble_would_cover_cards
	if _endless != null:
		mascot.idle_event = "idle_tip_endless"
	var frame := find_child("BoardFrame", true, false) as Control
	if frame != null:
		frame.add_child(mascot)
	else:
		add_child(mascot)

# The mascot's bubble must never cover a playable card (Board or Clearing Zone): it is hidden instead.
func _bubble_would_cover_cards(area: Rect2) -> bool:
	if controller == null:
		return false
	# Playable cards on the Board (the top rows may sit under the band) ...
	for node in _board_nodes.values():
		var card := node as Control
		if card != null and is_instance_valid(card) and card.is_visible_in_tree() and area.intersects(card.get_global_rect().grow(-1.5)):
			return true   # (1.5 dp of slack: the button box is a little larger than the painted frame)
	# ... and the cards in the Clearing Zone.
	if controller.zone.cards.is_empty():
		return false
	var slots := _rect("zone_cards")
	return area.intersects(Rect2(slots.position + get_global_rect().position, slots.size))

func _place_mascot() -> void:
	if mascot == null:
		return
	if not _is_landscape:
		if _mascot_area == null:
			return
		var area := _mascot_area.get_global_rect()
		if area.size.x <= 0.0 or area.size.y <= 0.0:
			return
	if _is_landscape:
		# Editor-tuned landscape box is local to BoardFrame. Mascot draws every base
		# portrait, expression and the bunny rig into this same box, preserving the
		# alpha-bound normalisation across all moods.
		var hero_rect: Rect2 = _layout.get("hero_rect", LevelLayout.LANDSCAPE_HERO_RECT)
		mascot.size = hero_rect.size
		mascot.global_position = hero_rect.position + _layout_origin()
		# The hero fills the left column: the bubble floats over the empty Clearing Zone bar instead.
		mascot.free_bounds = _landscape_bubble_band()
		# Keep the bubble clear of the gust counter in the top-left HUD row.
		if _gust_counter != null and is_instance_valid(_gust_counter) and _gust_counter.visible:
			var band: Rect2 = mascot.free_bounds
			var counter_rect := _gust_counter.get_global_rect()
			if band.has_area() and band.intersects(counter_rect):
				band.position.x = maxf(band.position.x, counter_rect.end.x + 3.0)
				mascot.free_bounds = band
		mascot.top_left_anchor = true
		mascot.fallback_bounds = _global_layout_rect("instruction_area")
		mascot.side_bubble_bounds = Rect2()
	else:
		mascot.top_left_anchor = false
		# Portrait: the hero stands on the left edge (partly off-screen), in front of the board
		# frame and behind the deck/powers/zone panels; the cards start to her right.
		mascot.size = Mascot.BASE_SIZE * MASCOT_SCALE_PORTRAIT
		var hero := _portrait_hero_rect()
		var scale_to_fit := minf(hero.size.x / Mascot.BASE_SIZE.x, hero.size.y / Mascot.BASE_SIZE.y)
		mascot.size = Mascot.BASE_SIZE * scale_to_fit
		mascot.global_position = Vector2(hero.position.x, hero.end.y - mascot.size.y) + _layout_origin()
		mascot.side_bubble_bounds = Rect2()
		mascot.free_bounds = _global_layout_rect("instruction_area")
	mascot.visible = not _ended

# W2.5: LevelLayout rects are local to the Layout node, which sits inside the safe area.
var _safe_insets := Rect2()

func _layout_origin() -> Vector2:
	var layout := get_node_or_null("Layout") as Control
	if layout != null:
		return layout.get_global_rect().position
	return get_global_rect().position + _safe_insets.position

func _global_layout_rect(rect_name: String) -> Rect2:
	var r := _rect(rect_name)
	return Rect2(r.position + _layout_origin(), r.size)

# Landscape: the mascot's bubble sits in the top-left corner: right of the Back arrow, above the clock and
# the Board's cards (it may rest on the frame's top rim), and ends before the "3 stars for X" rim hint.
func _landscape_bubble_band() -> Rect2:
	var back := _rect("back")
	var inner := _rect("board_inner")
	var plaque := _rect("plaque")
	if not back.has_area() or not inner.has_area() or not plaque.has_area():
		return Rect2()
	var hint_w := RIM_HINT_BAND_RESERVE
	var left := back.end.x + 4.0
	var right := plaque.position.x - RIM_HINT_PLAQUE_GAP - hint_w - 4.0
	var top := 3.0   # a little air under the top edge of the safe area
	# The plate hangs from the top edge (a two-line plate is ~30 dp): it may rest on the frame's top rim,
	# and the card check hides it if it would reach a card.
	var bottom := maxf(inner.position.y - 2.0, top + 34.0)
	if right - left < 60.0:
		return Rect2()
	return Rect2(Vector2(left, top) + _layout_origin(), Vector2(right - left, bottom - top))

# Portrait hero box (may extend off the left edge); empty in landscape or without the mascot.
func _portrait_hero_rect() -> Rect2:
	if _is_landscape or not Game.mascot_enabled():
		return Rect2()
	return _layout.get("hero_rect", Rect2())

func _say(event: String, context: Dictionary = {}) -> void:
	# During the tutorial its own bubble does the talking: no reaction lines over it.
	if mascot != null and not _ended and _tutorial == null:
		mascot.say(event, context)

# The how-to-play line shown at the start of a Level or Round: Ace says it in its bubble;
# with the mascot turned off a standalone bubble in the same free area shows it instead.
# Both go away by themselves after INSTRUCTION_SECONDS, so the board is never covered.
# On the tutorial board the director starts its first step here instead.
func _say_instruction() -> void:
	if _tutorial != null:
		if not _ended:
			_tutorial.start()
		return
	if _ended or _settings_open or _pause_open:
		return
	var text := Localizer.t("instruction")
	if mascot != null:
		mascot.say_text(text, INSTRUCTION_SECONDS, "instruction")
	else:
		_show_instruction_bubble(text)

func _show_instruction_bubble(text: String) -> void:
	if _ended:
		return
	var area: Rect2 = _global_layout_rect("instruction_area")
	if area.size.x <= 0.0 or area.size.y <= 0.0:
		return
	if _instruction_bubble != null and is_instance_valid(_instruction_bubble):
		_instruction_bubble.queue_free()
	var bubble := PanelContainer.new()
	bubble.name = "InstructionBubble"
	bubble.z_index = 600
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Mascot.CARD_FACE
	style.border_color = Mascot.INK
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	style.anti_aliasing = true
	bubble.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", Mascot.BUBBLE_FONT_SIZE)
	label.add_theme_color_override("font_color", Mascot.INK)
	var max_text_width := Mascot.BUBBLE_TEXT_MAX_WIDTH
	if area.size.x > Mascot.BUBBLE_TEXT_MAX_WIDTH + 14.0:
		max_text_width = Mascot.BUBBLE_WIDE_MAX_WIDTH
	var text_width := label.get_theme_default_font().get_string_size(
		text, HORIZONTAL_ALIGNMENT_LEFT, -1, Mascot.BUBBLE_FONT_SIZE).x
	label.custom_minimum_size = Vector2(clampf(text_width + 2.0, 36.0, minf(max_text_width, area.size.x - 14.0)), 0.0)
	bubble.add_child(label)
	bubble.modulate.a = 0.0
	add_child(bubble)
	_instruction_bubble = bubble
	# Autowrap settles its height over a couple of frames; place the bubble afterwards.
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(bubble) or _ended:
		return
	bubble.reset_size()
	var target := Vector2(area.get_center().x - bubble.size.x * 0.5, area.get_center().y - bubble.size.y * 0.5)
	bubble.global_position = Vector2(
		clampf(target.x, area.position.x, maxf(area.position.x, area.end.x - bubble.size.x)),
		clampf(target.y, area.position.y, maxf(area.position.y, area.end.y - bubble.size.y))
	)
	bubble.modulate.a = 1.0
	var fade := create_tween()
	fade.tween_interval(INSTRUCTION_SECONDS - 0.3)
	fade.tween_property(bubble, "modulate:a", 0.0, 0.3)
	fade.tween_callback(bubble.queue_free)

# --- Hero Orders (spec 3.2 / 6.5) ----------------------------------------------------------
func _order_plate_rect() -> Rect2:
	if _is_landscape:
		var board := _rect("board_frame")
		var clock := _rect("clock_pill")
		var clock_scale := float(_layout.get("clock_scale", 1.0))
		var clock_bottom := clock.position.y + clock.size.y * clock_scale
		var top := maxf(_rect("back").end.y, clock_bottom) + 4.0
		var bottom := _rect("deck_a").position.y - 4.0
		var width := clampf(minf(board.position.x - 6.0, ORDER_PLATE_MAX_WIDTH), 60.0, ORDER_PLATE_MAX_WIDTH)
		var height := minf(ORDER_PLATE_HEIGHT, maxf(32.0, bottom - top))
		# Sit at the bottom of the free band between the clock and the decks: the hero's face
		# keeps the space above, and the plate still clears the HUD and the play area.
		var y := clampf(bottom - height, top, maxf(top, bottom - height))
		return Rect2(4.0, y, width, height)
	var zone := _rect("zone")
	var board := _rect("board_frame")
	var portrait_width := clampf(zone.position.x - 5.0, 62.0, ORDER_PLATE_MAX_WIDTH)
	var x := maxf(2.0, zone.position.x - portrait_width - 3.0)
	if _portrait_hero_rect().size.y > 0.0:
		# The hero's face owns the top of the column, so the plate sits at the bottom of the
		# band between the face and the left deck (over the chest): the whole head, eyes
		# included, stays visible while the plate still clears the Board and the Zone.
		var deck := _rect("deck_a")
		var y := maxf(board.end.y + 1.0, deck.position.y - ORDER_PLATE_HEIGHT - 3.0)
		return Rect2(x, y, portrait_width, ORDER_PLATE_HEIGHT)
	# No hero on screen: right under the Board, as high as possible in the empty column.
	return Rect2(x, board.end.y + 1.0, portrait_width, ORDER_PLATE_HEIGHT)

func _build_order_plate(parent: Control) -> void:
	_order_plate = null
	_order_plate_art = null
	_order_progress_label = null
	_order_moves_label = null
	_order_mini = null
	if parent == null or controller == null:
		return
	if controller.get_active_order().is_empty():
		return
	var rect := _order_plate_rect()
	var plate := Control.new()
	plate.name = "OrderPlate"
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.z_index = ORDER_PLATE_Z
	_place(plate, rect)
	parent.add_child(plate)
	_order_plate = plate
	var art := TextureRect.new()
	art.name = "OrderPlateArt"
	art.texture = MechanicArt.order_plate_texture()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.position = Vector2.ZERO
	art.size = rect.size
	plate.add_child(art)
	_order_plate_art = art
	var progress := Label.new()
	progress.name = "OrderProgress"
	progress.text = "0/1"
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progress.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTypography.apply_role(progress, UiTypography.Role.HUD_NUMBER, 14)
	progress.add_theme_color_override("font_color", Color("#3a2410"))
	plate.add_child(progress)
	_order_progress_label = progress
	var moves := Label.new()
	moves.name = "OrderMoves"
	moves.text = ""
	moves.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	moves.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	moves.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTypography.apply_role(moves, UiTypography.Role.META, 10)
	moves.add_theme_color_override("font_color", Color("#6b2f1f"))
	plate.add_child(moves)
	_order_moves_label = moves
	_sync_order_plate()

func _make_order_mini(order_type: String, size: Vector2) -> Control:
	var mini := Control.new()
	mini.name = "OrderMiniCard"
	mini.size = size
	mini.custom_minimum_size = size
	mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini.set_meta("order_type", order_type)
	if order_type == LevelMechanics.ANY_HERO:
		var icon := TextureRect.new()
		icon.name = "OrderHeroEmblem"
		icon.texture = MechanicArt.hero_emblem_texture()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.position = Vector2.ZERO
		icon.size = size
		mini.add_child(icon)
	else:
		var card := _make_card_rect(order_type, 0, size, false)
		card.position = Vector2.ZERO
		card.size = size
		mini.add_child(card)
	return mini

func _order_type_label(order_type: String) -> String:
	if order_type == LevelMechanics.ANY_HERO:
		return Localizer.t("order_any_hero")
	var key := "order_type_" + order_type
	if Localizer.STRINGS.has(key):
		return Localizer.t(key)
	return order_type.capitalize()

func _order_request_text(order: Dictionary) -> String:
	var order_type := str(order.get("type", ""))
	var type_label := _order_type_label(order_type)
	var trios := int(order.get("trios", 1))
	var within := int(order.get("within", 0))
	if within > 0:
		if trios == 1 and within == 1:
			return Localizer.t("order_trios_within_one_one_move") % type_label
		if trios == 1:
			return Localizer.t("order_trios_within_one") % [type_label, within]
		if within == 1:
			return Localizer.t("order_trios_within_one_move") % [trios, type_label]
		return Localizer.t("order_trios_within") % [trios, type_label, within]
	if trios == 1:
		return Localizer.t("order_trios_one") % type_label
	return Localizer.t("order_trios") % [trios, type_label]

func _order_signature(order: Dictionary) -> String:
	return "%s|%d|%d" % [str(order.get("type", "")), int(order.get("trios", 1)), int(order.get("within", 0))]

# --- F6b first-time mechanic tutorials ------------------------------------------------
func _prepare_mechanic_tutorial_queue() -> void:
	mechanic_tutorials_pending.clear()
	mechanic_tutorials_spoken.clear()
	last_mechanic_tutorial = ""
	_mechanic_tutorial_current = ""
	mechanic_tutorials_active = false
	if controller == null:
		return
	var mechanics: LevelMechanics = controller.get_mechanics()
	var present: Array[String] = []
	if mechanics.veil_buried > 0.0:
		present.append("tut_veil_buried")
	if mechanics.veil_blind > 0:
		present.append("tut_veil_blind")
	if mechanics.has_joker():
		present.append("tut_joker")
	if mechanics.locks_vine > 0:
		present.append("tut_lock_vine")
	if not mechanics.locks_stone.is_empty():
		present.append("tut_lock_stone")
	if mechanics.has_orders():
		present.append("tut_order")
	if mechanics.has_gust():
		present.append("tut_gust")
	if mechanics.has_invasion():
		present.append("tut_invasion")
	if int(controller.clearing_capacity) < 7:
		present.append("tut_small_zone")
	for key in MECHANIC_TUTORIAL_ORDER:
		if present.has(key) and Game.progress.hint_count(key) == 0:
			mechanic_tutorials_pending.append(key)

func _run_mechanic_tutorial_queue() -> void:
	if controller == null or _tutorial != null or _ended:
		mechanic_tutorials_active = false
		return
	mechanic_tutorials_active = true
	if not deal_complete:
		await deal_finished
	if not is_inside_tree() or _ended:
		mechanic_tutorials_active = false
		return
	while not mechanic_tutorials_pending.is_empty() and is_inside_tree() and not _ended and _tutorial == null:
		var key: String = mechanic_tutorials_pending.pop_front()
		if Game.progress.hint_count(key) > 0:
			continue
		Game.progress.note_hint(key)
		Game.save_progress()
		_mechanic_tutorial_current = key
		last_mechanic_tutorial = key
		mechanic_tutorials_spoken.append(key)
		var text := Localizer.t(key)
		if mascot != null and is_instance_valid(mascot) and mascot.visible:
			mascot.hide_bubble(true)
			mascot.say_text(text, 0.0, "instruction")
			await _wait_for_mechanic_tutorial_bubble()
		else:
			_show_instruction_bubble(text)
			await get_tree().create_timer(INSTRUCTION_SECONDS).timeout
	_mechanic_tutorial_current = ""
	mechanic_tutorials_active = false
	if is_inside_tree() and not _ended and _tutorial == null:
		# The Hero Order request comes after the order tutorial (never at the same time).
		_announce_order_if_new()

func _wait_for_mechanic_tutorial_bubble() -> void:
	if mascot == null or not is_instance_valid(mascot):
		return
	await get_tree().process_frame
	await get_tree().process_frame
	while is_inside_tree() and not _ended and mascot != null and is_instance_valid(mascot) and mascot.bubble_active():
		await get_tree().process_frame

func _skip_mechanic_tutorial_speech() -> void:
	if _mechanic_tutorial_current == "":
		return
	if mascot != null and is_instance_valid(mascot):
		mascot.hide_bubble(true)

func _is_press_event(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).pressed
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		return mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	return false

func _intro_speech() -> void:
	if not _announce_order_if_new():
		_say_instruction()

func _announce_order_if_new() -> bool:
	if controller == null or _tutorial != null or _ended:
		return false
	var order: Dictionary = controller.get_active_order()
	if order.is_empty() or _order_signature(order) == _order_announced_signature:
		return false
	_order_announced_signature = _order_signature(order)
	var text := _order_request_text(order)
	order_announcements.append({
		"type": str(order.get("type", "")),
		"trios": int(order.get("trios", 1)),
		"within": int(order.get("within", 0)),
		"text": text,
	})
	_speak_order_text(text, Mascot.Mood.HAPPY)
	return true

func _speak_order_text(text: String, mood: int = Mascot.Mood.IDLE, seconds: float = 0.0) -> void:
	last_order_speech = text
	order_speech_log.append(text)
	if mascot != null and is_instance_valid(mascot) and not _ended and _tutorial == null:
		if mood != Mascot.Mood.IDLE:
			mascot.set_mood(mood, 2.0)
		mascot.say_text(text, seconds, "")

func _sync_order_plate() -> void:
	if _order_plate == null or not is_instance_valid(_order_plate) or controller == null:
		return
	var active: Dictionary = controller.get_active_order()
	if active.is_empty():
		if _order_plate_pending_hide:
			if not _order_plate_last_order.is_empty():
				var last_trios := int(_order_plate_last_order.get("trios", 1))
				if _order_progress_label != null:
					_order_progress_label.text = "%d/%d" % [last_trios, last_trios]
				if _order_moves_label != null:
					_order_moves_label.visible = false
			_order_plate.visible = true
			return
		_order_plate.visible = false
		_order_plate_last_order = {}
		return
	var order_type := str(active.get("type", ""))
	var trios := int(active.get("trios", 1))
	var progress := int(active.get("progress", 0))
	var within := int(active.get("within", 0))
	var moves_left := int(active.get("moves_left", 0))
	var plate_size := _order_plate.size
	var mini_size := Vector2.ONE * clampf(plate_size.y * 0.46, 22.0, 26.0)
	if _order_mini == null or not is_instance_valid(_order_mini) \
			or str(_order_mini.get_meta("order_type", "")) != order_type \
			or _order_mini.size != mini_size:
		if _order_mini != null and is_instance_valid(_order_mini):
			if _order_mini.get_parent() != null:
				_order_mini.get_parent().remove_child(_order_mini)
			_order_mini.queue_free()
		var mini := _make_order_mini(order_type, mini_size)
		_order_plate.add_child(mini)
		_order_mini = mini
	var inner := Rect2(
		Vector2(plate_size.x * ORDER_PLATE_INNER.position.x, plate_size.y * ORDER_PLATE_INNER.position.y),
		Vector2(plate_size.x * ORDER_PLATE_INNER.size.x, plate_size.y * ORDER_PLATE_INNER.size.y))
	var has_moves := within > 0
	# The mini card and the progress share the top row; the moves line then owns the full
	# parchment width under them, so a long localized count never reaches the rim.
	var mini_y := inner.position.y if has_moves else inner.get_center().y - mini_size.y * 0.5
	if _order_mini != null and is_instance_valid(_order_mini):
		_order_mini.position = Vector2(inner.position.x + 1.0, mini_y)
	var progress_h := 20.0
	var progress_x := inner.position.x + 1.0 + mini_size.x + 3.0
	var progress_y := inner.position.y + (mini_size.y - progress_h) * 0.5 if has_moves \
		else inner.get_center().y - progress_h * 0.5
	var progress_w := maxf(10.0, inner.end.x - progress_x - 1.0)
	if _order_progress_label != null:
		_order_progress_label.position = Vector2(progress_x, progress_y)
		_order_progress_label.size = Vector2(progress_w, progress_h)
		_order_progress_label.text = "%d/%d" % [progress, trios]
		UiTypography.fit_label(_order_progress_label,
			Rect2(Vector2(progress_x, progress_y), Vector2(progress_w, progress_h)),
			UiTypography.Role.HUD_NUMBER, 14, UiTypography.role_floor(UiTypography.Role.HUD_NUMBER))
	if _order_moves_label != null:
		var band := Rect2(inner.position.x + 1.0, inner.position.y + mini_size.y if has_moves else inner.position.y,
			inner.size.x - 2.0, inner.end.y - mini_y - (mini_size.y if has_moves else 0.0))
		var moves_h := minf(15.0, band.size.y)
		var moves_rect := Rect2(band.position + Vector2(0.0, (band.size.y - moves_h) * 0.5),
			Vector2(band.size.x, moves_h))
		_order_moves_label.position = moves_rect.position
		_order_moves_label.size = moves_rect.size
		_order_moves_label.visible = has_moves
		if has_moves:
			_order_moves_label.text = Localizer.t("order_moves_left_one") if moves_left == 1 \
				else Localizer.t("order_moves_left") % moves_left
			UiTypography.fit_label(_order_moves_label, moves_rect,
				UiTypography.Role.META, 10, UiTypography.role_floor(UiTypography.Role.META))
	_order_plate.visible = true
	_order_plate.set_meta("order_type", order_type)
	_order_plate.set_meta("order_progress", progress)
	_order_plate.set_meta("order_trios", trios)
	_order_plate.set_meta("within", within)
	_order_plate.set_meta("moves_left", moves_left)
	_order_plate_last_order = active.duplicate()

func _apply_order_result(result: Dictionary) -> void:
	if controller == null or _order_plate == null or not is_instance_valid(_order_plate):
		return
	var events: Array = result.get("order_events", [])
	var next_order: Dictionary = result.get("active_order", {})
	var completed_now := events.has("order_completed")
	var failed_now := events.has("order_failed")
	_order_announce_token += 1
	if completed_now:
		_show_order_time_bonus()
		_flash_order_plate()
		_speak_order_text(Localizer.t("order_done"), Mascot.Mood.HAPPY, 2.0)
	if failed_now:
		_speak_order_text(Localizer.t("order_failed"), Mascot.Mood.WORRIED, 2.0)
	if completed_now or failed_now:
		if next_order.is_empty():
			_order_plate_pending_hide = true
			_sync_order_plate()
			get_tree().create_timer(0.5).timeout.connect(_finish_order_plate_hide)
		else:
			_order_announced_signature = ""
			_schedule_order_announcement(ORDER_REQUEST_DELAY_SECONDS)
	_sync_order_plate()

func _finish_order_plate_hide() -> void:
	if not is_inside_tree():
		return
	_order_plate_pending_hide = false
	_sync_order_plate()

func _schedule_order_announcement(delay: float) -> void:
	var token := _order_announce_token
	get_tree().create_timer(delay).timeout.connect(func():
		if not is_inside_tree() or token != _order_announce_token or _ended:
			return
		_order_announced_signature = ""
		_announce_order_if_new()
	)

func _flash_order_plate() -> void:
	if _order_plate == null or not is_instance_valid(_order_plate):
		return
	order_plate_flashes += 1
	_order_plate.set_meta("flash_count", order_plate_flashes)
	if _order_plate.has_meta("order_flash_tween"):
		var previous = _order_plate.get_meta("order_flash_tween")
		if previous is Tween and (previous as Tween).is_valid():
			(previous as Tween).kill()
	_order_plate.modulate = Color.WHITE
	_order_plate.pivot_offset = _order_plate.size * 0.5
	var tween := _order_plate.create_tween()
	_order_plate.set_meta("order_flash_tween", tween)
	tween.tween_property(_order_plate, "modulate", Color(1.7, 1.45, 0.72, 1.0), 0.12)
	tween.parallel().tween_property(_order_plate, "scale", Vector2(1.08, 1.08), 0.12)
	tween.tween_property(_order_plate, "modulate", Color.WHITE, 0.32)
	tween.parallel().tween_property(_order_plate, "scale", Vector2.ONE, 0.32)

func _show_order_time_bonus() -> void:
	var anchor: Vector2
	if _order_plate != null and is_instance_valid(_order_plate):
		anchor = _order_plate.get_global_rect().get_center()
	else:
		anchor = _global_layout_rect("plaque").get_center()
	var label := Label.new()
	label.name = "OrderTimeBonus"
	label.text = Localizer.t("order_time_bonus")
	label.z_index = 1900
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size = Vector2(64.0, 22.0)
	label.position = anchor - global_position - label.size * 0.5
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", GOLD)
	label.add_theme_color_override("font_outline_color", Color("#3a1e08"))
	label.add_theme_constant_override("outline_size", 4)
	add_child(label)
	order_bonus_popups += 1
	last_order_bonus_text = label.text
	label.modulate = Color.WHITE
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 16.0, ORDER_BONUS_POPUP_SECONDS) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, ORDER_BONUS_POPUP_SECONDS).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(label.queue_free)

# --- Vendaval + Invasao (spec 4.1 / 4.2 / 6.4 / 6.5) --------------------------------------
func _gust_counter_rect() -> Rect2:
	var side := GUST_COUNTER_SIDE
	if _is_landscape:
		# Top-left HUD row, between the Back button and the Board frame (above the clock).
		# The hero rect starts at y=100 and the bubble band is pushed right of the counter, so
		# this slot never touches the hero, the clock, the board frame or the bubble.
		var x := _rect("back").end.x + 4.0
		var board_left := _rect("board_frame").position.x
		if board_left > 0.0:
			x = minf(x, maxf(2.0, board_left - side - 4.0))
		return Rect2(x, 4.0, side, side)
	# Portrait: right of the clock in the top HUD row, between the clock and the wordmark.
	var clock := _rect("clock_pill")
	var logo := _rect("logo")
	var x := clock.end.x + 3.0
	if logo.has_area():
		x = minf(x, logo.position.x - 3.0 - side)
	x = maxf(2.0, x)
	var y := maxf(2.0, (clock.size.y - side) * 0.5)
	return Rect2(x, y, side, side)

func _build_gust_counter(parent: Control) -> void:
	_gust_counter = null
	_gust_counter_signature = ""
	_gust_counter_was_next = false
	if parent == null or controller == null:
		return
	var state: Dictionary = controller.get_game_state()
	if int(state.get("moves_until_gust", 0)) <= 0:
		return
	var rect := _gust_counter_rect()
	var root := Control.new()
	root.name = "GustCounter"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.z_index = ORDER_PLATE_Z
	_place(root, rect)
	parent.add_child(root)
	_gust_counter = root
	var art := TextureRect.new()
	art.name = "GustCounterArt"
	art.texture = MechanicArt.gust_counter_texture()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.position = Vector2.ZERO
	art.size = rect.size
	root.add_child(art)
	var label := Label.new()
	label.name = "GustCounterNumber"
	label.text = str(int(state.get("moves_until_gust", 0)))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = Vector2.ZERO
	label.size = rect.size
	var counter_inner := Rect2(rect.size * 0.25, rect.size * 0.50)
	UiTypography.fit_label(label, counter_inner, UiTypography.Role.HUD_NUMBER,
		maxi(UiTypography.role_floor(UiTypography.Role.HUD_NUMBER), int(round(rect.size.y * 0.44))),
		UiTypography.role_floor(UiTypography.Role.HUD_NUMBER))
	label.add_theme_color_override("font_color", Color("#fff1d2"))
	label.add_theme_color_override("font_outline_color", Color("#2a1608"))
	label.add_theme_constant_override("outline_size", 3)
	root.add_child(label)

func _sync_field_hud() -> void:
	if controller == null:
		return
	var state: Dictionary = controller.get_game_state()
	_sync_gust_counter_state(int(state.get("moves_until_gust", 0)), bool(state.get("gust_next", false)))
	_sync_invasion_warning_state(str(state.get("invasion_warning_deck", "")))

func _sync_gust_counter_state(moves: int, gust_next: bool) -> void:
	if _gust_counter == null or not is_instance_valid(_gust_counter):
		return
	_gust_counter.visible = moves > 0
	var signature := "%d|%s" % [moves, str(gust_next)]
	if signature == _gust_counter_signature:
		return
	_gust_counter_signature = signature
	_gust_counter.set_meta("moves_until_gust", moves)
	_gust_counter.set_meta("gust_next", gust_next)
	var label := _gust_counter.get_node_or_null("GustCounterNumber") as Label
	if label != null:
		label.text = str(maxi(0, moves))
	if gust_next and not _gust_counter_was_next:
		_pulse_gust_counter()
	_gust_counter_was_next = gust_next

func _pulse_gust_counter() -> void:
	if _gust_counter == null or not is_instance_valid(_gust_counter):
		return
	gust_counter_pulses += 1
	_gust_counter.set_meta("pulse_count", gust_counter_pulses)
	_gust_counter.set_meta("pulsing", true)
	if _gust_counter.has_meta("pulse_tween"):
		var previous = _gust_counter.get_meta("pulse_tween")
		if previous is Tween and (previous as Tween).is_valid():
			(previous as Tween).kill()
	_gust_counter.pivot_offset = _gust_counter.size * 0.5
	_gust_counter.scale = Vector2.ONE
	var tween := _gust_counter.create_tween()
	_gust_counter.set_meta("pulse_tween", tween)
	tween.tween_property(_gust_counter, "scale", Vector2(1.22, 1.22), 0.14) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_gust_counter, "scale", Vector2.ONE, 0.23) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func():
		if is_instance_valid(_gust_counter):
			_gust_counter.set_meta("pulsing", false)
	)

func _play_gust_effect() -> void:
	gust_effects_played += 1
	var sheet := load(AmbientLayer.WIND_SHEET) as Texture2D
	if sheet == null:
		return
	var layer := Control.new()
	layer.name = "GustFx"
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.z_index = 5
	add_child(layer)
	var board_rect := _rect("board_frame")
	var area := Rect2(board_rect.position + _layout_origin(), board_rect.size)
	if not area.has_area():
		area = Rect2(Vector2.ZERO, get_viewport_rect().size)
	var facing := 1.0 if gust_effects_played % 2 == 1 else -1.0
	for i in 2:
		var sprite := Sprite2D.new()
		sprite.name = "GustSprite%d" % i
		sprite.texture = sheet
		sprite.hframes = AmbientLayer.WIND_GRID.x
		sprite.vframes = AmbientLayer.WIND_GRID.y
		sprite.frame = AmbientLayer.WIND_STREAK_FRAMES[(gust_effects_played + i) % AmbientLayer.WIND_STREAK_FRAMES.size()]
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var material := ShaderMaterial.new()
		material.shader = AmbientLayer.GUST_SHADER
		material.set_shader_parameter("cell_size", AmbientLayer.WIND_CELL)
		material.set_shader_parameter("tint", Color(0.82, 0.92, 1.0, 1.0))
		material.set_shader_parameter("progress", 0.0)
		material.set_shader_parameter("alpha", 0.0)
		sprite.material = material
		var scale_factor := 0.72 + 0.12 * float(i)
		sprite.scale = Vector2(scale_factor * facing, scale_factor)
		var start_x := area.position.x - 120.0 if facing > 0.0 else area.end.x + 120.0
		var travel := (area.size.x + 200.0) * facing
		sprite.position = Vector2(start_x, area.position.y + area.size.y * (0.34 + 0.28 * float(i)))
		layer.add_child(sprite)
		var duration := GUST_EFFECT_SECONDS - 0.1 * float(i)
		var tween := sprite.create_tween()
		tween.set_parallel(true)
		tween.tween_property(sprite, "position:x", start_x + travel, duration) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_method(func(value: float): material.set_shader_parameter("progress", value), 0.0, 1.0, duration)
		tween.tween_method(func(value: float): material.set_shader_parameter("alpha", minf(1.0, sin(PI * value) * 0.72)), 0.0, 1.0, duration)
		tween.chain().tween_callback(sprite.queue_free)
	var cleanup := layer.create_tween()
	cleanup.tween_interval(GUST_EFFECT_SECONDS + 0.15)
	cleanup.tween_callback(func():
		if is_instance_valid(layer):
			layer.queue_free()
	)

func _sync_invasion_warning_state(deck: String) -> void:
	if deck == invasion_warning_deck and (deck == "" or (_invasion_warning_node != null and is_instance_valid(_invasion_warning_node))):
		return
	if deck == "":
		_clear_invasion_warning()
		invasion_warning_deck = ""
		return
	_clear_invasion_warning()
	var btn := deck_a_btn if deck == "a" else deck_b_btn
	if not is_instance_valid(btn) or btn.get_parent() == null:
		invasion_warning_deck = ""
		return
	var slot := btn.get_parent() as Control
	if slot == null:
		invasion_warning_deck = ""
		return
	invasion_warning_deck = deck
	var mark := TextureRect.new()
	mark.name = "InvasionWarning"
	mark.texture = MechanicArt.invasion_warning_texture()
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var side := clampf(minf(slot.size.x, slot.size.y) * 0.36, 18.0, 26.0)
	mark.size = Vector2.ONE * side
	# The deck count badge owns the face's top-right corner: the warning sits on the opposite
	# edge (left, vertically centred) so neither the shield nor the number hides the other.
	var face: Rect2 = btn.get_meta("face_rect", Rect2(Vector2.ZERO, btn.size))
	mark.position = btn.position + face.position + Vector2(2.0, (face.size.y - side) * 0.5)
	mark.z_index = 20
	mark.set_meta("deck", deck)
	slot.add_child(mark)
	_invasion_warning_node = mark
	_invasion_warning_slot = slot
	invasion_warning_shakes += 1
	invasion_warning_events.append({"deck": deck})
	_shake_invasion_deck(slot, mark)

func _clear_invasion_warning() -> void:
	if _invasion_warning_shake_tween != null and _invasion_warning_shake_tween.is_valid():
		_invasion_warning_shake_tween.kill()
	_invasion_warning_shake_tween = null
	if _invasion_warning_slot != null and is_instance_valid(_invasion_warning_slot):
		var slot := _invasion_warning_slot
		if slot.has_meta("invasion_shake_tween"):
			var previous = slot.get_meta("invasion_shake_tween")
			if previous is Tween and (previous as Tween).is_valid():
				(previous as Tween).kill()
			slot.remove_meta("invasion_shake_tween")
		slot.rotation = 0.0
		slot.set_meta("invasion_shaking", false)
	if _invasion_warning_node != null and is_instance_valid(_invasion_warning_node):
		if _invasion_warning_node.get_parent() != null:
			_invasion_warning_node.get_parent().remove_child(_invasion_warning_node)
		_invasion_warning_node.queue_free()
	_invasion_warning_node = null
	_invasion_warning_slot = null

func _shake_invasion_deck(slot: Control, mark: Control) -> void:
	if slot == null or not is_instance_valid(slot):
		return
	if slot.has_meta("invasion_shake_tween"):
		var previous = slot.get_meta("invasion_shake_tween")
		if previous is Tween and (previous as Tween).is_valid():
			(previous as Tween).kill()
	slot.pivot_offset = slot.size * 0.5
	slot.rotation = 0.0
	slot.set_meta("invasion_shaking", true)
	if mark != null and is_instance_valid(mark):
		mark.set_meta("shaking", true)
	var tween := slot.create_tween()
	slot.set_meta("invasion_shake_tween", tween)
	_invasion_warning_shake_tween = tween
	var step := INVASION_WARNING_SHAKE_SECONDS / 6.0
	for angle in [-0.075, 0.075, -0.055, 0.045, -0.025, 0.0]:
		tween.tween_property(slot, "rotation", float(angle), step)
	tween.tween_callback(func():
		if is_instance_valid(slot):
			slot.set_meta("invasion_shaking", false)
			slot.rotation = 0.0
		if is_instance_valid(mark):
			mark.set_meta("shaking", false)
	)

func _pick(landscape_value, portrait_value):
	return landscape_value if _is_landscape else portrait_value

func _rect(name: String) -> Rect2:
	return _layout.get("rects", {}).get(name, Rect2())

func _place(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size

# A plain decorative picture at an exact size (never takes input).
func _make_art(node_name: String, texture: Texture2D, rect: Rect2, _hires: bool = false) -> TextureRect:
	var art := TextureRect.new()
	art.name = node_name
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	# Painted icons and plaques keep their source proportions in the fixed HUD boxes.
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(art, rect)
	return art

# A cached, pre-rendered soft drop shadow for a painted/pixel-art control. The alpha
# blur is baked once by UiHelpers.shadow_texture, so this costs one textured quad.
func _make_drop_shadow(texture: Texture2D, rect: Rect2, softness: float = 1.8, strength: float = 0.35) -> TextureRect:
	var shadow_tex := UiHelpers.shadow_texture(texture, softness, strength)
	if shadow_tex == null:
		return null
	var shadow := _make_art("Shadow", shadow_tex, rect, true)
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return shadow

# A 9-sliced painted panel from UiHelpers' alpha-cropped data: the carved corners
# keep their shape, the border never squashes, and nothing is stretched diagonally.
func _make_nine_patch_art(node_name: String, frame_data: Dictionary, rect: Rect2) -> NinePatchRect:
	# Oversampled bake drawn scaled down, so the panel stays sharp on 2x+ windows.
	var art := UiHelpers.nine_patch_rect(frame_data, rect.size)
	art.name = node_name
	return art

func _ensure_frame_border(data: Dictionary, target_size: Vector2, minimum: int) -> Dictionary:
	# Alpha-run detection can see only the thin centerline of a painted bevel. Keep at least
	# the visible 12 design-pixel rim fixed so the shade/cards never occupy the copper corners.
	if data.is_empty() or data.get("texture") == null:
		return data
	var texture := data["texture"] as Texture2D
	var texture_limit_x := maxi(1, texture.get_width() / 2 - 1)
	var texture_limit_y := maxi(1, texture.get_height() / 2 - 1)
	var margins: Rect2i = data.get("margins", Rect2i())
	var left := clampi(maxi(margins.position.x, minimum), 1, texture_limit_x)
	var top := clampi(maxi(margins.position.y, minimum), 1, texture_limit_y)
	var right := clampi(maxi(margins.size.x, minimum), 1, texture_limit_x)
	var bottom := clampi(maxi(margins.size.y, minimum), 1, texture_limit_y)
	if left + right >= int(target_size.x):
		left = mini(left, int(target_size.x * 0.25))
		right = mini(right, int(target_size.x * 0.25))
	if top + bottom >= int(target_size.y):
		top = mini(top, int(target_size.y * 0.25))
		bottom = mini(bottom, int(target_size.y * 0.25))
	margins = Rect2i(left, top, right, bottom)
	data["margins"] = margins
	data["inner"] = Rect2(
		left, top,
		maxf(1.0, target_size.x - left - right),
		maxf(1.0, target_size.y - top - bottom))
	if data.has("hires_texture"):
		var factor := float(data.get("oversample", 1.0))
		var hires := data["hires_texture"] as Texture2D
		data["hires_margins"] = Rect2i(
			roundi(left * factor), roundi(top * factor),
			mini(hires.get_width() / 2, roundi(right * factor)),
			mini(hires.get_height() / 2, roundi(bottom * factor)))
	return data

# The Clearing Zone bar: the new painted plank, alpha-cropped and 9-sliced so the
# carved end caps stay intact and the slots can use the wooden hole.
func _zone_bar_data(rect: Rect2) -> Dictionary:
	var margins := ZONE_BAR_MARGINS_LANDSCAPE if _is_landscape else ZONE_BAR_MARGINS
	return UiHelpers.trimmed_nine_patch(
		UiHelpers.hires_texture(ZONE_BAR_ART), rect.size, margins, "zone_bar", true)

# Clearing Zone art: landscape = sliced strip (caps and diamonds undistorted), portrait = the whole
# panel at its native proportion.
func _zone_art_node(rect: Rect2) -> TextureRect:
	if _is_landscape:
		return UiHelpers.sliced_bar(UiHelpers.hires_texture(ZONE_LANDSCAPE_ART), rect.size, ZONE_LANDSCAPE_SLICES, "zone_landscape")
	return UiHelpers.fitted_art(UiHelpers.hires_texture(ZONE_PORTRAIT_ART), rect.size, "zone_portrait")

func _reserve_art_node(rect: Rect2) -> TextureRect:
	if _is_landscape:
		return UiHelpers.sliced_bar(UiHelpers.hires_texture(RESERVE_LANDSCAPE_ART), rect.size, RESERVE_LANDSCAPE_SLICES, "reserve_landscape")
	return UiHelpers.fitted_art(UiHelpers.hires_texture(RESERVE_PORTRAIT_ART), rect.size, "reserve_portrait")

# Where the Reserve's cards live inside its box (local coordinates): about 12% in from the painted border.
func _reserve_inner_rect(rect: Rect2) -> Rect2:
	if _is_landscape:
		var cap := RESERVE_LANDSCAPE_CAP_SRC * rect.size.y / RESERVE_LANDSCAPE_ART_TRIM_HEIGHT * 0.6
		return Rect2(cap, rect.size.y * RESERVE_LANDSCAPE_INNER_Y, maxf(8.0, rect.size.x - cap * 2.0), rect.size.y * (1.0 - 2.0 * RESERVE_LANDSCAPE_INNER_Y))
	return Rect2(rect.size.x * RESERVE_PORTRAIT_INNER.position.x, rect.size.y * RESERVE_PORTRAIT_INNER.position.y,
		rect.size.x * RESERVE_PORTRAIT_INNER.size.x, rect.size.y * RESERVE_PORTRAIT_INNER.size.y)

# A flat button showing a picture at an exact size; it nudges down one pixel while pressed
# and brightens on hover.
func _make_icon_button(node_name: String, texture: Texture2D, rect: Rect2, hires: bool = false, inset: float = 0.0) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	_make_flat_button_compact(btn)
	_place(btn, rect)
	var icon_rect := Rect2(Vector2(inset, inset), rect.size - Vector2(inset, inset) * 2.0)
	var shadow := _make_drop_shadow(texture, Rect2(icon_rect.position + Vector2(1, 1), icon_rect.size), 1.5, 0.35)
	if shadow != null:
		btn.add_child(shadow)
	var icon := _make_art("Icon", texture, icon_rect, hires)
	btn.add_child(icon)
	btn.button_down.connect(func(): icon.position.y = inset + 1.0)
	btn.button_up.connect(func(): icon.position.y = inset)
	btn.mouse_entered.connect(func(): icon.modulate = Color(1.18, 1.18, 1.18))
	btn.mouse_exited.connect(func(): icon.modulate = Color.WHITE)
	return btn

func _build_hud(parent: Control) -> void:
	var hud := Control.new()
	hud.name = "Hud"
	hud.z_index = 8
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Portrait owns the full screen for safe z-order; landscape only needs a header row.
	_place(hud, _layout["hud"])
	parent.add_child(hud)

	# Portrait header icons are small (the 44 px touch area stays); landscape keeps its badges.
	# The back button and the pause button share one icon box, inset and hover/press behaviour.
	var header_inset := PORTRAIT_HEADER_ICON_INSET if not _is_landscape else 10.0
	var back := _make_icon_button("BackButton", UiHelpers.hires_texture(BACK_ARROW_ART), _rect("back"), true,
		header_inset if header_inset > 0.0 else 3.0)
	back.tooltip_text = Localizer.t("back")
	back.pressed.connect(_on_back)
	hud.add_child(back)

	# The Endless label ("Endless · Round 12") is wider than "Level 6": in the narrow portrait
	# title slot it wraps onto two lines.
	level_label = Label.new()
	level_label.name = "Title"
	if _endless != null:
		level_label.text = Localizer.t("endless_round") % _endless.current_round
	else:
		level_label.text = "%s %s" % [Localizer.t("level"), _level_id]
	level_label.add_theme_font_size_override("font_size", 14 if _is_landscape else 10)
	level_label.add_theme_color_override("font_color", TEXT_PRIMARY)
	UiHelpers.add_text_shadow(level_label)
	level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not _is_landscape:
		level_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(level_label, _rect("level_title"))
	level_label.visible = not _rect("level_title").size.is_zero_approx()
	hud.add_child(level_label)

	# Portrait has no help button in the top bar (empty rect): Help is a row of the settings overlay.
	if _rect("help").has_area():
		var help_texture := UiHelpers.hires_texture(V2_HELP_ART)
		var help := _make_icon_button(
			"HelpButton", help_texture, _rect("help"), true, 2.0)
		help.tooltip_text = Localizer.t("help")
		help.pressed.connect(_on_help)
		hud.add_child(help)

	# W1.1: the pause button takes the gear's slot (same octagonal frame); Settings are the Options
	# row inside the pause menu.
	var pause_texture := UiHelpers.hires_texture(PAUSE_ICON_ART)
	var pause_button := _make_icon_button("PauseButton", pause_texture, _rect("gear"), true, header_inset if header_inset > 0.0 else 3.0)
	pause_button.tooltip_text = Localizer.t("pause")
	pause_button.pressed.connect(_on_back)
	hud.add_child(pause_button)

	_sound_icon = null
	var sound := _make_icon_button("SoundButton", _sound_texture(), _rect("sound"), true, header_inset if header_inset > 0.0 else 2.0)
	_sound_icon = sound.get_node("Icon") as TextureRect
	_sound_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# Landscape reference: the speaker is pulled slightly towards Pause, closing the visual gap
	# between the two icons; the 44 px touch area itself does not move. Portrait keeps its layout.
	if _is_landscape:
		for child_name in ["Shadow", "Icon"]:
			var child := sound.get_node_or_null(child_name) as Control
			if child != null:
				child.position.x -= SOUND_ICON_LEFT_NUDGE
	sound.pressed.connect(_on_sound_toggle)
	hud.add_child(sound)

	var logo := _make_logo()
	if logo != null:
		hud.add_child(logo)
	_build_hud_pills(hud)

# The Claw & Crown wordmark: intrinsic aspect inside its footer slot, centred and never
# stretched. Returns null when the art is missing (the HUD then simply has no logo).
func _make_logo() -> Control:
	var texture := UiHelpers.hires_texture(LOGO_ART)
	if texture == null:
		return null
	var logo := TextureRect.new()
	logo.name = "Logo"
	logo.texture = texture
	logo.set_meta("source_path", LOGO_ART)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(logo, _rect("logo"))
	return logo

# The same octagonal gold speaker the Options use (music_on / music_off), so the Level and the
# Settings show one face for sound.
func _sound_texture() -> Texture2D:
	return UiHelpers.hires_texture(SettingsUi.MUSIC_ON_ART if Game.sound_enabled() else SettingsUi.MUSIC_OFF_ART)

func _on_sound_toggle() -> void:
	Game.set_sound(not Game.sound_enabled())
	if _sound_icon != null and is_instance_valid(_sound_icon):
		_sound_icon.texture = _sound_texture()

# One brown plate of the kit with a label centred on it (the plate itself is 64x32 and its
# drawn body sits a little above the middle, so the label box is offset to match).
func _make_pill(node_name: String, rect: Rect2) -> NinePatchRect:
	var pill := NinePatchRect.new()
	pill.name = node_name
	pill.texture = UiHelpers.kit_texture("pill")
	pill.patch_margin_left = 9
	pill.patch_margin_top = 8
	pill.patch_margin_right = 9
	pill.patch_margin_bottom = 8
	pill.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(pill, rect)
	return pill

func _make_pill_label(pill: Control, text: String, font_size: int, color: Color, symbols: bool = false, inset_left: float = 0.0, text_rect: Rect2 = Rect2()) -> Label:
	var label := UiHelpers.symbol_label(text, font_size) if symbols else Label.new()
	if not symbols:
		label.text = text
		label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	UiHelpers.add_text_shadow(label, 2)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if text_rect.has_area():
		_place(label, text_rect)
	else:
		_place(label, Rect2(inset_left, 3.0, pill.size.x - inset_left - 4.0, pill.size.y - 6.0))
	pill.add_child(label)
	return label

# Clock plate (the stopwatch badge stuck on its left end), then the live stars plaque
# (Endless: the run score plate instead).
func _build_hud_pills(hud: Control) -> void:
	var clock_rect := _rect("clock_pill")
	var clock_texture := UiHelpers.hires_texture(CLOCK_PLANK_ART)
	var clock_pill := _make_art("ClockPill", clock_texture, clock_rect, true)
	# Landscape draws the plank from its top-left corner at a tuned scale; the shadow follows
	# the scaled (visual) box so it never peeks out from under it.
	var clock_scale := float(_layout.get("clock_scale", 1.0))
	clock_pill.pivot_offset = Vector2.ZERO
	clock_pill.scale = Vector2(clock_scale, clock_scale)
	var shadow_size := clock_rect.size * clock_scale
	var clock_shadow := _make_drop_shadow(
		clock_texture, Rect2(clock_rect.position + Vector2(1.0, 2.0), shadow_size - Vector2(1.0, 2.0)), 1.5, 0.28)
	if clock_shadow != null:
		clock_shadow.name = "ClockShadow"
		hud.add_child(clock_shadow)
	hud.add_child(clock_pill)
	timer_label = _make_pill_label(clock_pill, "00:00", int(_layout.get("clock_font", 12)), TEXT_PRIMARY, false, float(_layout["clock_text_inset"]))
	if _layout.has("clock_text_rect"):
		_place(timer_label, _layout["clock_text_rect"])
	clock_pill.add_child(_make_art("Stopwatch", UiHelpers.hud_texture("icon_stopwatch"), _rect("stopwatch_in_pill"), true))

	if _endless != null:
		stars_row = null
		stars_base = null
		stars_overlay = null
		var score_rect := _rect("score_pill")
		var score := Control.new()
		score.name = "ScorePill"
		_place(score, score_rect)
		var plate := UiHelpers.plate(score, ENDLESS_SCORE_PLATE_ART, Rect2(Vector2.ZERO, score_rect.size), ENDLESS_SCORE_PLATE_MARGINS)
		var plate_rect: Rect2 = plate.get_meta("fitted_rect")
		var score_texture := UiHelpers.hires_texture(ENDLESS_SCORE_PLATE_ART)
		var score_shadow := _make_drop_shadow(score_texture, Rect2(score_rect.position + plate_rect.position, plate_rect.size).grow(1.0), 1.5, 0.35) if score_texture != null else null
		if score_shadow != null:
			hud.add_child(score_shadow)
		hud.add_child(score)
		score_label = _make_pill_label(score, _score_text(), 14, GOLD, true, 0.0, plate_rect.grow(-2.0))
		score_label.name = "ScoreAccessibleText"
		score_label.modulate.a = 0.0
		var score_text := HBoxContainer.new()
		score_text.name = "ScoreText"
		score_text.alignment = BoxContainer.ALIGNMENT_CENTER
		score_text.add_theme_constant_override("separation", 3)
		score_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var score_text_rect := plate_rect.grow(-2.0)
		score_text_rect.position.y += 1.2
		_place(score_text, score_text_rect)
		score.add_child(score_text)
		var score_symbol := UiHelpers.symbol_label("✦", 14)
		score_symbol.name = "ScoreSymbol"
		score_symbol.add_theme_color_override("font_color", GOLD)
		UiHelpers.add_text_shadow(score_symbol, 2)
		score_text.add_child(score_symbol)
		_score_value_label = Label.new()
		_score_value_label.name = "ScoreValue"
		_score_value_label.text = str(_endless.score)
		_score_value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_score_value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UiTypography.apply_role(_score_value_label, UiTypography.Role.HUD_NUMBER, 16)
		_score_value_label.add_theme_color_override("font_color", GOLD)
		UiHelpers.add_text_shadow(_score_value_label, 2)
		score_text.add_child(_score_value_label)
	else:
		score_label = null
		_score_value_label = null
		_build_stars_plaque(hud)
	_build_rim_hints(hud)

# W2.7: two quiet lines on the Board frame's top rim, either side of the stars plaque (score plate in
# Endless). Left: how long the current star count still holds ("3★ por mais 47 s"; campaign only, gone at
# 1 star). Right: the Level's progress, cards still to clear and free Clearing Zone slots, as pack icons
# with numbers (the card, and the same socket the Zone draws for a free slot).
const RIM_HINT_FONT := 11
const RIM_HINT_MIN_FONT := 9
const RIM_HINT_CORNER_GAP := 1.5  # clear of the frame art's corner block (its leaves) by at least this
const RIM_HINT_PLAQUE_GAP := 1.5
const RIM_HINT_BAND_RESERVE := 90.0   # width kept for the "3 stars for X" rim hint when sizing the bubble band
const RIM_HINT_STAR_ICON := 8.0
const RIM_HINT_STAR_ART := "res://assets/ui/map/star.png"
# The empty Clearing Zone socket: a purpose-made card frame (dark inside, gold rim) so it reads
# as a slot at rim size instead of a thin outline or a flat block.
const RIM_HINT_SLOT_ART := "res://assets/ui/hud/icon_slot_empty.png"
# Thin stone band (768x83) behind each rim hint: the text is centred on it and it never reaches
# the stars plaque in the middle.
const INFO_STRIP_ART = "res://assets/ui/hud/info_strip.png"
const INFO_STRIP_ART_SIZE := Vector2(768.0, 83.0)
const INFO_STRIP_FRAME := Rect2(0.049, 0.145, 0.048, 0.145)
const INFO_STRIP_PAD := 3.0  # clear air kept between the glyphs and the painted frame, design px
const INFO_STRIP_HEIGHT_FACTOR := 2.2  # strip height per text line height (frame stays proportional)
const INFO_STRIP_TEXT_NUDGE := 0.5  # the line box paints its ink above centre: settle it back down
var _star_hint: HBoxContainer
var _star_hint_count: Label
var _star_hint_time: Label
var _star_hint_strip: Control
var _progress_hint: HBoxContainer
var _progress_cards: Label
var _progress_cards_icon: TextureRect
var _progress_count_label: Label
var _progress_slots_icon: Control
var _progress_free_label: Label
var _progress_hint_strip: Control
var _rim_hint_signature := ""

func _rim_band() -> Rect2:
	var board := _rect("board_frame")
	return Rect2(board.position.x, board.position.y, board.size.x, LevelLayout.LANDSCAPE_FRAME_HOLE.y)

func _build_rim_hints(hud: Control) -> void:
	_rim_hint_signature = ""
	_star_hint = null
	_progress_hint = null
	_progress_cards = null
	_progress_cards_icon = null
	_progress_count_label = null
	_progress_slots_icon = null
	_progress_free_label = null
	var band := _rim_band()
	var plaque := _rect("score_pill") if _endless != null else _rect("plaque")
	if not band.has_area() or not plaque.has_area():
		return
	# The corner block of the frame art (BoardFrameArt draws it at SCALE, shrunk when the frame is small).
	var board_size := _rect("board_frame").size
	var min_size := BoardFrameArt.minimum_size()
	var corner := BoardFrameArt.CORNER * BoardFrameArt.SCALE * minf(1.0, minf(board_size.x / min_size.x, board_size.y / min_size.y)) + RIM_HINT_CORNER_GAP
	var left := Rect2(band.position.x + corner, band.position.y,
		maxf(0.0, plaque.position.x - RIM_HINT_PLAQUE_GAP - band.position.x - corner), band.size.y)
	var right_x := plaque.end.x + RIM_HINT_PLAQUE_GAP
	var right := Rect2(right_x, band.position.y, maxf(0.0, band.end.x - corner - right_x), band.size.y)
	if _endless == null and left.size.x > 0.0:
		_star_hint_strip = _make_rim_strip("StarTimeStrip")
		_star_hint_strip.visible = false
		hud.add_child(_star_hint_strip)
		_star_hint = _rim_box("StarTimeHint", left, BoxContainer.ALIGNMENT_CENTER)
		_star_hint.set_meta("rim_original_rect", left)
		_star_hint_count = _rim_label("StarTimeCount")
		_star_hint_count.visible = false  # StarsPill already shows the active star count
		_star_hint.add_child(_star_hint_count)
		var star_icon := _rim_icon("StarTimeIcon", RIM_HINT_STAR_ART, Vector2(RIM_HINT_STAR_ICON, RIM_HINT_STAR_ICON))
		star_icon.visible = false
		_star_hint.add_child(star_icon)
		_star_hint_time = _rim_label("StarTimeText")
		_star_hint_time.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_star_hint.add_child(_star_hint_time)
		hud.add_child(_star_hint)
	if right.size.x > 0.0:
		_progress_hint_strip = _make_rim_strip("LevelProgressStrip")
		_progress_hint_strip.visible = false
		hud.add_child(_progress_hint_strip)
		_progress_hint = _rim_box("LevelProgressHint", right, BoxContainer.ALIGNMENT_BEGIN)
		_progress_hint.set_meta("rim_original_rect", right)
		_progress_cards = _rim_label("LevelProgressText")
		_progress_cards.visible = false  # complete localized wording retained for accessibility/tooltips
		_progress_hint.add_child(_progress_cards)
		_progress_cards_icon = _rim_card_icon("LevelProgressCardIcon")
		_progress_hint.add_child(_progress_cards_icon)
		_progress_count_label = _rim_label("LevelProgressCount")
		_progress_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_progress_count_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_progress_hint.add_child(_progress_count_label)
		_progress_slots_icon = _rim_slot_icon("LevelProgressSlotsIcon")
		_progress_hint.add_child(_progress_slots_icon)
		_progress_free_label = _rim_label("LevelProgressFree")
		_progress_free_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_progress_free_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_progress_hint.add_child(_progress_free_label)
		hud.add_child(_progress_hint)
	_update_rim_hints()

func _rim_box(node_name: String, rect: Rect2, alignment: BoxContainer.AlignmentMode) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.name = node_name
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = alignment
	box.add_theme_constant_override("separation", 1)
	box.clip_contents = true
	_place(box, rect)
	return box

func _rim_label(node_name: String) -> Label:
	var label := Label.new()
	label.name = node_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiTypography.apply_role(label, UiTypography.Role.RIM_HINT, RIM_HINT_FONT)
	label.add_theme_color_override("font_color", TEXT_PRIMARY)
	label.add_theme_color_override("font_outline_color", Color(0.12, 0.05, 0.02, 0.95))
	label.add_theme_constant_override("outline_size", 3)
	return label

func _rim_icon(node_name: String, path: String, icon_size: Vector2) -> TextureRect:
	var icon := _make_art(node_name, UiHelpers.hires_texture(path), Rect2(Vector2.ZERO, icon_size), true)
	icon.custom_minimum_size = icon_size
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if path == ZONE_SLOT_FRAME_ART:
		icon.modulate = Color(ZONE_SLOT_TINT.r, ZONE_SLOT_TINT.g, ZONE_SLOT_TINT.b, 1.0)
	return icon

func _rim_card_icon(node_name: String) -> TextureRect:
	var icon := TextureRect.new()
	icon.name = node_name
	icon.texture = CardBackArt.back_texture()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.custom_minimum_size = Vector2(8.0, 9.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return icon

# The free-slot socket at rim size: a dedicated empty card frame (gold rim, dark middle) sampled
# from its full-resolution texture with mipmaps and linear filtering exactly like the card icon
# beside it. No code-drawn pixels, no flat fill.
func _rim_slot_icon(node_name: String) -> TextureRect:
	var icon := TextureRect.new()
	icon.name = node_name
	icon.texture = UiHelpers.hires_texture(RIM_HINT_SLOT_ART)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.custom_minimum_size = Vector2(8.0, 9.0)  # same height as the card icon
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return icon

# "47 s" under a minute, "1:05" from there.
static func _rim_time_text(seconds: int) -> String:
	seconds = maxi(0, seconds)
	return "%d s" % seconds if seconds < 60 else "%d:%02d" % [seconds / 60, seconds % 60]

# Hero Orders bonus (D-O1 / I-6): 10 s off the star clock per completed order, matching
# GameController.calculate_stars. The visible level clock stays the real elapsed time.
func _star_elapsed_seconds() -> float:
	return maxf(0.0, controller.timer.elapsed_seconds() - 10.0 * float(controller.get_orders_completed()))

func _star_bonus_seconds() -> int:
	return 10 * controller.get_orders_completed()

# Whole seconds the current star count still holds (the stars count whole clock seconds, so a star
# goes when the adjusted clock passes its threshold), or -1 when there is nothing left to lose.
func _star_seconds_left(stars: int) -> int:
	var key := "three_stars" if stars == 3 else ("two_stars" if stars == 2 else "")
	if key.is_empty() or not controller.time_thresholds.has(key):
		return -1
	return int(floorf(float(controller.time_thresholds[key]))) - floori(_star_elapsed_seconds())

func _cards_left() -> int:
	return controller.board.remaining_count() + controller.deck_a.remaining_count() + controller.deck_b.remaining_count() \
		+ controller.zone.size() + controller.reserve.size()

func _update_rim_hints() -> void:
	if controller == null:
		return
	var playing := controller.status == GameController.Status.PLAYING or controller.status == GameController.Status.PAUSED
	var stars := controller.calculate_stars(controller.timer.elapsed_seconds())
	var left := _star_seconds_left(stars) if playing else -1
	var cards := _cards_left()
	var free := maxi(0, controller.clearing_capacity - controller.zone.size())
	var signature := "%s|%d|%d|%d|%d|%d|%s|%s|%s|%s" % [str(playing), stars, left, cards, free, _star_bonus_seconds(), Localizer.current, str(_tutorial != null),
		str(_star_hint.size if is_instance_valid(_star_hint) else Vector2.ZERO),
		str(_progress_hint.size if is_instance_valid(_progress_hint) else Vector2.ZERO)]
	if signature == _rim_hint_signature:
		return
	_rim_hint_signature = signature
	if _star_hint != null and is_instance_valid(_star_hint):
		_star_hint.visible = left >= 0 and _tutorial == null  # the tutorial has no stars (W4.1)
		if left >= 0:
			_star_hint_count.text = str(stars)
			_star_hint_time.text = _rim_time_text(left)
			_star_hint.tooltip_text = Localizer.t("hud_star_time") % _star_hint_time.text
			_fit_rim_box(_star_hint, [_star_hint_count, _star_hint_time])
	if _progress_hint != null and is_instance_valid(_progress_hint):
		_progress_hint.visible = _tutorial == null  # hidden with the stars in the tutorial (W4.1)
		_progress_cards.text = Localizer.t("hud_progress_one" if free == 1 else "hud_progress") % [cards, free]
		_progress_hint.tooltip_text = _progress_cards.text
		var parts := _progress_cards.text.split(" · ", false, 1)
		if parts.size() == 2:
			var left_words: PackedStringArray = str(parts[0]).split(" ", false)
			var right_words: PackedStringArray = str(parts[1]).split(" ", false)
			_progress_count_label.text = str(left_words[left_words.size() - 1] if Localizer.current == "pt" else left_words[0])
			_progress_free_label.text = str(right_words[0])
		_fit_rim_box(_progress_hint, [_progress_cards])
	_layout_rim_strip(_star_hint_strip, _star_hint)
	_layout_rim_strip(_progress_hint_strip, _progress_hint)

# The stone band hugs its hint text inside the rim segment: as wide as the row plus the frame
# and 2 px of air, twice as tall as the text so it wraps it, centred on the rim band. The row is
# then re-seated inside the painted frame (not the band), so every glyph and icon keeps its
# clearance whatever the string length or the screen scale.
func _layout_rim_strip(strip: Control, box: HBoxContainer) -> void:
	if strip == null or not is_instance_valid(strip):
		return
	if box == null or not is_instance_valid(box):
		strip.visible = false
		return
	strip.visible = box.visible
	if not box.visible:
		return
	var content_w := 0.0
	var text_h := 0.0
	var count := 0
	for child in box.get_children():
		var control := child as Control
		if control == null or not control.visible:
			continue
		count += 1
		if control is Label:
			var label := control as Label
			var font_size := label.get_theme_font_size("font_size")
			var font := label.get_theme_font("font")
			content_w += font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			text_h = maxf(text_h, font.get_height(font_size))
		else:
			content_w += control.custom_minimum_size.x
			text_h = maxf(text_h, control.custom_minimum_size.y)
	content_w += float(box.get_theme_constant("separation")) * maxf(0.0, count - 1)
	if text_h <= 0.0:
		text_h = box.size.y
	var original_rect: Rect2 = box.get_meta("rim_original_rect", Rect2(box.position, box.size))
	var height := text_h * INFO_STRIP_HEIGHT_FACTOR
	var frame := _rim_strip_frame(height)
	var wanted := Vector2(
		minf(original_rect.size.x, content_w + frame.position.x + frame.size.x + INFO_STRIP_PAD * 2.0),
		height)
	var x := original_rect.position.x
	if box.alignment == BoxContainer.ALIGNMENT_END:
		x = original_rect.position.x + original_rect.size.x - wanted.x
	elif box.alignment == BoxContainer.ALIGNMENT_CENTER:
		x = original_rect.position.x + (original_rect.size.x - wanted.x) * 0.5
	# The band is taller than the rim inset, so it laps the painted frame: keep it on screen.
	var y := maxf(original_rect.position.y, original_rect.position.y + (original_rect.size.y - wanted.y) * 0.5)
	_layout_rim_strip_pieces(strip, Rect2(x, y, wanted.x, wanted.y))
	var inner := Rect2(
		Vector2(x + frame.position.x, y + frame.position.y),
		Vector2(maxf(0.0, wanted.x - frame.position.x - frame.size.x),
			maxf(0.0, wanted.y - frame.position.y - frame.size.y)))
	box.position = inner.position + Vector2(0.0, INFO_STRIP_TEXT_NUDGE)
	box.size = Vector2(inner.size.x, maxf(1.0, inner.size.y - INFO_STRIP_TEXT_NUDGE))
	box.alignment = BoxContainer.ALIGNMENT_CENTER

# Painted frame of the strip, in node pixels: the 768x83 art drawn at the strip height keeps its
# own proportion, so the measured fractions become exact margins.
func _rim_strip_frame(height: float) -> Rect2:
	var baked_h := maxi(1, roundi(height))
	var baked_w := maxi(1, roundi(INFO_STRIP_ART_SIZE.x * float(baked_h) / INFO_STRIP_ART_SIZE.y))
	return Rect2(
		roundi(INFO_STRIP_FRAME.position.x * float(baked_w)),
		roundi(INFO_STRIP_FRAME.position.y * float(baked_h)),
		roundi(INFO_STRIP_FRAME.size.x * float(baked_w)),
		roundi(INFO_STRIP_FRAME.size.y * float(baked_h)))

# The strip draws the original stone band at ONE texel density: both painted ends keep their
# source width and the middle is a 1:1 crop of the band's centre (never stretched). The old
# 9-slice squeezed ~690 source px into ~50 design px, which is what blurred the middle.
func _make_rim_strip(node_name: String) -> Control:
	var strip := Control.new()
	strip.name = node_name
	strip.set_meta("plate_source", INFO_STRIP_ART)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for piece_name in ["CapLeft", "Middle", "CapRight"]:
		var piece := TextureRect.new()
		piece.name = piece_name
		piece.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		piece.stretch_mode = TextureRect.STRETCH_SCALE
		piece.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip.add_child(piece)
	return strip

func _layout_rim_strip_pieces(strip: Control, rect: Rect2) -> void:
	var source := UiHelpers.hires_texture(INFO_STRIP_ART)
	if source == null:
		return
	strip.position = rect.position
	strip.size = rect.size
	var scale := rect.size.y / INFO_STRIP_ART_SIZE.y
	var left_src := INFO_STRIP_FRAME.position.x * INFO_STRIP_ART_SIZE.x
	var right_src := INFO_STRIP_FRAME.size.x * INFO_STRIP_ART_SIZE.x
	var left_w := left_src * scale
	var right_w := right_src * scale
	var middle_w := maxf(0.0, rect.size.x - left_w - right_w)
	var middle_src_w := minf(middle_w / maxf(0.0001, scale),
		INFO_STRIP_ART_SIZE.x - left_src - right_src)
	var middle_src_x := (INFO_STRIP_ART_SIZE.x - middle_src_w) * 0.5
	_set_strip_piece(strip.get_node_or_null("CapLeft") as TextureRect, source,
		Rect2(0.0, 0.0, left_src, INFO_STRIP_ART_SIZE.y),
		Rect2(Vector2.ZERO, Vector2(left_w, rect.size.y)))
	_set_strip_piece(strip.get_node_or_null("Middle") as TextureRect, source,
		Rect2(middle_src_x, 0.0, middle_src_w, INFO_STRIP_ART_SIZE.y),
		Rect2(Vector2(left_w, 0.0), Vector2(middle_w, rect.size.y)))
	_set_strip_piece(strip.get_node_or_null("CapRight") as TextureRect, source,
		Rect2(INFO_STRIP_ART_SIZE.x - right_src, 0.0, right_src, INFO_STRIP_ART_SIZE.y),
		Rect2(Vector2(rect.size.x - right_w, 0.0), Vector2(right_w, rect.size.y)))

func _set_strip_piece(piece: TextureRect, source: Texture2D, region: Rect2, rect: Rect2) -> void:
	if piece == null:
		return
	var atlas := piece.texture as AtlasTexture
	if atlas == null or atlas.atlas != source:
		atlas = AtlasTexture.new()
		atlas.atlas = source
		atlas.filter_clip = true
		piece.texture = atlas
	atlas.region = region
	piece.position = rect.position
	piece.size = rect.size

# Shrinks the box's labels (down to RIM_HINT_MIN_FONT) until the row fits inside the painted
# frame of its rim segment, keeping INFO_STRIP_PAD on each side.
func _fit_rim_box(box: HBoxContainer, _labels: Array) -> void:
	var original_rect: Rect2 = box.get_meta("rim_original_rect", Rect2(box.position, box.size))
	for font_size in range(RIM_HINT_FONT, RIM_HINT_MIN_FONT - 1, -1):
		var width := 0.0
		var text_h := 0.0
		var count := 0
		for child in box.get_children():
			var control := child as Control
			if control == null or not control.visible:
				continue
			count += 1
			if control is Label:
				var label := control as Label
				UiTypography.apply_role(label, UiTypography.Role.RIM_HINT, font_size)
				var font := label.get_theme_font("font")
				width += font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
				text_h = maxf(text_h, font.get_height(font_size))
			else:
				width += control.custom_minimum_size.x
				text_h = maxf(text_h, control.custom_minimum_size.y)
		width += float(box.get_theme_constant("separation")) * maxf(0.0, count - 1)
		var frame := _rim_strip_frame(text_h * INFO_STRIP_HEIGHT_FACTOR)
		var inner_w := original_rect.size.x - frame.position.x - frame.size.x
		var inner_h := text_h * INFO_STRIP_HEIGHT_FACTOR - frame.position.y - frame.size.y
		if width + INFO_STRIP_PAD * 2.0 <= inner_w and text_h + 4.5 <= inner_h:
			return

func _make_flat_button_compact(button: Button) -> void:
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, empty)

# The board window: a darkened copy of the background inside the kit frame, the cards on top.
func _build_board_frame(parent: Control) -> void:
	var rect := _rect("board_frame")
	var inner := _rect("board_inner")
	inner.position -= rect.position
	var frame_art: Control = null
	# The HQ frame (both orientations) keeps its corners and centre ornaments undistorted at any aspect;
	# the painted hole is the layout's board_inner (see LevelLayout.LANDSCAPE_FRAME_HOLE).
	var hq_texture := UiHelpers.hires_texture(BOARD_FRAME_HQ_ART)
	if hq_texture != null:
		var hq_art := BoardFrameArt.new()
		hq_art.name = "BoardArt"
		hq_art.texture = hq_texture
		_place(hq_art, Rect2(Vector2.ZERO, rect.size))
		frame_art = hq_art
	# The shade and card viewport must stay inside the painted border at all aspect ratios.
	var safe_inner := inner.intersection(Rect2(Vector2(6.0, 6.0), rect.size - Vector2(12.0, 12.0)))
	if safe_inner.has_area():
		inner = safe_inner
	var frame := Control.new()
	frame.name = "BoardFrame"
	frame.z_index = 0
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_meta("inner_rect", inner)
	_place(frame, rect)
	parent.add_child(frame)
	var shade := ColorRect.new()
	shade.name = "BoardShade"
	shade.color = BOARD_SHADE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shade_rect := Rect2(Vector2.ZERO, rect.size).intersection(inner.grow(BOARD_SHADE_OVERDRAW))
	if true:
		# The dark backing fills the painted hole exactly, whatever the aspect (and orientation). The
		# frame art is drawn over it, so it tucks under the bevel and never shows outside the frame or
		# over the copper corners; cards stay in the stricter hole (board_inner).
		var hole_left := BoardFrameArt.HOLE_LEFT - 0.5
		var hole_top := BoardFrameArt.HOLE_TOP - 0.5
		var hole_right := BoardFrameArt.HOLE_RIGHT - 0.5
		var hole_bottom := BoardFrameArt.HOLE_BOTTOM - 0.5
		shade_rect = Rect2(
			Vector2(hole_left, hole_top),
			Vector2(
				maxf(0.0, rect.size.x - hole_left - hole_right),
				maxf(0.0, rect.size.y - hole_top - hole_bottom)))
	_place(shade, shade_rect)
	frame.add_child(shade)
	if frame_art != null:
		frame.add_child(frame_art)
	board_container = Control.new()
	board_container.name = "Board"
	board_container.clip_contents = true
	board_container.z_index = 2
	var cards_area := inner.grow(-BOARD_PAD)
	# The hero is drawn in front of the frame art but behind the cards (LevelLayout.HERO_Z < card
	# layer): dense boards need the full width (touch-size floor), so she never hides a card.
	_place(board_container, cards_area)
	frame.add_child(board_container)

# A Support Deck is a pile drawn inside its kit slot: deck A fans its card edges to the left,
# deck B to the right.
func _build_deck_slot(parent: Control, deck_id: String) -> void:
	var rect := _rect("deck_a" if deck_id == "a" else "deck_b")
	var slot := Control.new()
	slot.name = "Deck%s" % deck_id.to_upper()
	slot.z_index = 8
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(slot, rect)
	parent.add_child(slot)
	# The square wooden plate is the deck's table; the pile sits on top of it.
	var table_texture := UiHelpers.hires_texture(DECK_TABLE_ART)
	var table_shadow := _make_drop_shadow(
		table_texture, Rect2(Vector2(1.0, 2.0), rect.size - Vector2(1.0, 2.0)), 1.8, 0.26)
	if table_shadow != null:
		table_shadow.name = "DeckTableShadow"
		slot.add_child(table_shadow)
	slot.add_child(_make_art("DeckTable", table_texture, Rect2(Vector2.ZERO, rect.size), true))
	var pile_size := _deck_pile_size()
	var pile_origin := ((rect.size - pile_size) * 0.5).floor()
	var stack := Control.new()
	stack.name = "DeckStack"
	stack.position = pile_origin
	stack.size = pile_size
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(stack)
	var btn := _make_deck_button(deck_id)
	var card_size := _deck_card_size()
	var face_offset := Vector2(pile_size.x - card_size.x, 0.0) if deck_id == "a" else Vector2.ZERO
	btn.position = pile_origin + face_offset if _is_landscape else pile_origin
	btn.set_meta("deck_stack", stack)
	btn.set_meta("deck_pile_origin", pile_origin)
	btn.set_meta("deck_face_offset", face_offset)
	slot.add_child(btn)
	if deck_id == "a":
		deck_a_btn = btn
	else:
		deck_b_btn = btn

# The Reserve box: the painted stone field 9-sliced to the box (no translucent fill
# over it), with the cards centred inside the stone hole. No header/count.
func _build_reserve_panel(parent: Control) -> void:
	var rect := _rect("reserve")
	var panel := Control.new()
	panel.name = "Reserve"
	panel.z_index = 10 if _reserve_collapsible() else 8
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(panel, rect)
	parent.add_child(panel)
	var art := _reserve_art_node(rect)
	art.name = "ReserveArt"
	panel.add_child(art)
	reserve_container = Control.new()
	reserve_container.name = "ReserveCards"
	reserve_container.clip_contents = true
	_place(reserve_container, _reserve_inner_rect(rect))
	panel.add_child(reserve_container)
	if _reserve_collapsible():
		_reserve_panel = panel
		panel.position.y = _reserve_closed_y()
		_build_reserve_tab(panel)

# GUI picking follows tree order, not z_index: the drawer must come after every other HUD piece
# (zone, powers, decks) to receive the taps it overlays.
func _raise_reserve_drawer(parent: Control) -> void:
	if _reserve_panel != null and is_instance_valid(_reserve_panel) and _reserve_panel.get_parent() == parent:
		parent.move_child(_reserve_panel, -1)

func _reserve_collapsible() -> bool:
	return not _is_landscape and _rect("reserve_tab").has_area()

# Collapsed, the painted box rests with only its top RESERVE_PEEK px of painted rim on screen (the
# layout lifts it by the art's transparent top, W2.4).
func _reserve_closed_y() -> float:
	var closed := _rect("reserve_closed")
	return closed.position.y if closed.has_area() else _rect("reserve_tab").position.y

# Where the grab strip starts inside the box: the top of the painted rim.
func _reserve_tab_top() -> float:
	return _rect("reserve").size.y * LevelLayout.RESERVE_ART_TOP_GAP if _rect("reserve_closed").has_area() else 0.0

func _reserve_open_y() -> float:
	return _rect("reserve").position.y

# The grab strip on the top edge of the Reserve box (carries the card count). Collapsed it is the
# whole visible peek; open it shrinks to the carved rim so the cards below stay tappable.
func _build_reserve_tab(panel: Control) -> void:
	var tab_rect := Rect2(Vector2(0.0, _reserve_tab_top()), Vector2(_rect("reserve_tab").size.x, LevelLayout.RESERVE_PEEK))
	_reserve_tab = Control.new()
	_reserve_tab.name = "ReserveTab"
	_reserve_tab.mouse_filter = Control.MOUSE_FILTER_STOP
	_place(_reserve_tab, tab_rect)
	_reserve_tab.gui_input.connect(_on_reserve_tab_input)
	# Glyph and count sit right of the rim's central gold gem (about 20 px wide), centred on the strip.
	# The glyph is the Collection pack's card (gold border, filled) in miniature, at its own proportion.
	var glyph := _make_art("ReserveTabGlyph", UiHelpers.hires_texture(RESERVE_TAB_CARD_ART),
		Rect2(tab_rect.size.x * 0.5 + RESERVE_TAB_GEM_CLEARANCE, (tab_rect.size.y - RESERVE_TAB_CARD_SIZE.y) * 0.5, RESERVE_TAB_CARD_SIZE.x, RESERVE_TAB_CARD_SIZE.y), true)
	_reserve_tab.add_child(glyph)
	_reserve_tab_count = Label.new()
	_reserve_tab_count.name = "ReserveTabCount"
	_reserve_tab_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reserve_tab_count.add_theme_font_size_override("font_size", 11)
	_reserve_tab_count.add_theme_color_override("font_color", TEXT_PRIMARY)
	UiHelpers.add_text_shadow(_reserve_tab_count, 1)
	_reserve_tab_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_reserve_tab_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(_reserve_tab_count, Rect2(tab_rect.size.x * 0.5 + RESERVE_TAB_GEM_CLEARANCE + 12.0, 0.0, 40.0, tab_rect.size.y))
	_reserve_tab.add_child(_reserve_tab_count)
	panel.add_child(_reserve_tab)
	_update_reserve_tab()

# Tap toggles; a drag follows the finger (up opens, down closes). Released past the threshold
# (40% of the travel) the drawer settles open, otherwise it falls back.
const RESERVE_DRAG_THRESHOLD := 6.0
const RESERVE_TAB_GEM_CLEARANCE := 14.0
const RESERVE_TAB_CARD_ART := "res://assets/ui/collection/card_frame_standard.png"
const RESERVE_TAB_CARD_SIZE := Vector2(10.0, 15.0)  # ~384x594 card proportion
const RESERVE_DRAG_OPEN_RATIO := 0.4
const RESERVE_OPEN_GRAB := 14.0
var _reserve_press_y := -1.0
var _reserve_press_panel_y := 0.0
var _reserve_dragging := false

func _reserve_event_global_y(event: InputEvent) -> float:
	return (_reserve_tab.get_global_transform() * event.position).y

func _on_reserve_tab_input(event: InputEvent) -> void:
	if _ended or _reserve_panel == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_reserve_press_y = _reserve_event_global_y(event)
			_reserve_press_panel_y = _reserve_panel.position.y
			_reserve_dragging = false
		elif _reserve_press_y >= 0.0:
			_reserve_release()
	elif event is InputEventMouseMotion and _reserve_press_y >= 0.0 and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		_reserve_drag_to(_reserve_event_global_y(event))
	elif event is InputEventScreenDrag and _reserve_press_y >= 0.0:
		_reserve_drag_to(_reserve_event_global_y(event))

func _reserve_drag_to(global_y: float) -> void:
	var dy := global_y - _reserve_press_y
	if not _reserve_dragging:
		if absf(dy) < RESERVE_DRAG_THRESHOLD:
			return
		_reserve_dragging = true
		_reserve_token += 1
		if _reserve_tween != null and _reserve_tween.is_valid():
			_reserve_tween.kill()
	_reserve_panel.position.y = clampf(_reserve_press_panel_y + dy, _reserve_open_y(), _reserve_closed_y())

func _reserve_release() -> void:
	_reserve_press_y = -1.0
	if not _reserve_dragging:
		_set_reserve_open(not _reserve_open)
		return
	_reserve_dragging = false
	var travel := _reserve_closed_y() - _reserve_open_y()
	var progress := (_reserve_closed_y() - _reserve_panel.position.y) / maxf(1.0, travel)
	_set_reserve_open(progress >= RESERVE_DRAG_OPEN_RATIO)

# A press anywhere outside the open drawer folds it away. The press is not consumed, so the tap
# still does its job (a Hold, a card, a deck).
func _input(event: InputEvent) -> void:
	_track_contact(event)
	if _mechanic_tutorial_current != "" and not _pause_open and not _help_shown and not _settings_open \
			and _is_press_event(event):
		_skip_mechanic_tutorial_speech()
	# Result screens (W1.4): read here, before the GUI, because with nothing focused the Viewport itself
	# would answer Tab by focusing the first focusable Control (a HUD icon) instead of the default plate.
	if _ended and not _help_shown and not _settings_open and not (event is InputEventMouse):
		var viewport := get_viewport()
		if _handle_end_input(event) and viewport != null:
			viewport.set_input_as_handled()
		return
	if _pause_open:
		if _handle_pause_input(event):
			var pause_viewport := get_viewport()
			if pause_viewport != null:
				pause_viewport.set_input_as_handled()
		return
	if not _reserve_open or _reserve_panel == null or _reserve_dragging or not (event is InputEventMouseButton and event.pressed):
		return
	if _reserve_panel.get_global_rect().has_point(event.position):
		return
	_set_reserve_open(false)

func _update_reserve_tab() -> void:
	if _reserve_tab == null or not is_instance_valid(_reserve_tab):
		return
	var count := controller.reserve.size() if controller != null else 0
	_reserve_tab_count.text = "x%d" % count
	# An empty, closed Reserve is discreet; a stocked or open one is at full strength.
	_reserve_panel.modulate = Color(1, 1, 1, 1.0 if (count > 0 or _reserve_open) else 0.7)
	# Open, only the carved rim grabs (the cards below must stay tappable).
	_reserve_tab.size.y = LevelLayout.RESERVE_PEEK if not _reserve_open else RESERVE_OPEN_GRAB

func _set_reserve_open(open: bool, animated: bool = true) -> void:
	if _reserve_panel == null or not is_instance_valid(_reserve_panel):
		return
	_reserve_open = open
	_reserve_dragging = false
	_reserve_token += 1
	if _reserve_tween != null and _reserve_tween.is_valid():
		_reserve_tween.kill()
	_update_reserve_tab()
	var target_y := _reserve_open_y() if open else _reserve_closed_y()
	if not animated or not is_inside_tree():
		_reserve_panel.position.y = target_y
		return
	_reserve_tween = create_tween()
	_reserve_tween.tween_property(_reserve_panel, "position:y", target_y, 0.18) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

# The Hold sent cards to the Reserve: show them landing, then fold the drawer away again unless
# the player opened it themselves meanwhile.
func _auto_open_reserve() -> void:
	if _reserve_panel == null:
		return
	var was_open := _reserve_open
	_set_reserve_open(true, false)
	if was_open:
		return
	var token := _reserve_token
	await get_tree().create_timer(RESERVE_AUTO_CLOSE_SECONDS).timeout
	if token == _reserve_token and _reserve_open and not _ended:
		_set_reserve_open(false)

# The Clearing Zone: the painted bar with the 7 slots inside its wooden hole, centred
# on both axes. No title/counter; render() distributes the leftover width into gaps.
func _build_zone_panel(parent: Control) -> void:
	var rect := _rect("zone")
	var zone := Control.new()
	zone.name = "ClearingZone"
	zone.z_index = 8
	zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(zone, rect)
	parent.add_child(zone)
	var zone_art := _zone_art_node(rect)
	zone_art.name = "ZoneArt"
	zone.add_child(zone_art)
	var card := _zone_card_size()
	var slots_rect := _rect("zone_cards")
	slots_rect.position -= rect.position
	zone_container = HFlowContainer.new()
	zone_container.name = "ZoneSlots"
	zone_container.alignment = FlowContainer.ALIGNMENT_CENTER
	zone_container.custom_minimum_size = card
	zone_container.add_theme_constant_override("h_separation", int(_layout["zone_h_separation"]))
	zone_container.add_theme_constant_override("v_separation", int(_layout["zone_v_separation"]))
	_place(zone_container, slots_rect)
	zone.add_child(zone_container)

# The power panel: the tall painted board stays vertical in both orientations (no
# 90-degree rotation blur); landscape puts it right of the board, portrait puts it
# as a column on the right, with the three buttons stacked.
func _build_controls(parent: Control) -> void:
	var rect := _rect("powers")
	var panel := Control.new()
	panel.name = "Powers"
	panel.z_index = 8
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(panel, rect)
	parent.add_child(panel)
	var power_art := UiHelpers.hires_texture(POWERS_BOARD_ART)
	var power_margins := POWERS_BOARD_MARGINS
	if not _is_landscape:
		# The same tall board turns sideways for the portrait action strip; the rotation
		# stays full source resolution before the 9-slice is oversampled for the window.
		power_art = UiHelpers.rotated_texture(POWERS_BOARD_ART)
		power_margins = Rect2(POWERS_BOARD_MARGINS.position.y, POWERS_BOARD_MARGINS.position.x,
			POWERS_BOARD_MARGINS.size.y, POWERS_BOARD_MARGINS.size.x)
	var frame_data := UiHelpers.trimmed_nine_patch(power_art, rect.size, power_margins)
	var inner := _rect("powers_inner")
	inner.position -= rect.position
	if not frame_data.is_empty():
		panel.add_child(_make_nine_patch_art("PowersArt", frame_data, rect))
		inner = frame_data["inner"]
	else:
		var art := UiHelpers.kit_panel("panel_powers", FRAME_MARGIN)
		art.name = "PowersArt"
		_place(art, Rect2(Vector2.ZERO, rect.size))
		panel.add_child(art)
	var box: BoxContainer = VBoxContainer.new() if _is_landscape else HBoxContainer.new()
	box.name = "PowerButtons"
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 2)
	_place(box, inner)
	panel.add_child(box)
	# The painted miolo is narrower than three 46 px cells plus the 2 px gaps, so the row is
	# fitted to it: otherwise the widest caption ("Embaralhar") runs into the right rim.
	var cell_width := floorf((inner.size.x - 4.0) / 3.0) if not _is_landscape else 0.0
	for i in PowerManager.POWERS.size():
		var button_rect: Rect2 = _layout["power_buttons"][i]
		var button_size := button_rect.size
		if cell_width > 0.0:
			button_size.x = minf(button_size.x, cell_width)
		box.add_child(_make_power_button(str(PowerManager.POWERS[i]), button_size))

# W2.2: height of the short power name under each icon (design px) and its font size.
const POWER_NAME_HEIGHT := 10.0
const POWER_NAME_FONT := 8

# One power: its icon and the "xN" stock, with its short name underneath (W2.2; the tooltip keeps
# it on PC too). At 0 the power greys out and a tap says how to earn more (_on_power_empty).
func _make_power_button(p: String, button_size: Vector2) -> Button:
	var btn := Button.new()
	btn.name = "Power_%s" % p
	btn.custom_minimum_size = button_size
	btn.size = button_size
	btn.focus_mode = Control.FOCUS_NONE
	btn.tooltip_text = _power_name(p)
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(1, 1, 1, 0.12)
	hover.set_corner_radius_all(4)
	for state in ["normal", "pressed", "focus", "disabled"]:
		btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("hover", hover)
	# Press, not release: a tap counts the moment it lands, even if render() rebuilds under it.
	btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	btn.pressed.connect(_on_power.bind(p))
	# A disabled button never emits pressed: catch the tap on an empty power here.
	btn.gui_input.connect(func(event: InputEvent):
		if btn.disabled and event is InputEventMouseButton and event.pressed \
				and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_on_power_empty(p))
	power_buttons[p] = btn
	# Icons are 20% larger than the original 30 / 28 px. Icon + "xN" form one row centred in the
	# cell (both axes) in both orientations, so the set sits in the middle of the wooden plate.
	# The name row below takes POWER_NAME_HEIGHT: the icon shrinks only as much as that needs.
	var icon_size := 36.0 if not _is_landscape else 33.6
	icon_size = clampf(button_size.y - POWER_NAME_HEIGHT - 2.0, 24.0, icon_size)
	var icon := TextureRect.new()
	icon.name = "PowerIcon"
	icon.texture = UiHelpers.hires_texture("res://assets/ui/icons/icon_power_%s.png" % p)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.custom_minimum_size = Vector2(icon_size, icon_size)
	icon.size = Vector2(icon_size, icon_size)
	icon.position = Vector2.ZERO
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon_box := Control.new()
	icon_box.name = "PowerIconBox"
	icon_box.custom_minimum_size = Vector2(icon_size, icon_size)
	icon_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Depth: a soft drop shadow down and to the right, plus a faint rim light on the top edge
	# (the icon again, nudged up, behind it). The whole button dims when the stock is 0.
	var icon_shadow := _make_drop_shadow(
		icon.texture, Rect2(Vector2(1.5, 2.5), Vector2(icon_size, icon_size)), 2.2, 0.55)
	if icon_shadow != null:
		icon_box.add_child(icon_shadow)
	var icon_rim := TextureRect.new()
	icon_rim.name = "PowerIconRim"
	icon_rim.texture = icon.texture
	icon_rim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rim.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon_rim.size = Vector2(icon_size, icon_size)
	icon_rim.position = Vector2(0.0, -0.9)
	icon_rim.modulate = Color(1.0, 0.97, 0.88, 0.45)
	icon_rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_box.add_child(icon_rim)
	icon_box.add_child(icon)
	var count_lbl := Label.new()
	count_lbl.text = "x0"
	count_lbl.add_theme_font_size_override("font_size", 10 if _is_landscape else 11)
	count_lbl.add_theme_color_override("font_color", GOLD)
	UiHelpers.add_text_shadow(count_lbl, 3)
	count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	count_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var content_row := HBoxContainer.new()
	content_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	content_row.alignment = BoxContainer.ALIGNMENT_CENTER
	content_row.add_theme_constant_override("separation", 0 if _is_landscape else 2)
	content_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(content_row)
	content_row.add_child(icon_box)
	if _is_landscape or button_size.x < 52.0:
		# Narrow cells (landscape, and the compact portrait Powers between the big decks): the stock is a badge on the icon's lower-right corner
		# (dark outline for legibility), so the icon alone is centred and the plate keeps its margin.
		count_lbl.add_theme_font_size_override("font_size", 11)
		count_lbl.add_theme_constant_override("outline_size", 4)
		count_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.02, 0.95))
		count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count_lbl.size = Vector2(22.0, 14.0)
		count_lbl.position = Vector2(icon_size - 22.0 + 2.0, icon_size - 14.0 - 4.0)
		icon_box.add_child(count_lbl)
		# Centre the icon + badge group (the badge hangs ~12 px right of the icon art), not just the icon.
		content_row.offset_right = -10.0
	else:
		content_row.add_child(count_lbl)
	btn.set_meta("count_label", count_lbl)
	# W2.2: the short name ("Segurar" / "Desfazer" / "Embaralhar") under the icon, in both
	# orientations; the icon row keeps the rest of the cell.
	content_row.offset_bottom = -POWER_NAME_HEIGHT
	var name_lbl := Label.new()
	name_lbl.name = "PowerName"
	name_lbl.text = _power_name(p)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_lbl.clip_text = false
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.add_theme_color_override("font_color", Color(1.0, 0.93, 0.78))
	# A hairline outline plus a 1 px drop shadow keeps the tiny caption legible on the wood
	# without widening the widest name ("Embaralhar") past the fitted cell.
	name_lbl.add_theme_constant_override("outline_size", 1)
	name_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.02, 0.95))
	name_lbl.add_theme_color_override("font_shadow_color", Color(0.05, 0.02, 0.01, 0.8))
	name_lbl.add_theme_constant_override("shadow_offset_x", 0)
	name_lbl.add_theme_constant_override("shadow_offset_y", 1)
	var name_size := POWER_NAME_FONT
	var face := name_lbl.get_theme_font("font")
	while name_size > 7 and face != null and face.get_string_size(name_lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x > button_size.x - 5.0:
		name_size -= 1
	name_lbl.add_theme_font_size_override("font_size", name_size)
	name_lbl.anchor_left = 0.0
	name_lbl.anchor_right = 1.0
	name_lbl.anchor_top = 1.0
	name_lbl.anchor_bottom = 1.0
	name_lbl.offset_top = -POWER_NAME_HEIGHT - 2.0
	name_lbl.offset_bottom = 0.0
	btn.add_child(name_lbl)
	btn.set_meta("name_label", name_lbl)
	btn.set_meta("icon_box", icon_box)
	return btn

# W2.2: a tap on a power with no stock says how to get more (Ace's bubble, like the other hints).
func _on_power_empty(p: String) -> void:
	if not _accepts_taps() or mascot == null or _ended or _tutorial != null:
		return
	var reason := Localizer.t("power_empty_level") % _power_name(p)
	if _endless != null:
		reason = Localizer.t("power_empty_endless") % [_power_name(p), EndlessRun.GRANT_EVERY_ROUNDS]
	mascot.say_text(reason, 0.0, "")

func _make_deck_button(deck_id: String) -> Button:
	var btn := Button.new()
	btn.name = "Deck%sButton" % deck_id.to_upper()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	var hit_size := _deck_card_size() if _is_landscape else _deck_pile_size()
	btn.custom_minimum_size = hit_size
	btn.size = hit_size
	btn.tooltip_text = "%s %s" % [Localizer.t("support_deck"), deck_id.to_upper()]
	_make_flat_button_compact(btn)
	btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	btn.pressed.connect(_on_deck.bind(deck_id))
	_hook_juice(btn)
	return btn

func _deck_card_size() -> Vector2:
	return DECK_CARD_SIZE * _deck_card_scale()

func _deck_pile_edge_step() -> float:
	return PILE_EDGE_STEP * _deck_card_scale()

# Both orientations size the pile from the layout (portrait: big decks near the thumbs).
func _deck_card_scale() -> float:
	return float(_layout.get("deck_card_scale", LANDSCAPE_DECK_CARD_SCALE if _is_landscape else 1.0))

# The pile shows its back-card edges, but only the face card is the clickable hit area.
func _deck_pile_size() -> Vector2:
	var card := _deck_card_size()
	return Vector2(card.x + PILE_MAX_EDGES * _deck_pile_edge_step(), card.y)

func render() -> void:
	var layout := _board_layout()
	_layout_cache = layout
	_layout_cache_size = board_container.size
	var offset: Vector2 = layout["offset"]
	var scale: float = layout["scale"]
	var origin: Vector2 = layout["origin"]
	var position_scale: Vector2 = layout["position_scale"]
	var grid_positions: Dictionary = layout["grid_positions"]
	var card_size := Vector2(_card_size, _card_size) * scale * BOARD_CARD_SCALE
	_update_zone_card_boost(card_size.x)
	_show_layout_warning_if_needed()

	var depths := _blocked_depths()
	var board_cards: Array = controller.board.cards.duplicate()
	board_cards.sort_custom(func(a, b): return a.layer < b.layer)
	var live_board_ids: Dictionary = {}
	for card in board_cards:
		if card.is_removed() or card.location != Card.Location.BOARD:
			continue
		live_board_ids[card.id] = true
		var depth := int(depths.get(card.id, 0))
		var node := _board_nodes.get(card.id) as Button
		var desired_veiled: bool = (card.veiled and not _veil_flip_pending.has(card.id)) or _reveal_flip_pending.has(card.id)
		if not is_instance_valid(node):
			node = _make_card_button(card, depth, _on_card.bind(card.id), card_size, false)
			_hook_juice(node)
			node.gui_input.connect(_on_board_card_gui_input.bind(card.id, node))
			_board_nodes[card.id] = node
			board_container.add_child(node)
		elif str(node.get_meta("card_type", "")) != card.type \
				or bool(node.get_meta("veiled", false)) != desired_veiled:
			_set_card_button_face(node, card.type, card_size, false, desired_veiled)
		var visual_position: Vector2 = grid_positions.get(card.id, Vector2(
			(card.position.x - origin.x) * position_scale.x,
			(card.position.y - origin.y) * position_scale.y
		))
		_update_board_card_node(node, depth, card_size, _board_node_position(layout, visual_position), card.layer)
		_sync_board_card_lock(node, card, card_size)
	for card_id in _board_nodes.keys().duplicate():
		if not live_board_ids.has(card_id):
			_reveal_flip_pending.erase(card_id)
			_veil_flip_pending.erase(card_id)
			_remove_cached_node(_board_nodes, card_id)
	_sync_board_pick_order()

	var zone_card_size := _zone_card_size()
	# The tutorial/reaction bubble floats over the Clearing Zone bar: once cards land there it must not hide them.
	if mascot != null and not controller.zone.cards.is_empty():
		var bubble_rect := mascot.bubble_global_rect()
		if not bubble_rect.has_area() and mascot.bubble_active():
			bubble_rect = mascot.free_bounds  # still waiting to be placed: it will land inside the free band
		if bubble_rect.has_area() and bubble_rect.intersects(Rect2(_rect("zone_cards").position + get_global_rect().position, _rect("zone_cards").size)):
			mascot.hide_bubble(true)
	# Fill the whole bar: distribute the leftover width into the slot step. When the seven
	# larger cards do not fit, the step goes negative so they overlap and still occupy one
	# row (the container's ALIGNMENT_CENTER keeps the overlapped row centred).
	var slots := maxi(1, controller.clearing_capacity)
	var gap := int(_layout["zone_h_separation"])
	var per_row := mini(slots, maxi(1, int(_layout.get("zone_columns", slots))))
	if per_row > 1:
		var usable: float = zone_container.size.x
		gap = floori((usable - per_row * zone_card_size.x) / float(per_row - 1))
		if gap > 0:
			gap = maxi(2, gap)
	zone_container.add_theme_constant_override("h_separation", gap)
	var live_zone_keys: Dictionary = {}
	for i in controller.clearing_capacity:
		var node: Control
		var key: String
		if i < controller.zone.cards.size():
			var zone_card: Card = controller.zone.cards[i]
			key = "card:%s" % zone_card.id
			node = _zone_nodes.get(key) as Control
			if is_instance_valid(node) and not _card_node_matches(node, zone_card.type, zone_card.veiled):
				_remove_cached_node(_zone_nodes, key)
				node = null
			if not is_instance_valid(node):
				node = _make_card_display(zone_card.type, zone_card_size, true, zone_card.veiled)
				_apply_zone_juice(node, str(zone_card.id))
				_zone_nodes[key] = node
			_sync_zone_juice(node, zone_card_size)
			# A card still flying in shows up in its slot only when its ghost lands.
			node.modulate = Color(1, 1, 1, 0) if _hidden_cards.has(zone_card.id) else Color.WHITE
		else:
			key = "empty:%d" % i
			node = _zone_nodes.get(key) as Control
			if not is_instance_valid(node):
				node = _make_empty_slot(zone_card_size, true)
				_zone_nodes[key] = node
			node.modulate = Color.WHITE
		live_zone_keys[key] = true
		node.custom_minimum_size = zone_card_size
		node.size = zone_card_size
		if node.get_parent() != zone_container:
			zone_container.add_child(node)
		var target_index := mini(i, zone_container.get_child_count() - 1)
		if node.get_index() != target_index:
			zone_container.move_child(node, target_index)
	for key in _zone_nodes.keys().duplicate():
		if not live_zone_keys.has(key):
			_remove_cached_node(_zone_nodes, key)
	# Slot rects are read right after a move, in the same frame: lay the slots out now.
	zone_container.notification(Container.NOTIFICATION_SORT_CHILDREN)

	# Any Reserve card can go back to the zone, so every one is a button laid out where it
	# can be seen and tapped (returning only the last one could soft-lock a level).
	var reserve_layout := _reserve_layout(controller.reserve.size())
	var reserve_size: Vector2 = reserve_layout["size"]
	var reserve_positions: Array = reserve_layout["positions"]
	var live_reserve_ids: Dictionary = {}
	for i in controller.reserve.size():
		var card: Card = controller.reserve[i]
		live_reserve_ids[card.id] = true
		var node := _reserve_nodes.get(card.id) as Button
		if not is_instance_valid(node):
			node = _make_card_button(card, 0, _on_reserve_return.bind(card.id), reserve_size, true)
			_reserve_nodes[card.id] = node
			reserve_container.add_child(node)
		elif str(node.get_meta("card_type", "")) != card.type \
				or bool(node.get_meta("veiled", false)) != card.veiled:
			_set_card_button_face(node, card.type, reserve_size, true, card.veiled)
		_update_board_card_node(node, 0, reserve_size, reserve_positions[i], i)
		var target_index := mini(i, reserve_container.get_child_count() - 1)
		if node.get_index() != target_index:
			reserve_container.move_child(node, target_index)
	for card_id in _reserve_nodes.keys().duplicate():
		if not live_reserve_ids.has(card_id):
			_remove_cached_node(_reserve_nodes, card_id)
	_update_reserve_tab()

	_update_deck_button(deck_a_btn, controller.deck_a, true)
	_update_deck_button(deck_b_btn, controller.deck_b, false)

	for p in PowerManager.POWERS:
		var btn: Button = power_buttons[p]
		var count: int = controller.powers.get_count(p)
		var count_lbl: Label = btn.get_meta("count_label")
		count_lbl.text = "x%d" % count
		btn.disabled = count <= 0
		btn.modulate = Color(1, 1, 1, 0.55) if count <= 0 else Color.WHITE
		# W2.2: at 0 the icon and its name also go grey, so "off" reads at a glance.
		var icon_box: Control = btn.get_meta("icon_box", null)
		if icon_box != null:
			icon_box.self_modulate = Color.WHITE
			icon_box.modulate = Color(0.5, 0.5, 0.5) if count <= 0 else Color.WHITE
		var name_lbl: Label = btn.get_meta("name_label", null)
		if name_lbl != null:
			name_lbl.modulate = Color(0.6, 0.6, 0.6) if count <= 0 else Color.WHITE
	_refresh_score()
	_place_mascot()
	_sync_field_hud()

# ---------------------------------------------------------------- card juice
# Only the card under the pointer/finger owns a ShaderMaterial (on its art); everyone else keeps
# the shared depth material (or none). Tilt updates on pointer motion only; no per-frame work.
var _juice_button: Button
var _juice_face: Control
var _juice_art: Control
var _juice_mat: ShaderMaterial
var _juice_tween: Tween
var _juice_live                  # CardLiveView of the hovered card (3D renderer only)
var _juice_n := Vector2.ZERO     # last pointer offset, -1..1, for the 3D tilt return
var _gyro_card_material: ShaderMaterial
var _gyro_card_size := Vector2.ZERO
# Real 3D cards (CardRender3D autoload): live views attached to card art, one owner at a time,
# plus the shared per-face views the gyroscope tilts. Empty when the renderer is not loaded and
# every effect then runs on card_juice.gdshader exactly as before.
var _live_views: Dictionary = {}      # TextureRect instance id -> {view, texture, owner, render}
var _gyro_lives: Dictionary = {}      # face -> shared CardLiveView
var _gyro_live_px: Dictionary = {}    # face -> Vector2i the shared view was made for
var _card_render_cache: Node

# ---------------------------------------------------------------- real 3D cards
# CardRender3D renders the card as the actual 3D model. It is optional: headless runs and any
# project without the autoload keep the 2D card_juice.gdshader path untouched.
func _card_render_3d() -> Node:
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return null
	if _card_render_cache == null or not is_instance_valid(_card_render_cache):
		_card_render_cache = CardRender3D
	if _card_render_cache == null or not _card_render_cache.has_method("acquire_live"):
		return null
	return _card_render_cache

func _face_kind(type: String, veiled: bool) -> String:
	if veiled:
		return "back"
	return "joker" if type == CardTypeRegistry.JOKER else type

func _live_px(art: TextureRect) -> Vector2i:
	return Vector2i(maxi(64, int(round(art.size.x))), maxi(64, int(round(art.size.y))))

# Attaches a live 3D view to a card art (owner: hover, zone or flip) and shows its texture.
# Returns null when the 3D renderer is not available, so the caller keeps the shader path.
func _live_attach(art: TextureRect, owner: String) -> Variant:
	var render := _card_render_3d()
	if render == null or art == null or not is_instance_valid(art):
		return null
	var face := str(art.get_meta("face_kind", ""))
	if face == "":
		return null
	var key := art.get_instance_id()
	if _live_views.has(key):
		var current: Dictionary = _live_views[key]
		if current["owner"] == owner and is_instance_valid(current["view"]):
			return current["view"]
		_live_detach(art)
	var view = render.call("acquire_live", face, _live_px(art))
	if view == null:
		return null
	_live_views[key] = {"view": view, "texture": art.texture, "owner": owner, "render": render}
	art.texture = view.texture
	art.material = null
	var detach := _live_detach.bind(art)
	if not art.tree_exiting.is_connected(detach):
		art.tree_exiting.connect(detach, CONNECT_ONE_SHOT)
	return view

# Releases the live view and puts the art texture back (skipped when the art is already gone).
func _live_detach(art: TextureRect) -> void:
	if art == null or not is_instance_valid(art):
		return
	var key := art.get_instance_id()
	if not _live_views.has(key):
		return
	var entry: Dictionary = _live_views[key]
	_live_views.erase(key)
	var render: Node = entry["render"]
	if is_instance_valid(render) and is_instance_valid(entry["view"]):
		render.call("release_live", entry["view"])
	if is_instance_valid(art):
		art.texture = entry["texture"]

func _live_owner(art: TextureRect) -> String:
	if art == null or not is_instance_valid(art):
		return ""
	var entry: Dictionary = _live_views.get(art.get_instance_id(), {})
	return str(entry.get("owner", ""))

func _hook_juice(btn: Button) -> void:
	btn.gui_input.connect(_on_juice_input.bind(btn))
	btn.mouse_exited.connect(_juice_release.bind(btn))

func _juice_face_of(btn: Button) -> Control:
	if btn.has_meta("face"):   # a Support Deck's top card
		return btn.get_meta("face") as Control
	if btn.get_child_count() > 0:   # a board card
		return btn.get_child(0) as Control
	return null

func _juice_art_of(face: Control) -> TextureRect:
	for child in face.get_children():
		if child is TextureRect:
			return child
	return null

func _on_juice_input(event: InputEvent, btn: Button) -> void:
	if _ended or not is_instance_valid(btn) or btn.disabled:
		return
	if event is InputEventMouseMotion:
		_juice_follow(btn, (event as InputEventMouseMotion).position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			_juice_follow(btn, mb.position)   # touch-down tilts too
		elif mb.device == InputEvent.DEVICE_ID_EMULATION:
			_juice_release(btn)               # a finger lifting is not followed by mouse_exited

func _juice_follow(btn: Button, local_pos: Vector2) -> void:
	if btn.disabled:
		return   # blocked cards keep their exact dimmed look
	var face := _juice_face_of(btn)
	if face == null or not is_instance_valid(face):
		return
	var art := _juice_art_of(face)
	if art == null:
		return   # placeholder/empty slot: nothing to tilt
	if _juice_button != btn or _juice_face != face or (_juice_live == null and not is_instance_valid(_juice_mat)):
		_juice_begin(btn, face, art)
	if _juice_tween != null and _juice_tween.is_valid():
		_juice_tween.kill()
		_juice_tween = null
	var area := Rect2(Vector2.ZERO, face.size)
	if btn.has_meta("face_rect"):
		area = btn.get_meta("face_rect")
	var n := ((local_pos - area.position) / area.size - Vector2(0.5, 0.5)) * 2.0
	n = n.clamp(Vector2(-1.0, -1.0), Vector2(1.0, 1.0))
	_juice_n = n
	if _juice_live != null:
		_juice_apply_live_tilt(1.0)
	else:
		_juice_mat.set_shader_parameter("y_rot", n.x * JUICE_MAX_TILT_DEG)
		_juice_mat.set_shader_parameter("x_rot", -n.y * JUICE_MAX_TILT_DEG)
	_juice_set_shadow(face, -n * JUICE_SHADOW_SHIFT)

# The real 3D card tilts like the shader did (same JUICE_MAX_TILT_DEG): x follows the vertical
# pointer, y the horizontal, and the shine follows the pointer offset. `weight` fades it to 0.
func _juice_apply_live_tilt(weight: float) -> void:
	if _juice_live == null or not is_instance_valid(_juice_live):
		return
	var n := _juice_n * weight
	_juice_live.set_tilt(-n.y * JUICE_MAX_TILT_DEG, n.x * JUICE_MAX_TILT_DEG)
	_juice_live.set_shine(JUICE_SHINE * minf(1.0, n.length()))

func _juice_begin(btn: Button, face: Control, art: TextureRect) -> void:
	_juice_end_now()
	var live: Variant = _live_attach(art, "hover")
	if live != null:
		art.use_parent_material = false
		_juice_button = btn
		_juice_face = face
		_juice_art = art
		_juice_live = live
		_juice_n = Vector2.ZERO
		face.pivot_offset = face.size * 0.5
		var pop_3d := create_tween()
		pop_3d.tween_property(face, "scale", Vector2(JUICE_HOVER_SCALE, JUICE_HOVER_SCALE), JUICE_POP_SECONDS) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return
	var mat := ShaderMaterial.new()
	mat.shader = JUICE_SHADER
	mat.set_shader_parameter("rect_size", art.size)
	mat.set_shader_parameter("fov", JUICE_FOV)
	mat.set_shader_parameter("shine_strength", JUICE_SHINE)
	mat.set_shader_parameter("inner_rect", Vector4(JUICE_INNER_RECT.position.x, JUICE_INNER_RECT.position.y, JUICE_INNER_RECT.end.x, JUICE_INNER_RECT.end.y))
	mat.set_shader_parameter("inner_strength", JUICE_INNER_STRENGTH)
	mat.set_shader_parameter("inner_feather", JUICE_INNER_FEATHER)
	art.material = mat
	art.use_parent_material = false
	_juice_button = btn
	_juice_face = face
	_juice_art = art
	_juice_mat = mat
	face.pivot_offset = face.size * 0.5
	var pop := create_tween()
	pop.tween_property(face, "scale", Vector2(JUICE_HOVER_SCALE, JUICE_HOVER_SCALE), JUICE_POP_SECONDS) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _juice_release(btn: Button) -> void:
	if _juice_button != btn:
		return
	if _juice_live == null and not is_instance_valid(_juice_mat):
		return
	if _juice_tween != null and _juice_tween.is_valid():
		_juice_tween.kill()
	var tween := create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_juice_tween = tween
	if _juice_live != null:
		tween.tween_method(_juice_apply_live_tilt, 1.0, 0.0, JUICE_RETURN_SECONDS)
	else:
		tween.tween_property(_juice_mat, "shader_parameter/x_rot", 0.0, JUICE_RETURN_SECONDS)
		tween.tween_property(_juice_mat, "shader_parameter/y_rot", 0.0, JUICE_RETURN_SECONDS)
	if is_instance_valid(_juice_face):
		tween.tween_property(_juice_face, "scale", Vector2.ONE, JUICE_RETURN_SECONDS)
		_juice_set_shadow(_juice_face, Vector2.ZERO)
	tween.chain().tween_callback(_juice_end_now)

# Back to the shared material at once (also when the card is rebuilt, blocked or removed).
func _juice_end_now() -> void:
	if _juice_tween != null and _juice_tween.is_valid():
		_juice_tween.kill()
	_juice_tween = null
	if _juice_live != null:
		if is_instance_valid(_juice_art):
			_live_detach(_juice_art as TextureRect)
		_juice_live = null
	if is_instance_valid(_juice_art):
		_juice_art.material = null
		if is_instance_valid(_juice_face) and _juice_face.material == _gyro_card_material and _gyro_cards_enabled():
			_juice_art.use_parent_material = true
	if is_instance_valid(_juice_face):
		_juice_face.scale = Vector2.ONE
		_juice_set_shadow(_juice_face, Vector2.ZERO)
	_juice_button = null
	_juice_face = null
	_juice_art = null
	_juice_mat = null
	_juice_n = Vector2.ZERO

func _juice_set_shadow(face: Control, shift: Vector2) -> void:
	var shadow := face.get_node_or_null("CardShadow") as Control
	if shadow != null:
		shadow.position = shift

func _gyro_cards_enabled() -> bool:
	return Game.gyro_parallax_enabled() and DeviceTiltService.is_available()

func _ensure_gyro_card_material(card_size: Vector2) -> ShaderMaterial:
	if _gyro_card_material == null:
		_gyro_card_material = ShaderMaterial.new()
		_gyro_card_material.shader = JUICE_SHADER
		_gyro_card_material.set_shader_parameter("fov", JUICE_FOV)
		_gyro_card_material.set_shader_parameter("shine_strength", 0.0)
		_gyro_card_material.set_shader_parameter("inner_rect", Vector4(
			JUICE_INNER_RECT.position.x, JUICE_INNER_RECT.position.y,
			JUICE_INNER_RECT.end.x, JUICE_INNER_RECT.end.y))
		_gyro_card_material.set_shader_parameter("inner_strength", JUICE_INNER_STRENGTH)
		_gyro_card_material.set_shader_parameter("inner_feather", JUICE_INNER_FEATHER)
	if _gyro_card_size != card_size:
		_gyro_card_size = card_size
		_gyro_card_material.set_shader_parameter("rect_size", card_size)
	return _gyro_card_material

# One shared live viewport per face for the gyroscope: every board card of that face tilts
# together (CardRender3D owns them, so there is nothing to release). Unlike acquire_live,
# shared_live takes the viewport size directly, so the card's LOGICAL size is scaled to
# PHYSICAL pixels here (stretch canvas_items) before asking for it.
func _gyro_shared_live(face: String, card_size: Vector2) -> Variant:
	var render := _card_render_3d()
	if render == null or face == "":
		return null
	var ui_scale := UiHelpers.ui_oversample()
	var px := Vector2i(maxi(64, int(card_size.x * ui_scale)), maxi(64, int(card_size.y * ui_scale)))
	if _gyro_lives.has(face) and is_instance_valid(_gyro_lives[face]) \
			and _gyro_live_px.get(face, Vector2i.ZERO) == px:
		return _gyro_lives[face]
	var view = render.call("shared_live", face, px)
	if view == null:
		return null
	_gyro_lives[face] = view
	_gyro_live_px[face] = px
	return view

func _update_gyro_card_material() -> void:
	var tilt := DeviceTiltService.tilt() if _gyro_cards_enabled() else Vector2.ZERO
	for face in _gyro_lives:
		var view = _gyro_lives[face]
		if is_instance_valid(view):
			view.set_tilt(-tilt.y * JUICE_MAX_TILT_DEG, tilt.x * JUICE_MAX_TILT_DEG)
			view.set_shine(JUICE_SHINE * tilt.length())
	if _gyro_card_material == null:
		return
	_gyro_card_material.set_shader_parameter("y_rot", tilt.x * JUICE_MAX_TILT_DEG)
	_gyro_card_material.set_shader_parameter("x_rot", -tilt.y * JUICE_MAX_TILT_DEG)
	_gyro_card_material.set_shader_parameter("shine_strength", JUICE_SHINE * tilt.length())

func _on_device_tilt_availability_changed(_available: bool) -> void:
	if controller == null or prewarm_only:
		return
	if _settings_open:
		_rebuild_for_settings()
	else:
		render()

# Clearing Zone cards retain the cached 3D rest render and use this canvas shader for sway and
# paper-only foil, with a prebuilt per-face alpha mask. No live viewport is kept for the effect.
# A live 3D viewport per settled slot was unnecessary: the shader preserves the approved base art
# and animates only the visible card texture without keeping another World3D rendering every frame.
func _apply_zone_juice(node: Control, card_id: String) -> void:
	var art := _juice_art_of(node)
	if art == null:
		return
	# Live SubViewport textures have no mip chain. Keep the cached static render on the same
	# linear sampler so switching between the two paths does not soften or sharpen the Zone card.
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var phase := float(card_id.hash() % 628) / 100.0
	var paper_mask: Texture2D
	var render := _card_render_3d()
	var face := str(art.get_meta("face_kind", ""))
	if render != null and face != "" and render.has_method("paper_mask_texture"):
		paper_mask = render.call("paper_mask_texture", face) as Texture2D
	var mat := ShaderMaterial.new()
	mat.shader = JUICE_SHADER
	mat.set_shader_parameter("rect_size", art.size)
	mat.set_shader_parameter("fov", ZONE_JUICE_FOV)
	mat.set_shader_parameter("sway_amount", ZONE_SWAY_DEG)
	mat.set_shader_parameter("holo_strength", ZONE_HOLO)
	mat.set_shader_parameter("paper_holo_strength", ZONE_PAPER_HOLO_STRENGTH if paper_mask != null else 0.0)
	mat.set_shader_parameter("paper_holo_band_speed", ZONE_PAPER_HOLO_BAND_SPEED)
	if paper_mask != null:
		mat.set_shader_parameter("paper_mask_tex", paper_mask)
	mat.set_shader_parameter("sway_phase", phase)
	mat.set_shader_parameter("sway_axis_sign", Vector2.ONE)
	mat.set_shader_parameter("inner_rect", Vector4(JUICE_INNER_RECT.position.x, JUICE_INNER_RECT.position.y, JUICE_INNER_RECT.end.x, JUICE_INNER_RECT.end.y))
	mat.set_shader_parameter("inner_strength", JUICE_INNER_STRENGTH)
	mat.set_shader_parameter("inner_feather", JUICE_INNER_FEATHER)
	art.material = mat

func _sync_zone_juice(node: Control, card_size: Vector2) -> void:
	var art := _juice_art_of(node)
	if art == null:
		return
	if art.size != card_size:
		art.size = card_size
	if art.material is ShaderMaterial:
		(art.material as ShaderMaterial).set_shader_parameter("rect_size", card_size)

func _clear(c: Node) -> void:
	for child in c.get_children():
		c.remove_child(child)
		child.queue_free()

## Godot picks the Control that receives a tap by tree order (last child wins), not by z_index.
## Board cards are drawn by z_index = layer, so the children of board_container must follow the
## layer order too, or a covered card created later steals taps from a free card drawn above it
## (Refresh reassigns layers on the same nodes; Undo recreates a node at the end of the tree).
## Cheap O(n) check every render; children are only moved when the order is actually broken.
## Card nodes are reordered among the slots they already occupy, so any other child keeps its index.
func _sync_board_pick_order() -> void:
	if board_container == null:
		return
	var card_nodes: Array[Control] = []
	var slots: Array[int] = []
	var ordered := true
	var last_z := -2147483648
	for child in board_container.get_children():
		var card_node := child as Control
		if card_node == null or not card_node.has_meta("card_type"):
			continue
		card_nodes.append(card_node)
		slots.append(card_node.get_index())
		if card_node.z_index < last_z:
			ordered = false
		last_z = card_node.z_index
	if ordered:
		return
	# Stable by (layer, current tree index): cards in the same layer keep their relative order.
	card_nodes.sort_custom(func(a: Control, b: Control) -> bool:
		if a.z_index != b.z_index:
			return a.z_index < b.z_index
		return a.get_index() < b.get_index())
	for i in card_nodes.size():
		if card_nodes[i].get_index() != slots[i]:
			board_container.move_child(card_nodes[i], slots[i])

func _remove_cached_node(cache: Dictionary, key: Variant) -> void:
	var node := cache.get(key) as Node
	if is_instance_valid(node):
		var parent := node.get_parent()
		if parent != null:
			parent.remove_child(node)
		node.queue_free()
	cache.erase(key)

func _update_board_card_node(button: Button, depth: int, card_size: Vector2, at: Vector2, z: int) -> void:
	if button.position != at:
		button.position = at
	if button.size != card_size:
		button.size = card_size
	if button.custom_minimum_size != card_size:
		button.custom_minimum_size = card_size
	if button.z_index != z:
		button.z_index = z
	var disabled := depth > 0
	if button.disabled != disabled:
		button.disabled = disabled
		if disabled and _juice_button == button:
			_juice_end_now()
	if button.get_child_count() == 0:
		return
	var face := button.get_child(0) as Control
	if face.size != card_size:
		face.size = card_size
	if face.custom_minimum_size != card_size:
		face.custom_minimum_size = card_size
	var has_art := bool(button.get_meta("veiled", false)) or _card_type_has_art(str(button.get_meta("card_type", "")))
	var use_gyro := depth == 0 and _gyro_cards_enabled()
	var render_3d := _card_render_3d() != null
	var material: Material
	if depth > 0:
		material = _dim_material(depth, has_art)
	elif use_gyro and not render_3d:
		material = _ensure_gyro_card_material(card_size)
	else:
		material = null
	if face.material != material:
		face.material = material
	for child in face.get_children():
		if child is Control:
			var child_control := child as Control
			if child_control.size != card_size:
				child_control.size = card_size
			if child_control.custom_minimum_size != card_size:
				child_control.custom_minimum_size = card_size
			if child.name != "CardShadow":
				var is_hovered_art := button == _juice_button and child_control == _juice_art
				if child_control is TextureRect:
					_sync_board_art_texture(child_control as TextureRect, button, card_size, depth, use_gyro, render_3d)
				var use_parent := depth > 0 or (use_gyro and not render_3d and not is_hovered_art)
				if child_control.use_parent_material != use_parent:
					child_control.use_parent_material = use_parent
				if child_control == _juice_art and not is_hovered_art:
					child_control.material = null

# In 3D mode an available board card shows the shared live view of its face while the gyroscope
# is on (one viewport per face, all cards of that face tilt together); otherwise the static
# texture. Art owned by hover/zone/flip is left alone.
func _sync_board_art_texture(art: TextureRect, button: Button, card_size: Vector2, depth: int, use_gyro: bool, render_3d: bool) -> void:
	if _live_owner(art) != "":
		return
	var shared = null
	if render_3d and use_gyro and depth == 0 and not bool(button.get_meta("veiled", false)):
		shared = _gyro_shared_live(str(art.get_meta("face_kind", "")), card_size)
	if shared != null:
		art.texture = shared.texture
		art.set_meta("gyro_live", true)
	elif bool(art.get_meta("gyro_live", false)):
		var type := str(button.get_meta("card_type", ""))
		art.texture = CardBackArt.back_texture() if bool(button.get_meta("veiled", false)) else _card_texture_for_type(type)
		art.set_meta("gyro_live", false)

func _set_card_button_face(button: Button, card_type: String, card_size: Vector2, shadow: bool, veiled: bool = false) -> void:
	button.set_meta("card_type", card_type)
	button.set_meta("veiled", veiled)
	for child in button.get_children():
		button.remove_child(child)
		child.queue_free()
	button.add_child(_make_card_rect(card_type, 0, card_size, shadow, false, veiled))

# --- Chains (spec 3.1 / 6.4) ---------------------------------------------------------------
func _make_lock_overlay(kind: String, card_size: Vector2, trios_left: int) -> Control:
	var overlay := Control.new()
	overlay.name = "LockOverlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.z_index = 30
	overlay.set_meta("lock_kind", kind)
	overlay.set_meta("trios_left", trios_left)
	var chains := TextureRect.new()
	chains.name = "LockChains"
	chains.texture = MechanicArt.chain_texture(kind)
	chains.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	chains.stretch_mode = TextureRect.STRETCH_SCALE
	chains.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	chains.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(chains)
	var badge := Control.new()
	badge.name = "LockBadge"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(badge)
	var art := TextureRect.new()
	art.name = "LockBadgeArt"
	art.texture = MechanicArt.lock_badge_texture(kind)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(art)
	if kind == LockRules.STONE:
		var label := Label.new()
		label.name = "LockNumber"
		label.text = str(maxi(1, trios_left))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_color_override("font_color", Color("#fff1d2"))
		label.add_theme_color_override("font_outline_color", Color("#14171b"))
		badge.add_child(label)
	_layout_lock_overlay(overlay, kind, card_size, trios_left)
	return overlay

func _layout_lock_overlay(overlay: Control, kind: String, card_size: Vector2, trios_left: int) -> void:
	overlay.size = card_size
	overlay.custom_minimum_size = card_size
	overlay.set_meta("trios_left", trios_left)
	var chains := overlay.get_node_or_null("LockChains") as Control
	if chains != null:
		chains.size = card_size
		chains.custom_minimum_size = card_size
	var badge := overlay.get_node_or_null("LockBadge") as Control
	if badge == null:
		return
	var badge_size := maxf(18.0, minf(card_size.x, card_size.y) * 0.58)
	badge.size = Vector2.ONE * badge_size
	badge.position = (card_size - badge.size) * 0.5
	badge.pivot_offset = badge.size * 0.5
	var art := badge.get_node_or_null("LockBadgeArt") as Control
	if art != null:
		art.size = badge.size
		art.custom_minimum_size = badge.size
	if kind == LockRules.STONE:
		var label := badge.get_node_or_null("LockNumber") as Label
		if label != null:
			label.text = str(maxi(1, trios_left))
			var number_size := maxi(UiTypography.role_floor(UiTypography.Role.HUD_NUMBER),
				int(round(badge_size * 0.62)))
			label.add_theme_constant_override("outline_size", maxi(1, int(round(badge_size * 0.05))))
			UiTypography.fit_label(label,
				Rect2(badge_size * Vector2(0.12, 0.10), badge_size * Vector2(0.76, 0.80)),
				UiTypography.Role.HUD_NUMBER, number_size,
				UiTypography.role_floor(UiTypography.Role.HUD_NUMBER))

func _attach_lock_overlay(face: Control, kind: String, card_size: Vector2, trios_left: int) -> Control:
	if face == null or not is_instance_valid(face) or kind == "":
		return null
	var overlay := _make_lock_overlay(kind, card_size, trios_left)
	face.add_child(overlay)
	return overlay

func _sync_board_card_lock(button: Button, card: Card, card_size: Vector2) -> void:
	if button == null or button.get_child_count() == 0:
		return
	var face := button.get_child(0) as Control
	if face == null:
		return
	var existing := face.get_node_or_null("LockOverlay") as Control
	if card.lock_kind == "":
		button.set_meta("locked", false)
		if existing != null:
			face.remove_child(existing)
			existing.queue_free()
		return
	button.set_meta("locked", true)
	if existing != null and str(existing.get_meta("lock_kind", "")) == card.lock_kind:
		_layout_lock_overlay(existing, card.lock_kind, card_size, card.lock_trios_left)
		return
	if existing != null:
		face.remove_child(existing)
		existing.queue_free()
	_attach_lock_overlay(face, card.lock_kind, card_size, card.lock_trios_left)

func _shake_card_lock(card_id: String) -> bool:
	var node := _board_nodes.get(card_id) as Button
	if not is_instance_valid(node) or node.get_child_count() == 0:
		return false
	var face := node.get_child(0) as Control
	if face == null:
		return false
	var overlay := face.get_node_or_null("LockOverlay") as Control
	if overlay == null:
		return false
	var badge := overlay.get_node_or_null("LockBadge") as Control
	if badge == null:
		return false
	if badge.has_meta("lock_shake_tween"):
		var previous = badge.get_meta("lock_shake_tween")
		if previous is Tween and (previous as Tween).is_valid():
			(previous as Tween).kill()
	var rest := (overlay.size - badge.size) * 0.5
	badge.position = rest
	overlay.set_meta("shaking", true)
	badge.set_meta("shaking", true)
	var tween := badge.create_tween()
	badge.set_meta("lock_shake_tween", tween)
	var step := LOCK_SHAKE_SECONDS / 6.0
	for x in [-LOCK_SHAKE_PX, LOCK_SHAKE_PX, -LOCK_SHAKE_PX * 0.72, LOCK_SHAKE_PX * 0.52, -LOCK_SHAKE_PX * 0.26, 0.0]:
		tween.tween_property(badge, "position:x", rest.x + float(x), step)
	tween.tween_callback(func():
		if is_instance_valid(overlay):
			overlay.set_meta("shaking", false)
		if is_instance_valid(badge):
			badge.set_meta("shaking", false)
			badge.position = rest
	)
	return true

func _on_locked_tap(card_id: String) -> void:
	locked_taps += 1
	var card: Card = controller.board.get_card(card_id) if controller != null else null
	var kind := str(card.lock_kind) if card != null else ""
	var trios_left := int(card.lock_trios_left) if card != null else 0
	last_lock_shake = {"card_id": card_id, "kind": kind, "trios_left": trios_left}
	lock_shakes.append(last_lock_shake.duplicate())
	_shake_card_lock(card_id)
	_play_effect("play_blocked")
	hero_bad_choice_reactions += 1
	if mascot != null and is_instance_valid(mascot):
		mascot.set_mood(Mascot.Mood.WORRIED, 2.0)

func _collect_unlock_info(unlocked_ids: Array) -> Array:
	var out: Array = []
	for raw_id in unlocked_ids:
		var card_id := str(raw_id)
		var kind := ""
		var node := _board_nodes.get(card_id) as Button
		if is_instance_valid(node) and node.get_child_count() > 0:
			var face := node.get_child(0) as Control
			var overlay := face.get_node_or_null("LockOverlay") as Control if face != null else null
			if overlay != null:
				kind = str(overlay.get_meta("lock_kind", ""))
		out.append({"card_id": card_id, "kind": kind})
	return out

func _on_locks_unlocked(unlocked_info: Array) -> void:
	for info in unlocked_info:
		var card_id := str(info.get("card_id", ""))
		var kind := str(info.get("kind", ""))
		lock_breaks.append({"card_id": card_id, "kind": kind})
		var node := _board_nodes.get(card_id) as Button
		if is_instance_valid(node):
			CardImpactFx.play(_fx(), node, _impact_config("", {"squash": false, "full": true, "intensity": 0.9}))

# Depth of every board card under the cards that cover it: 0 = reachable, 1 = covered only
# by reachable cards, 2 = covered by a depth-1 card, and so on. Cards are visited from the
# top layer down, so a card's blockers already have their depth when it is reached.
func _blocked_depths() -> Dictionary:
	var geometry_cards: Array[Card] = []
	var signature_parts := PackedStringArray()
	for c in controller.board.cards:
		if c.source != Card.Source.BOARD:
			continue
		geometry_cards.append(c)
		signature_parts.append("%s:%.3f:%.3f:%d" % [c.id, c.position.x, c.position.y, c.layer])
	var signature := "|".join(signature_parts)
	if signature != _blocker_cache_signature:
		_blocker_cache.clear()
		for card in geometry_cards:
			var blockers: Array[String] = []
			for other in geometry_cards:
				if other.layer > card.layer and BoardSpatialRules.blocks_with_layers(
					card.get_display_rect(), other.get_display_rect(), card.layer, other.layer):
					blockers.append(other.id)
			_blocker_cache[card.id] = blockers
		_blocker_cache_signature = signature
	var cards: Array[Card] = []
	for card in geometry_cards:
		if card.location == Card.Location.BOARD and not card.is_removed():
			cards.append(card)
	cards.sort_custom(func(a, b): return a.layer > b.layer)
	var depths: Dictionary = {}
	for card in cards:
		if card.state == Card.State.AVAILABLE:
			depths[card.id] = 0
			continue
		var depth := 1
		for blocker_id in _blocker_cache.get(card.id, []):
			if not depths.has(blocker_id):
				continue
			depth = maxi(depth, int(depths[blocker_id]) + 1)
		depths[card.id] = depth
	return depths

func _reserve_max_card_size() -> Vector2:
	return LANDSCAPE_RESERVE_CARD_SIZE if _is_landscape else PORTRAIT_RESERVE_CARD_SIZE

# Grid for the Reserve cards: the largest card size (down to RESERVE_MIN_CARD_PX) at which
# every card fits the box without overlap; only past that are rows overlapped, keeping a
# tappable strip of each card.
func _reserve_layout(count: int) -> Dictionary:
	var box := reserve_container.size
	var max_size := _reserve_max_card_size()
	if count <= 0 or box.x <= 0.0 or box.y <= 0.0:
		return {"size": max_size, "positions": []}
	var gap := 1.0
	var side := minf(max_size.x, box.y)
	var cols := 1
	var rows := count
	while true:
		cols = maxi(1, floori((box.x + gap) / (side + gap)))
		rows = ceili(float(count) / float(cols))
		if rows * side + (rows - 1) * gap <= box.y or side <= RESERVE_MIN_CARD_PX:
			break
		side -= 1.0
	var step_y := side + gap
	if rows > 1 and rows * side + (rows - 1) * gap > box.y:
		step_y = maxf(side * 0.4, (box.y - side) / float(rows - 1))
	# Centre the whole grid vertically and each row horizontally inside the field.
	var total_h := side + float(rows - 1) * step_y
	var y0 := maxf(0.0, (box.y - total_h) * 0.5)
	var positions: Array = []
	for i in count:
		var row := floori(float(i) / float(cols))
		var col := i % cols
		var in_row := mini(cols, count - row * cols)
		var row_width := in_row * side + float(in_row - 1) * gap
		var row_x0 := maxf(0.0, (box.x - row_width) * 0.5)
		positions.append(Vector2(row_x0 + col * (side + gap), y0 + float(row) * step_y))
	return {"size": Vector2(side, side), "positions": positions}

func _zone_card_size() -> Vector2:
	var base: Vector2 = _layout["zone_card_size"]
	if _is_landscape and _zone_card_boost > base.x:
		return Vector2(_zone_card_boost, _zone_card_boost)
	return base

# Landscape: zone cards track the Board's cards (>= ~88%) while the Board's are bigger than the zone's
# base size, up to LevelLayout.LANDSCAPE_ZONE_CARD_SIDE_MAX; they float higher over the bar.
func _update_zone_card_boost(board_card_px: float) -> void:
	if not _is_landscape or zone_container == null:
		_zone_card_boost = 0.0
		return
	var base: Vector2 = _layout["zone_card_size"]
	_zone_card_boost = clampf(floorf(board_card_px * ZONE_CARD_BOARD_RATIO), base.x, LevelLayout.LANDSCAPE_ZONE_CARD_SIDE_MAX)
	var side := maxf(base.x, _zone_card_boost)
	var bar := _rect("zone")
	var slots := _rect("zone_cards")
	zone_container.custom_minimum_size = Vector2(0.0, side)
	zone_container.position.y = (bar.size.y - side) * 0.5
	# The slots stay between the art's end caps (the miolo); only when the cards do not fit there may the
	# first / last one overlap up to a third of a cap (the layout's zone_cards is that widest row).
	var cols := maxi(1, int(_layout.get("zone_columns", 7)))
	var needed := side * cols + 2.0 * (cols - 1)
	var row_width := clampf(needed, minf(_rect("zone_miolo").size.x, slots.size.x), slots.size.x)
	zone_container.position.x = slots.position.x - bar.position.x + (slots.size.x - row_width) * 0.5
	zone_container.size = Vector2(row_width, side)

func _board_layout() -> Dictionary:
	# Scale the whole set of square faces into the clipped interior. The frame's inner
	# rect can be narrower than the generated grid, so include card extents in the fit.
	var positions: Array[Vector2] = []
	for card in controller.board.cards:
		if card.source == Card.Source.BOARD:
			positions.append(card.position)
	if positions.is_empty():
		return {"offset": Vector2.ZERO, "scale": 1.0, "origin": Vector2.ZERO, "position_scale": Vector2.ONE, "grid_positions": {}}
	var origin := Vector2(INF, INF)
	var far_edge := Vector2(-INF, -INF)
	for position in positions:
		origin = Vector2(minf(origin.x, position.x), minf(origin.y, position.y))
		far_edge = Vector2(maxf(far_edge.x, position.x), maxf(far_edge.y, position.y))
	var card_extent := Vector2.ONE * _card_size * BOARD_CARD_SCALE
	var content := far_edge - origin + card_extent
	var available := (board_container.size - Vector2.ONE * BOARD_PAD * 2.0).max(Vector2.ONE)
	var scale := minf(available.x / content.x, available.y / content.y)
	var scale_cap := LevelConfig.MAX_BOARD_CARD_PX / maxf(1.0, _card_size * BOARD_CARD_SCALE)
	scale = minf(scale, scale_cap)
	var position_scale := Vector2(BOARD_X_COMPRESSION, BOARD_Y_COMPRESSION)
	var grid_positions: Dictionary = {}
	for card in controller.board.cards:
		if card.source == Card.Source.BOARD:
			grid_positions[card.id] = Vector2(
				(card.position.x - origin.x) * position_scale.x,
				(card.position.y - origin.y) * position_scale.y)
	var scaled_content := content * scale
	return {
		"offset": (board_container.size - scaled_content) * 0.5,
		"scale": scale,
		"origin": origin,
		"position_scale": position_scale,
		"grid_positions": grid_positions,
	}

func _board_layout_legacy() -> Dictionary:
	# Keep the original board frame so removing cards does not collapse the layout.
	# Cards are drawn exactly where the generator put them (no per-layer visual offset).
	var visual_positions: Array = []
	for c in controller.board.cards:
		if c.source != Card.Source.BOARD:
			continue
		visual_positions.append(c.position)
	if visual_positions.is_empty():
		return {"offset": Vector2.ZERO, "scale": 1.0, "origin": Vector2.ZERO, "position_scale": Vector2.ONE, "grid_positions": {}}
	# Single source of scale: logical positions are mapped to the container by
	# BoardLayout.compute with a uniform scale. Positions are NOT snapped to a
	# fixed pitch — snapping scaled positions collapses distinct slots. The
	# scale never goes below LevelConfig.MIN_CARD_SCALE; if the container is too
	# small the layout is flagged (scale_limited) and surfaced as a warning.
	var card := _card_size * BOARD_CARD_SCALE
	var fit := BoardLayout.compute(visual_positions, board_container.size, card, LevelConfig.MIN_CARD_SCALE)
	_scale_limited = bool(fit["scale_limited"])
	# Boards are wide with many small cards: a board card is never drawn larger than
	# LevelConfig.MAX_BOARD_CARD_PX. Small boards keep that size and are re-centered.
	var max_scale := LevelConfig.MAX_BOARD_CARD_PX / maxf(1.0, _card_size * BOARD_CARD_SCALE)
	if float(fit["scale"]) > max_scale:
		fit["scale"] = max_scale
		fit["offset"] = Vector2(
			maxf(0.0, (board_container.size.x - (float(fit["span_x"]) + card) * max_scale) / 2.0),
			maxf(0.0, (board_container.size.y - (float(fit["span_y"]) + card) * max_scale) / 2.0)
		)
	var position_scale := Vector2(BOARD_X_COMPRESSION, BOARD_Y_COMPRESSION)
	var grid_positions := {}
	for c in controller.board.cards:
		if c.source != Card.Source.BOARD:
			continue
		grid_positions[c.id] = Vector2(
			(c.position.x - fit["origin"].x) * position_scale.x,
			(c.position.y - fit["origin"].y) * position_scale.y
		)
	# BoardLayout.compute sizes the *logical* span, but the final node rect is the scaled
	# position plus the rendered card size (and the max-scale cap can re-centre it). Measure
	# that real bbox and re-centre the offset so no card can ever leave the container:
	# min >= 0 and max <= board_container.size, with the same uniform scale/pitches.
	var scale: float = float(fit["scale"])
	var card_size := Vector2(_card_size, _card_size) * scale * BOARD_CARD_SCALE
	var content_min := Vector2(INF, INF)
	var content_max := Vector2(-INF, -INF)
	for p: Vector2 in grid_positions.values():
		var scaled := p * scale
		content_min = Vector2(minf(content_min.x, scaled.x), minf(content_min.y, scaled.y))
		content_max = Vector2(maxf(content_max.x, scaled.x + card_size.x), maxf(content_max.y, scaled.y + card_size.y))
	var content := content_max - content_min
	var target := (board_container.size - content) * 0.5 - content_min
	# When the board fits, pin it inside (lower bound keeps min >= 0; upper keeps max <= size).
	if content.x <= board_container.size.x:
		target.x = clampf(target.x, -content_min.x, board_container.size.x - content_max.x)
	if content.y <= board_container.size.y:
		target.y = clampf(target.y, -content_min.y, board_container.size.y - content_max.y)
	fit["offset"] = target
	return {
		"offset": fit["offset"],
		"scale": fit["scale"],
		"origin": fit["origin"],
		"position_scale": position_scale,
		"grid_positions": grid_positions,
	}

# Single transform, shared by render() and _board_card_rect(): logical ->
# visual node position. No re-snap happens here.
func _board_node_position(layout: Dictionary, visual_position: Vector2) -> Vector2:
	return layout["offset"] + visual_position * layout["scale"]

func _show_layout_warning_if_needed() -> void:
	var warn := _scale_limited
	if not warn:
		if _layout_warning != null:
			_layout_warning.visible = false
		return
	if _layout_warning == null:
		_layout_warning = Label.new()
		_layout_warning.add_theme_font_size_override("font_size", 10)
		_layout_warning.add_theme_color_override("font_color", Color("#3a2410"))
		_layout_warning.add_theme_color_override("font_color_shadow", Color(1, 1, 1, 0.7))
		_layout_warning.add_theme_constant_override("shadow_offset_x", 1)
		_layout_warning.add_theme_constant_override("shadow_offset_y", 1)
		_layout_warning.z_index = 2000
		_layout_warning.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_layout_warning)
	var msg := Localizer.t("landscape_warning") if (_is_landscape and not _fits_landscape) else Localizer.t("layout_warning")
	_layout_warning.text = msg
	_layout_warning.visible = true
	_layout_warning.reset_size()
	# Portrait has no 44 px bar any more: keep the warning above the footer, never off-screen.
	var warn_y := float(_layout["header_height"]) if _is_landscape else maxf(
		0.0, get_viewport_rect().size.y - _layout_warning.size.y - 8.0)
	_layout_warning.position = Vector2(get_viewport_rect().size.x - _layout_warning.size.x - 8, warn_y)

# `depth` > 0 marks a blocked board card: it is dimmed by the DEPTH_* tables (see
# _dim_material). `shadow` adds the soft drop shadow board cards use so stacked layers read.
# A type with art is drawn as that art alone (it already carries its own frame); the others
# get the coloured panel with the emoji placeholder.
func _card_texture_for_type(type: String) -> Texture2D:
	if type == CardTypeRegistry.JOKER:
		return CardBackArt.joker_texture()
	return UiHelpers.card_texture(type)

func _card_type_has_art(type: String) -> bool:
	return type == CardTypeRegistry.JOKER or UiHelpers.has_card_art(type)

func _card_node_matches(node: Control, type: String, veiled: bool) -> bool:
	return str(node.get_meta("card_type", "")) == type and bool(node.get_meta("veiled", false)) == veiled

func _apply_card_rect_style(root: Panel, type: String, shadow: bool, zone_shadow: bool, veiled: bool) -> void:
	var card_style := StyleBoxFlat.new()
	# bg_color names the type for face-up cards (smoke_rapid_taps reads it back from the zone slots).
	# A veiled card uses a neutral back colour so its style never leaks the hidden type.
	card_style.bg_color = Color("#162560") if veiled else CardTypeRegistry.color(type)
	var has_art := veiled or _card_type_has_art(type)
	if has_art:
		# Painted face: the fill is not drawn and there is no border, rounding or extra
		# shadow, so only the frame painted in the PNG is visible.
		card_style.draw_center = false
		card_style.set_corner_radius_all(0)
		card_style.shadow_size = 0
	else:
		card_style.border_color = Color("#fff2d5")
		card_style.set_border_width_all(2)
		card_style.set_corner_radius_all(5)
	if (shadow or zone_shadow) and not has_art:
		# Placeholder cards have no alpha silhouette; a soft rounded box shadow is fine.
		card_style.shadow_color = Color(0.0, 0.0, 0.0, 0.50 if zone_shadow else 0.30)
		card_style.shadow_size = 5 if zone_shadow else 2
		card_style.shadow_offset = Vector2(2.0, 4.0) if zone_shadow else Vector2(1.0, 2.0)
	root.add_theme_stylebox_override("panel", card_style)

func _make_card_rect(type: String, depth: int, card_size: Vector2, shadow: bool = false, zone_shadow: bool = false, veiled: bool = false) -> Control:
	var root := Panel.new()
	root.set_meta("card_type", type)
	root.set_meta("veiled", veiled)
	root.custom_minimum_size = card_size
	root.size = card_size
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_card_rect_style(root, type, shadow, zone_shadow, veiled)
	var has_art := veiled or _card_type_has_art(type)
	if (shadow or zone_shadow) and has_art:
		# Painted cards use their own alpha silhouette, never a transparent rectangle.
		var card_tex: Texture2D = CardBackArt.back_texture() if veiled else _card_texture_for_type(type)
		var shadow_tex := UiHelpers.shadow_texture(
			card_tex, 3.4 if zone_shadow else 1.5, 0.62 if zone_shadow else 0.30)
		if shadow_tex != null:
			var shadow_node := Control.new()
			shadow_node.name = "CardShadow"
			shadow_node.custom_minimum_size = card_size
			shadow_node.size = card_size
			shadow_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var shadow_offset := Vector2(3.0, 5.0) if zone_shadow else Vector2(1.0, 2.0)
			shadow_node.draw.connect(func():
				shadow_node.draw_texture_rect(shadow_tex, Rect2(shadow_offset, shadow_node.size), false))
			root.add_child(shadow_node)
	var art := _make_card_art(type, card_size, veiled)
	root.add_child(art)
	if depth > 0:
		root.material = _dim_material(depth, has_art)
		art.use_parent_material = true
	return root

# Swaps the face of an existing card rect in place (veil reveal on a flight ghost, Joker
# chameleon on a matched card overlay) without touching its layout or transform.
func _set_card_rect_face(root: Control, type: String, card_size: Vector2, veiled: bool) -> void:
	if root is Panel:
		_apply_card_rect_style(root as Panel, type, false, false, veiled)
	for child in root.get_children():
		if child.name == "CardShadow":
			continue
		root.remove_child(child)
		child.queue_free()
	root.set_meta("card_type", type)
	root.set_meta("veiled", veiled)
	root.add_child(_make_card_art(type, card_size, veiled))

# One shared material per depth (and per art/placeholder kind): brightness and saturation
# come from the DEPTH_* tables.
func _dim_material(depth: int, art: bool = false) -> ShaderMaterial:
	var brightness: Array = ART_DEPTH_BRIGHTNESS if art else DEPTH_BRIGHTNESS
	var saturation: Array = ART_DEPTH_SATURATION if art else DEPTH_SATURATION
	var index := clampi(depth, 0, brightness.size() - 1)
	var key := index + (100 if art else 0)
	if not _dim_materials.has(key):
		if _dim_shader == null:
			_dim_shader = Shader.new()
			_dim_shader.code = DIM_SHADER_CODE
		var material := ShaderMaterial.new()
		material.shader = _dim_shader
		material.set_shader_parameter("brightness", float(brightness[index]))
		material.set_shader_parameter("saturation", float(saturation[index]))
		_dim_materials[key] = material
	return _dim_materials[key]

# Art cards draw the full-resolution face (UiHelpers.card_texture) at the card's size; the GPU
# picks the right mipmap for the physical screen size, so it stays sharp at any window scale.
func _make_card_art(type: String, card_size: Vector2, veiled: bool = false) -> Control:
	var texture: Texture2D = CardBackArt.back_texture() if veiled else _card_texture_for_type(type)
	if texture != null:
		var art := TextureRect.new()
		art.name = "CardArt"
		art.texture = texture
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_SCALE
		# Full-resolution art scaled by the GPU to the real on-screen size (see card_texture).
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		art.position = Vector2.ZERO
		art.size = card_size
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.set_meta("veiled", veiled)
		art.set_meta("face_kind", _face_kind(type, veiled))
		return art
	return _make_card_placeholder(type, card_size)

func _make_card_placeholder(type: String, card_size: Vector2) -> Label:
	var label := UiHelpers.symbol_label(CardTypeRegistry.symbol(type), int(card_size.y * 0.55))
	label.position = Vector2.ZERO
	label.size = card_size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _make_card_button(card: Card, depth: int, on_click: Callable, card_size: Vector2, shadow: bool = false) -> Button:
	var btn := Button.new()
	btn.set_meta("card_type", card.type)
	btn.set_meta("veiled", card.veiled)
	btn.flat = true
	btn.custom_minimum_size = card_size
	btn.size = card_size
	btn.disabled = depth > 0
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_child(_make_card_rect(card.type, depth, card_size, shadow, false, card.veiled))
	btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	btn.pressed.connect(on_click)
	return btn

func _make_card_display(type: String, card_size: Vector2, zone_shadow: bool = false, veiled: bool = false) -> Control:
	return _make_card_rect(type, 0, card_size, false, zone_shadow, veiled)

# `on_zone` draws the painted card frame as the empty selection slot; otherwise it is
# the dark kit slot used by an empty Support Deck.
func _make_empty_slot(card_size: Vector2, on_zone: bool = false) -> Control:
	if on_zone:
		# W2.4: every free slot of the Clearing Zone shows from the start as a dim socket (the Collection
		# pack's open gold card frame, 9-sliced square), so the empty bar reads as "7 places to fill".
		var empty := Control.new()
		empty.name = "ZoneEmptySlot"
		empty.custom_minimum_size = card_size
		empty.size = card_size
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Landscape: the cards float taller than the thin bar, so the socket keeps to the wood between
		# the carved diamonds on its rims (a card-wide band, centred like the floating card).
		var socket := Rect2(Vector2.ZERO, card_size)
		if _is_landscape:
			var band := minf(card_size.y, _rect("zone").size.y * ZONE_SLOT_LANDSCAPE_BAND)
			socket = Rect2(ZONE_SLOT_LANDSCAPE_INSET, (card_size.y - band) * 0.5, card_size.x - ZONE_SLOT_LANDSCAPE_INSET * 2.0, band)
		var frame_data := UiHelpers.trimmed_nine_patch(UiHelpers.hires_texture(ZONE_SLOT_FRAME_ART), socket.size, ZONE_SLOT_FRAME_MARGINS, "zone_slot_frame")
		if not frame_data.is_empty():
			var frame := UiHelpers.nine_patch_rect(frame_data, socket.size)
			frame.position = socket.position
			frame.name = "ZoneSlotFrame"
			frame.draw_center = false
			frame.modulate = ZONE_SLOT_TINT
			empty.add_child(frame)
		return empty
	var slot := Panel.new()
	slot.custom_minimum_size = card_size
	slot.size = card_size
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# The kit's 48 px square, 9-sliced to the slot size and dimmed so cards stand out on it.
	var style := UiHelpers.kit_stylebox("slot_48", 4, 0)
	style.modulate_color = Color(0.62, 0.55, 0.5, 0.75)
	slot.add_theme_stylebox_override("panel", style)
	return slot

# Number of visible card edges: the pile's thickness follows its share of the deck left.
func _pile_edges(deck: DeckManager) -> int:
	var remaining := deck.remaining_count()
	if remaining <= 1:
		return 0
	var total := maxi(deck.card_types.size(), 2)
	var edges := clampi(roundi(float(PILE_MAX_EDGES) * float(remaining - 1) / float(total - 1)), 1, PILE_MAX_EDGES)
	# Never pretend there are more cards than the ones actually left under the top.
	return mini(edges, remaining - 1)

# Draws a deck as a pile: the real faces of the next cards are stacked behind the
# face-up top card, fanning left (deck A) or right (deck B). The top card covers most
# of each lower face, leaving its frame as the visible stacked edge.
func _update_deck_button(btn: Button, deck: DeckManager, edges_left: bool) -> void:
	var card_size := _deck_card_size()
	var signature := "%d|%d|%s|%s|%s" % [
		deck.current_index, deck.remaining_count(), deck.current_type(), str(edges_left), str(card_size),
	]
	if str(btn.get_meta("deck_render_signature", "")) == signature:
		return
	btn.set_meta("deck_render_signature", signature)
	if _juice_button == btn:
		_juice_end_now()
	var stack := btn.get_meta("deck_stack") as Control
	if stack != null:
		_clear(stack)
	_clear(btn)
	var pile_size := _deck_pile_size()
	var pile_origin: Vector2 = btn.get_meta("deck_pile_origin", Vector2.ZERO)
	var face_offset: Vector2 = btn.get_meta("deck_face_offset", Vector2.ZERO)
	var face_position := Vector2.ZERO if _is_landscape else face_offset
	btn.position = pile_origin + face_offset if _is_landscape else pile_origin
	btn.size = card_size if _is_landscape else pile_size
	var face_rect := Rect2(face_position, card_size)
	btn.set_meta("face_rect", face_rect)
	if deck.is_empty():
		btn.disabled = true
		var empty := _make_empty_slot(card_size)
		empty.position = face_position
		btn.add_child(empty)
		btn.set_meta("face", empty)
		_fade_out_deck(btn)
		return
	btn.set_meta("faded", false)
	if btn.has_meta("fade_tween"):
		var fade: Tween = btn.get_meta("fade_tween")
		if fade != null and fade.is_valid():
			fade.kill()
		btn.remove_meta("fade_tween")
	btn.modulate = Color.WHITE
	btn.scale = Vector2.ONE
	btn.visible = true
	btn.disabled = false
	var edges := _pile_edges(deck)
	var edge_step := _deck_pile_edge_step()
	# Far cards first, then nearer ones, so the top card covers them naturally.
	for i in range(edges, 0, -1):
		var type_index := deck.current_index + i
		if type_index >= deck.card_types.size():
			continue
		var lower := _make_card_rect(str(deck.card_types[type_index]), 0, card_size)
		lower.position = face_offset + Vector2(
			(-1.0 if edges_left else 1.0) * float(i) * edge_step, 0.0)
		lower.modulate = Color(1, 1, 1, 1).darkened(0.05 * float(i))
		if stack != null:
			stack.add_child(lower)
	var face := _make_card_rect(deck.current_type(), 0, card_size, true)
	face.position = face_position
	btn.add_child(face)
	btn.set_meta("face", face)
	var badge := Panel.new()
	badge.name = "DeckCountBadge"
	var badge_scale := card_size.x / DECK_CARD_SIZE.x
	badge.size = Vector2(16.0, 12.0) * badge_scale
	badge.position = face_position + Vector2(
		card_size.x - badge.size.x - 2.0 * badge_scale,
		2.0 * badge_scale)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_style := StyleBoxFlat.new()
	badge_style.bg_color = Color(0, 0, 0, 0.58)
	badge_style.set_corner_radius_all(5)
	badge.add_theme_stylebox_override("panel", badge_style)
	btn.add_child(badge)
	var cnt := Label.new()
	cnt.name = "DeckCount"
	cnt.text = str(deck.remaining_count())
	cnt.set_anchors_preset(Control.PRESET_FULL_RECT)
	cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cnt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cnt.add_theme_font_size_override("font_size", 9)
	cnt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(cnt)

# Global rect of the pile's top card (where a drawn card takes off from).
func _deck_face_rect(btn: Button) -> Rect2:
	var local: Rect2 = btn.get_meta("face_rect", Rect2(Vector2.ZERO, btn.size))
	return Rect2(btn.get_global_rect().position + local.position, local.size)

func _fade_out_deck(btn: Button) -> void:
	if bool(btn.get_meta("faded", false)):
		return
	btn.set_meta("faded", true)
	var t := btn.create_tween()
	btn.set_meta("fade_tween", t)
	t.set_parallel(true)
	t.tween_property(btn, "modulate:a", 0.0, 0.3)
	t.tween_property(btn, "scale", Vector2(0.7, 0.7), 0.3)
	t.chain().tween_callback(func(): btn.visible = false)

# A PanelContainer in the kit's brown window style (help and end panels).
func _make_kit_panel(margin_x: int, margin_top: int, margin_bottom: int) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := UiHelpers.kit_stylebox("panel_board", FRAME_MARGIN, 0)
	style.content_margin_left = margin_x
	style.content_margin_right = margin_x
	style.content_margin_top = margin_top
	style.content_margin_bottom = margin_bottom
	panel.add_theme_stylebox_override("panel", style)
	return panel

func _viewport_is_landscape() -> bool:
	var viewport_size := get_viewport_rect().size
	return viewport_size.x >= viewport_size.y

func _power_name(p: String) -> String:
	if p in PowerManager.POWERS:
		return Localizer.t("power_" + p)
	return p

func _power_icon(p: String) -> String:
	match p:
		"hold":
			return "ðŸ“¥"
		"undo":
			return "↩️"
		"refresh":
			return "ðŸ”€"
	return "?"

func _on_help() -> void:
	if _help_shown:
		return
	_help_shown = true
	if controller != null:
		controller.pause()
	if mascot != null:
		mascot.hide_bubble()
	# The Fantasy Collection pack panel, built by the same helper as the main menu's Help (HelpPanel):
	# veil (a tap outside closes), plaque, description board and the red X; Esc / Back close it too.
	var overlay := HelpPanel.build(get_viewport_rect().size, Localizer.t("help"), Localizer.t("help_text"), _close_help, {"tabs": true})
	overlay.name = "HelpOverlay"
	overlay.z_index = 900
	add_child(overlay)
	_sync_pause_overlay()

func _close_help() -> void:
	var overlay := get_node_or_null("HelpOverlay")
	if overlay == null:
		return
	overlay.name = "HelpOverlayClosing"
	overlay.queue_free()
	_help_shown = false
	# Help reached from the pause menu (portrait: Options > Help) goes back to the pause.
	if _pause_open:
		_sync_pause_overlay()
	elif controller != null and not _settings_open:
		controller.resume()

# --- In-game settings ---------------------------------------------------------------------
# The gear opens the same settings as the Options screen. Everything applies at once
# through the Game API (and so persists); the level itself is never restarted: language
# rebuilds the screen UI around the live controller, orientation goes through the
# existing resize path, and the overlay is re-created on top of either rebuild.

func _on_settings() -> void:
	if _settings_open or _help_shown or _ended or controller == null:
		return
	_play_effect("play_ui_setting")
	_settings_open = true
	controller.pause()
	# A quick gear tap can land while the level-name intro is still on screen (z1500);
	# it must not sit over the settings panel.
	var intro := find_child("IntroOverlay", true, false)
	if intro != null:
		intro.queue_free()
	if _instruction_bubble != null and is_instance_valid(_instruction_bubble):
		_instruction_bubble.queue_free()
		_instruction_bubble = null
	if mascot != null:
		mascot.hide_bubble()
	_build_settings_overlay()
	_sync_pause_overlay()

# Portrait: Help is reached from the settings overlay (which resumes the Level when it closes).
func _on_settings_help() -> void:
	_close_settings()
	_on_help()

func _close_settings() -> void:
	var overlay := get_node_or_null("SettingsOverlay")
	if overlay != null:
		overlay.name = "SettingsOverlayClosing"
		overlay.queue_free()
	_settings_sound_page = false
	_settings_display_page = false
	DisplaySettings.revert(Game)  # an unanswered "Keep these settings?" does not survive the panel
	DisplaySettings.close_picker()
	if not _settings_open:
		return
	_settings_open = false
	_orientation_change_armed = false
	# Options opened from the pause menu close back onto it; the clock stays stopped.
	if _pause_open:
		_sync_pause_overlay()
	elif controller != null and not _help_shown:
		controller.resume()

# W2.1 Sound page: the gear panel swaps its rows in place (the Level stays paused underneath).
func _show_settings_page(sound_page: bool, display_page: bool = false) -> void:
	_settings_sound_page = sound_page
	_settings_display_page = display_page
	var overlay := get_node_or_null("SettingsOverlay")
	if overlay != null:
		overlay.name = "SettingsOverlayClosing"
		overlay.queue_free()
	_build_settings_overlay()

func _on_settings_sound_page() -> void:
	_show_settings_page(true)

# Check / X: back to the main rows from the Sound page, otherwise close the panel.
func _on_settings_display_page() -> void:
	DisplaySettings.close_picker()
	_show_settings_page(false, true)

func _on_settings_close_page() -> void:
	if _settings_display_page and DisplaySettings.pending():
		# Esc / back on "Keep these settings?" = Revert (the page stays open).
		DisplaySettings.revert(Game)
		_show_settings_page(false, true)
		return
	if _settings_display_page and DisplaySettings.picking():
		DisplaySettings.close_picker()  # the list closes onto the rows
		_show_settings_page(false, true)
		return
	if _settings_sound_page or _settings_display_page:
		_show_settings_page(false)
		return
	_close_settings()

func _on_settings_audio_restore() -> void:
	Game.reset_audio_defaults()
	_refresh_sound_icon()
	_show_settings_page(true)

func _build_settings_overlay() -> void:
	var overlay := Control.new()
	overlay.name = "SettingsOverlay"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.z_index = 900
	add_child(overlay)
	# Tapping the shade also closes, so the overlay can never trap the player.
	var shade := ColorRect.new()
	shade.name = "SettingsShade"
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed:
			_close_settings()
	)
	overlay.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	var row_count := 3 + (1 if SettingsUi.gyro_on_main_page() else 0) \
		+ (0 if _rect("help").has_area() else 1) + (1 if SettingsUi.extra_page_available() and not _is_landscape else 0)
	if _settings_sound_page:
		row_count = 5  # three labelled sliders + Restore defaults (SettingsUi.add_sound_rows)
	elif _settings_display_page:
		row_count = SettingsUi.display_row_count(Game.settings)
	var panel := _make_settings_panel(row_count)
	center.add_child(panel)
	var col := panel.find_child("SettingsBody", true, false) as VBoxContainer
	if col == null:
		return
	# The v2 settings plate is localised (config_2/Configu); the text Label is only
	# a missing-art fallback. The close badge is positioned independently below.
	var header := HBoxContainer.new()
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(header)
	var title_art: String = str(V2_SETTINGS_TITLE_ART["pt" if Localizer.current == "pt" else "en"])
	var title_texture := UiHelpers.hires_texture(V2_KIT_DIR + title_art)
	var plate_height := 38.0 if _is_landscape else 46.0
	if SettingsUi.texture(SettingsUi.HEADER_ART) != null:
		var title_key := "sound_label" if _settings_sound_page else (SettingsUi.extra_page_title_key() if _settings_display_page else "settings")
		header.add_child(SettingsUi.title_plate("SettingsTitle", Localizer.t(title_key), plate_height, int(round(plate_height * 0.62)), Color.WHITE, 255.0))
	elif title_texture != null:
		var heading_art := TextureRect.new()
		heading_art.name = "SettingsTitle"
		heading_art.texture = title_texture
		heading_art.set_meta("source_path", V2_KIT_DIR + title_art)
		heading_art.set_meta("locale", "pt" if Localizer.current == "pt" else "en")
		heading_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		heading_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		heading_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		heading_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		heading_art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heading_art.custom_minimum_size = Vector2(0, 28 if _is_landscape else 32)
		header.add_child(heading_art)
	else:
		var heading := Label.new()
		heading.name = "SettingsTitle"
		heading.text = Localizer.t("settings")
		heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heading.add_theme_font_size_override("font_size", 16)
		heading.add_theme_color_override("font_color", TEXT_PRIMARY)
		header.add_child(heading)
	var row_height := 32 if _is_landscape else 36
	var rows: VBoxContainer
	if _is_landscape:
		var rows_center := HBoxContainer.new()
		rows_center.name = "SettingsRowsCenter"
		rows_center.alignment = BoxContainer.ALIGNMENT_CENTER
		rows_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(rows_center)
		rows = VBoxContainer.new()
		rows.name = "SettingsRows"
		rows.custom_minimum_size.x = 260.0
		rows.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		rows.add_theme_constant_override("separation", 2)
		rows_center.add_child(rows)
	else:
		rows = col
	if _settings_sound_page:
		SettingsUi.add_sound_rows(rows, row_height, _is_landscape, _refresh_sound_icon, _on_settings_audio_restore)
	elif _settings_display_page:
		SettingsUi.add_display_rows(rows, row_height, _is_landscape,
			func(node_name: String, text: String, callback: Callable, index: int) -> Control:
				return _make_settings_row(node_name, text, callback, row_height, V2_CONFIG_ROW_ART[index % 2]),
			# The gyroscope row changes the cards' parallax: rebuild the screen (the panel survives it).
			func():
				if DisplaySettings.is_supported():
					_show_settings_page(false, true)
				else:
					_rebuild_for_settings())
	else:
		rows.add_child(_make_settings_row("LanguageButton", Localizer.t("language"), _on_settings_language, row_height, V2_CONFIG_ROW_ART[0]))
		rows.add_child(_make_settings_row("OrientationButton", _settings_orientation_text(), _on_settings_orientation, row_height, V2_CONFIG_ROW_ART[1]))
		rows.add_child(_make_settings_row("AmbientFxButton", _settings_ambient_fx_text(), _on_settings_ambient_fx, row_height, V2_CONFIG_ROW_ART[2]))
		# On a phone the gyroscope row is on the Device page (W2.9).
		if SettingsUi.gyro_on_main_page():
			rows.add_child(_make_settings_row("GyroParallaxButton", _settings_gyro_parallax_text(), _on_settings_gyro_parallax, row_height, V2_CONFIG_ROW_ART[2]))
		if not _rect("help").has_area():
			rows.add_child(_make_settings_row("HelpButton", Localizer.t("help"), _on_settings_help, row_height, V2_CONFIG_ROW_ART[0]))
		# W2.1: the volume lives on the Sound page (one slider per category); this row opens it.
		# W2.10 / W2.9: extra page = Display on PC, Device (Vibration) on a phone; in landscape it shares
		# the Sound row (no room for one more row).
		if SettingsUi.extra_page_available() and _is_landscape:
			rows.add_child(SettingsUi.page_pair_row(row_height, _on_settings_sound_page, _on_settings_display_page))
		else:
			rows.add_child(_make_settings_row("SoundPageButton", Localizer.t("sound_label"), _on_settings_sound_page, row_height, V2_CONFIG_ROW_ART[1]))
			if SettingsUi.extra_page_available():
				rows.add_child(_make_settings_row("DisplayPageButton", Localizer.t(SettingsUi.extra_page_title_key()), _on_settings_display_page, row_height, V2_CONFIG_ROW_ART[0]))
	SettingsUi.unify_fonts(rows)
	# W2.10: while "Keep these settings?" is open only Keep / Revert answer it (Esc / back = Revert).
	if _settings_display_page and DisplaySettings.pending():
		var keep_version := SettingsUi.version_footer()
		if keep_version != null:
			panel.add_child(keep_version)
		_connect_settings_clicks(overlay)
		return
	# Same pattern in both orientations: red X at the panel's top-right corner, green check on the
	# bottom edge. On the Sound page they go back to the main rows.
	var close := _make_v2_action_icon(
		"SettingsClose", V2_ACCEPT_ART, Localizer.t("confirm"),
		_on_settings_close_page, Vector2(317.04, 65.61), true)
	close.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	close.offset_left = -158.52
	close.offset_top = -65.61
	close.offset_right = 158.52
	close.offset_bottom = 0.0
	panel.add_child(close)
	var corner_close := _make_v2_action_icon(
		"SettingsCornerClose", V2_CLOSE_ART, Localizer.t("close"),
		_on_settings_close_page, Vector2(280.0, 78.0), true)
	corner_close.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	corner_close.offset_left = -280.0
	corner_close.offset_top = 0.0
	corner_close.offset_right = 0.0
	corner_close.offset_bottom = 78.0
	_align_action_face_right(corner_close)
	panel.add_child(corner_close)
	var version := SettingsUi.version_footer()
	if version != null:
		panel.add_child(version)
	# Every option inside the gear window clicks with the same sound as the gear itself.
	_connect_settings_clicks(overlay)

# Connected once per overlay build (the overlay is always re-created), covering the option
# rows, the volume buttons and both closes.
func _connect_settings_clicks(node: Node) -> void:
	for child in node.get_children():
		if child is BaseButton:
			(child as BaseButton).pressed.connect(_play_settings_click)
		_connect_settings_clicks(child)

func _play_settings_click() -> void:
	_play_effect("play_ui_setting")

# v2 Options frame: panel_options.png scaled to its own aspect, with a body margin that
# keeps the rows on the painted stone, clear of the gold border and the top gem.
func _make_settings_panel(row_count := 4) -> Control:
	return UiHelpers.options_panel(_is_landscape, row_count)

# Circular v2 Accept/Close badge (the painted icon carries the action; no text label).
func _make_v2_action_icon(node_name: String, art_path: String, label: String, callback: Callable, button_size: Vector2, nine_slice: bool = false) -> Button:
	var texture := UiHelpers.hires_texture(art_path)
	if texture == null:
		var fallback := Button.new()
		fallback.name = node_name
		fallback.text = label
		fallback.custom_minimum_size = button_size
		fallback.size = button_size
		fallback.pressed.connect(callback)
		return fallback
	var btn := _make_face_button(node_name, texture, button_size, label, callback, nine_slice)
	btn.set_meta("source_path", art_path)
	return btn

func _align_action_face_right(button: Button) -> void:
	var face := button.find_child("Face", true, false) as Control
	var shadow := button.find_child("Shadow", true, false) as Control
	if face != null:
		if face is NinePatchRect:
			face.position = Vector2(button.size.x - button.size.y, 0.0)
		else:
			face.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			face.offset_left = -button.size.y
			face.offset_top = 0.0
			face.offset_right = 0.0
			face.offset_bottom = button.size.y
	if shadow != null:
		shadow.position = Vector2(button.size.x - button.size.y + 2.0, 3.0)
		shadow.size = Vector2(button.size.y, button.size.y)

func _apply_v2_row_style(btn: Button, art_path: String, row_height: int) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var tint := Color.WHITE
		match state:
			"hover":
				tint = Color(1.12, 1.12, 1.12)
			"pressed":
				tint = Color(0.82, 0.82, 0.82)
			"disabled":
				tint = Color(0.65, 0.65, 0.65, 0.85)
		btn.add_theme_stylebox_override(state, _v2_row_style(art_path, tint, row_height))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", TEXT_PRIMARY)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)

func _v2_row_style(art_path: String, tint := Color.WHITE, row_height: int = 36) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	var texture := UiHelpers.hires_texture(art_path)
	if texture != null:
		# Fit to the displayed row height, then 9-slice the gem end-caps while the centre expands.
		var aspect := float(texture.get_width()) / float(maxi(1, texture.get_height()))
		var target := Vector2(float(row_height) * aspect, float(row_height))
		var sliced := UiHelpers.trimmed_nine_patch(
			texture, target, Rect2(0.12, 0.14, 0.12, 0.14),
			"settings_row:%s:%d" % [art_path, row_height])
		style.texture = sliced.get("texture", texture)
		var margins: Rect2i = sliced.get("margins", Rect2i())
		style.texture_margin_left = margins.position.x
		style.texture_margin_top = margins.position.y
		style.texture_margin_right = margins.size.x
		style.texture_margin_bottom = margins.size.y
	style.draw_center = true
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.set_meta("source_path", art_path)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	style.modulate_color = tint
	return style

func _make_settings_row(node_name: String, text: String, callback: Callable, height: int, art_path: String) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.text = text
	btn.custom_minimum_size = Vector2(0, height)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 16 if height >= 36 else 13)
	btn.tooltip_text = text
	btn.pressed.connect(callback)
	if SettingsUi.texture(SettingsUi.OPTION_ART) != null:
		var kind := SettingsUi.Kind.VARIANT if art_path == V2_CONFIG_ROW_ART[1] else SettingsUi.Kind.OPTION
		SettingsUi.apply_row(btn, kind, height, Color.WHITE)
		var base_size := 16 if height >= 36 else 14
		SettingsUi.apply_font(btn, base_size)
		SettingsUi.fit_text(btn, kind, height, base_size, 260.0)
		btn.add_theme_stylebox_override("focus", btn.get_theme_stylebox("hover"))
		return btn
	_apply_v2_row_style(btn, art_path, height)
	return btn

func _settings_orientation_text() -> String:
	var current := "landscape" if str(Game.settings.get("orientation", "portrait")) == "landscape" else "portrait"
	return "%s: %s" % [Localizer.t("orientation_label"), Localizer.t(current)]

func _settings_gyro_parallax_text() -> String:
	return "%s: %s" % [Localizer.t("gyro_parallax_label"), Localizer.t("option_on") if Game.gyro_parallax_enabled() else Localizer.t("option_off")]

func _on_settings_language() -> void:
	Game.set_locale("en" if Localizer.current == "pt" else "pt")
	_rebuild_for_settings()

func _settings_ambient_fx_text() -> String:
	return "%s: %s" % [Localizer.t("ambient_fx_label"), Localizer.t("ambient_fx_on") if Game.ambient_fx_enabled() else Localizer.t("ambient_fx_off")]

func _on_settings_ambient_fx() -> void:
	Game.set_ambient_fx_enabled(not Game.ambient_fx_enabled())
	_rebuild_for_settings()

func _on_settings_gyro_parallax() -> void:
	Game.set_gyro_parallax_enabled(not Game.gyro_parallax_enabled())
	_rebuild_for_settings()

# Inside a Level the Board geometry belongs to the orientation, so switching restarts the Level
# on the new geometry. The first tap only warns (the button text turns into the warning); the
# second one switches and reloads the screen. Desktop window resizes never come through here.
var _orientation_change_armed := false
var _orientation_restarting := false

func _on_settings_orientation() -> void:
	if _orientation_restarting:
		return
	if not _orientation_change_armed:
		_orientation_change_armed = true
		var button := find_child("OrientationButton", true, false) as Button
		if button != null:
			button.text = Localizer.t("orientation_restart_warning")
			button.tooltip_text = button.text
		return
	_orientation_restarting = true
	_orientation_change_armed = false
	if _endless != null:
		_endless.restart_round()
	Game.change_orientation_and_restart(str(Game.settings.get("orientation", "portrait")) != "landscape")

# Rebuilds the screen UI around the live controller (state untouched) and redraws the board.
func _rebuild_for_settings() -> void:
	_build_ui()
	render()
	# Ace's area is only laid out a couple of frames later: draw once more by then.
	await get_tree().process_frame
	await get_tree().process_frame
	if is_inside_tree() and controller != null:
		render()
		if _tutorial != null:
			_tutorial.relayout()

func _refresh_sound_icon() -> void:
	if _sound_icon != null and is_instance_valid(_sound_icon):
		_sound_icon.texture = _sound_texture()

func _unhandled_input(event: InputEvent) -> void:
	# Esc / B (ui_cancel) and Esc / Start (pause) are one "back" (W1.1/W1.2). Result screens answer
	# in _input (W1.4).
	if _ended and not _help_shown and not _settings_open:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		var viewport := get_viewport()
		if _handle_back(true) and viewport != null:
			viewport.set_input_as_handled()

# --- Moves --------------------------------------------------------------------------------
# A tap goes to the controller immediately, whatever is still animating: state is the source
# of truth and the visuals (ghost flights, match flash) catch up on top of it.

func _flash_zone_full() -> void:
	var panel := find_child("ClearingZone", true, false) as Control
	if panel == null:
		return
	var t := panel.create_tween()
	t.tween_property(panel, "modulate", Color(1.0, 0.55, 0.5), 0.08)
	t.tween_property(panel, "modulate", Color.WHITE, 0.3)

# One pointer contact = at most one action. On Android a touch arrives as ScreenTouch plus the
# emulated mouse press, and the Board is rebuilt the moment a card is taken, so a second press of
# the SAME contact can land on a card that just appeared under the finger. The first tap of a
# contact takes the gate; later presses inside it (and any second finger) are ignored until every
# pointer is lifted. The gate reacts on the press itself, so it never delays a tap. Calls with no
# pointer held (keyboard, scripted `pressed.emit()`) are not gated.
const CONTACT_STALE_MS := 1500
var _touch_down := false
var _mouse_down := false
var _extra_fingers := 0
var _contact_used := false
var _contact_started_ms := 0

func _track_contact(event: InputEvent) -> void:
	var was_down := _touch_down or _mouse_down
	if event is InputEventScreenTouch:
		if event.index == 0:
			_touch_down = event.pressed
		else:
			_extra_fingers = maxi(0, _extra_fingers + (1 if event.pressed else -1))
			if event.pressed:
				_contact_used = true  # a second finger never plays anything, nor does it re-arm the gate
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_mouse_down = event.pressed
	else:
		return
	var is_down := _touch_down or _mouse_down
	var now := Time.get_ticks_msec()
	if is_down and not was_down:
		_contact_used = _extra_fingers > 0
		_contact_started_ms = now
	elif not is_down and _extra_fingers == 0:
		_contact_used = false
	elif is_down and was_down and now - _contact_started_ms > CONTACT_STALE_MS:
		# A lost release must not lock the Board: treat a very old contact as a new one.
		_contact_used = false
		_contact_started_ms = now

# True when this tap may act. Takes the contact's single action.
func _take_contact() -> bool:
	if not (_touch_down or _mouse_down):
		return true
	if _contact_used or _extra_fingers > 0:
		return false
	_contact_used = true
	return true

func _accepts_taps() -> bool:
	if controller == null or controller.status != GameController.Status.PLAYING or _refresh_animation_active:
		return false
	return _take_contact()

# --- Covered card feedback (W2.6) ------------------------------------------------------------------
# A covered (dimmed) board card is a disabled Button: it never emits `pressed`, but gui_input still
# reaches it. A press there gives a short horizontal wiggle of the card face and a dry sound, with no
# penalty. The "covered card" hint shows only the first COVERED_HINT_TIMES times (saved).
const BLOCKED_SHAKE_SECONDS := 0.24
const BLOCKED_SHAKE_PX := 3.0
const BLOCKED_FEEDBACK_GAP_MS := 120
const COVERED_HINT_ID := "covered_card"
const COVERED_HINT_TIMES := 3
var _blocked_feedback_ms := -100000
# Taps on covered cards this screen (checks).
var blocked_taps := 0

func _on_board_card_gui_input(event: InputEvent, card_id: String, btn: Button) -> void:
	if not is_instance_valid(btn) or not btn.disabled:
		return
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	_on_blocked_card(card_id, btn)

func _on_blocked_card(_card_id: String, btn: Button) -> void:
	if _ended or controller == null or controller.status != GameController.Status.PLAYING:
		return
	var now := Time.get_ticks_msec()
	if now - _blocked_feedback_ms < BLOCKED_FEEDBACK_GAP_MS:
		return
	_blocked_feedback_ms = now
	blocked_taps += 1
	_play_effect("play_blocked")
	_wiggle_card_face(btn)
	_hint_covered_card()

# Wiggles the face (the button's first child), not the button: render() owns the button's position.
func _wiggle_card_face(btn: Button) -> void:
	if btn.get_child_count() == 0:
		return
	var face := btn.get_child(0) as Control
	if face == null:
		return
	if btn.has_meta("blocked_tween"):
		var previous = btn.get_meta("blocked_tween")
		if previous is Tween and (previous as Tween).is_valid():
			(previous as Tween).kill()
	face.position.x = 0.0
	var step := BLOCKED_SHAKE_SECONDS / 5.0
	var t := face.create_tween()
	for x in [-BLOCKED_SHAKE_PX, BLOCKED_SHAKE_PX, -BLOCKED_SHAKE_PX * 0.6, BLOCKED_SHAKE_PX * 0.4, 0.0]:
		t.tween_property(face, "position:x", float(x), step)
	btn.set_meta("blocked_tween", t)

func _hint_covered_card() -> void:
	_hints.note_action(_play_clock)
	if _hint_blocked():
		return
	var key := _hints.on_error("covered", _play_clock, Game.progress.hints_seen, false)
	if key == "":
		return
	mascot.say_text(Localizer.t(key), 0.0, "")
	Game.save_progress()  # the "first 3 times ever" counter lives in progress.hints_seen

# ---- Mascot hints (W4.3): MascotHints decides when and which; this feeds it the play clock and the state.
var _hints := MascotHints.new()
var _play_clock := 0.0  # seconds spent PLAYING (pause, Help and Settings freeze it)
# W4.5: what the result screen's precision bonuses read.
var _powers_used := 0   # powers spent in this attempt
var _zone_peak := 0     # most cards the Clearing Zone held at once

# No hint while the tutorial, an overlay or the end is on screen, or without a visible mascot.
func _hint_blocked() -> bool:
	return mascot == null or not mascot.idle_tips or _ended or _tutorial != null \
		or _help_shown or _settings_open or _pause_open or not mascot.visible \
		or controller.status != GameController.Status.PLAYING

func _hint_tick() -> void:
	if _hint_blocked() or mascot.bubble_active():
		return
	var key := _hints.tick(_play_clock, _hint_state(), false)
	if key == "":
		return
	if key == MascotHints.GENERIC_KEY:
		mascot.say(mascot.idle_event)
	else:
		mascot.say_text(Localizer.t(key), 0.0, "")

# What the hint picker looks at: the Zone, the free cards, the decks and the power stock.
func _hint_state() -> Dictionary:
	var zone_counts := {}
	for card in controller.zone.cards:
		zone_counts[card.type] = int(zone_counts.get(card.type, 0)) + 1
	var free_counts := {}
	for card in controller.board.cards:
		if card.location == Card.Location.BOARD and not card.is_removed() and card.state == Card.State.AVAILABLE:
			free_counts[card.type] = int(free_counts.get(card.type, 0)) + 1
	var pair_third_free := false
	var reachable := false
	for type in zone_counts:
		if int(zone_counts[type]) >= 2 and int(free_counts.get(type, 0)) >= 1:
			pair_third_free = true
	var types := {}
	for type in zone_counts:
		types[type] = true
	for type in free_counts:
		types[type] = true
	for type in types:
		if int(zone_counts.get(type, 0)) + int(free_counts.get(type, 0)) >= 3:
			reachable = true
	var powers := {}
	for p in PowerManager.POWERS:
		powers[p] = controller.powers.get_count(p)
	return {
		"zone_size": controller.zone.size(),
		"pair_third_free": pair_third_free,
		"trio_reachable": reachable,
		"deck_cards": controller.deck_a.remaining_count() + controller.deck_b.remaining_count(),
		"powers": powers,
	}

# A tap on an empty Support Deck: said once per Level (through the same anti-spam gate).
func _hint_deck_empty() -> void:
	if _hint_blocked():
		return
	var key := _hints.on_error("deck_empty", _play_clock, Game.progress.hints_seen, false)
	if key != "":
		mascot.say_text(Localizer.t(key), 0.0, "")

func _on_card(card_id: String) -> void:
	if not _accepts_taps():
		return
	if _tutorial != null and not _tutorial.allows_card(card_id):
		_tutorial.refused()
		return
	_hints.note_action(_play_clock)
	var card := controller.board.get_card(card_id)
	if card == null:
		return
	_settle_deal_card(card_id)
	var source_rect := _board_card_rect(card)
	var snap := _snapshot_zone()
	var result := controller.select_card(card_id)
	# A card taken from the Board has its own landing sound; a refused tap plays nothing.
	if bool(result.get("ok", false)):
		_play_effect("play_card_select")
	_apply_move(card.type, card_id, source_rect, snap, result)

func _on_deck(deck_id: String) -> void:
	if not _accepts_taps():
		return
	if _tutorial != null and not _tutorial.allows_deck():
		_tutorial.refused()
		return
	var deck: DeckManager = controller.deck_a if deck_id == "a" else controller.deck_b
	_hints.note_action(_play_clock)
	if deck.remaining_count() == 0:
		_hint_deck_empty()
	var card_type := deck.current_type()
	var source_rect := _deck_face_rect(deck_a_btn if deck_id == "a" else deck_b_btn)
	var snap := _snapshot_zone()
	var result := controller.use_deck(deck_id)
	# A draw from a Support Deck has its own sound; a refused draw plays nothing.
	if bool(result.get("ok", false)):
		_play_effect("play_deck_draw")
	_apply_move(card_type, "", source_rect, snap, result)

func _on_reserve_return(card_id: String) -> void:
	if not _accepts_taps():
		return
	var card := _reserve_card(card_id)
	if card == null:
		return
	_hints.note_action(_play_clock)
	var source_rect := _reserve_card_rect(card_id)
	var snap := _snapshot_zone()
	var result := controller.return_from_reserve(card_id)
	_apply_move(card.type, card_id, source_rect, snap, result)

# Redraws from the new state at once, then launches the visuals of the move. `card_id` is ""
# for a deck draw (the controller makes the card up). `snap` is the zone before the move.
func _apply_move(card_type: String, card_id: String, source_rect: Rect2, snap: Dictionary, result: Dictionary) -> void:
	if not bool(result["ok"]):
		if str(result.get("message", "")) == "locked":
			_on_locked_tap(card_id)
			return
		# A refused tap must never look like a frozen game: say why when the zone is full.
		if controller.status == GameController.Status.PLAYING and controller.zone.is_full():
			_flash_zone_full()
			_say("zone_warning")
		_check_end()
		return
	if _tutorial != null:
		# Deferred: the step's next target is picked once render() has placed the new state.
		_tutorial.call_deferred("on_move", result)
	var matched: Array = result["matched_ids"]
	# W4.4: the combo is counted in game time the moment the trio is made; the feedback (popup,
	# pitch, shake) plays when the trio lands, with the level stored on its MatchGroup.
	var combo_level := _combo.register_match(_play_clock) if not matched.is_empty() else 0
	# Score right away: a winning move ends the round once its flash has played.
	_record_endless_match(matched.size(), combo_level)
	var snap_ids: Array = snap["ids"]
	var snap_rects: Array = snap["rects"]
	var target_index := int(result.get("zone_index", -1))
	if target_index < 0:
		target_index = _zone_insertion_index(snap["types"], card_type)
	if card_id == "":
		card_id = _drawn_card_id(snap_ids, matched, target_index)
	var revealed_ids: Array = result.get("revealed_ids", [])
	var pending_flips: Array = _queue_board_reveal_flips(revealed_ids)
	var pending_veils: Array = _queue_board_veil_flips(result.get("gust_veiled_ids", []))
	var starts_veiled := card_id != "" and revealed_ids.has(card_id)
	var unlocked_info: Array = _collect_unlock_info(result.get("unlocked_ids", []))
	var gust_fired := bool(result.get("gust_fired", false))
	var invasion: Dictionary = result.get("invasion", {})
	var target := _zone_slot_rect(snap_rects, target_index)
	var group: MatchGroup = null
	if not matched.is_empty():
		group = MatchGroup.new()
		group.combo_level = combo_level
		group.joker_id = str(result.get("joker_id", ""))
		group.joker_as_type = str(result.get("joker_as_type", ""))
		for id in matched:
			var matched_id := str(id)
			if matched_id == card_id:
				continue
			if _flights.has(matched_id):
				# Still in the air: it keeps flying to the slot it was heading for and
				# joins the flash when it gets there.
				var flight: Flight = _flights[matched_id]
				flight.group = group
				flight.warn = false
				group.pending += 1
				_hidden_cards.erase(matched_id)
			else:
				var index := snap_ids.find(matched_id)
				if index >= 0:
					group.nodes.append(_spawn_card_overlay(snap["types"][index], snap_rects[index]))
					group.rects.append(snap_rects[index])
					group.card_ids.append(matched_id)
	else:
		_hidden_cards[card_id] = true
	render()
	_start_pending_board_flips(pending_flips)
	_start_pending_board_veil_flips(pending_veils)
	if not unlocked_info.is_empty():
		_on_locks_unlocked(unlocked_info)
	_apply_order_result(result)
	if gust_fired:
		_play_gust_effect()
	if not invasion.is_empty():
		_play_invasion_drop(invasion)
	_animate_zone_reorder(snap, group)
	var warn := matched.is_empty() and controller.zone.size() == controller.clearing_capacity - 1
	_launch_flight(card_id, card_type, source_rect, target, group, warn, starts_veiled)
	_check_end()

# Holds newly revealed board cards on their back for the first half of their flip, so render()
# does not swap them to the face before the horizontal turn.
func _queue_board_reveal_flips(revealed_ids: Array) -> Array[String]:
	var pending: Array[String] = []
	for raw_id in revealed_ids:
		var rid := str(raw_id)
		if _reveal_flip_pending.has(rid) or not _board_nodes.has(rid):
			continue
		var card: Card = controller.board.get_card(rid)
		if card == null or card.is_removed() or card.location != Card.Location.BOARD:
			continue
		_reveal_flip_pending[rid] = true
		pending.append(rid)
	return pending

func _start_pending_board_flips(ids: Array) -> void:
	for raw_id in ids:
		_start_board_reveal_flip(str(raw_id))

func _start_board_reveal_flip(card_id: String) -> void:
	var node := _board_nodes.get(card_id) as Button
	if not is_instance_valid(node):
		_reveal_flip_pending.erase(card_id)
		return
	var card: Card = controller.board.get_card(card_id) if controller != null else null
	if card != null and _start_board_flip_live(node, _face_kind(card.type, false), _swap_board_reveal_face.bind(card_id)):
		return
	if node.has_meta("reveal_tween"):
		var previous = node.get_meta("reveal_tween")
		if previous is Tween and (previous as Tween).is_valid():
			(previous as Tween).kill()
	node.pivot_offset = node.size * 0.5
	node.scale = Vector2.ONE
	var tween := node.create_tween()
	node.set_meta("reveal_tween", tween)
	tween.tween_property(node, "scale:x", 0.0, REVEAL_FLIP_IN_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(_swap_board_reveal_face.bind(card_id))
	tween.tween_property(node, "scale:x", 1.0, REVEAL_FLIP_OUT_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _swap_board_reveal_face(card_id: String) -> void:
	_reveal_flip_pending.erase(card_id)
	var node := _board_nodes.get(card_id) as Button
	if not is_instance_valid(node) or controller == null:
		return
	var card: Card = controller.board.get_card(card_id)
	if card == null or card.is_removed() or card.location != Card.Location.BOARD:
		return
	# render() rebuilds the face from the controller state (now face-up) and reapplies the
	# depth material; the flip tween keeps scaling the same node from 0 back to 1.
	render()

# Gust: the selected free cards flip from their face back to the card back (the same horizontal
# flip, reversed). They stay on the face through the first half and draw the back at the midpoint.
func _queue_board_veil_flips(gust_veiled_ids: Array) -> Array[String]:
	var pending: Array[String] = []
	for raw_id in gust_veiled_ids:
		var rid := str(raw_id)
		if _veil_flip_pending.has(rid) or _reveal_flip_pending.has(rid) or not _board_nodes.has(rid):
			continue
		var card: Card = controller.board.get_card(rid)
		if card == null or card.is_removed() or card.location != Card.Location.BOARD or not card.veiled:
			continue
		_veil_flip_pending[rid] = true
		pending.append(rid)
	return pending

func _start_pending_board_veil_flips(ids: Array) -> void:
	for raw_id in ids:
		_start_board_veil_flip(str(raw_id))

func _start_board_veil_flip(card_id: String) -> void:
	var node := _board_nodes.get(card_id) as Button
	if not is_instance_valid(node):
		_veil_flip_pending.erase(card_id)
		return
	if _start_board_flip_live(node, "back", _swap_board_veil_face.bind(card_id)):
		return
	if node.has_meta("veil_tween"):
		var previous = node.get_meta("veil_tween")
		if previous is Tween and (previous as Tween).is_valid():
			(previous as Tween).kill()
	node.pivot_offset = node.size * 0.5
	node.scale = Vector2.ONE
	var tween := node.create_tween()
	node.set_meta("veil_tween", tween)
	tween.tween_property(node, "scale:x", 0.0, REVEAL_FLIP_IN_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(_swap_board_veil_face.bind(card_id))
	tween.tween_property(node, "scale:x", 1.0, REVEAL_FLIP_OUT_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _swap_board_veil_face(card_id: String) -> void:
	_veil_flip_pending.erase(card_id)
	var node := _board_nodes.get(card_id) as Button
	if not is_instance_valid(node) or controller == null:
		return
	var card: Card = controller.board.get_card(card_id)
	if card == null or card.is_removed() or card.location != Card.Location.BOARD:
		return
	render()

# Real 3D turn for a board reveal/veil: the card rotates in Y and its face swaps at 90 degrees
# inside the live view; `swap` rebuilds the node afterwards (same REVEAL_FLIP_* times as the
# scale:x tween it replaces). False when the 3D renderer is not available.
func _start_board_flip_live(node: Button, target_face: String, swap: Callable) -> bool:
	if _card_render_3d() == null or node.get_child_count() == 0:
		return false
	var art := _juice_art_of(node.get_child(0) as Control)
	if art == null:
		return false
	var view: Variant = _live_attach(art, "flip")
	if view == null:
		return false
	var done: Signal = view.flip_to(target_face, REVEAL_FLIP_IN_SECONDS + REVEAL_FLIP_OUT_SECONDS)
	if done.is_null():
		_live_detach(art)
		return false
	done.connect(_on_live_flip_done.bind(art, swap), CONNECT_ONE_SHOT)
	return true

func _on_live_flip_done(art: TextureRect, swap: Callable) -> void:
	_live_detach(art)
	if swap.is_valid():
		swap.call()

# Where a card of `card_type` goes: right after the last card of its kind, else at the end.
func _zone_insertion_index(types: Array, card_type: String) -> int:
	var index := types.size()
	for i in types.size():
		if str(types[i]) == card_type:
			index = i + 1
	return index

# Id of the card a deck draw just put in the zone (it is gone again if it matched).
func _drawn_card_id(snap_ids: Array, matched: Array, target_index: int) -> String:
	if matched.is_empty():
		if target_index >= 0 and target_index < controller.zone.cards.size():
			return controller.zone.cards[target_index].id
		return ""
	for id in matched:
		if not snap_ids.has(str(id)):
			return str(id)
	return ""

func _on_power(power: String) -> void:
	if not _accepts_taps() or _power_animation_active:
		return
	if _tutorial != null and not _tutorial.allows_power(power):
		_tutorial.refused()
		return
	_hints.note_action(_play_clock)
	_play_effect("play_power", power)
	# Hold, Undo and Refresh move or remove zone cards: land the cards still flying in first,
	# so no ghost or hidden slot outlives the zone it was heading for.
	_cancel_zone_flights()
	var zone_before: Array = _snapshot_power_zone()
	var refresh_before: Dictionary = _snapshot_refresh_cards() if power == "refresh" else {}
	_power_animation_active = true
	_refresh_animation_active = power == "refresh"
	_refresh_end_sound_called = false
	var result: Dictionary = {}
	match power:
		"hold":
			result = controller.use_hold()
		"undo":
			result = controller.use_undo()
		"refresh":
			result = controller.use_refresh()
	if not bool(result.get("ok", false)):
		_power_animation_active = false
		_refresh_animation_active = false
		render()
		_check_end()
		return
	# Campaign power stock is permanent: persist it now, not only on the end screen.
	# An Endless run's stock lives in memory and dies with the run.
	if _endless == null:
		Game.save_progress()
	_say("power_used")
	_powers_used += 1
	var pending_flips: Array = _queue_board_reveal_flips(result.get("revealed_ids", []))
	render()
	_start_pending_board_flips(pending_flips)
	if _tutorial != null:
		_tutorial.call_deferred("on_power", power)
	var flights: Array = []
	var hidden_nodes: Array = []
	match power:
		"refresh":
			flights = _build_refresh_flights(refresh_before)
			var refresh_targets: Array = []
			for node in _board_nodes.values():
				refresh_targets.append(node)
			refresh_targets.append(deck_a_btn)
			refresh_targets.append(deck_b_btn)
			hidden_nodes = _hide_power_nodes(refresh_targets)
			await _animate_power_flights(flights, true)
			_restore_power_nodes(hidden_nodes)
		"undo":
			flights = _build_undo_flights(zone_before)
			hidden_nodes = _hide_power_nodes(_power_flight_targets(flights))
			await _animate_power_flights(flights, false)
			_restore_power_nodes(hidden_nodes)
		"hold":
			_auto_open_reserve()
			flights = _build_hold_flights(zone_before)
			hidden_nodes = _hide_power_nodes(_power_flight_targets(flights))
			await _animate_power_flights(flights, false)
			_restore_power_nodes(hidden_nodes)
	_power_animation_active = false
	_refresh_animation_active = false
	_check_end()

func _snapshot_power_zone() -> Array:
	var snapshot: Array = []
	for i in controller.zone.cards.size():
		var card: Card = controller.zone.cards[i]
		snapshot.append({
			"id": str(card.id),
			"type": str(card.type),
			"veiled": card.veiled,
			"lock_kind": card.lock_kind,
			"lock_trios_left": card.lock_trios_left,
			"card": card,
			"rect": _zone_child_rect(i),
		})
	return snapshot

func _snapshot_refresh_cards() -> Dictionary:
	var depths := _blocked_depths()
	var board: Array = []
	for card in controller.board.cards:
		if card.is_removed() or card.location != Card.Location.BOARD:
			continue
		board.append({
			"id": str(card.id), "type": str(card.type), "layer": int(card.layer),
			"veiled": card.veiled,
			"lock_kind": card.lock_kind, "lock_trios_left": card.lock_trios_left,
			"depth": int(depths.get(card.id, 0)), "rect": _board_card_rect(card),
		})
	var decks: Dictionary = {}
	for deck_id in ["a", "b"]:
		var deck: DeckManager = controller.deck_a if deck_id == "a" else controller.deck_b
		var button: Button = deck_a_btn if deck_id == "a" else deck_b_btn
		if deck.remaining_count() > 0 and is_instance_valid(button):
			decks[deck_id] = {"type": str(deck.current_type()), "rect": _deck_face_rect(button)}
	return {"board": board, "decks": decks}

func _build_refresh_flights(before: Dictionary) -> Array:
	var flights: Array = []
	var new_depths := _blocked_depths()
	for old in before.get("board", []):
		var card: Card = controller.board.get_card(str(old["id"]))
		if card == null or card.is_removed() or card.location != Card.Location.BOARD:
			continue
		var depth := int(new_depths.get(card.id, 0))
		var target_node := _board_nodes.get(card.id) as Button
		var flight := {
			"id": str(card.id),
			"from": old["rect"], "to": _board_card_rect(card),
			"old_type": str(old["type"]), "new_type": str(card.type),
			"old_veiled": bool(old.get("veiled", false)), "new_veiled": bool(card.veiled),
			"old_lock_kind": str(old.get("lock_kind", "")), "old_lock_trios": int(old.get("lock_trios_left", 0)),
			"new_lock_kind": str(card.lock_kind), "new_lock_trios": int(card.lock_trios_left),
			"old_depth": int(old["depth"]), "new_depth": depth,
			"layer": int(card.layer), "target_node": target_node,
		}
		flights.append(flight)

	# The visible tops flip in place; four additional exchange ghosts (two per non-empty deck)
	# travel between a deck and the board so unchanged pile counts still read as a real exchange.
	var board_flows: Array = flights.duplicate()
	board_flows.shuffle()
	var flow_index := 0
	for deck_id in ["a", "b"]:
		if not before.get("decks", {}).has(deck_id) or board_flows.is_empty():
			continue
		var old_deck: Dictionary = before["decks"][deck_id]
		var deck: DeckManager = controller.deck_a if deck_id == "a" else controller.deck_b
		var deck_button: Button = deck_a_btn if deck_id == "a" else deck_b_btn
		if deck.remaining_count() <= 0 or not is_instance_valid(deck_button):
			continue
		var deck_rect := _deck_face_rect(deck_button)
		var board_flow: Dictionary = board_flows[flow_index % board_flows.size()]
		flow_index += 1
		flights.append({
			"from": old_deck["rect"], "to": board_flow["to"],
			"old_type": str(old_deck["type"]), "new_type": str(board_flow["new_type"]),
			"old_veiled": false, "new_veiled": bool(board_flow.get("new_veiled", false)),
			"old_lock_kind": "", "old_lock_trios": 0,
			"new_lock_kind": str(board_flow.get("new_lock_kind", "")), "new_lock_trios": int(board_flow.get("new_lock_trios", 0)),
			"old_depth": 0, "new_depth": int(board_flow["new_depth"]),
			"layer": int(board_flow["layer"]), "target_node": board_flow["target_node"],
			"exchange": true,
		})
		flights.append({
			"from": board_flow["from"], "to": deck_rect,
			"old_type": str(board_flow["old_type"]), "new_type": str(deck.current_type()),
			"old_veiled": bool(board_flow.get("old_veiled", false)), "new_veiled": false,
			"old_lock_kind": str(board_flow.get("old_lock_kind", "")), "old_lock_trios": int(board_flow.get("old_lock_trios", 0)),
			"new_lock_kind": "", "new_lock_trios": 0,
			"old_depth": int(board_flow["old_depth"]), "new_depth": 0,
			"layer": 2147483647, "target_node": deck_button,
			"exchange": true,
		})
	return flights

func _build_undo_flights(zone_before: Array) -> Array:
	var current_ids: Dictionary = {}
	for card in controller.zone.cards:
		current_ids[str(card.id)] = true
	var flights: Array = []
	for old in zone_before:
		if current_ids.has(str(old["id"])):
			continue
		var card: Card = old["card"]
		var board_card: Card = controller.board.get_card(str(card.id))
		var target_rect: Rect2
		var target_node: Control
		var target_layer := 0
		var target_type := str(card.type)
		var target_veiled := bool(card.veiled)
		var target_lock_kind := str(card.lock_kind)
		var target_lock_trios := int(card.lock_trios_left)
		if board_card != null and not board_card.is_removed() and board_card.location == Card.Location.BOARD:
			target_rect = _board_card_rect(board_card)
			target_node = _board_nodes.get(str(card.id)) as Control
			target_layer = int(board_card.layer)
			target_veiled = bool(board_card.veiled)
			target_lock_kind = str(board_card.lock_kind)
			target_lock_trios = int(board_card.lock_trios_left)
		else:
			var deck_id := "b" if card.source == Card.Source.DECK_B else "a"
			var deck: DeckManager = controller.deck_b if deck_id == "b" else controller.deck_a
			var button: Button = deck_b_btn if deck_id == "b" else deck_a_btn
			if deck.remaining_count() <= 0:
				continue
			target_rect = _deck_face_rect(button)
			target_node = button
			target_type = str(deck.current_type())
			target_veiled = false
			target_lock_kind = ""
			target_lock_trios = 0
		flights.append({
			"from": old["rect"], "to": target_rect,
			"old_type": str(old["type"]), "new_type": target_type,
			"old_veiled": bool(old.get("veiled", false)), "new_veiled": target_veiled,
			"old_lock_kind": str(old.get("lock_kind", "")), "old_lock_trios": int(old.get("lock_trios_left", 0)),
			"new_lock_kind": target_lock_kind, "new_lock_trios": target_lock_trios,
			"old_depth": 0, "new_depth": 0, "layer": target_layer,
			"target_node": target_node,
		})
	return flights

func _build_hold_flights(zone_before: Array) -> Array:
	var flights: Array = []
	for old in zone_before:
		var card_id := str(old["id"])
		var card: Card = _reserve_card(card_id)
		if card == null:
			continue
		var index := controller.reserve.find(card)
		var node := _reserve_nodes.get(card_id) as Control
		flights.append({
			"from": old["rect"], "to": _reserve_card_rect(card_id),
			"old_type": str(old["type"]), "new_type": str(card.type),
			"old_veiled": bool(old.get("veiled", false)), "new_veiled": bool(card.veiled),
			"old_lock_kind": str(old.get("lock_kind", "")), "old_lock_trios": int(old.get("lock_trios_left", 0)),
			"new_lock_kind": str(card.lock_kind), "new_lock_trios": int(card.lock_trios_left),
			"old_depth": 0, "new_depth": 0, "layer": index,
			"target_node": node,
		})
	return flights

func _power_flight_targets(flights: Array) -> Array:
	var targets: Array = []
	for flight in flights:
		if flight.get("target_node") != null:
			targets.append(flight["target_node"])
	return targets

func _hide_power_nodes(nodes: Array) -> Array:
	var hidden: Array = []
	var seen: Dictionary = {}
	for node in nodes:
		if node == null or not is_instance_valid(node) or seen.has(node.get_instance_id()):
			continue
		seen[node.get_instance_id()] = true
		hidden.append({"node": node, "modulate": node.modulate})
		node.modulate.a = 0.0
	return hidden

func _restore_power_nodes(hidden: Array) -> void:
	for item in hidden:
		var node: Variant = item["node"]
		if is_instance_valid(node):
			node.modulate = item["modulate"]

func _make_power_ghost(flight: Dictionary) -> Dictionary:
	var source: Rect2 = flight["from"]
	var ghost := Node2D.new()
	ghost.name = "PowerCardGhost"
	ghost.set_meta("power_card_id", str(flight.get("id", "")))
	ghost.z_index = randi_range(0, 1000)
	ghost.global_position = source.get_center()
	ghost.scale = Vector2.ONE
	var face := _make_card_rect(str(flight["old_type"]), int(flight["old_depth"]), source.size, true, false, bool(flight.get("old_veiled", false)))
	face.position = -source.size * 0.5
	var old_kind := str(flight.get("old_lock_kind", ""))
	if old_kind != "":
		_attach_lock_overlay(face, old_kind, source.size, int(flight.get("old_lock_trios", 0)))
	ghost.add_child(face)
	_fx().add_child(ghost)
	return {"node": ghost, "face": face, "flight": flight}

func _random_board_point() -> Vector2:
	var rect := board_container.get_global_rect()
	var pad := minf(24.0, minf(rect.size.x, rect.size.y) * 0.12)
	return Vector2(
		randf_range(rect.position.x + pad, maxf(rect.position.x + pad, rect.end.x - pad)),
		randf_range(rect.position.y + pad, maxf(rect.position.y + pad, rect.end.y - pad)))

func _set_power_flight_progress(progress: float, state: Dictionary) -> void:
	var flight: Dictionary = state["flight"]
	var from_rect: Rect2 = flight["from"]
	var to_rect: Rect2 = flight["to"]
	var start := from_rect.get_center() - Vector2(0.0, 8.0)
	var end := to_rect.get_center() - Vector2(0.0, 8.0)
	var bend: Vector2 = state["bend"]
	var inverse := 1.0 - progress
	var center := inverse * inverse * start + 2.0 * inverse * progress * bend + progress * progress * end
	var ghost: Node2D = state["node"]
	ghost.global_position = center
	ghost.rotation = lerpf(float(state["start_rotation"]), float(state["end_rotation"]), progress)

func _flip_power_ghost(state: Dictionary) -> void:
	if _start_power_ghost_flip_live(state):
		return
	_swap_power_ghost_face(state)

# Real 3D turn on the flying ghost (the same 0.045 + 0.045 of the scale:x squash it replaces):
# the face is rebuilt when the turn ends.
func _start_power_ghost_flip_live(state: Dictionary) -> bool:
	var flight: Dictionary = state["flight"]
	var old_face: Control = state["face"]
	if _card_render_3d() == null or old_face == null or not is_instance_valid(old_face):
		return false
	var art := _juice_art_of(old_face)
	if art == null:
		return false
	var view: Variant = _live_attach(art, "flip")
	if view == null:
		return false
	var target := _face_kind(str(flight["new_type"]), bool(flight.get("new_veiled", false)))
	var done: Signal = view.flip_to(target, POWER_FLIP_HALF_SECONDS * 2.0)
	if done.is_null():
		_live_detach(art)
		return false
	done.connect(_on_live_flip_done.bind(art, _swap_power_ghost_face.bind(state)), CONNECT_ONE_SHOT)
	return true

func _swap_power_ghost_face(state: Dictionary) -> void:
	var flight: Dictionary = state["flight"]
	var ghost: Node2D = state["node"]
	var old_face: Control = state["face"]
	if is_instance_valid(old_face):
		ghost.remove_child(old_face)
		old_face.queue_free()
	var destination: Rect2 = flight["to"]
	var size := destination.size
	var face := _make_card_rect(str(flight["new_type"]), int(flight["new_depth"]), size, true, false, bool(flight.get("new_veiled", false)))
	face.position = -size * 0.5
	var new_kind := str(flight.get("new_lock_kind", ""))
	if new_kind != "":
		_attach_lock_overlay(face, new_kind, size, int(flight.get("new_lock_trios", 0)))
	ghost.add_child(face)
	state["face"] = face

func _animate_power_flights(flights: Array, refresh: bool) -> void:
	if flights.is_empty():
		if refresh:
			_end_refresh_sound()
		return
	var lift_seconds := REFRESH_LIFT_SECONDS if refresh else POWER_LIFT_SECONDS
	var flight_seconds := REFRESH_FLIGHT_SECONDS if refresh else POWER_FLIGHT_SECONDS
	var land_seconds := REFRESH_LAND_SECONDS if refresh else POWER_LAND_SECONDS
	var stagger_seconds := REFRESH_LAND_STAGGER if refresh else 0.025
	var states: Array = []
	for flight in flights:
		var state := _make_power_ghost(flight)
		state["bend"] = _random_board_point()
		state["start_rotation"] = randf_range(-0.09, 0.09)
		state["end_rotation"] = randf_range(-0.06, 0.06)
		states.append(state)
		var ghost: Node2D = state["node"]
		var lift := ghost.create_tween().set_parallel(true)
		lift.tween_property(ghost, "scale", Vector2.ONE * 1.28, lift_seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		lift.tween_property(ghost, "global_position", ghost.global_position + Vector2(0.0, -10.0), lift_seconds)
		lift.tween_property(ghost, "rotation", float(state["start_rotation"]), lift_seconds)
	await get_tree().create_timer(lift_seconds).timeout
	if not is_inside_tree():
		return
	for state in states:
		if not is_instance_valid(state["node"]):
			continue
		var ghost: Node2D = state["node"]
		ghost.z_index = randi_range(0, 1000)
		var route := ghost.create_tween()
		route.tween_method(_set_power_flight_progress.bind(state), 0.0, 1.0, flight_seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		var flip := ghost.create_tween()
		flip.tween_interval(flight_seconds * 0.43)
		if _card_render_3d() != null:
			# The live view turns the card in 3D; no scale:x squash on top of it.
			flip.tween_callback(_flip_power_ghost.bind(state))
		else:
			flip.tween_property(ghost, "scale:x", 0.18, POWER_FLIP_HALF_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			flip.tween_callback(_flip_power_ghost.bind(state))
			flip.tween_property(ghost, "scale:x", 1.28, POWER_FLIP_HALF_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(flight_seconds).timeout
	if not is_inside_tree():
		return
	var landing_order := states.duplicate()
	landing_order.sort_custom(func(a, b): return int(a["flight"]["layer"]) < int(b["flight"]["layer"]))
	var full_candidates: Array = []
	for state in states:
		var flight: Dictionary = state["flight"]
		state["full_impact"] = false
		if int(flight["new_depth"]) == 0 and not bool(flight.get("exchange", false)):
			full_candidates.append(state)
	full_candidates.sort_custom(func(a, b): return int(a["flight"]["layer"]) > int(b["flight"]["layer"]))
	for i in mini(REFRESH_FULL_FX_MAX, full_candidates.size()):
		full_candidates[i]["full_impact"] = true
	_power_landing_count = 0
	for rank in landing_order.size():
		var state: Dictionary = landing_order[rank]
		var flight: Dictionary = state["flight"]
		var full := not refresh or bool(state["full_impact"])
		if not is_instance_valid(state["node"]):
			_power_landing_count += 1
			continue
		var ghost: Node2D = state["node"]
		var land := ghost.create_tween()
		land.tween_interval(float(rank) * stagger_seconds)
		land.chain().set_parallel(true)
		var destination: Rect2 = flight["to"]
		land.tween_property(ghost, "global_position", destination.get_center(), land_seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		land.tween_property(ghost, "scale", Vector2.ONE, land_seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		land.tween_property(ghost, "rotation", 0.0, land_seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		land.chain().tween_callback(_finish_power_landing.bind(state, "red", full))
	while _power_landing_count < states.size():
		# The level can be left mid-animation (retry, menu): stop waiting once off the tree.
		if not is_inside_tree():
			return
		await get_tree().process_frame
	if refresh:
		_end_refresh_sound()
	if is_inside_tree():
		await get_tree().process_frame

func _finish_power_landing(state: Dictionary, palette: String, full: bool) -> void:
	# Untyped on purpose: these nodes may already be freed (scene rebuilt or left mid-flight),
	# and assigning a freed instance to a typed variable is itself a script error.
	var target_node = state["flight"].get("target_node")
	if is_instance_valid(target_node):
		target_node.modulate.a = 1.0
	var face = state["face"]
	if is_instance_valid(face):
		CardImpactFx.play(_fx(), face, {
			"palette": palette, "full": full, "light_dust": not full, "squash": false,
			"intensity": 0.88 if full else 0.55,
		})
	var ghost = state["node"]
	if is_instance_valid(ghost):
		ghost.queue_free()
	_power_landing_count += 1

func _end_refresh_sound() -> void:
	var audio := Audio
	if audio != null and audio.has_method("end_refresh_sound"):
		_refresh_end_sound_called = true
		audio.call("end_refresh_sound", 0.25)

func _board_card_rect(card: Card) -> Rect2:
	# render() caches the layout of the board it drew; reuse it while the board has not resized.
	var layout := _layout_cache
	if layout.is_empty() or _layout_cache_size != board_container.size:
		layout = _board_layout()
	var scale: float = layout["scale"]
	var origin: Vector2 = layout["origin"]
	var position_scale: Vector2 = layout["position_scale"]
	var grid_positions: Dictionary = layout["grid_positions"]
	var card_size := Vector2(_card_size, _card_size) * scale * BOARD_CARD_SCALE
	var fallback_position := Vector2(
		(card.position.x - origin.x) * position_scale.x,
		(card.position.y - origin.y) * position_scale.y
	)
	var visual_position: Vector2 = grid_positions.get(card.id, fallback_position)
	return Rect2(board_container.global_position + _board_node_position(layout, visual_position), card_size)

func _reserve_card(card_id: String) -> Card:
	for card in controller.reserve:
		if card.id == card_id:
			return card
	return null

func _reserve_card_rect(card_id: String) -> Rect2:
	var card := _reserve_card(card_id)
	if card == null or reserve_container.get_child_count() == 0:
		return Rect2(reserve_container.global_position, CARD_DISPLAY_SIZE)
	var index := controller.reserve.find(card)
	if index < 0 or index >= reserve_container.get_child_count():
		return Rect2(reserve_container.global_position, CARD_DISPLAY_SIZE)
	return reserve_container.get_child(index).get_global_rect()

# --- Move visuals -------------------------------------------------------------------------
# Everything below is an overlay in the FxLayer: it never changes state and never blocks a tap.
# Each node owns its tween (node.create_tween), so freeing a node (rebuild, scene reload)
# stops its animation with it, and no coroutine is left awaiting a freed node.

# True when no ghost, flash or burst is left on screen.
func visuals_settled() -> bool:
	if _power_animation_active:
		return false
	if _fx_layer == null or not is_instance_valid(_fx_layer):
		return true
	for child in _fx_layer.get_children():
		# Landing FX are decoration that frees itself; only ghosts and flashes are "visuals".
		if child is CardImpactFx:
			continue
		if not child.is_queued_for_deletion():
			return false
	return true

func _fx() -> Control:
	if _fx_layer == null or not is_instance_valid(_fx_layer):
		_fx_layer = Control.new()
		_fx_layer.name = "FxLayer"
		_fx_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fx_layer.z_index = 2000
		add_child(_fx_layer)
	return _fx_layer

func _drop_fx_node(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.queue_free()

# Removes every overlay and re-syncs the zone (all slots visible).
func _clear_fx() -> void:
	if _fx_layer != null and is_instance_valid(_fx_layer):
		for child in _fx_layer.get_children():
			_drop_fx_node(child)
	_flights.clear()
	_hidden_cards.clear()
	_shifts.clear()
	if controller != null and zone_container != null:
		render()

# Cards flying to a slot are landed on the spot (ghost removed, slot shown). Cards that are
# part of a match keep flying: they sit outside the zone already and only feed the flash.
func _cancel_zone_flights() -> void:
	for id in _flights.keys():
		var flight: Flight = _flights[id]
		if flight.group != null:
			continue
		_flights.erase(id)
		_drop_fx_node(flight.ghost)
	_clear_shifts()
	_hidden_cards.clear()

func _launch_flight(card_id: String, card_type: String, source_rect: Rect2, target: Rect2, group: MatchGroup, warn: bool, starts_veiled: bool = false) -> void:
	var ghost_size := source_rect.size if source_rect.size.x > 0.0 else CARD_DISPLAY_SIZE
	var ghost := _make_card_rect(card_type, 0, ghost_size, false, false, starts_veiled)
	ghost.set_meta("flight_card_id", card_id)
	_fx().add_child(ghost)
	ghost.global_position = source_rect.position
	ghost.rotation = FLIGHT_TILT
	ghost.scale = Vector2.ONE * FLIGHT_START_SCALE
	var flight := Flight.new()
	flight.card_id = card_id
	flight.card_type = card_type
	flight.ghost = ghost
	flight.target = target
	flight.origin_pos = source_rect.position
	flight.origin_scale = ghost.scale
	flight.base_scale_now = ghost.scale
	flight.starts_veiled = starts_veiled
	flight.flip_swapped = not starts_veiled
	flight.group = group
	flight.warn = warn
	if group != null:
		group.pending += 1
	_flights[card_id] = flight
	CardImpactFx.play_trail(_fx(), source_rect.get_center(), source_rect.size.x * FLIGHT_START_SCALE)
	var tween := ghost.create_tween()
	tween.tween_method(_step_flight.bind(flight), 0.0, 1.0, FLIGHT_SECONDS)
	tween.tween_callback(_land_flight.bind(flight))

# `progress` is the eased 0..1 of the flight. The target is read live, by card id, so a ghost
# follows its slot when a match elsewhere in the zone compacts the cards around it.
func _step_flight(t: float, flight: Flight) -> void:
	var ghost := flight.ghost
	if ghost == null or not is_instance_valid(ghost):
		return
	# Mild acceleration (hangs a touch, then drops: ~1.8x the average speed at contact) so it lands, not glides.
	var progress := 0.2 * t + 0.8 * t * t
	var rect := _flight_target(flight)
	if not rect.is_equal_approx(flight.target):
		flight.origin_pos = ghost.global_position - Vector2(0.0, flight.lift)
		flight.origin_scale = flight.base_scale_now
		flight.origin_progress = flight.last_progress
		flight.target = rect
	var k := clampf((progress - flight.origin_progress) / maxf(0.0001, 1.0 - flight.origin_progress), 0.0, 1.0)
	flight.lift = -sin(PI * progress) * ghost.size.y * flight.base_scale_now.y * FLIGHT_ARC_RATIO
	ghost.global_position = flight.origin_pos.lerp(rect.position, k) + Vector2(0.0, flight.lift)
	var base_scale := flight.origin_scale.lerp(Vector2.ONE * (rect.size.x / maxf(1.0, ghost.size.x)), k)
	flight.base_scale_now = base_scale
	# A blind (veiled) card reveals on its way to the zone with the same horizontal-axis flip.
	var flip_scale := 1.0
	if flight.starts_veiled:
		var flip_progress := clampf((progress - 0.08) / 0.84, 0.0, 1.0)
		if flip_progress < 0.5:
			flip_scale = maxf(0.0, 1.0 - flip_progress * 2.0)
		else:
			if not flight.flip_swapped:
				flight.flip_swapped = true
				_set_card_rect_face(ghost, flight.card_type, ghost.size, false)
			flip_scale = minf(1.0, (flip_progress - 0.5) * 2.0)
	ghost.scale = Vector2(base_scale.x * flip_scale, base_scale.y)
	ghost.rotation = lerpf(FLIGHT_TILT, 0.0, progress)
	flight.last_progress = progress

# The slot the flying card occupies right now; a card that left the zone (matched away)
# keeps the last slot it was heading for.
func _flight_target(flight: Flight) -> Rect2:
	var index := _zone_index_of(flight.card_id)
	if index >= 0 and index < zone_container.get_child_count():
		return (zone_container.get_child(index) as Control).get_global_rect()
	return flight.target

func _land_flight(flight: Flight) -> void:
	if _flights.get(flight.card_id) == flight:
		_flights.erase(flight.card_id)
	var ghost := flight.ghost
	if flight.group != null:
		CardImpactFx.play(_fx(), ghost, _impact_config("", _zone_back_config({"squash": false})))
		var group: MatchGroup = flight.group
		group.nodes.append(ghost)
		group.rects.append(flight.target)
		group.card_ids.append(flight.card_id)
		group.pending -= 1
		if group.pending <= 0:
			_play_match(group)
		return
	# Plain move: the card counts as placed now (state already says so); the ghost squashes and
	# bounces under the impact FX and hands over to the real slot card when it settles.
	# The ghost stays as the card until the big glow (drawn behind it) is gone, so the halo never
	# washes the art: only then does the real slot card take over.
	var done := _hand_over_flight.bind(flight.card_id, ghost, flight.warn)
	var squashed := _hold_then.bind(ghost, done)
	if CardImpactFx.play(_fx(), ghost, _impact_config("", _zone_back_config({"on_done": squashed}))) == null:
		done.call()

func _hold_then(ghost: Control, done: Callable) -> void:
	if not is_instance_valid(ghost):
		return
	var t := ghost.create_tween()
	t.tween_interval(IMPACT_HOLD_SECONDS)
	t.tween_callback(done)

func _hand_over_flight(card_id: String, ghost: Control, warn: bool) -> void:
	_hidden_cards.erase(card_id)
	var index := _zone_index_of(card_id)
	if index >= 0 and index < zone_container.get_child_count():
		(zone_container.get_child(index) as Control).modulate = Color.WHITE
	_drop_fx_node(ghost)
	if warn:
		_say("zone_warning")

# Impact FX config for a landing; `card_type` is the hook for per-type colours later.
func _impact_config(_card_type: String, extra: Dictionary = {}) -> Dictionary:
	return extra

# Zone landings draw their Back layer inside the zone, below the slot cards (see CardImpactFx).
func _zone_back_config(extra: Dictionary = {}) -> Dictionary:
	var config := extra.duplicate()
	if zone_container != null and is_instance_valid(zone_container):
		config["back_parent"] = zone_container.get_parent()
		config["back_before"] = zone_container
	return config

func _zone_index_of(card_id: String) -> int:
	for i in controller.zone.cards.size():
		if controller.zone.cards[i].id == card_id:
			return i
	return -1

func _zone_child_rect(index: int) -> Rect2:
	if index >= 0 and index < zone_container.get_child_count():
		return (zone_container.get_child(index) as Control).get_global_rect()
	return Rect2(zone_container.global_position, _zone_card_size())

func _hide_zone_card(card_id: String) -> void:
	var index := _zone_index_of(card_id)
	if index >= 0 and index < zone_container.get_child_count():
		(zone_container.get_child(index) as Control).modulate = Color(1, 1, 1, 0)

func _show_zone_card(card_id: String) -> void:
	var index := _zone_index_of(card_id)
	if index >= 0 and index < zone_container.get_child_count():
		(zone_container.get_child(index) as Control).modulate = Color.WHITE

# Every card the move pushed to another slot gets a ghost that walks to it: cards right of the
# fresh gap slide while the new card flies in, and the cards the removal frees up wait for the
# flash, then hop left and drop into their slot with an impact.
func _animate_zone_reorder(snap: Dictionary, group: MatchGroup) -> void:
	var ids: Array = snap["ids"]
	var rects: Array = snap["rects"]
	for i in controller.zone.cards.size():
		var card: Card = controller.zone.cards[i]
		var old_index := ids.find(card.id)
		if old_index < 0 or old_index == i or i >= zone_container.get_child_count():
			continue
		if _flights.has(card.id) or old_index >= rects.size():
			continue
		var shift := _make_shift(card, rects[old_index], _zone_child_rect(i), old_index > i)
		if shift == null:
			continue
		if group != null:
			group.shifts.append(shift)
		else:
			_start_shift(shift, 0.0)

func _make_shift(card: Card, from: Rect2, to: Rect2, hop: bool) -> ZoneShift:
	var size := to.size if to.size.x > 0.0 else from.size
	if size.x <= 0.0 or from.size.x <= 0.0:
		return null
	var ghost := _make_card_rect(card.type, 0, size)
	_fx().add_child(ghost)
	ghost.global_position = from.position
	var shift := ZoneShift.new()
	shift.card_id = card.id
	shift.ghost = ghost
	shift.from = from
	shift.to = to
	shift.lift = maxf(8.0, size.y * ZONE_HOP_LIFT_RATIO) if hop else 0.0
	_hidden_cards[card.id] = true
	_hide_zone_card(card.id)
	_shifts.append(shift)
	return shift

func _start_shift(shift: ZoneShift, delay: float) -> void:
	if shift == null or shift.ghost == null or not is_instance_valid(shift.ghost):
		return
	var tween := shift.ghost.create_tween()
	if delay > 0.0:
		tween.tween_interval(delay)
	tween.tween_method(_step_shift.bind(shift), 0.0, 1.0, ZONE_HOP_SECONDS if shift.lift > 0.0 else ZONE_SHIFT_SECONDS) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(_land_shift.bind(shift))

func _step_shift(progress: float, shift: ZoneShift) -> void:
	if shift.ghost == null or not is_instance_valid(shift.ghost):
		return
	var pos := shift.from.position.lerp(shift.to.position, progress)
	if shift.lift > 0.0:
		pos.y -= shift.lift * sin(progress * PI)
	shift.ghost.global_position = pos

func _land_shift(shift: ZoneShift) -> void:
	_shifts.erase(shift)
	_hidden_cards.erase(shift.card_id)
	_show_zone_card(shift.card_id)
	if shift.lift > 0.0:
		CardImpactFx.play(_fx(), shift.ghost, _impact_config("", _zone_back_config({"squash": false, "full": false})))
	_drop_fx_node(shift.ghost)

func _clear_shifts() -> void:
	for shift: ZoneShift in _shifts.duplicate():
		_drop_fx_node(shift.ghost)
	_shifts.clear()

# Stand-in for a card that already left the zone state, drawn where it sat until the flash.
func _spawn_card_overlay(card_type: String, rect: Rect2) -> Control:
	var overlay := _make_card_rect(card_type, 0, rect.size)
	_fx().add_child(overlay)
	overlay.global_position = rect.position
	return overlay

func _snapshot_zone() -> Dictionary:
	var ids: Array = []
	var types: Array = []
	var rects: Array = []
	for c in controller.zone.cards:
		ids.append(c.id)
		types.append(c.type)
	for i in zone_container.get_child_count():
		rects.append(zone_container.get_child(i).get_global_rect())
	return {"ids": ids, "types": types, "rects": rects}

func _zone_slot_rect(rects: Array, index: int) -> Rect2:
	if rects.size() > 0:
		return rects[mini(index, rects.size() - 1)]
	return Rect2(zone_container.global_position, _zone_card_size())

# The gold flash over the three matched cards; they fade away under it. Plays once the last
# of the three has landed, as an overlay: the zone underneath is already updated.
func _play_match(group: MatchGroup) -> void:
	if group.joker_id != "" and group.joker_as_type != "":
		_start_chameleon(group)
		get_tree().create_timer(CHAMELEON_HOLD_SECONDS).timeout.connect(_play_match_now.bind(group))
		return
	_play_match_now(group)

# Joker chameleon (spec 2.2): the matched Joker assumes the paired type's face for half a second
# before the normal burst. Three Jokers never set joker_id, so they use the plain burst.
func _start_chameleon(group: MatchGroup) -> void:
	chameleon_active_type = group.joker_as_type
	chameleon_effects.append({
		"joker_id": group.joker_id,
		"joker_as_type": group.joker_as_type,
	})
	for i in group.card_ids.size():
		if group.card_ids[i] != group.joker_id or i >= group.nodes.size():
			continue
		var joker_node := group.nodes[i] as Control
		if not is_instance_valid(joker_node):
			break
		_set_card_rect_face(joker_node, group.joker_as_type, joker_node.size, false)
		joker_node.set_meta("chameleon_as_type", group.joker_as_type)
		break

func _play_match_now(group: MatchGroup) -> void:
	if not is_inside_tree():
		return
	chameleon_active_type = ""
	match_flashes += 1
	var combo_level := maxi(group.combo_level, 1)
	_play_effect("play_match", combo_level)
	# W2.9: a light vibration on every trio, a bit longer from x3 (handhelds only, Settings option).
	Game.vibrate(Game.HAPTIC_COMBO_MS if combo_level >= COMBO_HAPTIC_FROM else Game.HAPTIC_TRIO_MS)
	var speech := "combo" if combo_level >= COMBO_SPEECH_FROM else "match"
	if combo_level >= 2:
		# The plate and the speech bubble share the area over the Zone: the bubble steps aside
		# while the plate is up and the line is said right after it.
		if mascot != null:
			mascot.hide_bubble(true)
		get_tree().create_timer(COMBO_POPUP_SECONDS).timeout.connect(_say.bind(speech))
	else:
		_say(speech)
	_show_combo_popup(combo_level, group.rects)
	# Phase Q combo shake: the trauma follows the combo level the tracker gave.
	if _shake != null:
		_shake.add_match(combo_level)
	for rect: Rect2 in group.rects:
		var flash := Panel.new()
		flash.size = rect.size
		flash.pivot_offset = rect.size / 2.0
		flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#ffd54a")
		style.border_color = Color("#fff7d6")
		style.set_border_width_all(3)
		style.set_corner_radius_all(6)
		flash.add_theme_stylebox_override("panel", style)
		_fx().add_child(flash)
		flash.global_position = rect.position
		var tween := flash.create_tween()
		tween.set_parallel(true)
		tween.tween_property(flash, "scale", Vector2(1.3, 1.3), 0.3)
		tween.tween_property(flash, "modulate:a", 0.0, MATCH_FLASH_SECONDS)
		tween.chain().tween_callback(flash.queue_free)
	for node: Control in group.nodes:
		if not is_instance_valid(node):
			continue
		var fade := node.create_tween()
		fade.tween_property(node, "modulate:a", 0.0, MATCH_FADE_SECONDS).set_delay(0.08)
		fade.tween_callback(node.queue_free)
	for shift: ZoneShift in group.shifts:
		_start_shift(shift, ZONE_HOP_DELAY)
	group.shifts.clear()
	# One burst + smoke per matched card, scaled to that card (not one central FX).
	for rect: Rect2 in group.rects:
		_play_match_burst(rect.get_center(), rect.size.x)

# Painted burst + smoke over one matched card, played as the three cards fade.
# Kept short and entirely on the FX layer so rapid taps never wait for it.
func _play_match_burst(center: Vector2, card_side: float) -> void:
	var side := maxf(72.0, card_side * MATCH_FX_CARD_SPAN)
	if _spawn_combo_burst(center, ComboBurstFx.peak_width_for_card(card_side)):
		return
	# Fallback (atlas missing): the old blue burst + smoke.
	_spawn_match_fx(MATCH_BURST_ART, center, side * MATCH_FX_VISUAL_SCALE, 0.15, 1.08)
	_spawn_match_fx(MATCH_SMOKE_ART, center, side * 1.14 * MATCH_FX_VISUAL_SCALE, 0.15, 1.12)

# Plays the sheet's explosion once, centred on `center`, its peak frame `peak_width` wide.
func _spawn_combo_burst(center: Vector2, peak_width: float) -> bool:
	return ComboBurstFx.spawn(_fx(), center, peak_width, COMBO_BURST_ART) != null

# The painted FX files carry wide transparent margins, so centring the whole texture rect
# made the visible puff sit visibly above the card. This returns the alpha bounding box
# (the visible picture) in texture px, cached per texture.
static func _fx_optical_rect(texture: Texture2D) -> Rect2:
	var key := texture.resource_path
	if key == "":
		key = str(texture.get_rid())
	if _fx_optical_cache.has(key):
		return _fx_optical_cache[key]
	var used := Rect2(Vector2.ZERO, texture.get_size())
	var image := texture.get_image()
	if image != null:
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		# Sample the alpha on a grid: the files carry a near-invisible 1-4/255 border, so
		# Image.get_used_rect() (alpha > 0) still reports the whole file.
		var w := image.get_width()
		var h := image.get_height()
		var step := maxi(1, int(minf(float(w), float(h)) / 96.0))
		var min_x := w
		var min_y := h
		var max_x := -1
		var max_y := -1
		for y in range(0, h, step):
			for x in range(0, w, step):
				if image.get_pixel(x, y).a > 0.02:
					min_x = mini(min_x, x)
					min_y = mini(min_y, y)
					max_x = maxi(max_x, x)
					max_y = maxi(max_y, y)
		if max_x >= min_x and max_y >= min_y:
			used = Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x + step, max_y - min_y + step))
	_fx_optical_cache[key] = used
	return used

func _spawn_match_fx(path: String, center: Vector2, side: float, start_scale: float, end_scale: float) -> void:
	var texture := UiHelpers.hires_texture(path)
	if texture == null:
		return
	# Draw only the visible alpha box and centre THAT on the card centre.
	var optical := _fx_optical_rect(texture)
	var aspect := optical.size.x / maxf(1.0, optical.size.y)
	var drawn := Vector2(side, side / aspect) if aspect >= 1.0 else Vector2(side * aspect, side)
	var atlas := AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = optical
	var node := TextureRect.new()
	node.texture = atlas
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_SCALE
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	node.size = drawn
	node.pivot_offset = drawn * 0.5
	node.modulate = Color(1, 1, 1, 0)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx().add_child(node)
	# Put the pivot (the visible centre) on the card centre while the node is still at scale 1,
	# then scale around it: the FX expands in place and can never drift off the card.
	node.global_position = center - drawn * 0.5
	node.scale = Vector2(start_scale, start_scale)
	var tween := node.create_tween()
	tween.set_parallel(true)
	tween.tween_property(node, "modulate:a", 1.0, 0.05)
	tween.tween_property(node, "scale", Vector2(end_scale, end_scale), MATCH_FX_SECONDS)
	tween.chain().tween_property(node, "modulate:a", 0.0, 0.20)
	tween.chain().tween_callback(node.queue_free)

# --- Initial deal ---------------------------------------------------------------------
# Every board card starts above its place, invisible and inert, and falls in a fast cascade
# (bottom layer first). Landing = the same impact as the zone, in full for a capped subset.
func _play_deal() -> void:
	deal_started = true
	# Phase R: the level clock only starts when the player can actually play, and from zero. The
	# time spent building, prewarming and dealing this level is not the player's time.
	controller.timer.reset()
	var cards: Array = []
	for card in controller.board.cards:
		if card.is_removed() or card.location != Card.Location.BOARD:
			continue
		if is_instance_valid(_board_nodes.get(card.id)):
			cards.append(card)
	if cards.is_empty():
		_finish_deal_state()
		controller.timer.resume()   # nothing to deal: the player can play right away
		return
	cards.sort_custom(func(a, b): return a.layer < b.layer)
	var depths := _blocked_depths()
	var free_total := 0
	for card in cards:
		if int(depths.get(card.id, 0)) == 0:
			free_total += 1
	var stride := maxi(1, ceili(float(free_total) / float(DEAL_FULL_FX_MAX)))
	var step := (DEAL_TOTAL_SECONDS - DEAL_FALL_SECONDS - 0.25) / float(maxi(1, cards.size() - 1))
	_dealing = true
	controller.timer.pause()
	# Heroes: the few cards that get the full green effect, spread over the cascade's second half.
	var free_ranks: Array = []
	for i in cards.size():
		if int(depths.get((cards[i] as Card).id, 0)) == 0:
			free_ranks.append(i)
	var heroes := {}
	for j in mini(DEAL_HERO_FX_MAX, free_ranks.size()):
		var frac := 0.35 + 0.65 * float(j) / float(maxi(1, DEAL_HERO_FX_MAX - 1))
		heroes[free_ranks[int(frac * float(free_ranks.size() - 1))]] = true
	var free_index := 0
	for i in cards.size():
		var card: Card = cards[i]
		var node := _board_nodes[card.id] as Button
		var level := 0
		if int(depths.get(card.id, 0)) == 0:
			if free_index % stride == 0:
				level = 1
			if heroes.has(i):
				level = 2
			free_index += 1
		var final_pos := node.position
		node.position = final_pos - Vector2(0.0, node.size.y * DEAL_DROP_RATIO)
		node.modulate = Color(1, 1, 1, 0)
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tween := node.create_tween()
		tween.tween_interval(step * i)
		tween.tween_property(node, "modulate:a", 1.0, 0.07)
		tween.parallel().tween_property(node, "position", final_pos, DEAL_FALL_SECONDS) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_callback(_on_deal_landed.bind(card.id, level))
		_deal_nodes[card.id] = {"node": node, "tween": tween, "final": final_pos}
	var finish := create_tween()
	finish.tween_interval(DEAL_TOTAL_SECONDS)
	finish.tween_callback(_end_deal)

# Invasion (spec 4.2): the invader leaves the warning deck's top card and drops onto its board
# slot, then lands with the initial-deal dust impact (_deal_fx). The real board node is created
# by render() (layer/tree order already synced) and revealed at the landing.
func _play_invasion_drop(invasion: Dictionary) -> void:
	if invasion.is_empty() or controller == null or not is_instance_valid(board_container):
		return
	var card_id := str(invasion.get("id", ""))
	var card_type := str(invasion.get("type", ""))
	var node := _board_nodes.get(card_id) as Button
	if not is_instance_valid(node):
		return
	var deck_btn := deck_a_btn if str(invasion.get("deck", "")) == "a" else deck_b_btn
	var source_rect := _deck_face_rect(deck_btn) if is_instance_valid(deck_btn) else Rect2()
	var final_pos := node.position
	var final_size := node.size
	node.modulate = Color(1, 1, 1, 0)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.set_meta("invasion_pending", true)
	var ghost := _make_card_rect(card_type, 0, final_size, true)
	ghost.name = "InvasionGhost"
	ghost.set_meta("invasion_card_id", card_id)
	_fx().add_child(ghost)
	var start_center := source_rect.get_center() if source_rect.has_area() else board_container.global_position
	var end_center := board_container.global_position + final_pos + final_size * 0.5
	var start_size := source_rect.size if source_rect.has_area() else final_size
	var start_scale := Vector2(start_size.x / maxf(1.0, final_size.x), start_size.y / maxf(1.0, final_size.y))
	ghost.scale = start_scale
	ghost.global_position = start_center - final_size * start_scale * 0.5
	ghost.rotation = 0.0
	ghost.modulate = Color(1, 1, 1, 0)
	invasion_drops_started += 1
	var tween := ghost.create_tween()
	tween.set_parallel(true)
	tween.tween_property(ghost, "modulate:a", 1.0, 0.08)
	tween.tween_property(ghost, "global_position", end_center - final_size * 0.5, INVASION_DROP_SECONDS) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(ghost, "scale", Vector2.ONE, INVASION_DROP_SECONDS) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(_on_deal_landed.bind(card_id, 0))
	_deal_nodes[card_id] = {"node": node, "tween": tween, "final": final_pos, "invasion": true, "ghost": ghost}

func _on_deal_landed(card_id: String, level: int) -> void:
	var entry: Dictionary = _deal_nodes.get(card_id, {})
	_deal_nodes.erase(card_id)
	var was_invasion := bool(entry.get("invasion", false))
	var ghost = entry.get("ghost")
	if is_instance_valid(ghost):
		_drop_fx_node(ghost)
	if entry.is_empty() or not is_instance_valid(entry["node"]):
		# The drop node can be gone (the board was rebuilt mid-deal): still clear the pending
		# invasion on the live card, so neither the ghost nor the pending marker is left behind.
		if was_invasion:
			var live := _board_nodes.get(card_id) as Button
			if is_instance_valid(live):
				live.remove_meta("invasion_pending")
		return
	var node := entry["node"] as Button
	if was_invasion:
		node.modulate = Color.WHITE
		node.remove_meta("invasion_pending")
		node.set_meta("invasion_landed", true)
		invasion_landings += 1
	node.position = entry["final"]
	node.mouse_filter = Control.MOUSE_FILTER_STOP
	# level 0: dust puff; 1: dust + sparks + motes (no ring/glow/flash/rim); 2: the full green effect.
	var config := {"full": level >= 1, "squash_depth": 0.1 if level >= 1 else 0.06, "intensity": 0.85}
	if level == 1:
		config.merge({"ring": false, "glow": false, "flash": false, "rim": false})
	elif level == 2:
		config["glow_strength"] = 0.5
	if was_invasion:
		config["intensity"] = 1.0
	CardImpactFx.play(_deal_fx_layer(), node, _impact_config("", config))

# A programmatic tap on a card still in the air puts it in its place first (no half-fallen source).
func _settle_deal_card(card_id: String) -> void:
	var entry: Dictionary = _deal_nodes.get(card_id, {})
	if entry.is_empty():
		return
	_deal_nodes.erase(card_id)
	if not is_instance_valid(entry["node"]):
		return
	var node := entry["node"] as Button
	(entry["tween"] as Tween).kill()
	var ghost = entry.get("ghost")
	if is_instance_valid(ghost):
		_drop_fx_node(ghost)
	if bool(entry.get("invasion", false)):
		node.remove_meta("invasion_pending")
		node.set_meta("invasion_landed", true)
		invasion_landings += 1
	node.position = entry["final"]
	node.modulate = Color.WHITE
	node.mouse_filter = Control.MOUSE_FILTER_STOP

func is_dealing() -> bool:
	return not deal_complete

func _finish_deal_state() -> void:
	_dealing = false
	if not deal_complete:
		deal_complete = true
		deal_finished.emit()

func _deal_fx_layer() -> Control:
	if _deal_fx == null or not is_instance_valid(_deal_fx):
		_deal_fx = Control.new()
		_deal_fx.name = "DealFx"
		_deal_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_deal_fx.z_index = board_container.z_index
		var parent := board_container.get_parent()
		parent.add_child(_deal_fx)
		parent.move_child(_deal_fx, board_container.get_index() + 1)
	return _deal_fx

func _end_deal() -> void:
	_finish_deal_state()
	for card_id in _deal_nodes.keys().duplicate():
		_settle_deal_card(card_id)
	# W1.3: a pause asked for during the deal (focus lost, Esc, back) opens now, before the clock runs.
	if _pause_pending:
		_pause_pending = false
		_open_pause(false)
	if controller != null and controller.status == GameController.Status.PLAYING and not _help_shown and not _settings_open and not _pause_open:
		# Phase R: play starts now, so the clock starts now — from zero, whatever any earlier
		# resume (focus, overlay) may have banked while the level was still setting up.
		controller.timer.reset()
		controller.timer.resume()

# Plays one of the real effects owned by the Audio autoload (Board, Deck, win, lose).
func _play_effect(method_name: String, argument = null) -> void:
	var audio := Audio
	if audio == null:
		return
	if argument == null:
		audio.call(method_name)
	else:
		audio.call(method_name, argument)

# The end panel waits for the visuals still in flight (the last match must be seen), but
# never longer than END_WAIT_MAX_MSEC. _process keeps calling this until the panel is up.
func _check_end() -> void:
	if _ended:
		return
	var win := controller.status == GameController.Status.WON
	if not win and controller.status != GameController.Status.LOST:
		return
	if not visuals_settled():
		var now := Time.get_ticks_msec()
		if _end_wait_started_msec < 0:
			_end_wait_started_msec = now
		if now - _end_wait_started_msec < END_WAIT_MAX_MSEC:
			return
		_clear_fx()
	_show_end(win)

# --- Tutorial (W4.1, docs/spec-tutorial.md) ------------------------------------------------
# The board is ordinary Level data (levels/tutorial.json, mode "tutorial"); this only hangs the
# TutorialDirector on top and quiets what the first run does not need (stars, clock, idle tips).

func _setup_tutorial(level: Dictionary) -> void:
	# Also on a prewarmed screen (the loading screen builds it ahead): it only starts after the intro.
	if _tutorial != null:
		return
	_tutorial = TutorialDirector.new()
	_tutorial.setup(self, level, Game.tutorial_replay)
	add_child(_tutorial)
	# Pause: Restart becomes "Skip tutorial", Quit skips to the menu (Ponte's contract).
	set_pause_skip_action(func(exit_to_menu: bool) -> void:
		if _tutorial != null:
			_tutorial.skip(exit_to_menu))
	_tutorial_hud()

# Re-applied after every layout rebuild: the director goes back on top, the HUD pieces the
# tutorial does not use are hidden and the Skip plate takes the logo's place.
func _tutorial_hud() -> void:
	if _tutorial == null:
		return
	move_child(_tutorial, get_child_count() - 1)
	if mascot != null and is_instance_valid(mascot):
		mascot.idle_tips = false
	for piece in ["StarsPill", "ClockPill", "ClockShadow"]:
		var node := find_child(piece, true, false) as CanvasItem
		if node != null:
			node.visible = false
	var logo_rect := _rect("logo")
	var logo := find_child("Logo", true, false) as Control
	if logo != null:
		logo.visible = false
		logo_rect = logo.get_global_rect()
	else:
		logo_rect.position += global_position
	_tutorial.place_skip(logo_rect)

func _show_end(win: bool) -> void:
	if _ended:
		return
	_ended = true
	# Nothing in _process matters once the Level is over (timer, live stars and the end check
	# are done; the victory/defeat/hero-card FX run on tweens), so stop paying for it per frame.
	set_process(false)
	_juice_end_now()
	if _tutorial != null:
		# The tutorial board has no stars, rewards or result screen: a goodbye line, then on to the
		# next Level (TutorialDirector.on_won). It cannot be lost (no decks, no clock); if it ever
		# is, it simply starts over.
		if win:
			_play_effect("play_level_complete")
			_tutorial.on_won()
		else:
			Game.start_tutorial(Game.tutorial_replay, false)
		return
	if mascot != null:
		mascot.visible = false
	if _instruction_bubble != null and is_instance_valid(_instruction_bubble):
		_instruction_bubble.queue_free()
	_play_effect("play_level_complete" if win else "play_level_failed")
	# A very fast defeat can land while the level-name intro is still on screen; it sits at
	# z1500 and would cover the result plates.
	var intro := find_child("IntroOverlay", true, false)
	if intro != null:
		intro.queue_free()
	if _endless != null:
		_show_endless_end(win)
		return
	if win:
		# The best combo comes from the screen's ComboTracker (W4.4); x1 until it exists.
		var combo_tracker = get("_combo")
		var best_combo := int(combo_tracker.best_level) if combo_tracker != null else 1
		_zone_peak = maxi(_zone_peak, controller.zone.size())
		Game.complete_level(controller.stars, controller.rewards, {
			"seconds": controller.timer.elapsed_seconds(), "combo": best_combo,
			"powers_used": _powers_used, "zone_peak": _zone_peak, "zone_capacity": controller.clearing_capacity})
		_show_victory_screen(false, {})
		_queue_victory_rewards()
		return
	else:
		# Powers spent during a lost attempt are already gone from the inventory; the loss counts as an
		# attempt (the "first try" bonus needs none before the win).
		Game.progress.record_failed_attempt(Game.current_level_id)
		Game.save_progress()
		# A campaign defeat has its own composition: the stage stays visible behind the
		# stone window and the HUD remains available for menu/help.
		_show_defeat_screen()
		return

# The campaign defeat composition. The stage (background and HUD) stays behind a lighter
# shade; the hero is mapped from HeroRoster and drawn large behind the stone window, which
# carries the localised title and the two real retry/quit plates. The HUD is lifted above
# the shade so Back/Help/Sound keep working.
func _show_defeat_screen() -> void:
	var overlay := Control.new()
	overlay.name = "DefeatOverlay"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.z_index = DEFEAT_OVERLAY_Z
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)

	var shade := ColorRect.new()
	shade.name = "DefeatShade"
	shade.color = Color(0, 0, 0, 0.46)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(shade)

	var hero_id := HeroRoster.hero_for(_level_id)
	var character_file := defeat_character_file(hero_id)
	var character_texture := _defeat_texture(character_file)
	if character_texture == null:
		character_file = "defeat_archer.png"
		character_texture = _defeat_texture(character_file)
	if character_texture != null:
		var character := TextureRect.new()
		character.name = "DefeatCharacter"
		character.texture = character_texture
		character.set_meta("source_path", DEFEAT_DIR + character_file)
		character.set_meta("hero", hero_id)
		character.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		character.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		character.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		character.mouse_filter = Control.MOUSE_FILTER_IGNORE
		character.z_index = 1
		_place(character, _defeat_character_rect(character_texture, character_file))
		overlay.add_child(character)

	var panel := Control.new()
	panel.name = "DefeatPanel"
	panel.z_index = 2
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(panel, _defeat_panel_rect())
	overlay.add_child(panel)

	var panel_texture := _defeat_texture("defeat_panel.png")
	if panel_texture != null:
		var shadow := _make_drop_shadow(panel_texture, Rect2(Vector2(2, 4), panel.size), 2.2, 0.5)
		if shadow != null:
			shadow.name = "DefeatPanelShadow"
			shadow.z_index = 0
			panel.add_child(shadow)
		var art := TextureRect.new()
		art.name = "DefeatPanelArt"
		art.texture = panel_texture
		art.set_meta("source_path", DEFEAT_PANEL_ART)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.z_index = 1
		_place(art, Rect2(Vector2.ZERO, panel.size))
		panel.add_child(art)
	else:
		var fallback := Panel.new()
		fallback.name = "DefeatPanelArt"
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#5b4a42")
		style.border_color = Color("#d9a441")
		style.set_border_width_all(4)
		style.set_corner_radius_all(12)
		fallback.add_theme_stylebox_override("panel", style)
		fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fallback.z_index = 1
		_place(fallback, Rect2(Vector2.ZERO, panel.size))
		panel.add_child(fallback)

	var locale := _defeat_locale()
	var title_texture := _defeat_texture(str(DEFEAT_TITLE_ART[locale]))
	if title_texture != null:
		var title := TextureRect.new()
		title.name = "DefeatTitle"
		title.texture = title_texture
		title.set_meta("source_path", DEFEAT_DIR + str(DEFEAT_TITLE_ART[locale]))
		title.set_meta("locale", locale)
		title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		title.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title.z_index = 3
		_place(title, _defeat_title_rect())
		overlay.add_child(title)
	else:
		var fallback_title := Label.new()
		fallback_title.name = "DefeatTitle"
		fallback_title.text = Localizer.t("defeat")
		fallback_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fallback_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fallback_title.add_theme_font_size_override("font_size", 28 if _is_landscape else 30)
		fallback_title.add_theme_color_override("font_color", Color("#ffd86b"))
		UiHelpers.add_text_shadow(fallback_title, 4)
		fallback_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fallback_title.z_index = 3
		_place(fallback_title, _defeat_title_rect())
		overlay.add_child(fallback_title)

	var retry := _make_defeat_button(
		"DefeatRetry", str(DEFEAT_RETRY_ART[locale]), _defeat_retry_rect(),
		"retry", func(): Game.restart_level())
	retry.z_index = 2
	panel.add_child(retry)
	var quit := _make_defeat_button(
		"DefeatQuit", str(DEFEAT_QUIT_ART[locale]), _defeat_quit_rect(),
		"quit", _on_end_quit)
	quit.z_index = 2
	panel.add_child(quit)
	_arm_end_buttons([retry, quit])

# Hero -> defeat art, per the HeroRoster contract. Everything that is not bunny/cat/sacer
# uses the archer plate; the caller falls back to the archer file if a PNG is missing.
static func defeat_character_file(hero_id: String) -> String:
	return HeroRoster.defeat_character_file(hero_id)

func _defeat_locale() -> String:
	return "pt" if Localizer.current == "pt" else "en"

func _defeat_texture(file_name: String) -> Texture2D:
	var path := DEFEAT_DIR + file_name
	if not ResourceLoader.exists(path):
		return null
	return UiHelpers.hires_texture(path)

# Composition (reference: docs/visual-reference/end_screens/reference_defeat_panel.png): a big
# stone title plaque (about the panel's width, banners at its ends) floats SEPARATE above the stone
# window with a small gap; the two buttons are centred in the window under its red gem.
# Landscape scales the whole stack down so plaque + window fit the screen height.
func _defeat_scale() -> float:
	if not _is_landscape:
		return 1.0
	var base := DEFEAT_PANEL_LANDSCAPE.size
	var stack := base.y + DEFEAT_TITLE_GAP + base.x * DEFEAT_TITLE_WIDTH * DEFEAT_TITLE_RATIO
	return minf(1.0, (get_viewport_rect().size.y - 8.0) / stack)

func _defeat_panel_rect() -> Rect2:
	var screen := get_viewport_rect().size
	if _is_landscape:
		var size := DEFEAT_PANEL_LANDSCAPE.size * _defeat_scale()
		return Rect2(DEFEAT_PANEL_LANDSCAPE.get_center().x - size.x * 0.5, screen.y - size.y - 4.0, size.x, size.y)
	# Portrait: the stone window sits low and centred; the hero stands above it, see
	# _defeat_character_rect.
	var base := DEFEAT_PANEL_PORTRAIT.size
	return Rect2((screen.x - base.x) * 0.5, screen.y - base.y - DEFEAT_PORTRAIT_BOTTOM_GAP, base.x, base.y)

# Global rect of the title plaque, above the panel.
func _defeat_title_rect() -> Rect2:
	var screen_w := get_viewport_rect().size.x
	var panel := _defeat_panel_rect()
	var width := minf(panel.size.x * DEFEAT_TITLE_WIDTH, screen_w - 6.0)
	var height := width * DEFEAT_TITLE_RATIO
	var x := clampf(panel.get_center().x - width * 0.5, 3.0, screen_w - 3.0 - width)
	return Rect2(x, panel.position.y - DEFEAT_TITLE_GAP - height, width, height)

func _defeat_scaled(rect: Rect2) -> Rect2:
	var k := _defeat_scale()
	return Rect2(rect.position * k, rect.size * k)

# Button plates, local to the panel, vertically centred in the window under the gem.
func _defeat_retry_rect() -> Rect2:
	return _defeat_scaled(Rect2(39, 88, 190, 56) if _is_landscape else Rect2(45, 88, 180, 53))

func _defeat_quit_rect() -> Rect2:
	return _defeat_scaled(Rect2(39, 158, 190, 56) if _is_landscape else Rect2(45, 156, 180, 53))

func _defeat_character_rect(texture: Texture2D, file_name: String) -> Rect2:
	var aspect := float(texture.get_width()) / float(maxi(1, texture.get_height()))
	var screen_h := get_viewport_rect().size.y
	if not _is_landscape:
		# Portrait: the whole hero stands centred above the stone window, which covers her legs
		# (her face and torso stay clear); never wider than the screen.
		var screen_w := get_viewport_rect().size.x
		var panel := _defeat_panel_rect()
		var feet_y := panel.position.y + DEFEAT_PORTRAIT_LEG_OVERLAP
		var fit_w := minf((feet_y - DEFEAT_PORTRAIT_TOP) * aspect, screen_w * 1.05)
		var x := (screen_w - fit_w) * 0.5
		if DEFEAT_CLIPPED_LEFT.has(file_name):
			# The painting itself is cropped at its left edge: bleed it off the screen so the
			# cut is not seen as a hard vertical line.
			x = -fit_w * 0.02
		return Rect2(x, feet_y - fit_w / aspect, fit_w, fit_w / aspect)
	# Landscape: large hero on the left, allowed to bleed off the left and bottom screen edges;
	# the stone window is drawn over her.
	var height := screen_h
	var width := minf(height * aspect, get_viewport_rect().size.x * 0.62)
	height = width / aspect
	return Rect2(-width * 0.10, screen_h - height + height * 0.03, width, height)

# A localised defeat plate. If the PNG is missing, the old text button is used as a safe
# fallback; the art itself carries the label, so no duplicate Label is drawn over it.
func _make_defeat_button(node_name: String, file_name: String, rect: Rect2, label_key: String, callback: Callable) -> Button:
	var texture := _defeat_texture(file_name)
	if texture == null:
		var fallback := _make_end_button(Localizer.t(label_key), callback)
		fallback.name = node_name
		_place(fallback, rect)
		return fallback
	var btn := _make_face_button(node_name, texture, rect.size, Localizer.t(label_key), callback)
	btn.set_meta("source_path", DEFEAT_DIR + file_name)
	_place(btn, rect)
	return btn

# Board-art geometry: the stone window's inner hole as fractions of the PNG (1165x1350).
const VICTORY_HOLE := Rect2(0.235, 0.205, 0.53, 0.60)
# Reference composition: the title plaque is wider than the frame (x board width) and ends right
# at the frame's top; the three stars (width x board width) sit just under it, centred on
# VICTORY_STARS_CENTER_Y (x board height), overlapping the frame's top arch.
const VICTORY_TITLE_WIDTH := 1.13
const VICTORY_TITLE_BOTTOM := 0.05
const VICTORY_STARS_WIDTH := 0.66
const VICTORY_STARS_CENTER_Y := 0.15

# The victory composition, same arrangement as the defeat one: the celebrating bunny large on
# the left, the painted board with the localised title and the earned stars plaque, and the
# painted Continue / Retry / Quit buttons. `endless` swaps the plaque for the round summary
# (ctx["lines"]: Controls) and drops Retry; the shade covers the whole screen, HUD included.
func _show_victory_screen(endless: bool, ctx: Dictionary) -> void:
	var overlay := Control.new()
	overlay.name = "VictoryOverlay"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.z_index = DEFEAT_OVERLAY_Z
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)

	var shade := ColorRect.new()
	shade.name = "VictoryShade"
	shade.color = Color(0, 0, 0, 0.5)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(shade)

	var screen := get_viewport_rect().size
	var locale := _defeat_locale()

	var board_texture := UiHelpers.hires_texture(VICTORY_BOARD_ART)
	var board_aspect := 0.863
	if board_texture != null:
		board_aspect = float(board_texture.get_width()) / float(board_texture.get_height())
	# The big stone title plaque (banners outside the frame) sits on the frame's top, so the
	# panel is sized so that plaque + frame fit the screen height.
	var title_path: String = VICTORY_DIR + str(VICTORY_TITLE_ART[locale])
	var title_texture := _victory_texture(title_path)
	var title_ratio := 0.361
	if title_texture != null:
		title_ratio = float(title_texture.get_height()) / float(title_texture.get_width())
	var board_h: float
	if _is_landscape:
		var stack := 1.0 - VICTORY_TITLE_BOTTOM + VICTORY_TITLE_WIDTH * board_aspect * title_ratio
		board_h = minf(minf(screen.y - 46.0, 312.0), (screen.y - 10.0) / stack)
	else:
		board_h = minf(minf(screen.y - 150.0, 360.0), (screen.x - 30.0) / board_aspect)
	var board_w := board_h * board_aspect
	var title_w := minf(board_w * VICTORY_TITLE_WIDTH, screen.x - 6.0)
	var title_h := title_w * title_ratio
	var board_x: float
	var board_y: float
	if _is_landscape:
		board_x = maxf(screen.x * 0.5, screen.x - board_w - 44.0)
		board_y = screen.y - board_h - 6.0
	else:
		board_x = (screen.x - board_w) * 0.5 + 8.0
		# Low enough that the plaque clears the hero's face, at most flush with the bottom.
		var clear_y := screen.y * 0.27 + title_h - VICTORY_TITLE_BOTTOM * board_h
		board_y = minf(screen.y - board_h - 12.0, maxf((screen.y - board_h) * 0.5 + 52.0, clear_y))
	var board_rect := Rect2(board_x, board_y, board_w, board_h)

	# The bunny: large, behind the board, bleeding off the left/bottom edges.
	var bunny_texture := _victory_texture(VICTORY_BUNNY_ART)
	if bunny_texture != null:
		var aspect := float(bunny_texture.get_width()) / float(bunny_texture.get_height())
		# Portrait: tall enough that her feet reach the bottom edge (a shorter art ended in a
		# visible hard cut mid-body above the screen bottom), capped on tall screens.
		var bh := screen.y if _is_landscape else minf(screen.y + 46.0, 760.0)
		var bw := bh * aspect
		if _is_landscape and bw > screen.x * 0.62:
			bw = screen.x * 0.62
			bh = bw / aspect
		var bunny := _make_art("VictoryCharacter", bunny_texture,
			Rect2(-bw * (0.06 if _is_landscape else 0.30), screen.y - bh + (bh * 0.02 if _is_landscape else 4.0), bw, bh))
		bunny.set_meta("source_path", VICTORY_BUNNY_ART)
		bunny.z_index = 1
		overlay.add_child(bunny)

	var panel := Control.new()
	panel.name = "VictoryPanel"
	panel.z_index = 2
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(panel, board_rect)
	overlay.add_child(panel)

	if board_texture != null:
		var board_shadow := _make_drop_shadow(board_texture, Rect2(Vector2(2, 4), board_rect.size), 2.2, 0.5)
		if board_shadow != null:
			panel.add_child(board_shadow)
		var board := _make_art("VictoryBoard", board_texture, Rect2(Vector2.ZERO, board_rect.size), true)
		board.set_meta("source_path", VICTORY_BOARD_ART)
		panel.add_child(board)

	var hole := Rect2(board_rect.size * VICTORY_HOLE.position, board_rect.size * VICTORY_HOLE.size)

	# Title straddling the board's top laurel. The plaque PNG has far more transparent margin on
	# its left than on its right (the shield and banners sit right of the image centre), so
	# centring the raw rect pushed the visible plaque right of the stars/buttons axis. Landscape
	# centres the visible ink instead; portrait keeps its old placement untouched.
	var title_x := (board_w - title_w) * 0.5
	if _is_landscape and title_texture != null:
		var ink := _fx_optical_rect(title_texture)
		var ink_center := (ink.position.x + ink.size.x * 0.5) / maxf(1.0, title_texture.get_width())
		title_x = board_w * 0.5 - title_w * ink_center
	if title_texture != null:
		var title := _make_art("VictoryTitle", title_texture,
			Rect2(clampf(title_x, 3.0 - board_x, screen.x - 3.0 - title_w - board_x),
				VICTORY_TITLE_BOTTOM * board_h - title_h, title_w, title_h))
		title.set_meta("source_path", title_path)
		title.set_meta("locale", locale)
		title.z_index = 3
		panel.add_child(title)
	else:
		var fallback := _make_end_label(Localizer.t("level_complete"), 26, GOLD)
		_place(fallback, Rect2(0, -34, board_w, 40))
		panel.add_child(fallback)

	# Buttons: [node name, art path, label key, callback].
	var specs: Array = []
	var has_next := endless or LevelLoader.level_exists(int(controller.level_id) + 1)
	if has_next:
		var cont_cb: Callable = func(): Game.restart_level()
		if not endless:
			cont_cb = func(): Game.start_level(int(controller.level_id) + 1)
		specs.append(["VictoryContinue", V2_KIT_DIR + str(END_CONTINUE_ART[locale]),
			"next_round" if endless else "next_level", cont_cb])
	if not endless:
		specs.append(["VictoryRetry", VICTORY_DIR + str(VICTORY_RETRY_ART[locale]), "retry",
			func(): Game.restart_level()])
	specs.append(["VictoryQuit", V2_KIT_DIR + str(END_EXIT_ART[locale]), "quit", _on_end_quit])

	var gap := 3.0
	var btn_w := hole.size.x * 0.94
	var textures: Array = []
	var btn_h_total := 0.0
	for spec in specs:
		var tex := _victory_texture(str(spec[1]))
		textures.append(tex)
		btn_h_total += btn_w * float(tex.get_height()) / float(tex.get_width()) if tex != null else 36.0
	btn_h_total += gap * (specs.size() - 1)
	# Stars: wide, centred under the title and overlapping the frame's top arch; the buttons start
	# below them. Endless keeps its summary block at the top of the window instead.
	var stars_w := board_w * VICTORY_STARS_WIDTH
	var stars_h := stars_w * 0.4
	var stars_bottom := board_h * VICTORY_STARS_CENTER_Y + stars_h * 0.5
	var top_h := hole.size.y * 0.40
	if not endless:
		top_h = maxf(0.0, stars_bottom - hole.position.y) + 6.0
	var avail_buttons := hole.size.y - top_h - 4.0
	var shrink := minf(1.0, avail_buttons / maxf(1.0, btn_h_total))
	btn_w *= shrink

	# Top block: the earned stars plaque, or the endless round summary.
	var top_rect := Rect2(hole.position, Vector2(hole.size.x, top_h))
	if endless:
		var column := VBoxContainer.new()
		column.name = "VictorySummary"
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_theme_constant_override("separation", 1)
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_place(column, top_rect)
		column.z_index = 2
		for line in ctx.get("lines", []):
			column.add_child(line)
		panel.add_child(column)
	else:
		var stars_path := VICTORY_DIR + "victory_stars_%d.png" % clampi(controller.stars, 1, 3)
		var stars_texture := _victory_texture(stars_path)
		if stars_texture != null:
			var ratio := float(stars_texture.get_width()) / float(stars_texture.get_height())
			var sw := stars_w
			var sh := sw / ratio
			var plaque := _make_art("VictoryStars", stars_texture,
				Rect2(Vector2((board_w - sw) * 0.5, board_h * VICTORY_STARS_CENTER_Y - sh * 0.5), Vector2(sw, sh)))
			plaque.set_meta("source_path", stars_path)
			plaque.set_meta("stars", clampi(controller.stars, 1, 3))
			plaque.z_index = 2
			plaque.pivot_offset = plaque.size * 0.5
			plaque.scale = Vector2(0.3, 0.3)
			plaque.modulate.a = 0.0
			panel.add_child(plaque)
			var pop := create_tween()
			pop.set_parallel(true)
			pop.tween_property(plaque, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			pop.tween_property(plaque, "modulate:a", 1.0, 0.2)

	var by := top_rect.end.y + 4.0 + maxf(0.0, avail_buttons - btn_h_total * shrink) * 0.5
	var end_buttons: Array = []
	for i in specs.size():
		var spec: Array = specs[i]
		var tex: Texture2D = textures[i]
		var size := Vector2(btn_w, 36.0 * shrink)
		if tex != null:
			size = Vector2(btn_w, btn_w * float(tex.get_height()) / float(tex.get_width()))
		var rect := Rect2(Vector2(hole.position.x + (hole.size.x - size.x) * 0.5, by), size)
		var btn: Button
		if tex != null:
			btn = _make_face_button(str(spec[0]), tex, size, Localizer.t(str(spec[2])), spec[3])
			btn.set_meta("source_path", str(spec[1]))
		else:
			btn = _make_end_button(Localizer.t(str(spec[2])), spec[3])
			btn.name = str(spec[0])
		_place(btn, rect)
		btn.z_index = 2
		panel.add_child(btn)
		end_buttons.append(btn)
		by += size.y + gap * shrink
	_arm_end_buttons(end_buttons)
	if not endless and not Game.last_result.is_empty():
		_add_result_panel(overlay, screen, board_rect)

# W4.5: the detail card (time, best combo, seals, medal) goes beside the victory window in landscape
# (over the hero's legs, bottom-left) and under it in portrait when the screen has the room, else above it.
func _add_result_panel(overlay: Control, screen: Vector2, board_rect: Rect2) -> void:
	var margin := 8.0
	var card := ResultPanel.card_size(Game.last_result, screen.x - 2.0 * margin)
	var pos: Vector2
	if _is_landscape:
		card.x = minf(card.x, board_rect.position.x - 2.0 * margin)
		pos = Vector2(margin, screen.y - card.y - margin)
	else:
		var below := screen.y - board_rect.end.y
		if below >= card.y + 2.0 * margin:
			pos = Vector2((screen.x - card.x) * 0.5, board_rect.end.y + (below - card.y) * 0.5)
		else:
			pos = Vector2((screen.x - card.x) * 0.5, margin)
	var result := ResultPanel.create(Game.last_result, Rect2(pos, card))
	result.z_index = 3
	overlay.add_child(result)
	result.play()

# Hero Card reveal (when this win gave one) waits for the result tally to end, so the two never overlap.
func _queue_victory_rewards() -> void:
	if Game.last_hero_card.is_empty():
		_queue_final_art_reveal()
		return
	var card: Dictionary = Game.last_hero_card.duplicate()
	var panel := find_child("ResultPanel", true, false) as ResultPanel
	if panel != null and not panel.is_finished():
		await panel.tally_finished
		await get_tree().create_timer(0.3).timeout
		if is_inside_tree() and find_child("HeroCardReveal", true, false) == null:
			_show_hero_card_reveal(card)
		return
	_schedule_hero_card_reveal(card)

# The final art (all the medals, data/rewards.json) enters like the Hero Card reveal: after the result tally.
# This path is the win that gave no new Hero Card. Since O-7 the 15th medal usually comes WITH the 15th card:
# then the art follows the card's Continue (_show_hero_card_reveal). Skipping it (Collection from the card
# reveal, app closed) loses nothing: the art is unlocked by the medals alone and the reveal stays pending
# for the menu, map or Collection (Game.pending_final_art, FinalArtReveal.show_pending).
func _queue_final_art_reveal() -> void:
	if Game.last_final_art.is_empty():
		return
	var rule: Dictionary = Game.last_final_art.duplicate()
	var panel := find_child("ResultPanel", true, false) as ResultPanel
	if panel != null and not panel.is_finished():
		await panel.tally_finished
		await get_tree().create_timer(0.3).timeout
	else:
		await get_tree().create_timer(HERO_CARD_REVEAL_DELAY).timeout
	if is_inside_tree():
		show_final_art_reveal(rule)

func show_final_art_reveal(rule: Dictionary) -> FinalArtReveal:
	if find_child("FinalArtReveal", true, false) != null:
		return find_child("FinalArtReveal", true, false) as FinalArtReveal
	# Shown once: a completed reveal marks it (a quit before the end leaves it pending).
	return FinalArtReveal.show_on(self, rule, Game)

# The Hero Card reveal enters once the stars plaque has landed, over the victory screen.
const HERO_CARD_REVEAL_DELAY := 0.8
const HERO_CARD_REVEAL_Z := 1200

func _schedule_hero_card_reveal(card: Dictionary) -> void:
	await get_tree().create_timer(HERO_CARD_REVEAL_DELAY).timeout
	if not is_inside_tree() or find_child("HeroCardReveal", true, false) != null:
		return
	_show_hero_card_reveal(card)

func _show_hero_card_reveal(card: Dictionary) -> HeroCardReveal:
	var reveal := HeroCardReveal.new()
	reveal.z_index = HERO_CARD_REVEAL_Z
	reveal.setup(card, _is_landscape, get_viewport_rect().size)
	add_child(reveal)
	var card_id := str(card.get("id", ""))
	# A completed reveal counts as seen (the Collection marks it too when opened).
	reveal.revealed.connect(func(_id: String):
		Game.progress.mark_seen(card_id)
		Game.save_progress())
	reveal.continued.connect(func():
		reveal.queue_free()
		# The 15th medal comes with the 15th card (O-7): the final art follows the card.
		if not Game.last_final_art.is_empty():
			show_final_art_reveal.call_deferred(Game.last_final_art.duplicate()))
	reveal.collection_requested.connect(func(id: String): Game.open_collection(id, "levels"))
	reveal.play()
	return reveal

func _victory_texture(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	return UiHelpers.hires_texture(path)

# Endless end panels: a cleared round (the run goes on) or the end of the run.
func _show_endless_end(win: bool) -> void:
	if win:
		var cleared := _endless.complete_round()
		var round_number: int = int(cleared["round"]) - 1
		var lines: Array = []
		lines.append(_make_end_label("%s %d" % [Localizer.t("round_cleared"), round_number], 13, TEXT_PRIMARY))
		lines.append(_make_end_label("%s  +%d" % [Localizer.t("round_bonus"), int(cleared["bonus"])], 12, GOLD))
		for r in cleared["granted"]:
			var rtype := str(r.get("type", ""))
			var reward := UiHelpers.symbol_label("%s +%d" % [_power_icon(rtype), int(r.get("quantity", 0))], 12)
			reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			reward.add_theme_color_override("font_color", GOLD)
			lines.append(reward)
		lines.append(_make_end_label("%s: %d" % [Localizer.t("score"), _endless.score], 12, TEXT_PRIMARY))
		_show_victory_screen(true, {"lines": lines})
		return
	var info := _open_end_panel()
	var result := _finish_endless_run()
	info.add_child(_make_end_label(Localizer.t("run_over"), 22, TEXT_MUTED))
	info.add_child(_make_end_label(str(result["score"]), 40, TEXT_PRIMARY))
	info.add_child(_make_end_label("%s: %d" % [Localizer.t("rounds_cleared"), int(result["rounds_cleared"])], 14, TEXT_PRIMARY))
	if bool(result["new_best"]):
		# The bitmap game font has no U+2605, so the star is the HUD's star texture, not a glyph.
		var best_row := HBoxContainer.new()
		best_row.name = "NewBestRow"
		best_row.alignment = BoxContainer.ALIGNMENT_CENTER
		best_row.add_theme_constant_override("separation", 6)
		var best_star := TextureRect.new()
		best_star.name = "NewBestStar"
		best_star.texture = UiHelpers.hires_texture(RIM_HINT_STAR_ART)
		best_star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		best_star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		best_star.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		best_star.custom_minimum_size = Vector2(18.0, 18.0)
		best_star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		best_star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		best_row.add_child(best_star)
		best_row.add_child(_make_end_label(Localizer.t("new_best"), 18, GOLD))
		info.add_child(best_row)
	else:
		info.add_child(_make_end_label("%s: %d" % [Localizer.t("best_score"), Game.progress.endless_best], 14, TEXT_MUTED))
	_add_end_mascot(info, false, "lose", {})
	var buttons := _add_end_buttons(info)
	var again := _make_end_art_button("new_game", "play_again", func(): Game.start_endless(false))
	var leave := _make_end_art_button("exit", "quit", _on_end_quit)
	buttons.add_child(again)
	buttons.add_child(leave)
	_arm_end_buttons([again, leave], false)

# Shared end-of-round panel shell: dark shade + centered warm panel. Returns the
# VBox the caller fills with rows.
func _open_end_panel() -> VBoxContainer:
	# The result takes the whole screen: the HUD row would only peek out behind the stars.
	var hud := find_child("Hud", true, false) as Control
	if hud != null:
		hud.visible = false

	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.z_index = 1000
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.z_index = 1001
	add_child(center)

	# The column centers the panel with the earned stars plaque riding on its top edge.
	var column := VBoxContainer.new()
	column.name = "EndColumn"
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 0)
	center.add_child(column)

	var panel := _make_kit_panel(22, 16, 18)
	panel.name = "EndPanel"
	panel.custom_minimum_size = Vector2(240, 0)
	panel.theme = UiHelpers.warm_theme()
	column.add_child(panel)

	var info := VBoxContainer.new()
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	# Landscape is only 360 px tall: tighten the rows to make room for Ace's line.
	info.add_theme_constant_override("separation", 3 if _is_landscape and Game.mascot_enabled() else 6)
	panel.add_child(info)
	return info

# The earned stars plaque, sitting on top of the result panel and straddling its edge.
func _add_end_stars(info: Container) -> void:
	var plaque := TextureRect.new()
	plaque.name = "EndStars"
	plaque.texture = UiHelpers.hud_texture(STARS_PATH_FORMAT % clampi(controller.stars, 1, 3))
	plaque.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	plaque.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plaque.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	plaque.custom_minimum_size = END_PLAQUE_LANDSCAPE if _is_landscape else END_PLAQUE_PORTRAIT
	plaque.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plaque.pivot_offset = plaque.custom_minimum_size * 0.5
	plaque.modulate = Color(1, 1, 1, 0)
	plaque.scale = Vector2(0.3, 0.3)
	var column := info.get_parent().get_parent() as VBoxContainer
	if column == null:
		return
	column.add_child(plaque)
	column.move_child(plaque, 0)
	# The stars sit in front of the panel, over its top edge.
	plaque.z_index = 2
	column.add_theme_constant_override("separation", -roundi(plaque.custom_minimum_size.y * float(_pick(END_STARS_OVERLAP_LANDSCAPE, END_STARS_OVERLAP_PORTRAIT))))
	if _is_landscape:
		# The plaque eats into the short landscape screen: tighten the rows to keep it inside.
		var sep := info.get_theme_constant("separation")
		info.add_theme_constant_override("separation", maxi(1, sep - 2))
	_reveal_plaque(plaque)

func _make_end_label(text: String, font_size: int, color: Color, symbols: bool = false) -> Label:
	var label := UiHelpers.symbol_label(text, font_size) if symbols else Label.new()
	if not symbols:
		label.text = text
		label.add_theme_font_size_override("font_size", font_size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", color)
	return label

# "Reward" heading plus one "icon Name +qty" line per granted power (nothing when empty).
func _add_reward_lines(parent: Container, title_key: String, granted: Array) -> void:
	if granted.is_empty():
		return
	var reward_title := Label.new()
	reward_title.text = Localizer.t(title_key)
	reward_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reward_title.add_theme_font_size_override("font_size", 13)
	reward_title.add_theme_color_override("font_color", TEXT_MUTED)
	parent.add_child(reward_title)
	for r in granted:
		var rtype := str(r.get("type", ""))
		var qty := int(r.get("quantity", 0))
		var line := UiHelpers.symbol_label("%s %s  +%d" % [_power_icon(rtype), _power_name(rtype), qty], 15)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_theme_color_override("font_color", GOLD)
		parent.add_child(line)

# Spacer + empty button row at the bottom of an end panel; the caller adds the buttons.
func _add_end_buttons(parent: Container) -> HBoxContainer:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	parent.add_child(gap)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 10)
	parent.add_child(buttons)
	return buttons

# Ace's line, inside the result panel: `event` picks the pool ("win" depends on the stars).
func _add_end_mascot(parent: Container, win: bool, event: String, context: Dictionary) -> void:
	if not Game.mascot_enabled():
		return
	var ace := Mascot.new()
	ace.idle_tips = false
	# End-panel portrait keeps the 2:3 hero aspect, just smaller than the in-game one.
	ace.custom_minimum_size = Vector2(36, 54)
	ace.size = Vector2(36, 54)
	ace.set_mood(Mascot.Mood.HAPPY if win else Mascot.Mood.SAD)
	var line := ace.localized_line(event, context)
	var row := HBoxContainer.new()
	row.name = "MascotRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.add_child(ace)
	var speech := Label.new()
	speech.text = line
	speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	speech.custom_minimum_size = Vector2(170, 0)
	speech.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	speech.add_theme_font_size_override("font_size", 11)
	speech.add_theme_color_override("font_color", TEXT_MUTED)
	row.add_child(speech)
	parent.add_child(row)

# Back button (HUD): the same "back" as Esc and the Android back — it opens the pause menu, where
# Quit asks for confirmation, so a stray tap never throws the attempt away.
func _on_back() -> void:
	_handle_back(false)

# --- Pause menu, back and auto-pause (W1.1, W1.2, W1.3) ------------------------------------------
# The pause stops the controller clock (never get_tree().paused: ambience, tweens and music keep
# running) and its shade blocks the Board. Rows: Continue, Restart (or Skip tutorial), Options
# (the in-game settings on top; closing them comes back here) and Quit (to the map). Restart and
# Quit ask for a second tap. See docs/spec-pause-back.md.
const PAUSE_CONFIRM_SECONDS := 3.0
const PAUSE_DUCK_DB := -8.0
const PAUSE_Z := 880

var _pause_open := false
# Asked for while the cards are still being dealt: opens when the deal ends.
var _pause_pending := false
# Tutorial hook (data, not a Level number): when valid, Restart becomes "Skip tutorial" and Quit
# skips too, both without confirmation. Called as skip_action.call(exit_to_menu: bool); it records
# the tutorial and changes the scene itself.
var _pause_skip_action := Callable()
# Row waiting for its confirming second tap: "restart", "leave" or "".
var _pause_armed := ""
var _pause_arm_token := 0
var _pause_leaving := false
var _pause_via_keys := false
var _pause_duck_applied := false

func set_pause_skip_action(action: Callable) -> void:
	_pause_skip_action = action
	if _pause_open:
		_build_pause_overlay()

func _can_pause() -> bool:
	return controller != null and not _ended and not prewarm_only and not _orientation_restarting \
		and not _pause_leaving and is_inside_tree()

# The single "back" of a Level: closes the top overlay, else toggles the pause. A result screen
# quits to the map (its own Quit plate).
func _handle_back(from_key: bool) -> bool:
	if controller == null and has_node("BoardErrorPanel"):
		# W3.6: the Level could not be prepared; back is the same as the way-out button.
		_on_board_error_leave()
		return true
	if _help_shown:
		_close_help()
		return true
	if _settings_open:
		# One screen per back: the Sound page goes back to the main rows first (W2.1).
		_on_settings_close_page()
		return true
	if _ended:
		if find_child("HeroCardReveal", true, false) != null or find_child("FinalArtReveal", true, false) != null:
			return false
		for i in range(_end_buttons.size() - 1, -1, -1):
			var b := _end_buttons[i]
			if is_instance_valid(b) and b.is_visible_in_tree():
				b.pressed.emit()
				return true
		return false
	if _pause_open:
		_close_pause()
		return true
	_pause_via_keys = from_key
	_open_pause(true)
	return true

func _on_go_back() -> void:
	var reveal := find_child("HeroCardReveal", true, false)
	if reveal == null:
		reveal = find_child("FinalArtReveal", true, false)
	if reveal != null and reveal.has_method("handle_back"):
		reveal.call("handle_back")
		return
	_handle_back(false)

# FOCUS_OUT / APPLICATION_PAUSED. Help or Settings on screen already hold the clock.
func _auto_pause() -> void:
	if _pause_open or not _can_pause():
		return
	if _help_shown or _settings_open:
		controller.pause()
		return
	_pause_via_keys = false
	_open_pause(false)

func _open_pause(with_sound: bool = true) -> void:
	if _pause_open or not _can_pause():
		return
	if not deal_complete:
		_pause_pending = true
		return
	if _help_shown or _settings_open:
		return
	_pause_open = true
	_pause_pending = false
	controller.pause()
	_set_pause_duck(true)
	if with_sound:
		_play_effect("play_ui_setting")
	# Same clean-up as the settings: the level-name intro (z1500) and Ace's line must not sit over it.
	var intro := find_child("IntroOverlay", true, false)
	if intro != null:
		intro.queue_free()
	if _instruction_bubble != null and is_instance_valid(_instruction_bubble):
		_instruction_bubble.queue_free()
		_instruction_bubble = null
	if mascot != null:
		mascot.hide_bubble()
	_set_reserve_open(false, false)
	_disarm_pause_confirm()
	_build_pause_overlay()

func _close_pause() -> void:
	if not _pause_open:
		return
	_pause_open = false
	_disarm_pause_confirm()
	var overlay := get_node_or_null("PauseOverlay")
	if overlay != null:
		overlay.name = "PauseOverlayClosing"
		overlay.queue_free()
	_set_pause_duck(false)
	if controller != null and deal_complete and not _help_shown and not _settings_open:
		controller.resume()

# Audio.set_music_duck lowers only the music under the pause (never the Music bus directly).
func _set_pause_duck(on: bool) -> void:
	if on == _pause_duck_applied:
		return
	_pause_duck_applied = on
	var audio := Audio
	if audio != null and audio.has_method("set_music_duck"):
		audio.call("set_music_duck", PAUSE_DUCK_DB if on else 0.0)

# The pause panel hides while Options or Help are on top of it.
func _sync_pause_overlay() -> void:
	var overlay := get_node_or_null("PauseOverlay") as Control
	if overlay == null:
		return
	var shown := _pause_open and not _settings_open and not _help_shown
	if shown == overlay.visible:
		return
	overlay.visible = shown
	if shown and _pause_via_keys:
		var options := overlay.find_child("PauseOptionsButton", true, false) as Button
		if options != null:
			options.grab_focus()

func _pause_rows() -> Array[Button]:
	var rows: Array[Button] = []
	var overlay := get_node_or_null("PauseOverlay")
	if overlay == null:
		return rows
	for row_name in ["PauseResumeButton", "PauseRestartButton", "PauseOptionsButton", "PauseLeaveButton"]:
		var b := overlay.find_child(row_name, true, false) as Button
		if b != null:
			rows.append(b)
	return rows

func _build_pause_overlay() -> void:
	# A rebuild (language, orientation) starts with no pending confirmation.
	_pause_armed = ""
	_pause_arm_token += 1
	var old := get_node_or_null("PauseOverlay")
	if old != null:
		old.name = "PauseOverlayClosing"
		old.queue_free()
	var overlay := Control.new()
	overlay.name = "PauseOverlay"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.z_index = PAUSE_Z
	overlay.visible = not _settings_open and not _help_shown
	add_child(overlay)
	if overlay.get_parent() != self:
		# add_child failed (the tree was busy): never go on building on a node that is not in the tree.
		overlay.free()
		_build_pause_overlay.call_deferred()
		return
	# A tap on the shade is Continue, so the pause can never trap the player.
	var shade := ColorRect.new()
	shade.name = "PauseShade"
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and _pause_open and not _pause_leaving:
			_close_pause()
	)
	overlay.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	var panel := _make_settings_panel(4)
	panel.name = "PausePanel"
	center.add_child(panel)
	var col := panel.find_child("SettingsBody", true, false) as VBoxContainer
	if col == null:
		return
	var header := HBoxContainer.new()
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(header)
	var plate_height := 38.0 if _is_landscape else 46.0
	header.add_child(SettingsUi.title_plate("PauseTitle", Localizer.t("pause"), plate_height, int(round(plate_height * 0.62)), Color.WHITE, 255.0,
		SettingsUi.PAUSE_HEADER_ART, SettingsUi.PAUSE_TEXT_LEFT_SRC, SettingsUi.PAUSE_TEXT_RIGHT_SRC))
	var row_height := 32 if _is_landscape else 36
	var rows: VBoxContainer
	if _is_landscape:
		var rows_center := HBoxContainer.new()
		rows_center.alignment = BoxContainer.ALIGNMENT_CENTER
		rows_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(rows_center)
		rows = VBoxContainer.new()
		rows.name = "PauseRows"
		rows.custom_minimum_size.x = 260.0
		rows.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		rows.add_theme_constant_override("separation", 2)
		rows_center.add_child(rows)
	else:
		rows = col
	var skip := _pause_skip_action.is_valid()
	var buttons: Array[Button] = [
		_make_settings_row("PauseResumeButton", Localizer.t("resume"), _close_pause, row_height, V2_CONFIG_ROW_ART[0]),
		_make_settings_row("PauseRestartButton", _pause_row_text("restart"), _on_pause_restart, row_height, V2_CONFIG_ROW_ART[1]),
		_make_settings_row("PauseOptionsButton", Localizer.t("options"), _on_pause_options, row_height, V2_CONFIG_ROW_ART[0]),
		_make_settings_row("PauseLeaveButton", _pause_row_text("leave"), _on_pause_leave, row_height, V2_CONFIG_ROW_ART[1]),
	]
	buttons[1].set_meta("pause_key", "restart")
	buttons[3].set_meta("pause_key", "leave")
	if skip:
		buttons[1].set_meta("skip", true)
	for b in buttons:
		rows.add_child(b)
		b.focus_mode = Control.FOCUS_ALL
		# Moving to another row drops a pending confirmation.
		b.focus_entered.connect(_on_pause_row_focus.bind(b))
	KeyFocus.chain(buttons, true)
	SettingsUi.unify_fonts(rows)
	for b in buttons:
		b.set_meta("unified_font_size", b.get_theme_font_size("font_size"))
	var corner_close := _make_v2_action_icon(
		"PauseCornerClose", V2_CLOSE_ART, Localizer.t("resume"),
		_close_pause, Vector2(280.0, 78.0), true)
	corner_close.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	corner_close.offset_left = -280.0
	corner_close.offset_top = 0.0
	corner_close.offset_right = 0.0
	corner_close.offset_bottom = 78.0
	corner_close.focus_mode = Control.FOCUS_NONE
	_align_action_face_right(corner_close)
	panel.add_child(corner_close)
	_connect_settings_clicks(overlay)
	if overlay.visible and _pause_via_keys:
		buttons[0].grab_focus()
	elif get_viewport() != null:
		# Nothing behind the shade (a HUD icon) keeps the keyboard focus.
		var focus_owner := get_viewport().gui_get_focus_owner()
		if focus_owner != null and not overlay.is_ancestor_of(focus_owner):
			focus_owner.release_focus()

func _pause_row_text(key: String) -> String:
	if key == "restart":
		if _pause_skip_action.is_valid():
			return Localizer.t("tut_skip")
		return Localizer.t("restart_confirm") if _pause_armed == "restart" else Localizer.t("restart")
	return Localizer.t("leave_confirm") if _pause_armed == "leave" else Localizer.t("leave_level")

func _refresh_pause_row(key: String) -> void:
	var name_by_key := {"restart": "PauseRestartButton", "leave": "PauseLeaveButton"}
	var overlay := get_node_or_null("PauseOverlay")
	if overlay == null or not name_by_key.has(key):
		return
	var b := overlay.find_child(str(name_by_key[key]), true, false) as Button
	if b == null:
		return
	b.text = _pause_row_text(key)
	b.tooltip_text = b.text
	var row_height := 32 if _is_landscape else 36
	if SettingsUi.texture(SettingsUi.OPTION_ART) != null:
		var base_size := 16 if row_height >= 36 else 14
		# Only the armed row refits (a longer "tap again" line must not shrink the other rows).
		var unified := int(b.get_meta("unified_font_size", base_size))
		SettingsUi.fit_text(b, SettingsUi.Kind.VARIANT, row_height, unified, 260.0)

func _arm_pause_confirm(key: String) -> void:
	var previous := _pause_armed
	_pause_armed = key
	_pause_arm_token += 1
	if previous != "" and previous != key:
		_refresh_pause_row(previous)
	_refresh_pause_row(key)
	var token := _pause_arm_token
	get_tree().create_timer(PAUSE_CONFIRM_SECONDS, true).timeout.connect(func():
		if is_instance_valid(self) and token == _pause_arm_token:
			_disarm_pause_confirm())

func _disarm_pause_confirm() -> void:
	if _pause_armed == "":
		return
	var previous := _pause_armed
	_pause_armed = ""
	_pause_arm_token += 1
	_refresh_pause_row(previous)

func _on_pause_row_focus(row: Button) -> void:
	if _pause_armed != "" and str(row.get_meta("pause_key", "")) != _pause_armed:
		_disarm_pause_confirm()

func _on_pause_restart() -> void:
	if not _pause_open or _pause_leaving:
		return
	if _pause_skip_action.is_valid():
		_leave_pause_scene(func(): _pause_skip_action.call(false))
		return
	if _pause_armed != "restart":
		_arm_pause_confirm("restart")
		return
	_leave_pause_scene(func():
		if _endless != null:
			# A new run: the one in progress is recorded first.
			if not _endless.is_over:
				_finish_endless_run()
			Game.start_endless(false)
		else:
			# A restart mid-attempt counts as an attempt (the "first try" bonus).
			if _tutorial == null and not _ended:
				Game.progress.record_failed_attempt(Game.current_level_id)
				Game.save_progress()
			Game.restart_level())

func _on_pause_leave() -> void:
	if not _pause_open or _pause_leaving:
		return
	if _pause_skip_action.is_valid():
		_leave_pause_scene(func(): _pause_skip_action.call(true))
		return
	if _pause_armed != "leave":
		_arm_pause_confirm("leave")
		return
	_leave_pause_scene(func():
		if _endless != null and not _endless.is_over:
			_finish_endless_run()
		Game.go_to_map())

# One scene change per pause: a double tap or Enter after the click never starts a second one.
func _leave_pause_scene(action: Callable) -> void:
	if _pause_leaving:
		return
	_pause_leaving = true
	_disarm_pause_confirm()
	_set_pause_duck(false)
	action.call()

func _on_pause_options() -> void:
	if not _pause_open or _pause_leaving:
		return
	_disarm_pause_confirm()
	_on_settings()

# Keys while the pause is up: the first arrow / Tab lands on Continue (nothing behind the shade
# takes the focus), Enter with nothing focused is Continue. A focused row handles Enter itself.
func _handle_pause_input(event: InputEvent) -> bool:
	if _help_shown or _settings_open:
		return false
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		_pause_via_keys = false
		return false
	if event is InputEventMouse:
		return false
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return false
	var rows := _pause_rows()
	if rows.is_empty():
		return false
	var focused := get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	if focused is Button and rows.has(focused):
		_pause_via_keys = true
		return false
	if KeyFocus.is_nav(event):
		_pause_via_keys = true
		rows[0].grab_focus()
		return true
	if event.is_action_pressed("ui_accept"):
		_pause_via_keys = true
		rows[0].pressed.emit()
		return true
	return false

# The run so far counts if the app is killed in the background (the run itself goes on).
func _checkpoint_endless_best() -> void:
	if _endless == null or _endless.is_over:
		return
	if Game.progress != null and Game.progress.record_endless_result(_endless.score, _endless.rounds_cleared):
		Game.save_progress()

# --- End screens: keyboard, gamepad and one action per screen (W1.4) -------------------------------
# The plates of the result screen, in order: the first is the default (Enter with nothing focused
# presses it, the arrows start on it) and the last is "Quit" (Esc / B press it).
var _end_buttons: Array[Button] = []
var _end_action_taken := false

# "Quit" from a result screen goes to the world map; an Endless run is recorded first.
func _on_end_quit() -> void:
	if _endless != null and not _endless.is_over:
		_finish_endless_run()
	Game.go_to_map()

func _arm_end_buttons(buttons: Array, vertical: bool = true) -> void:
	_end_buttons.clear()
	_end_action_taken = false
	for b in buttons:
		var btn := b as Button
		if btn == null or not is_instance_valid(btn):
			continue
		KeyFocus.make_focusable(btn)
		# A second tap, a double click or Enter right after a click must not start a second scene change.
		for connection in btn.pressed.get_connections():
			var action: Callable = connection["callable"]
			btn.pressed.disconnect(action)
			btn.pressed.connect(_run_end_action.bind(action))
		_end_buttons.append(btn)
	KeyFocus.chain(_end_buttons, vertical)

func _run_end_action(action: Callable) -> void:
	if _end_action_taken:
		return
	_end_action_taken = true
	action.call()

# Keys on a result screen with nothing focused yet. A focused plate handles Enter itself (BaseButton).
func _handle_end_input(event: InputEvent) -> bool:
	if _end_buttons.is_empty() or find_child("HeroCardReveal", true, false) != null:
		return false
	var live: Array[Button] = []
	for b in _end_buttons:
		if is_instance_valid(b) and b.is_visible_in_tree():
			live.append(b)
	if live.is_empty():
		return false
	if event.is_action_pressed("ui_cancel"):
		live[live.size() - 1].pressed.emit()
		return true
	var focused := get_viewport().gui_get_focus_owner()
	if focused is Button and live.has(focused):
		return false
	if event.is_action_pressed("ui_accept"):
		live[0].pressed.emit()
		return true
	if KeyFocus.is_nav(event):
		live[0].grab_focus()
		return true
	return false

# Ends the run in memory, then writes the best score to disk. Idempotent.
func _finish_endless_run() -> Dictionary:
	var result := _endless.end_run(Game.progress)
	Game.save_progress()
	return result

func _record_endless_match(card_count: int, combo_level: int = 1) -> void:
	if _endless == null or card_count <= 0:
		return
	var points := _endless.record_match(card_count, ComboTracker.multiplier_for(combo_level))
	_refresh_score()
	_pop_score(points)

func _score_text() -> String:
	return "✦ %d" % _endless.score

func _refresh_score() -> void:
	if score_label != null and _endless != null:
		score_label.text = _score_text()
	if _score_value_label != null and _endless != null:
		_score_value_label.text = str(_endless.score)

# W4.4: the "COMBO xN" plate (from x2), over the matched trio, popping up and fading. One at a time.
func _show_combo_popup(level: int, rects: Array) -> void:
	if level < 2 or rects.is_empty():
		return
	var texture := UiHelpers.hires_texture(COMBO_PLATE_ART)
	if texture == null:
		return
	if is_instance_valid(_combo_popup):
		# Leaves the tree at once, so the new plate keeps the "ComboPopup" name and never stacks.
		_combo_popup.get_parent().remove_child(_combo_popup)
		_combo_popup.queue_free()
	var area: Rect2 = rects[0]
	for rect: Rect2 in rects:
		area = area.merge(rect)
	var view := get_viewport_rect().size
	var width := COMBO_PLATE_WIDTH_LANDSCAPE if view.x >= view.y else COMBO_PLATE_WIDTH_PORTRAIT
	var plate_size := Vector2(width, width * texture.get_size().y / texture.get_size().x)
	var plate := TextureRect.new()
	plate.texture = texture
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.stretch_mode = TextureRect.STRETCH_SCALE
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	plate.name = "ComboPopup"
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.size = plate_size
	plate.pivot_offset = plate_size / 2.0
	plate.z_index = 2100  # over the match bursts (FxLayer is 2000)
	# The label sits in the dark stone centre of the plate and shrinks until it fits.
	var label := Label.new()
	label.name = "ComboText"
	label.text = Localizer.t("combo_popup") % mini(level, ComboTracker.MAX_MULTIPLIER)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", GOLD)
	label.add_theme_color_override("font_outline_color", Color(0.16, 0.10, 0.08))
	label.add_theme_constant_override("outline_size", 2)
	var text_rect := Rect2(plate_size * COMBO_PLATE_TEXT_RECT.position, plate_size * COMBO_PLATE_TEXT_RECT.size)
	UiTypography.fit_label(label, text_rect, UiTypography.Role.HUD_LABEL,
		UiTypography.role_preferred(UiTypography.Role.HUD_LABEL), UiTypography.role_floor(UiTypography.Role.HUD_LABEL))
	plate.add_child(label)
	add_child(plate)
	_combo_popup = plate
	# Centred on the trio, kept inside the screen.
	var top_left := area.get_center() - plate_size / 2.0
	top_left.x = clampf(top_left.x, 2.0, maxf(2.0, view.x - plate_size.x - 2.0))
	top_left.y = clampf(top_left.y, 2.0, maxf(2.0, view.y - plate_size.y - 2.0))
	plate.global_position = top_left
	plate.scale = Vector2.ONE * 0.7
	var tween := plate.create_tween()
	tween.tween_property(plate, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(plate, "global_position:y", top_left.y - 16.0, COMBO_POPUP_SECONDS)
	tween.parallel().tween_property(plate, "modulate:a", 0.0, COMBO_POPUP_SECONDS * 0.4).set_delay(COMBO_POPUP_SECONDS * 0.6)
	tween.tween_callback(plate.queue_free)

# Small "+30" that floats up from the score pill and fades.
func _pop_score(points: int) -> void:
	if score_label == null or points <= 0:
		return
	var pop := Label.new()
	pop.text = "+%d" % points
	pop.add_theme_font_size_override("font_size", 14)
	pop.add_theme_color_override("font_color", GOLD)
	pop.add_theme_color_override("font_outline_color", Color(0.16, 0.10, 0.08))
	pop.add_theme_constant_override("outline_size", 4)
	pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pop.z_index = 1900
	add_child(pop)
	var rect := score_label.get_global_rect()
	pop.global_position = Vector2(rect.end.x - 34.0, rect.end.y + 2.0)
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(pop, "global_position:y", pop.global_position.y + 14.0, 0.7)
	t.tween_property(pop, "modulate:a", 0.0, 0.7).set_delay(0.25)
	t.chain().tween_callback(pop.queue_free)

func _make_end_button(text: String, callback: Callable) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(108, 40)
	btn.pressed.connect(callback)
	return btn

# End-panel action plate from the v2 kit. The art carries the label; the fallback text
# button is only used when the PNG is unavailable.
func _make_end_art_button(kind: String, label_key: String, callback: Callable) -> Button:
	var locale := "pt" if Localizer.current == "pt" else "en"
	var art := ""
	match kind:
		"continue":
			art = str(END_CONTINUE_ART[locale])
		"new_game":
			art = str(END_NEW_GAME_ART[locale])
		"exit":
			art = str(END_EXIT_ART[locale])
	var texture := UiHelpers.hires_texture(V2_KIT_DIR + art) if not art.is_empty() else null
	if texture == null:
		return _make_end_button(Localizer.t(label_key), callback)
	var aspect := float(texture.get_width()) / float(maxi(1, texture.get_height()))
	var btn := _make_face_button("End" + kind.capitalize(), texture, Vector2(104, 104.0 / aspect), Localizer.t(label_key), callback)
	btn.set_meta("source_path", V2_KIT_DIR + art)
	btn.set_meta("locale", locale)
	return btn

# A flat button with a painted face (no text). The face is centred in the hit box, so a
# taller plate such as the PT retry banner never distorts; hover brightens and press dips it.
func _make_face_button(node_name: String, texture: Texture2D, size: Vector2, label: String, callback: Callable, nine_slice: bool = false) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.custom_minimum_size = size
	btn.size = size
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.tooltip_text = label
	btn.set_meta("label", label)
	var icon_side := minf(size.x, size.y)
	var icon_rect := Rect2(Vector2((size.x - icon_side) * 0.5, 0.0), Vector2.ONE * icon_side)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	btn.pressed.connect(callback)
	var shadow_rect := Rect2(Vector2(2, 3), size)
	if nine_slice:
		shadow_rect = Rect2(icon_rect.position + Vector2(2.0, 3.0), icon_rect.size)
	var shadow := _make_drop_shadow(texture, shadow_rect, 1.8, 0.45)
	if shadow != null:
		shadow.name = "Shadow"
		shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		btn.add_child(shadow)
	var face: Control = UiHelpers.oversampled_badge(texture, icon_rect.size) if nine_slice else TextureRect.new()
	face.name = "Face"
	if face is TextureRect:
		(face as TextureRect).texture = texture
		(face as TextureRect).expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		(face as TextureRect).stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if nine_slice:
		face.position = icon_rect.position
	else:
		_place(face, Rect2(Vector2.ZERO, size))
	btn.add_child(face)
	btn.button_down.connect(func(): face.position.y = 1.0)
	btn.button_up.connect(func(): face.position.y = 0.0)
	btn.mouse_entered.connect(func(): face.modulate = Color(1.12, 1.12, 1.12))
	btn.mouse_exited.connect(func(): face.modulate = Color.WHITE)
	return btn

# The earned plaque pops in with a little overshoot.
func _reveal_plaque(plaque: Control) -> void:
	await get_tree().process_frame
	if not is_instance_valid(plaque):
		return
	var t := plaque.create_tween()
	t.set_parallel(true)
	t.tween_property(plaque, "modulate", Color.WHITE, 0.2)
	t.tween_property(plaque, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# The level-name plaque of the intro: title_plaque_empty (Collection pack, native aspect) centred on the
# screen with the localized name on it. A Control so the pop-in tween scales plaque and text together.
func _make_intro_plaque(text: String, view: Vector2) -> Control:
	var plaque_w := minf(view.x * 0.62, 320.0)
	var plaque_h := plaque_w / HelpPanel.PLAQUE_ASPECT
	var holder := Control.new()
	holder.name = "IntroPlaque"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size = Vector2(plaque_w, plaque_h)
	holder.position = (view - holder.size) * 0.5
	holder.pivot_offset = holder.size * 0.5
	var art := TextureRect.new()
	art.name = "PlaqueArt"
	art.texture = UiHelpers.hires_texture(HelpPanel.PLAQUE_ART)
	art.set_meta("source_path", HelpPanel.PLAQUE_ART)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.size = holder.size
	holder.add_child(art)
	var label := Label.new()
	label.name = "IntroText"
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", GOLD)
	UiHelpers.add_text_shadow(label)
	# Below the plaque's gem, as the Collection's name label; the type shrinks to fit the stone.
	label.position = Vector2(holder.size.x * 0.2, holder.size.y * 0.16)
	label.size = Vector2(holder.size.x * 0.6, holder.size.y * 0.72)
	var font_size := int(minf(34.0, holder.size.y * 0.5))
	var face := label.get_theme_font("font")
	while face != null and font_size > 10 and face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > label.size.x:
		font_size -= 1
	label.add_theme_font_size_override("font_size", font_size)
	holder.add_child(label)
	return holder

func _play_intro() -> void:
	_play_effect("play_level_start")
	_prepare_mechanic_tutorial_queue()
	var overlay := Control.new()
	overlay.name = "IntroOverlay"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.z_index = 1500
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)

	# The level name rides on the Fantasy Collection pack's title_plaque_empty (the same pattern as the Help and
	# the Collection detail); no code-drawn glyph. The plaque pops in and fades with its text.
	var intro_text: String
	if _endless != null:
		intro_text = Localizer.t("round_title") % _endless.current_round
	elif _tutorial != null:
		intro_text = Localizer.t("tut_title")
	else:
		intro_text = "%s %s" % [Localizer.t("level"), controller.level_id]
	var title := _make_intro_plaque(intro_text, get_viewport_rect().size)
	title.modulate = Color(1, 1, 1, 0)
	title.scale = Vector2(0.7, 0.7)
	overlay.add_child(title)

	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(title, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(title, "modulate", Color.WHITE, 0.25)
	await get_tree().create_timer(0.7).timeout
	# A rebuild (settings change) during the intro frees the overlay with everything else.
	if not is_instance_valid(overlay) or not is_instance_valid(title):
		if not mechanic_tutorials_pending.is_empty():
			_run_mechanic_tutorial_queue()
		else:
			_intro_speech()
		return
	var fade := create_tween()
	fade.tween_property(title, "modulate:a", 0.0, 0.2)
	await fade.finished
	if is_instance_valid(overlay):
		overlay.queue_free()
	if not mechanic_tutorials_pending.is_empty():
		# First-time mechanic tutorials take priority over the normal opening hero speech.
		await _run_mechanic_tutorial_queue()
		return
	_intro_speech()
	# After the how-to line, the hero says one neutral intro line (hero_intro_*).
	# Skip it if a match/warning bubble is already showing or the level ended.
	await get_tree().create_timer(INSTRUCTION_SECONDS + 0.25).timeout
	if _ended or not is_inside_tree() or mascot == null or not is_instance_valid(mascot) or _tutorial != null:
		return
	# bubble_active() also covers a bubble that is still waiting to be placed (alpha 0 for a few frames).
	if not mascot.bubble_active():
		mascot.say("intro")

# W3.6: a Level that cannot be prepared never shows the raw error to the player. The raw text goes to
# the log; the screen says it in plain words and offers "Try again" and a way out (back to the map,
# or the menu during the tutorial). The Android back does the same as the way-out button.
func _show_error(raw_message: String) -> void:
	push_warning("Level could not be prepared: %s" % raw_message)
	# Nothing is playing: the clock and the star plaque would only show a stuck 00:00 and 3 stars.
	for hud_name in ["ClockPill", "ClockShadow", "StarsPill"]:
		var hud_part := find_child(hud_name, true, false)
		if hud_part != null:
			hud_part.visible = false
	if stars_row != null and is_instance_valid(stars_row):
		stars_row.visible = false
	var holder := CenterContainer.new()
	holder.name = "BoardErrorPanel"
	holder.z_index = 100
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(260, 0)
	box.add_theme_constant_override("separation", 12)
	var label := Label.new()
	label.name = "BoardErrorText"
	label.text = Localizer.t("board_error")
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(260, 0)
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", TEXT_PRIMARY)
	label.add_theme_color_override("font_outline_color", Color(0.16, 0.10, 0.08))
	label.add_theme_constant_override("outline_size", 4)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)
	box.add_child(_make_settings_row("BoardErrorRetry", Localizer.t("retry"), _on_board_error_retry, 40, V2_CONFIG_ROW_ART[0]))
	box.add_child(_make_settings_row("BoardErrorLeave", Localizer.t("back"), _on_board_error_leave, 40, V2_CONFIG_ROW_ART[1]))
	holder.add_child(box)
	add_child(holder)
	# Centered in the board window (the frame), not the whole screen, so it sits inside the picture.
	if board_container != null and is_instance_valid(board_container) and board_container.size.x > 0.0:
		holder.set_anchors_preset(Control.PRESET_TOP_LEFT)
		holder.global_position = board_container.global_position
		holder.size = board_container.size

func _on_board_error_retry() -> void:
	Game.restart_level()

func _on_board_error_leave() -> void:
	if Game.tutorial_active:
		Game.go_to_menu()
	else:
		Game.go_to_map()

func _format_time(sec: float) -> String:
	var s := int(sec)
	var m := int(s / 60.0)
	var ss := s % 60
	return "%02d:%02d" % [m, ss]

# The wooden plaque with three stars (campaign HUD). Base = the state kept so far; the overlay
# is the next-lower state, faded in as the star at stake turns to stone.
func _build_stars_plaque(hud: Control) -> void:
	var rect := _rect("plaque")
	stars_row = Control.new()
	stars_row.name = "StarsPill"
	stars_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(stars_row, rect)
	stars_row.pivot_offset = rect.size * 0.5
	var plaque_shadow := _make_drop_shadow(
		UiHelpers.hud_texture(STARS_PATH_FORMAT % 3),
		Rect2(rect.position + Vector2(1, 1), rect.size), 3.0, 0.35)
	if plaque_shadow != null:
		hud.add_child(plaque_shadow)
	hud.add_child(stars_row)
	var full := Rect2(Vector2.ZERO, rect.size)
	stars_base = _make_art("StarsBase", UiHelpers.hud_texture(STARS_PATH_FORMAT % 3), full, true)
	stars_row.add_child(stars_base)
	stars_overlay = _make_art("StarsOverlay", UiHelpers.hud_texture(STARS_PATH_FORMAT % 2), full, true)
	stars_overlay.modulate.a = 0.0
	stars_row.add_child(stars_overlay)
	# -1 = not synced yet: the first update shows the right state with no puff.
	stars_shown = -1
	_star_overlay_index = -1
	_star_burn_state = -1

# Fraction of the current star's time window already used (0 = fresh, 1 = about to puff).
# Star 3 burns from 0 s to three_stars, star 2 from three_stars to two_stars.
func _star_burn(elapsed: float, stars: int) -> float:
	var three: float = float(controller.time_thresholds.get("three_stars", INF))
	var two: float = float(controller.time_thresholds.get("two_stars", INF))
	# Stars count whole seconds like the clock, so a star really goes one second after its
	# threshold: burn over that whole window so it is fully dark exactly when it puffs.
	var start := 0.0 if stars == 3 else three + 1.0
	var finish := (three if stars == 3 else two) + 1.0
	if is_inf(finish) or finish <= start:
		return 0.0
	return clampf((elapsed - start) / (finish - start), 0.0, 1.0)

func _update_live_stars() -> void:
	if stars_row == null or stars_base == null or not is_instance_valid(stars_base):
		return
	var elapsed := controller.timer.elapsed_seconds()
	var star_elapsed := _star_elapsed_seconds()
	var playing := controller.status == GameController.Status.PLAYING
	var stars: int = controller.stars if controller.status == GameController.Status.WON else controller.calculate_stars(elapsed)
	stars = clampi(stars, 1, 3)
	if stars_shown < 0:
		# First sync (new screen or rebuild): stars already lost are just stone, no puff.
		stars_shown = stars
		stars_base.texture = UiHelpers.hud_texture(STARS_PATH_FORMAT % stars)
	elif stars < stars_shown:
		# The star at stake passed its threshold: puff at its place, then show the lower state.
		for index in range(stars, stars_shown):
			_puff_star(index)
		stars_shown = stars
		stars_base.texture = UiHelpers.hud_texture(STARS_PATH_FORMAT % stars)
	elif stars > stars_shown:
		# A completed Hero Order gives its 10 s back (D-O1), so a star can come back: re-sync the
		# base art with no puff, and let the burn state below re-arm the overlay from scratch.
		stars_shown = stars
		stars_base.texture = UiHelpers.hud_texture(STARS_PATH_FORMAT % stars)
	var overlay_index := stars - 1 if stars > 1 else -1
	if overlay_index != _star_overlay_index:
		if overlay_index > 0:
			stars_overlay.texture = UiHelpers.hud_texture(STARS_PATH_FORMAT % overlay_index)
		_star_overlay_index = overlay_index
	var burn_state := stars if playing and stars > 1 else 0
	if burn_state != _star_burn_state:
		stars_overlay.visible = burn_state > 0
		if burn_state == 0 and absf(stars_overlay.modulate.a) > 0.005:
			stars_overlay.modulate.a = 0.0
		_star_burn_state = burn_state
	if burn_state > 0:
		var burn := _star_burn(star_elapsed, stars)
		if absf(stars_overlay.modulate.a - burn) > 0.005:
			stars_overlay.modulate.a = burn

# Global centre of star `index` (0-2) on the plaque.
func _plaque_star_center(index: int) -> Vector2:
	return stars_row.global_position + Vector2(stars_row.size.x * float(PLAQUE_STAR_X[index]), stars_row.size.y * PLAQUE_STAR_Y)

# The star that just turned to stone: the plaque pops, a small flash and puff of smoke are left
# at that star's place (overlay only).
func _puff_star(index: int) -> void:
	var center := _plaque_star_center(index)
	var pop := stars_row.create_tween()
	pop.tween_property(stars_row, "scale", Vector2(1.12, 1.12), 0.09)
	pop.tween_property(stars_row, "scale", Vector2.ONE, 0.16)
	var fx := _fx()
	var flash := UiHelpers.symbol_label("✦", 22)
	flash.size = Vector2(22, 22)
	flash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flash.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	flash.modulate = Color(1, 0.95, 0.8, 0.95)
	flash.pivot_offset = Vector2(11, 11)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.add_child(flash)
	flash.global_position = center - Vector2(11, 11)
	var burst := flash.create_tween()
	burst.set_parallel(true)
	burst.tween_property(flash, "scale", Vector2(1.7, 1.7), 0.18)
	burst.tween_property(flash, "modulate:a", 0.0, 0.18)
	burst.chain().tween_callback(flash.queue_free)
	for i in STAR_PUFF_COUNT:
		var puff := Panel.new()
		puff.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.86, 0.84, 0.80, 0.92)
		style.set_corner_radius_all(4)
		puff.add_theme_stylebox_override("panel", style)
		puff.size = Vector2(7, 7)
		puff.pivot_offset = puff.size * 0.5
		puff.global_position = center - puff.size * 0.5
		fx.add_child(puff)
		var dir := Vector2.RIGHT.rotated(TAU * float(i) / float(STAR_PUFF_COUNT) + randf_range(-0.3, 0.3))
		var drift := puff.create_tween()
		drift.set_parallel(true)
		drift.tween_property(puff, "position", puff.position + dir * randf_range(10.0, 15.0), 0.42).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		drift.tween_property(puff, "scale", Vector2.ONE * randf_range(1.6, 2.2), 0.42)
		drift.tween_property(puff, "modulate:a", 0.0, 0.42).set_ease(Tween.EASE_IN)
		# A rebuild mid-puff frees the overlay first; never touch a freed puff.
		drift.chain().tween_callback(func():
			if is_instance_valid(puff):
				puff.queue_free()
		)
