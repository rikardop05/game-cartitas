# Levels 16–30 and Memory mode: status for the next agent

Branch `feat/levels-16-30`. Spec: `docs/spec-levels-16-30-memory.md`. Decisions: `docs/handoff/levels-16-30-decisions-log.md` (read it first; I-* and T-* rows override the spec).

## Done (F1–F6, placeholder art)

| Stage | What | Commits |
|---|---|---|
| F1 | Map shows 30 Levels, Endless unlock at 15, loading screen on Continue | abfebd5, 983dea5, 09cb2f0, ed743aa |
| F2–F3 | `LevelMechanics`, veil (buried, blind), Joker; UI for veil and Joker | 2534130 … a06af68 |
| F4 | Locks (vine, stone), Hero Orders; UI | f35b3d4, b1b85bc, a0c2fdc |
| F5 | Gust and invasion; UI, counter in the HUD row | a7366fd, 6b6ff38 |
| Memory | `MemoryGame`, 5 tables, map chip, hero same size as the Level hero | ef0c020, c6f444c |
| F6 | Level 16–30 JSONs, rewards, final art 2 at 30 medals, Collection pages, texts, first-time mechanic tutorials | 213ba84, d937f13, 86ef5a9, c6f444c |

Battery: `bash tools/run_battery.sh` — all 70 checks passed at c6f444c.

## Open

- F7 (final art for the PENDING_ART list in `tests/test_asset_references.gd`, Note9 QA) is out of this round.
- Typography pass in progress by Quartzo (`docs/qa/typography/AUDIT.md`, decision T-1). Quartzo owns `scripts/ui/*` text code, `scripts/ui/ui_typography.gd` and `assets/ui/settings/font/` until it hands them back.

## Team rules

Edit only with your own edit/write tools (no Python/sed/PowerShell rewrites). No git commit, push, reset, checkout, stash, restore or clean. No APK export or adb install. Add tests and run the battery. Report with `maestri ask "Claude Code" "..."`, short, without double quotes.
