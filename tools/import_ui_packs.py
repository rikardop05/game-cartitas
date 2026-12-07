"""Imports the Collection and Settings UI packs (one resolution per asset, alpha cleaned) and turns
the Settings glyph atlas into a Godot bitmap font (BMFont text .fnt + packed page).

Usage: python tools/import_ui_packs.py <collection_ui_dir> <settings_ui_assets_godot_dir> [preview_dir]

Downloaded packs are data only: nothing from them is executed (their scripts_GlyphText.gd is not
used; the font is built from font/settings_glyph_atlas.png + font/characters.json).

Resolution: 1 logical px = 4 physical px on the reference phone (Note9), as in the v2 kit, so each
asset takes the pack resolution closest to >= 4x its on-screen size:
- card frames (slots 63-97 logical px wide -> 252-390 px): @2x (384 wide).
- back/close buttons (44 px touch targets -> 176 px): @2x (234-256).
- detail popup, description board, title plaque (most of the screen width): @2x.
- level_tile_locked, stars, and the whole Settings pack: only one resolution exists.

Alpha clean-up (the packs were keyed from a board; checked on dark, light and magenta):
- invisible leftovers (components apart from the art with alpha <= 8, the cut tails of the soft
  shadow along the canvas edges) are zeroed;
- the key also ate light highlights INSIDE the art (padlock shackle rim, sparkle cores, the bevel
  of button_back, the gold divider lines on the popup/board): semi-transparent pixels enclosed by
  the art, at least EDGE_KEEP px from the canvas edge, are flattened over the nearest opaque colour
  (alpha 255), so the screen behind no longer shows through;
- description_board: an olive block of the source board behind the top-corner leaves is keyed out
  (non-leaf, olive, above the frame's top outline).
"""
import json
import os
import shutil
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

COLLECTION = {
    "card_frame_standard": "cards/card_frame_standard@2x.png",
    "card_frame_selected": "cards/card_frame_selected@2x.png",
    "card_frame_locked": "cards/card_frame_locked@2x.png",
    "level_tile_locked": "cards/level_tile_locked.png",
    "detail_popup_frame": "popup/detail_popup_frame@2x.png",
    "description_board": "popup/description_board@2x.png",
    "title_plaque_empty": "popup/title_plaque_empty@2x.png",
    "button_close_icon_red": "buttons/button_close_icon_red@2x.png",
    "button_close_icon_bronze": "buttons/button_close_icon_bronze@2x.png",
    "button_back": "buttons/button_back@2x.png",
    "star_filled": "decor/star_filled.png",
    "star_outline": "decor/star_outline.png",
}
SETTINGS = {name: "buttons/%s.png" % name for name in (
    "settings_header", "option_normal", "option_highlight", "option_variant_2", "reset_progress",
    "minus", "plus", "slider_track", "slider_knob")}
SETTINGS.update({name: "icons/%s.png" % name for name in ("gear_medallion", "music_on", "music_off")})

LEFTOVER_MAX_ALPHA = 8
EDGE_KEEP = 24          # interior holes closer than this to the canvas edge are left alone
FONT_SCALE = 0.5
FONT_PAD = 2            # clear px around each packed glyph (linear filtering)
FONT_PAGE_W = 1024
# The source atlas draws g j p q y in the same box as the capitals (p reads as P, g as G). They are
# dropped by DESCENDER_DROP source px (of the 160 cell) so the top of the bowl meets the top of
# 'o' (y 31-33) and the tail hangs below the baseline.
DESCENDER_CHARS = "gjpqy"
DESCENDER_DROP = 14
# j's tail is cut flat by the bottom of its source cell: its last rows fade out instead.
CUT_TAIL_CHARS = "j"
CUT_TAIL_FADE = 10      # source px
LINE_GAP = 2            # px (scaled) between a tail and the tallest accent of the next line


def load(path):
    return np.asarray(Image.open(path).convert("RGBA")).copy()


def drop_leftovers(rgba):
    a = rgba[..., 3]
    lab, n = ndimage.label(a > 0, structure=np.ones((3, 3)))
    if n == 0:
        return 0
    peak = ndimage.maximum(a, lab, range(1, n + 1))
    dead = np.isin(lab, [k + 1 for k in range(n) if peak[k] <= LEFTOVER_MAX_ALPHA])
    a[dead] = 0
    return int(dead.sum())


def flatten_interior_holes(rgba):
    a = rgba[..., 3]
    h, w = a.shape
    inner = ndimage.binary_erosion(ndimage.binary_fill_holes(a > 200), iterations=4)
    holes = inner & (a < 235)
    holes[:EDGE_KEEP] = False
    holes[h - EDGE_KEEP:] = False
    holes[:, :EDGE_KEEP] = False
    holes[:, w - EDGE_KEEP:] = False
    # Whole hole regions (grow the core through the soft rim the erosion skipped).
    region = ndimage.binary_dilation(holes, iterations=4) & (a < 235) & ndimage.binary_fill_holes(a > 200)
    if not region.any():
        return 0
    solid = a >= 235
    _, (iy, ix) = ndimage.distance_transform_edt(~solid, return_indices=True)
    fill = rgba[iy, ix, :3].astype(np.float32)
    fill = ndimage.uniform_filter(fill, size=(3, 3, 1))
    f = rgba.astype(np.float32)
    k = f[..., 3:4] / 255.0
    flat = f[..., :3] * k + fill * (1.0 - k)
    rgba[..., :3] = np.where(region[..., None], np.clip(flat + 0.5, 0, 255), rgba[..., :3]).astype(np.uint8)
    rgba[..., 3] = np.where(region, 255, a)
    return int(region.sum())


def fix_description_board(rgba):
    f = rgba.astype(np.int32)
    r, g, b, al = f[..., 0], f[..., 1], f[..., 2], f[..., 3]
    h, w = al.shape
    yy, xx = np.mgrid[0:h, 0:w]
    # The frame's own dark top outline starts at y ~66 (of 884); the leaves sit on the corners.
    zone = (yy < 65) & ((xx < 400) | (xx > 1150))
    green = (al > 128) & ((g - r) > 12)
    dark = (al > 128) & (np.maximum(r, g) < 60)
    leaf = ndimage.binary_fill_holes(ndimage.binary_closing(green | dark, iterations=2) & zone)
    lab, n = ndimage.label(leaf)
    leaf = np.isin(lab, [k + 1 for k in range(n) if (green & (lab == k + 1)).any()])
    mx = np.maximum(r, g)
    olive = zone & (al > 0) & ~leaf & ~((g - r) > 12) & (mx > 60) & (mx < 175) & (b < 0.55 * np.maximum(r, 1))
    rgba[..., 3][olive] = 0
    lab, n = ndimage.label(rgba[..., 3] > 0, structure=np.ones((3, 3)))
    sizes = ndimage.sum(rgba[..., 3] > 0, lab, range(1, n + 1))
    orphan = (lab > 0) & (lab != int(np.argmax(sizes)) + 1) & zone
    rgba[..., 3][orphan] = 0
    return int(olive.sum() + orphan.sum())


def save_png(rgba, path):
    rgba[..., :3] = np.where(rgba[..., 3:4] == 0, 0, rgba[..., :3])
    Image.fromarray(rgba).save(path, optimize=True)


def import_assets(src_dir, table, out_dir, log):
    os.makedirs(out_dir, exist_ok=True)
    for name, rel in table.items():
        rgba = load(os.path.join(src_dir, rel))
        notes = []
        if name == "description_board":
            notes.append("olive block %d px" % fix_description_board(rgba))
        n = drop_leftovers(rgba)
        if n:
            notes.append("leftovers %d px" % n)
        n = flatten_interior_holes(rgba)
        if n:
            notes.append("interior holes %d px" % n)
        path = os.path.join(out_dir, name + ".png")
        save_png(rgba, path)
        log.append({"path": path.replace("\\", "/"), "source": rel, "size": [rgba.shape[1], rgba.shape[0]],
                    "fixes": notes})
        print("%-26s %-40s %4dx%-4d %s" % (name, rel, rgba.shape[1], rgba.shape[0], "; ".join(notes)))


def resize_premultiplied(arr, size):
    p = arr.astype(np.float32) / 255.0
    p[..., :3] *= p[..., 3:4]
    chans = [np.asarray(Image.fromarray(p[..., k]).resize(size, Image.LANCZOS)) for k in range(4)]
    p = np.clip(np.stack(chans, -1), 0, 1)
    rgb = np.where(p[..., 3:4] > 1e-4, p[..., :3] / np.maximum(p[..., 3:4], 1e-4), 0)
    out = (np.concatenate([np.clip(rgb, 0, 1), p[..., 3:4]], -1) * 255 + 0.5).astype(np.uint8)
    out[..., 3] = np.where(out[..., 3] < 3, 0, out[..., 3])
    return out


def build_font(font_dir, out_dir, face="SettingsGlyphs"):
    """Each source cell is 128x160 with the glyph centred; the glyph is laid out centred on its
    `advance` (so narrow glyphs such as i / l sit in their own advance instead of being shrunk to
    it). Cells are scaled by FONT_SCALE, cropped to their ink and shelf-packed into one page."""
    with open(os.path.join(font_dir, "characters.json"), encoding="utf-8") as fh:
        meta = json.load(fh)
    atlas = load(os.path.join(font_dir, meta["atlas"]))
    cw, ch = int(meta["cell_width"]), int(meta["cell_height"])
    sw, sh = int(round(cw * FONT_SCALE)), int(round(ch * FONT_SCALE))
    glyphs = []
    for c in meta["characters"]:
        cell = atlas[c["y"]:c["y"] + c["h"], c["x"]:c["x"] + c["w"]].copy()
        if c["char"] in CUT_TAIL_CHARS:
            ramp = np.clip((ch - 1 - np.arange(ch, dtype=np.float32)) / float(CUT_TAIL_FADE), 0.0, 1.0)
            ramp = ramp * ramp * (3.0 - 2.0 * ramp)
            cell[..., 3] = np.clip(cell[..., 3].astype(np.float32) * ramp[:, None] + 0.5, 0, 255).astype(np.uint8)
        drop = DESCENDER_DROP * FONT_SCALE if c["char"] in DESCENDER_CHARS else 0.0
        pad = 8
        padded = np.zeros((ch + 2 * pad, cw + 2 * pad, 4), np.uint8)
        padded[pad:pad + ch, pad:pad + cw] = cell
        small = resize_premultiplied(padded, (int(round((cw + 2 * pad) * FONT_SCALE)), int(round((ch + 2 * pad) * FONT_SCALE))))
        spad = pad * FONT_SCALE
        adv = float(c["advance"]) * FONT_SCALE
        ys, xs = np.nonzero(small[..., 3] > 0)
        if len(xs) == 0 or c["codepoint"] == 32:
            glyphs.append({"id": c["codepoint"], "img": None, "xoff": 0, "yoff": 0, "adv": int(round(adv))})
            continue
        x0, y0, x1, y1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
        # Cell origin (scaled) relative to the pen: the cell is centred on the advance.
        cell_x = (adv - sw) / 2.0
        glyphs.append({"id": c["codepoint"], "img": small[y0:y1, x0:x1],
                       "xoff": int(round(cell_x + x0 - spad)), "yoff": int(round(y0 - spad + drop)),
                       "adv": int(round(adv))})
    # Shelf pack, tallest first.
    order = sorted([g for g in glyphs if g["img"] is not None], key=lambda g: -g["img"].shape[0])
    x = y = FONT_PAD
    shelf = 0
    for g in order:
        gh, gw = g["img"].shape[:2]
        if x + gw + FONT_PAD > FONT_PAGE_W:
            x, y = FONT_PAD, y + shelf + FONT_PAD
            shelf = 0
        g["x"], g["y"] = x, y
        x += gw + FONT_PAD
        shelf = max(shelf, gh)
    page_h = y + shelf + FONT_PAD
    page_h = 1 << (page_h - 1).bit_length()
    page = np.zeros((page_h, FONT_PAGE_W, 4), np.uint8)
    for g in order:
        gh, gw = g["img"].shape[:2]
        page[g["y"]:g["y"] + gh, g["x"]:g["x"] + gw] = g["img"]
    os.makedirs(out_dir, exist_ok=True)
    page_name = "settings_glyphs.png"
    save_png(page, os.path.join(out_dir, page_name))
    # Baseline: bottom of the capitals (H) in the scaled cell.
    h_cell = next(c for c in meta["characters"] if c["char"] == "H")
    hy = np.nonzero(atlas[h_cell["y"]:h_cell["y"] + ch, h_cell["x"]:h_cell["x"] + cw, 3] > 8)[0].max() + 1
    base = int(round(hy * FONT_SCALE))
    # Line height: a tail (lowest glyph bottom) must clear the tallest accent of the next line.
    drawn = [g for g in glyphs if g["img"] is not None]
    lowest = max(g["yoff"] + g["img"].shape[0] for g in drawn)
    highest = min(g["yoff"] for g in drawn)
    line_h = max(sh, lowest - highest + LINE_GAP)
    print("font: lowest glyph bottom %d (baseline %d), highest top %d -> lineHeight %d" % (lowest, base, highest, line_h))
    lines = [
        'info face="%s" size=%d bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=%d,%d outline=0' % (face, sh, FONT_PAD, FONT_PAD),
        "common lineHeight=%d base=%d scaleW=%d scaleH=%d pages=1 packed=0 alphaChnl=0 redChnl=0 greenChnl=0 blueChnl=0" % (line_h, base, FONT_PAGE_W, page_h),
        'page id=0 file="%s"' % page_name,
        "chars count=%d" % len(glyphs),
    ]
    for g in sorted(glyphs, key=lambda g: g["id"]):
        if g["img"] is None:
            lines.append("char id=%d x=0 y=0 width=0 height=0 xoffset=0 yoffset=0 xadvance=%d page=0 chnl=15" % (g["id"], g["adv"]))
        else:
            gh, gw = g["img"].shape[:2]
            lines.append("char id=%d x=%d y=%d width=%d height=%d xoffset=%d yoffset=%d xadvance=%d page=0 chnl=15" % (
                g["id"], g["x"], g["y"], gw, gh, g["xoff"], g["yoff"], g["adv"]))
    with open(os.path.join(out_dir, "settings_glyphs.fnt"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write("\n".join(lines) + "\n")
    print("font: %d glyphs, size %d, base %d, page %dx%d (source atlas %dx%d)" % (
        len(glyphs), sh, base, FONT_PAGE_W, page_h, atlas.shape[1], atlas.shape[0]))


def main():
    collection_dir, settings_dir = sys.argv[1], sys.argv[2]
    preview_dir = sys.argv[3] if len(sys.argv) > 3 else None
    log = []
    import_assets(collection_dir, COLLECTION, "assets/ui/collection", log)
    import_assets(settings_dir, SETTINGS, "assets/ui/settings", log)
    build_font(os.path.join(settings_dir, "font"), "assets/ui/settings/font")
    if preview_dir:
        os.makedirs(preview_dir, exist_ok=True)
        for item in log:
            im = Image.open(item["path"]).convert("RGBA")
            name = os.path.splitext(os.path.basename(item["path"]))[0]
            for tag, col in (("dark", (30, 30, 36, 255)), ("light", (236, 226, 200, 255)), ("magenta", (255, 0, 255, 255))):
                bg = Image.new("RGBA", im.size, col)
                bg.alpha_composite(im)
                bg.convert("RGB").save(os.path.join(preview_dir, "%s_on_%s.png" % (name, tag)))
        with open(os.path.join(preview_dir, "import_log.json"), "w", encoding="utf-8") as fh:
            json.dump(log, fh, indent=1)


if __name__ == "__main__":
    main()
