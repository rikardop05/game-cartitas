# Levels 16–30 + Memory: implementation decision log

Orchestrator decisions taken during implementation (branch `feat/levels-16-30`), for the user's review.

| Date | Id | Decision | Why |
|---|---|---|---|
| 2026-12-14 | I-1 | Accepted the open spec proposals: D-P2 (`final_art_2` at 30 medals), D-A1 (Bufão Camaleão), D-A2 (one background per block); D-M3 is out of this round. | User answer before start. |
| 2026-12-14 | I-2 | No map page 2: `world_map.png` already paints nodes 1–30 and `level_select_map.gd` already places 30 nodes (16–30 shown as "coming soon"). F2 unlocks 16–30 on the current map; `world_map_2.png` is dropped from §6.6. | The asset and code the spec assumed missing already exist. |
| 2026-12-14 | I-4 | Joker count rule corrected: counting board + Support Decks, every type has `count mod 3` in {0, 2}; with P = types at 2, `J - P` must be 0 or 3. | The spec's "sum of mod 3 = jokers" is wrong: a Joker completing a pair leaves its type at 3n-1 (mod 3 = 2). |
| 2026-12-14 | I-5 | Memory: when the only unmatched cards left are Jokers, they close automatically (no points, no peek). | Otherwise table 5 can end with a lone Joker and never finish. |
| 2026-12-14 | I-6 | Stone locks: Undo does not give back closed trios, so a stone counter never goes back up. Orders: the −10 s is applied as a bonus inside the star calculation (elapsed − 10 × completed, floor 0); no save or inventory change. | Spec §1.3 says Undo doesn't undo board events; D-O1. |
| 2026-12-14 | I-7 | Victory "Continue" to the next Level now goes through the loading screen (user request). Endless "next round", Endless "play again" and the tutorial hand-off still skip it. | User report: next Level showed without assets for a few seconds. |
| 2026-12-14 | I-8 | Hero Orders: only card moves (board card, Support Deck, return from Reserve) count toward `within`; powers (Undo, Hold, Refresh) don't. `any_hero` = the 11 hero Card Types (`CardTypeRegistry.HERO_TYPES`; leaf, heart, gem and the Joker are not heroes). | Using Undo shouldn't make an order fail faster. |
| 2026-12-14 | I-9 | A card re-veiled by a gust becomes blind (still free and selectable, reveals in the Clearing Zone, comes back revealed on Undo). Gusts never leave two blind cards of the same type free at once. | Same fairness as the blind veil; one rule for both. |
| 2026-12-14 | I-10 | Art ordered in spec §6 but not delivered yet keeps literal paths in code and is listed in `PENDING_ART` in `tests/test_asset_references.gd`; the code draws a fallback until F7. A test fails once a listed file exists, so the list gets cleaned. | Building paths by concatenation hid them from the asset audit. |
| 2026-12-15 | T-1 | Typography: SettingsGlyphs (the painted game font) is used on every plate, button, title, chip and HUD number. Running dark text on light parchment (hero balloon, card lore, help) uses one readable support font embedded in the project, with the same size, margin and centering rules. | User decision. |
| 2026-12-15 | I-12 | Level 30 combines every mechanic family but its lock is vine only (no stone): with stone the default seed did not pass the solvability check. Stone stays covered by L23, L24, L25, L29. | Basalto F6a report; accepted. |
| 2026-12-15 | I-13 | Memory landscape: the hero balloon uses the same top-left band as the Level and may briefly cover the table badge and score while it speaks; it never covers cards. Accepted as is. | Ametista report; accepted. |
| 2026-12-15 | I-14 | Star times for L16-30 use the repo method (1.5 s/card for 3 stars, 2.6 s/card for 2 stars, rounded to 5 s), checked by solver simulation; Levels with orders add +10 s per order to both limits. | Basalto F6a. |
| 2026-12-14 | I-11 | Memory hero: same size and anchor as the Level screen hero, portrait and landscape; the card grid fits the remaining space. Replaces spec §5.3 (smaller than in the campaign). | User request. |
| 2026-12-14 | I-3 | Scope of this round: F1–F6 with placeholder art; F7 (final assets, Note9 QA) later. | User answer before start. |
