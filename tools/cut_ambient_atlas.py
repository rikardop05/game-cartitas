"""Cuts the ambient weather boards into uniform-grid atlases for GPUParticles2D flipbooks.

Usage:
  python tools/cut_ambient_atlas.py <clean_v2.png> <foliage_wind_sprite_sheet_transparent.png>
         [out_dir=assets/fx/ambient] [preview_dir]

Sources (transparent; the coloured backdrop of clean_v2 sits in alpha-0 pixels only):
  * clean_v2.png (main): rows of summer / autumn / spring / winter / fantasy leaves, each row
    ending in small fragments; a row of 8 painterly gusts (one long gust along the bottom right);
    a bottom row of loose particles (small leaves, gold sparkles, petals, snowflakes, snowballs).
  * the older glassy board: only its 13 gusts are used, as `wind_alt` (extra variety).

Atlases (one element centred per cell, uniform grid, clear gutter so mipmaps never bleed):
  leaves_summer / leaves_autumn / leaves_spring / leaves_winter / leaves_fantasy - the big
      elements of each row, one scale for all (largest <= 128 px).
  wind      - the 8 v2 gusts (widest <= 384 px), loose leaves around them removed.
  wind_alt  - the 13 older gusts (1:1, widest 344 px).
  particles_small - small painted bits and procedural sprites, each KIND in a contiguous frame
      range (`kinds` in the JSON) so one emitter picks only its kind through
      anim_offset_min/max = first/total .. (first+count)/total.

Every PNG gets a JSON next to it (grid, frame rects, kinds, anim offsets).
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

PAD = 2                  # crop padding around each element's alpha
GUTTER = 6               # extra clear border per cell side
SOLID = 24               # alpha above this counts as the element (soft painted edges)
LEAF_MAX_SIDE = 128
WIND_MAX_WIDTH = 384
SMALL_CELL = 64          # particles_small cell (content <= SMALL_CELL - 2 * GUTTER)
SMALL_COLS = 8
MIN_BIT_PX = 40          # specks smaller than this are dropped
STUCK_MIN_PX = 20        # coloured regions on a gust smaller than this are shading, not leaves

# clean_v2 layout (centre y of each component decides its row).
ROWS_V2 = [("summer", 0, 150), ("autumn", 150, 300), ("spring", 300, 410),
           ("winter", 410, 545), ("fantasy", 545, 680)]
WIND_ROW = (680, 870)
BOTTOM_ROW = 870
BOTTOM_WIND_X = 1020     # bottom-row components right of this belong to the long gust
BIG_LEAF_PX = 3500       # row components at least this big are leaves; smaller ones are bits

LEAF_COUNTS = {"summer": 8, "autumn": 8, "spring": 8, "winter": 7, "fantasy": 7}
SMALL_KINDS = ["summer_bits", "autumn_bits", "spring_petals", "gold_bits", "sparkles",
               "snowflakes", "snowballs", "sand", "dust", "embers", "fireflies", "glints"]
ROW_BITS = {"summer": "summer_bits", "autumn": "autumn_bits", "spring": "spring_petals",
            "fantasy": "gold_bits"}


# ----------------------------------------------------------------------------- image helpers

def load_rgba(path):
    rgba = np.asarray(Image.open(path).convert("RGBA")).copy()
    top = int(rgba[..., 3].max())
    if 0 < top < 255:
        # clean_v2 tops out at 254: stretch so solid paint is fully opaque.
        rgba[..., 3] = np.clip(rgba[..., 3].astype(np.int32) * 255 // top, 0, 255).astype(np.uint8)
    return rgba


def cut(rgba, element_mask):
    """The element's pixels (mask grown 2 px over any non-zero alpha), cropped with PAD."""
    alpha = rgba[..., 3]
    grown = ndimage.binary_dilation(element_mask, iterations=2) & (alpha > 0)
    ys, xs = np.nonzero(grown)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    crop = rgba[y0:y1, x0:x1].copy()
    crop[..., 3] = np.where(grown[y0:y1, x0:x1], crop[..., 3], 0)
    out = np.zeros((y1 - y0 + 2 * PAD, x1 - x0 + 2 * PAD, 4), np.uint8)
    out[PAD:-PAD, PAD:-PAD] = crop
    return out, [int(x0), int(y0), int(x1 - x0), int(y1 - y0)]


def resize_premultiplied(arr, scale):
    if abs(scale - 1.0) < 1e-6:
        return arr
    h, w = arr.shape[:2]
    size = (max(1, round(w * scale)), max(1, round(h * scale)))
    f = arr.astype(np.float32) / 255.0
    f[..., :3] *= f[..., 3:4]
    chans = [np.asarray(Image.fromarray(f[..., c]).resize(size, Image.LANCZOS)) for c in range(4)]
    f = np.clip(np.stack(chans, axis=-1), 0.0, 1.0)
    rgb = np.where(f[..., 3:4] > 1e-4, f[..., :3] / np.maximum(f[..., 3:4], 1e-4), 0.0)
    out = np.concatenate([np.clip(rgb, 0, 1), f[..., 3:4]], axis=-1)
    return (out * 255.0 + 0.5).astype(np.uint8)


def components(mask, dilation):
    lab, n = ndimage.label(ndimage.binary_dilation(mask, iterations=dilation))
    lab = lab * mask
    out = []
    for i, s in enumerate(ndimage.find_objects(lab)):
        if s is None:
            continue
        m = lab == i + 1
        px = int(m[s].sum())
        if px == 0:
            continue
        ys, xs = np.nonzero(m[s])
        out.append({"mask": m, "px": px, "cy": float(ys.mean() + s[0].start),
                    "cx": float(xs.mean() + s[1].start),
                    "box": (s[1].start, s[0].start, s[1].stop - s[1].start, s[0].stop - s[0].start)})
    return out


def merge_fragments(elements, fragments, reach):
    """Attach each fragment to the nearest element within `reach` px (else drop it)."""
    if not elements:
        return elements
    owner = np.zeros(elements[0]["mask"].shape, np.int32)
    for i, e in enumerate(elements):
        owner[e["mask"]] = i + 1
    dist, (iy, ix) = ndimage.distance_transform_edt(owner == 0, return_indices=True)
    for f in fragments:
        ys, xs = np.nonzero(f["mask"])
        d = dist[ys, xs]
        k = int(np.argmin(d))
        if d[k] <= reach:
            e = elements[owner[iy[ys[k], xs[k]], ix[ys[k], xs[k]]] - 1]
            e["mask"] = e["mask"] | f["mask"]
    return elements


def mean_rgb(rgba, mask):
    sel = mask & (rgba[..., 3] > 128)
    if not sel.any():
        sel = mask
    return rgba[..., :3][sel].astype(float).mean(axis=0)


def fill_ratio(c):
    x, y, w, h = c["box"]
    return c["px"] / float(max(1, w * h))


# ----------------------------------------------------------------------------- atlas writer

def write_atlas(name, items, scale, cols, rows, out_dir, cell=None, kinds=None):
    """items: list of (rgba array, source rect or tag). One element centred per cell."""
    scaled = [(resize_premultiplied(img, scale) if scale is not None else img, src) for img, src in items]
    if cell is None:
        cw = max(img.shape[1] for img, _ in scaled) + 2 * GUTTER
        ch = max(img.shape[0] for img, _ in scaled) + 2 * GUTTER
        cell = (cw + cw % 2, ch + ch % 2)
    cw, ch = cell
    assert len(scaled) <= cols * rows, name
    atlas = np.zeros((rows * ch, cols * cw, 4), np.uint8)
    frames = []
    for i, (img, src) in enumerate(scaled):
        assert img.shape[1] <= cw and img.shape[0] <= ch, (name, i, img.shape, cell)
        x, y = (i % cols) * cw, (i // cols) * ch
        ox, oy = (cw - img.shape[1]) // 2, (ch - img.shape[0]) // 2
        atlas[y + oy:y + oy + img.shape[0], x + ox:x + ox + img.shape[1]] = img
        frames.append({"frame": i, "cell": [x, y, cw, ch],
                       "content": [x + ox, y + oy, int(img.shape[1]), int(img.shape[0])],
                       "source": src})
    Image.fromarray(atlas).save(os.path.join(out_dir, name + ".png"), optimize=True)
    total = cols * rows
    meta = {
        "texture": "res://assets/fx/ambient/%s.png" % name,
        "hframes": cols, "vframes": rows, "frame_count": len(items), "cell_size": [cw, ch],
        "scale_from_source": None if scale is None else round(scale, 4),
        "anim_offset_min": 0.0,
        "anim_offset_max": round(len(items) / float(total) - 0.0001, 4),
    }
    if kinds:
        meta["kinds"] = {k: {"first": a, "count": n,
                             "anim_offset_min": round(a / float(total), 4),
                             "anim_offset_max": round((a + n) / float(total) - 0.0001, 4)}
                         for k, (a, n) in kinds.items()}
    meta["frames"] = frames
    with open(os.path.join(out_dir, name + ".json"), "w", encoding="utf-8") as fh:
        json.dump(meta, fh, indent=1)
        fh.write("\n")
    print("%-16s %4dx%-4d grid %dx%d cell %dx%d frames %d" % (
        name, atlas.shape[1], atlas.shape[0], cols, rows, cw, ch, len(items)))
    return atlas


def grid_for(count, max_cols=4):
    cols = min(max_cols, count)
    return cols, int(math.ceil(count / float(cols)))


# ----------------------------------------------------------------------------- procedural sprites

def _radial(size):
    c = (size - 1) / 2.0
    y, x = np.mgrid[0:size, 0:size]
    return np.hypot(x - c, y - c) / c, x - c, y - c


def soft_dot(size, rgb, hardness):
    """Round particle: flat core, smooth falloff. hardness 0 = all falloff, 1 = crisp disc."""
    r, _, _ = _radial(size)
    a = np.clip((1.0 - r) / max(1e-3, 1.0 - hardness), 0.0, 1.0)
    a = a * a * (3 - 2 * a)
    return _rgba(rgb, a)


def star4(size, rgb, arm_width, halo):
    """Four-point glint: two thin tapered arms plus a soft halo."""
    r, x, y = _radial(size)
    c = (size - 1) / 2.0
    ax, ay = np.abs(x) / c, np.abs(y) / c
    arms = np.maximum(np.clip(1 - ax, 0, 1) * np.exp(-(ay / arm_width) ** 2),
                      np.clip(1 - ay, 0, 1) * np.exp(-(ax / arm_width) ** 2))
    glow = halo * np.clip(1 - r, 0, 1) ** 2.5
    a = np.clip(arms ** 1.2 + glow, 0, 1)
    return _rgba(rgb, a, core=np.clip(1 - r * 3.0, 0, 1))


def ember(size, core_rgb, glow_rgb):
    """Hot core (near white-yellow) fading to an orange glow."""
    r, _, _ = _radial(size)
    glow = np.clip(1 - r, 0, 1) ** 2.2
    core = np.clip(1 - r / 0.28, 0, 1)
    rgb = np.array(glow_rgb, float)[None, None, :] * (1 - core[..., None]) + \
        np.array(core_rgb, float)[None, None, :] * core[..., None]
    a = np.clip(glow * 0.85 + core, 0, 1)
    out = np.zeros((size, size, 4), np.uint8)
    out[..., :3] = np.clip(rgb, 0, 255)
    out[..., 3] = np.clip(a * 255 + 0.5, 0, 255)
    return out


def _rgba(rgb, a, core=None):
    size = a.shape[0]
    out = np.zeros((size, size, 4), np.uint8)
    col = np.array(rgb, float)[None, None, :].repeat(size, 0).repeat(size, 1)
    if core is not None:
        col = col * (1 - core[..., None]) + 255.0 * core[..., None]
    out[..., :3] = np.clip(col, 0, 255)
    out[..., 3] = np.clip(a * 255 + 0.5, 0, 255)
    return out


def procedural_kinds():
    """White-ish where tinting is expected (dust, glints) so the emitter colour drives them."""
    return {
        "sand": [soft_dot(16, (226, 196, 140), 0.55), soft_dot(12, (210, 176, 118), 0.7),
                 soft_dot(20, (238, 212, 160), 0.4)],
        "dust": [soft_dot(32, (236, 228, 214), 0.0), soft_dot(48, (236, 228, 214), 0.0),
                 soft_dot(24, (236, 228, 214), 0.15)],
        "embers": [ember(24, (255, 246, 200), (255, 120, 30)), ember(32, (255, 236, 170), (240, 90, 20)),
                   ember(18, (255, 250, 220), (255, 150, 50))],
        "fireflies": [ember(32, (250, 255, 200), (190, 240, 90)), ember(24, (255, 255, 220), (214, 246, 120))],
        "glints": [star4(40, (255, 255, 255), 0.07, 0.35), star4(28, (255, 255, 255), 0.09, 0.45),
                   star4(48, (255, 250, 230), 0.05, 0.25)],
    }


# ----------------------------------------------------------------------------- the boards

def v2_board(path):
    rgba = load_rgba(path)
    alpha = rgba[..., 3]
    solid = alpha > SOLID
    comps = [c for c in components(solid, 2) if c["px"] >= MIN_BIT_PX]
    rows = {name: [] for name, _, _ in ROWS_V2}
    wind, bottom = [], []
    for c in comps:
        if WIND_ROW[0] <= c["cy"] < WIND_ROW[1] or (c["cy"] >= BOTTOM_ROW and c["cx"] >= BOTTOM_WIND_X):
            wind.append(c)
        elif c["cy"] >= BOTTOM_ROW:
            bottom.append(c)
        else:
            for name, y0, y1 in ROWS_V2:
                if y0 <= c["cy"] < y1:
                    rows[name].append(c)
    return rgba, rows, wind, bottom


def snow_kind(rgba, c):
    """Snowball (a filled disc) or snowflake (thin arms): opaque share of the bounding disc."""
    x, y, w, h = c["box"]
    if max(w, h) <= 16:
        return "snowballs"   # too small to read as a flake
    opaque = (c["mask"] & (rgba[..., 3] > 160)).sum()
    disc = math.pi * (max(w, h) / 2.0) ** 2
    return "snowballs" if opaque / max(1.0, disc) > 0.62 else "snowflakes"


def classify_bit(rgba, c):
    r, g, b = mean_rgb(rgba, c["mask"])
    x, y, w, h = c["box"]
    if g > r + 15 and g > b + 10:
        return "summer_bits"
    if b >= r - 10 and b > 140 and max(r, g, b) - min(r, g, b) < 90:
        return snow_kind(rgba, c)
    if r > 180 and b > g + 5:
        return "spring_petals"
    if r > g > b:
        # Sparkles are pale gold stars; tiny orange leaves are darker.
        if (max(w, h) <= 20 and g > 170) or (max(w, h) <= 34 and fill_ratio(c) < 0.5):
            return "sparkles"
        return "autumn_bits"
    return None


def gusts_v2(rgba, wind_comps):
    """The 8 v2 gusts: drop loose green leaves, clear leaves stuck on strokes, merge strokes."""
    c = rgba.astype(int)
    # Strokes are white to grey-blue (blue >= green); leaves are green or yellow-green.
    leafish = (c[..., 1] > c[..., 2] + 20) & (rgba[..., 3] > 8)
    region = np.zeros(rgba.shape[:2], bool)
    for w in wind_comps:
        region |= w["mask"]
    clab, cn = ndimage.label(leafish & ndimage.binary_dilation(region, iterations=3))
    csize = ndimage.sum(np.ones_like(clab), clab, index=np.arange(1, cn + 1))
    stuck = ndimage.binary_dilation(np.isin(clab, np.nonzero(csize >= STUCK_MIN_PX)[0] + 1), iterations=1)
    clean = rgba.copy()
    clean[..., 3] = np.where(stuck, 0, clean[..., 3])
    strokes = region & ~stuck & (clean[..., 3] > SOLID)
    parts = components(strokes, 3)
    big = [p for p in parts if p["px"] >= 4000]
    small = [p for p in parts if p["px"] < 4000]
    for p in sorted(big, key=lambda p: (p["cy"], p["cx"])):
        print("   gust part", p["box"], p["px"])
    # The long bottom gust is painted as two overlapping strokes: one element.
    low = [p for p in big if p["cy"] >= BOTTOM_ROW]
    if len(low) > 1:
        for p in low[1:]:
            low[0]["mask"] = low[0]["mask"] | p["mask"]
        big = [p for p in big if not any(p is q for q in low[1:])]
    gusts = merge_fragments(big, small, 40)
    gusts.sort(key=lambda g: (g["cy"] >= BOTTOM_ROW, g["cx"]))
    return clean, gusts


def gusts_v1(path):
    """The 13 glassy gusts of the older board (rows of 7 + 6), loose leaves/petals removed."""
    rgba = load_rgba(path)
    alpha = rgba[..., 3]
    solid = alpha > 8
    comp, n = ndimage.label(solid)
    cy = np.array(ndimage.center_of_mass(solid, comp, np.arange(1, n + 1)))[:, 0]
    in_wind = np.isin(comp, np.nonzero(cy >= 712)[0] + 1)
    c = rgba.astype(int)
    windish = (c[..., 2] >= c[..., 0] - 4) & (c[..., 2] >= c[..., 1] - 12)
    coloured = solid & ~windish & in_wind
    clab, cn = ndimage.label(coloured)
    csize = ndimage.sum(coloured, clab, index=np.arange(1, cn + 1))
    stuck = ndimage.binary_dilation(np.isin(clab, np.nonzero(csize >= STUCK_MIN_PX)[0] + 1), iterations=1)
    clean = rgba.copy()
    clean[..., 3] = np.where(stuck, 0, alpha)
    wind_mask = solid & in_wind & ~stuck
    parts = components(wind_mask, 4)
    big = [p for p in parts if p["px"] >= 2000]
    gusts = merge_fragments(big, [p for p in parts if p["px"] < 2000], 40)
    gusts.sort(key=lambda g: (g["cy"] >= 840, g["cx"]))
    return clean, gusts


def main():
    v2_path, v1_path = sys.argv[1], sys.argv[2]
    out_dir = sys.argv[3] if len(sys.argv) > 3 else "assets/fx/ambient"
    preview_dir = sys.argv[4] if len(sys.argv) > 4 else None
    os.makedirs(out_dir, exist_ok=True)
    atlases = {}

    rgba, rows, wind_comps, bottom = v2_board(v2_path)
    bits = {k: [] for k in SMALL_KINDS}
    leaf_items = {}
    for name, _, _ in ROWS_V2:
        row = rows[name]
        big = sorted([c for c in row if c["px"] >= BIG_LEAF_PX], key=lambda c: c["cx"])
        assert len(big) == LEAF_COUNTS[name], "%s: %d leaves" % (name, len(big))
        leaf_items[name] = [cut(rgba, c["mask"]) for c in big]
        for c in sorted([c for c in row if c["px"] < BIG_LEAF_PX], key=lambda c: c["cx"]):
            kind = ROW_BITS.get(name) or classify_bit(rgba, c)
            if name == "winter":
                kind = snow_kind(rgba, c)
            bits[kind].append(cut(rgba, c["mask"]))
    for c in sorted(bottom, key=lambda c: c["cx"]):
        kind = classify_bit(rgba, c)
        if kind is None:
            print("unclassified bottom bit at", c["box"])
            continue
        bits[kind].append(cut(rgba, c["mask"]))

    longest = max(max(img.shape[:2]) for items in leaf_items.values() for img, _ in items)
    leaf_scale = min(1.0, LEAF_MAX_SIDE / float(longest))
    for name, items in leaf_items.items():
        cols, rws = grid_for(len(items))
        atlases["leaves_" + name] = write_atlas("leaves_" + name, items, leaf_scale, cols, rws, out_dir)

    clean, gusts = gusts_v2(rgba, wind_comps)
    assert len(gusts) == 8, "v2 gusts: %d" % len(gusts)
    items = [cut(clean, g["mask"]) for g in gusts]
    widest = max(img.shape[1] for img, _ in items)
    atlases["wind"] = write_atlas("wind", items, min(1.0, WIND_MAX_WIDTH / float(widest)), 4, 2, out_dir)

    clean1, gusts1 = gusts_v1(v1_path)
    assert len(gusts1) == 13, "v1 gusts: %d" % len(gusts1)
    items = [cut(clean1, g["mask"]) for g in gusts1]
    widest = max(img.shape[1] for img, _ in items)
    atlases["wind_alt"] = write_atlas("wind_alt", items, min(1.0, WIND_MAX_WIDTH / float(widest)), 4, 4, out_dir)

    # particles_small: painted bits keep their painted size (only the ones bigger than the cell
    # content shrink, never upscaled), then the procedural kinds.
    content = SMALL_CELL - 2 * GUTTER
    for kind, sprites in procedural_kinds().items():
        bits[kind] = [(s, "procedural") for s in sprites]
    small_items, kinds = [], {}
    for kind in SMALL_KINDS:
        entries = bits[kind]
        if not entries:
            continue
        kinds[kind] = (len(small_items), len(entries))
        small_items += [(resize_premultiplied(img, min(1.0, content / float(max(img.shape[:2])))), src)
                        for img, src in entries]
    rws = int(math.ceil(len(small_items) / float(SMALL_COLS)))
    atlases["particles_small"] = write_atlas("particles_small", small_items, None, SMALL_COLS, rws,
                                             out_dir, cell=(SMALL_CELL, SMALL_CELL), kinds=kinds)
    print("kinds:", {k: v for k, v in kinds.items()})

    if preview_dir:
        os.makedirs(preview_dir, exist_ok=True)
        for name, atlas in atlases.items():
            bg = Image.new("RGBA", (atlas.shape[1], atlas.shape[0]), (58, 53, 72, 255))
            bg.alpha_composite(Image.fromarray(atlas))
            bg.convert("RGB").save(os.path.join(preview_dir, name + "_preview.png"))


if __name__ == "__main__":
    main()
