# Handoff: 3D card (frame, shadow, character tilt) — 2026-12-16

Context written by the orchestrator (Claude Code). These are verified facts; do not assume anything outside them without measuring.
For older history, use ai-memory (memory_query) on this project, but if it disagrees with this file, THIS file wins.

## Project
- Godot 4.7, renderer `gl_compatibility`, project at `E:\Cartitas`, branch `feat/card-3d-layers` (nothing committed in this work yet).
- Godot: `E:\Cartitas\Godot\Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tests/<file>.gd`
- Full spec: `docs/spec-card-3d-layers.md` (API, layers, decision log).

## How the 3D card is built (already approved, do not break it)
- `scripts/ui/cards/card_3d.gd` (class `Card3D`), `card_render_3d.gd` (autoload `CardRender3D`: SubViewport pool, camera, light), `card_live_view.gd`, `card_3d_fx.gdshader` (holo/juice), `card_3d_frame.gdshader` (frame), `scenes/cards/card_3d.tscn`.
- Assets: `assets/cards/3d/card_3d.glb` (low-poly frame mesh, ~15.5k tris, card faces +Z), `card_3d_info.json`, `frame_lit.png` (frame color WITH the approved lighting already baked, 2048, glb UV), `frame_normal.png`, `frame_orm.png` (G=rough, B=metal), `frame_albedo.png` (old, near-black albedo: do not use as the base color).
- Layers per face: `assets/cards/layers/card_<face>_bg.png` (paper, enlarged, with the character shadow baked in) and `card_<face>_char.png`. Approved flattened art: `assets/cards/card_<face>.png` (1914x1914). Approved frame alone: `E:\Cartitas\art_src\3d\split\moldura_3d.png` (1914, RGBA).
- Geometry (1 px of the art = 1 mm = 0.001 m; card half 0.957): paper at z −0.040 (behind the frame, receives its shadow); frame z −0.028..0.226; CharBack and CharFront at the SAME z (CharFront z, perspective-compensated), order set by render_priority: paper −2, CharBack −1 (no depth test), frame 0 (transparent pass, depth_draw_always, alpha 1), CharFront 1 (no depth test). This removed the seam and the paper strip under the legs: APPROVED.
- Camera FOV 30, distance 3.6716, linear tonemap, transparent background, 512 px views. Hover tilt up to 14° on x/y.
- Approved and must keep working: paper behind the frame with no leaks at maximum tilt (4 quadrants), holo only in the Clearing Zone (reset on acquire/release; test in `tests/test_card_render_3d_alpha.gd`), real 3D flip in Memory, character distance and shadow.

## Open problem 1 — frame too dark (where Granito failed)
- Target: at rest, frame luminance within ±5% of the approved art, in the BARS and the CORNERS, for cat, rhino and back.
- Official measurer (same as the orchestrator's): `python docs/qa/card-3d/measure_frame.py <round_dir>`. It reads `rest_{cat,rhino,back}_flat_vs_3d.png` (512x512 pairs: left half flat, right half 3D) and compares ONLY opaque frame pixels outside the character. Prints PASS/FAIL.
- Measured history: round3b bars −21% corners −55%; round4 (scale 0.9) bars −14% corners +10%; round4b (scale 0.763) bars −20% corners +3%. The error is the SAME across the three faces: per-face calibration is forbidden (the frame is identical on every card).
- Proven fact: in Blender, the game mesh (`art_src/3d/game3d/card_frame_low.blend`, UV `UVMap`) with `frame_lit` as pure emission, from the approved front camera, comes out bars +8% and corners +20% against `moldura_3d.png` (image `docs/qa/card-3d/frame_lit_vs_approved.png`). So the texture and the UV are right; it is the Godot path that darkens the BARS relative to the corners (~16% extra).
- Granito tried: `source_color` on the sampler, textureLod 0, import without VRAM/mipmap, camera; none got PASS. Current state: `FRAME_COLOR_SCALE = 0.84`, the shader has relative light_factor (clamp 0.85..1.15) and specular.
- Hypotheses not yet ruled out with a test: (a) light_factor/specular differ between bars and corners at rest (dot with a tangent-space normal against a world-space light; bar UV islands rotated); (b) the holo `next_pass` (`_frame_fx`) or another pass blending over the bars; (c) the frame's shadows_only copy (`_frame_shadow`) or the paper drawing over the bars; (d) a difference in what the flat art includes on the bars (the flattened card = bg + char + frame + char front; check whether in the flat the bars receive anything extra); (e) MSAA/filtering on the thin edges. Do a frame-only render (`frame_only_rest.png`, 512, transparent) and compare it directly with `moldura_3d.png` scaled down, isolating each pass.

## Open problem 2 — frame shadow on the paper too sharp (user request)
- The user: the frame shadow on the paper is too sharp and sometimes looks like an artifact; it needs a gradient/softening.
- Today it is a real-time shadow (directional light, `shadow_blur 1.5`, `_frame_shadow` mesh shadows_only). In gl_compatibility the edge comes out hard and steps on tilt.
- Approved direction: replace it with a SOFT shadow drawn on the paper (blurred mask of the frame's inner outline, ~40 to 70 px at art scale, stronger next to the frame), shifted slightly with the tilt (parallax), no live shadow map. Same color as the paper where there is no shadow.

## Open problem 3 — character tilt (comparison only, the user picks)
- The user wants to see the character tilted toward the viewer (pivot on the bottom bar edge, head forward) to give depth. Recommendation: 12° (safe range 10 to 15°). Deliver a COMPARISON at 8°, 12° and 16°: at rest and at the 4 maximum tilts, side by side, plus a 1920x1080 sheet. At rest it must look identical to the approved art (compensate 1/cos and perspective). Do not change the game's default until the user chooses.

## Team rules
- Edit only with your edit tools; no Python or shell rewrites of project files (`level_screen.gd` was already truncated that way).
- No git, no APK/adb, no full battery (`tools/run_battery.sh`) until the orchestrator approves.
- Captures for review at 512 per card and screens at 1920x1080 / 1080x1920. Deliver in `docs/qa/card-3d/<round>/`.
- Do not touch what is approved (layers, order, holo, flip, HUD, music).
- Answer briefly, no double quotes, and stop at the end of each stage for review.
