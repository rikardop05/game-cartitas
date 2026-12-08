# Hero Cards art

Final art goes here; no placeholder PNGs are committed (the code falls back to the hero portrait).

- `card_<id>.png` — one 2:3 illustration per Level (suggested 768x1152), `<id>` is `hero_card.id` from `levels/level_N.json` (e.g. `card_l01_cat.png`). L15 is the final scene (`card_l15_finale.png`).
- `hero_card_frame.png` — card frame (transparent centre).
- `hero_card_back.png` — card back, also used for locked slots without art.
- `hero_card_new_badge.png` — "New" seal.

Dropping a file here is enough: `HeroCardArt` (`scripts/ui/hero_card_art.gd`) picks it up with no code change. See `docs/ART-GUIDE-EN.md` (Hero Cards).
