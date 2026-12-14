# Levels 16–30 + Memory: implementation decision log

Orchestrator decisions taken during implementation (branch `feat/levels-16-30`), for the user's review.

| Date | Id | Decision | Why |
|---|---|---|---|
| 2026-12-14 | I-1 | Accepted the open spec proposals: D-P2 (`final_art_2` at 30 medals), D-A1 (Bufão Camaleão), D-A2 (one background per block); D-M3 is out of this round. | User answer before start. |
| 2026-12-14 | I-2 | No map page 2: `world_map.png` already paints nodes 1–30 and `level_select_map.gd` already places 30 nodes (16–30 shown as "coming soon"). F2 unlocks 16–30 on the current map; `world_map_2.png` is dropped from §6.6. | The asset and code the spec assumed missing already exist. |
| 2026-12-14 | I-3 | Scope of this round: F1–F6 with placeholder art; F7 (final assets, Note9 QA) later. | User answer before start. |
