"""Builds the ambient weather atlases from the painted environment pack (already keyed, real
alpha 0): leaves per season, harbour mist strips and desert sand gusts, and drops the painted
autumn fragments / snowflake / snowballs into particles_small.

Usage: python tools/build_env_atlases.py <env_pack_dir> [out_dir] [preview_dir]

<env_pack_dir> holds leaves/<season>_01..08.png (272x272, art <= 256), mist/mist_01..06.png
(~1008x150) and sand/sand_gust_01..06.png (768x256).

Outputs (uniform grids, the format AmbientLayer reads; the .json files are metadata only and do
not ship in the APK):
- leaves_<theme>.png: 4x2 cells of 256. autumn_08 and winter_08 are clusters of bits, not leaves,
  so autumn and winter keep 7 leaves (the 8th cell is empty).
- mist.png: 3x2 cells of 1024x192 (6 strips).
- sand_gust.png: 3x2 cells of 768x256 (6 gusts).
- particles_small.png is patched IN PLACE (same 8x11 grid of 64, same kind ranges, so no
  anim_offset the game uses moves): the painted bits overwrite the first cells of the unused
  autumn_bits / snowflakes / snowballs ranges. Re-running tools/cut_ambient_atlas.py rebuilds
  particles_small without them: run this script after it.

Art fixes (bleed from neighbouring cells of the source board):
- autumn_02: the green leaf tip above the maple is keyed out (green over orange).
- sand_gust_04: the flat-cut bottom of another gust along the top edge is removed; small specks
  cut by the top edge too (sand_gust_03).
- sand_gust_01/02: their bottom is cut flat at the cell edge; it gets a soft fade.
- autumn_08 / winter_08: bits cut by the cell edge (and a stray pink petal) are not used.
"""
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

LEAF_CELL = 256
LEAF_THEMES = ["summer", "autumn", "spring", "winter", "fantasy"]
LEAF_SKIP = {"autumn": {8}, "winter": {8}}      # clusters of bits, not leaves
MIST_CELL = (1024, 192)
SAND_CELL = (768, 256)
SMALL_CELL = 64
SMALL_GUTTER = 6
SMALL_COLS = 8
# Painted bits -> first cells of unused particles_small ranges (cell index, from cut_ambient_atlas).
AUTUMN_BITS_FIRST = 7
SNOWFLAKES_FIRST = 46
SNOWBALLS_FIRST = 51
SPECK_PX = 30           # leaf components smaller than this are stray specks
EDGE_FADE = 24          # px of fade over a flat-cut edge


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def load(path):
    return np.asarray(Image.open(path).convert("RGBA")).copy()


def components(a, thr=16):
    lab, n = ndimage.label(a > thr, structure=np.ones((3, 3)))
    sizes = ndimage.sum(a > thr, lab, range(1, n + 1)) if n else np.zeros(0)
    return lab, n, sizes, ndimage.find_objects(lab)


def drop_specks(rgba, min_px=SPECK_PX):
    """Removes components smaller than min_px, keeping their soft (alpha <= 16) halo off too."""
    lab, n, sizes, _ = components(rgba[..., 3])
    small = np.isin(lab, [k + 1 for k in range(n) if sizes[k] < min_px])
    small = ndimage.binary_dilation(small, iterations=2) & ~np.isin(lab, [k + 1 for k in range(n) if sizes[k] >= min_px])
    rgba[..., 3][small] = 0
    return rgba


def fix_autumn_02(rgba):
    """Keys out the green leaf tip (and its dark yellow outline) that bled in above the orange
    maple: only what lies within a few px of the maple's orange paint (red well above green) stays."""
    f = rgba.astype(np.float32)
    orange = ((f[..., 0] - f[..., 1]) > 40.0) & (f[..., 3] > 100.0)
    lab, n = ndimage.label(orange)
    if n:
        sizes = ndimage.sum(orange, lab, range(1, n + 1))
        orange = lab == int(np.argmax(sizes)) + 1
    keep = ndimage.gaussian_filter(ndimage.binary_dilation(orange, iterations=4).astype(np.float32), 1.0)
    rgba[..., 3] = np.clip(f[..., 3] * np.clip(keep * 1.5, 0, 1) + 0.5, 0, 255).astype(np.uint8)
    return drop_specks(rgba)


def fix_sand(rgba, name):
    a = rgba[..., 3]
    top = int(np.nonzero(a.max(1) > 0)[0].min())
    lab, n, sizes, objs = components(a)
    main = int(np.argmax(sizes))
    # Non-main components that start on the art's first row were cut by the source cell edge.
    cut = [k + 1 for k, s in enumerate(objs) if k != main and s[0].start <= top + 1]
    if cut:
        kill = ndimage.binary_dilation(np.isin(lab, cut), iterations=3) & ~(lab == main + 1)
        a[kill] = 0
    # A flat cut along the bottom: fade the last EDGE_FADE rows of art.
    bottom = int(np.nonzero(a.max(1) > 0)[0].max())
    if (a[bottom] > 40).sum() > 50:
        ys = np.arange(a.shape[0], dtype=np.float32)
        ramp = smoothstep(float(bottom + 1), float(bottom + 1 - EDGE_FADE), ys)[:, None]
        a[:] = np.clip(a.astype(np.float32) * ramp + 0.5, 0, 255).astype(np.uint8)
    rgba[..., 3] = a
    return cut, bottom


def fade_sides(rgba):
    """Mist strips: make sure both ends reach alpha 0 (some stop at ~20)."""
    w = rgba.shape[1]
    xs = np.arange(w, dtype=np.float32)
    ramp = smoothstep(0.0, EDGE_FADE, xs) * smoothstep(float(w - 1), float(w - 1 - EDGE_FADE), xs)
    rgba[..., 3] = np.clip(rgba[..., 3].astype(np.float32) * ramp[None, :] + 0.5, 0, 255).astype(np.uint8)
    return rgba


def bbox(a):
    ys, xs = np.nonzero(a > 0)
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1


def resize_premultiplied(arr, size):
    p = arr.astype(np.float32) / 255.0
    p[..., :3] *= p[..., 3:4]
    chans = [np.asarray(Image.fromarray(p[..., k]).resize(size, Image.LANCZOS)) for k in range(4)]
    p = np.clip(np.stack(chans, -1), 0, 1)
    rgb = np.where(p[..., 3:4] > 1e-4, p[..., :3] / np.maximum(p[..., 3:4], 1e-4), 0)
    out = (np.concatenate([np.clip(rgb, 0, 1), p[..., 3:4]], -1) * 255 + 0.5).astype(np.uint8)
    out[..., 3] = np.where(out[..., 3] < 3, 0, out[..., 3])
    out[..., :3] = np.where(out[..., 3:4] == 0, 0, out[..., :3])
    return out


def place_centered(cell_w, cell_h, art):
    """Crops art to its alpha bbox and centres it in a cell (1:1; art must fit)."""
    x0, y0, x1, y1 = bbox(art[..., 3])
    crop = art[y0:y1, x0:x1]
    h, w = crop.shape[:2]
    if w > cell_w or h > cell_h:
        s = min(cell_w / float(w), cell_h / float(h))
        crop = resize_premultiplied(crop, (max(1, int(w * s)), max(1, int(h * s))))
        h, w = crop.shape[:2]
    cell = np.zeros((cell_h, cell_w, 4), np.uint8)
    ox, oy = (cell_w - w) // 2, (cell_h - h) // 2
    cell[oy:oy + h, ox:ox + w] = crop
    return cell, [int(ox), int(oy), int(w), int(h)], [int(x0), int(y0), int(x1 - x0), int(y1 - y0)]


def write_grid(out_dir, name, cells, cols, rows, cell_w, cell_h, sources, extra=None):
    atlas = np.zeros((rows * cell_h, cols * cell_w, 4), np.uint8)
    frames = []
    for i, (cell, content, src) in enumerate(cells):
        cx, cy = (i % cols) * cell_w, (i // cols) * cell_h
        atlas[cy:cy + cell_h, cx:cx + cell_w] = cell
        frames.append({"frame": i, "cell": [cx, cy, cell_w, cell_h],
                       "content": [cx + content[0], cy + content[1], content[2], content[3]],
                       "source": sources[i], "source_bbox": src})
    path = os.path.join(out_dir, name + ".png")
    Image.fromarray(atlas).save(path, optimize=True)
    total = cols * rows
    meta = {"texture": "res://assets/fx/ambient/%s.png" % name, "hframes": cols, "vframes": rows,
            "frame_count": len(cells), "cell_size": [cell_w, cell_h],
            "anim_offset_min": 0.0, "anim_offset_max": round(len(cells) / float(total) - 0.0001, 4),
            "frames": frames}
    if extra:
        meta.update(extra)
    with open(os.path.join(out_dir, name + ".json"), "w", encoding="utf-8") as fh:
        json.dump(meta, fh, indent=1)
        fh.write("\n")
    return atlas, meta


def cluster_bits(rgba, keep):
    """Components of a bits cluster, by index in reading order of ndimage.label (only `keep`)."""
    lab, n, sizes, objs = components(rgba[..., 3])
    out = []
    for k in keep:
        s = objs[k]
        m = ndimage.binary_dilation(lab == k + 1, iterations=2)
        piece = rgba.copy()
        piece[..., 3] = np.where(m, piece[..., 3], 0)
        y0, y1 = max(0, s[0].start - 3), min(rgba.shape[0], s[0].stop + 3)
        x0, x1 = max(0, s[1].start - 3), min(rgba.shape[1], s[1].stop + 3)
        out.append((piece[y0:y1, x0:x1], [int(x0), int(y0), int(x1 - x0), int(y1 - y0)]))
    return out


def patch_particles(out_dir, groups):
    """groups: list of (kind_name, first_cell, [(piece, src_box)], source_name). One scale per
    group so the bits keep their relative sizes; content <= SMALL_CELL - 2 * SMALL_GUTTER."""
    path = os.path.join(out_dir, "particles_small.png")
    atlas = np.asarray(Image.open(path).convert("RGBA")).copy()
    meta_path = os.path.join(out_dir, "particles_small.json")
    with open(meta_path, encoding="utf-8") as fh:
        meta = json.load(fh)
    inner = SMALL_CELL - 2 * SMALL_GUTTER
    painted = meta.setdefault("painted", {})
    for kind, first, pieces, source in groups:
        biggest = max(max(p.shape[0], p.shape[1]) for p, _ in pieces)
        scale = min(1.0, inner / float(biggest))
        for j, (piece, src) in enumerate(pieces):
            h, w = piece.shape[:2]
            small = resize_premultiplied(piece, (max(1, round(w * scale)), max(1, round(h * scale))))
            cell, content, _ = place_centered(SMALL_CELL, SMALL_CELL, small)
            idx = first + j
            cx, cy = (idx % SMALL_COLS) * SMALL_CELL, (idx // SMALL_COLS) * SMALL_CELL
            atlas[cy:cy + SMALL_CELL, cx:cx + SMALL_CELL] = cell
            frame = meta["frames"][idx]
            frame["content"] = [cx + content[0], cy + content[1], content[2], content[3]]
            frame["source"] = src
            frame["source_file"] = source
        total = meta["hframes"] * meta["vframes"]
        painted[kind] = {"first": first, "count": len(pieces), "scale": round(scale, 4),
                         "anim_offset_min": round(first / float(total), 4),
                         "anim_offset_max": round((first + len(pieces)) / float(total) - 0.0001, 4)}
    Image.fromarray(atlas).save(path, optimize=True)
    with open(meta_path, "w", encoding="utf-8") as fh:
        json.dump(meta, fh, indent=1)
        fh.write("\n")
    return atlas


def main():
    src = sys.argv[1]
    out_dir = sys.argv[2] if len(sys.argv) > 2 else "assets/fx/ambient"
    preview_dir = sys.argv[3] if len(sys.argv) > 3 else None
    os.makedirs(out_dir, exist_ok=True)
    previews = {}

    # Leaves.
    for theme in LEAF_THEMES:
        cells, sources = [], []
        for i in range(1, 9):
            if i in LEAF_SKIP.get(theme, ()):
                continue
            name = "%s_%02d" % (theme, i)
            art = load(os.path.join(src, "leaves", name + ".png"))
            art = fix_autumn_02(art) if name == "autumn_02" else drop_specks(art)
            cells.append(place_centered(LEAF_CELL, LEAF_CELL, art))
            sources.append("leaves/%s.png" % name)
        atlas, meta = write_grid(out_dir, "leaves_" + theme, cells, 4, 2, LEAF_CELL, LEAF_CELL, sources)
        previews["leaves_" + theme] = atlas
        print("leaves_%s: %d leaves, anim_offset_max %.4f" % (theme, meta["frame_count"], meta["anim_offset_max"]))

    # Mist.
    cells, sources = [], []
    for i in range(1, 7):
        art = fade_sides(load(os.path.join(src, "mist", "mist_%02d.png" % i)))
        cells.append(place_centered(MIST_CELL[0], MIST_CELL[1], art))
        sources.append("mist/mist_%02d.png" % i)
    previews["mist"], _ = write_grid(out_dir, "mist", cells, 3, 2, MIST_CELL[0], MIST_CELL[1], sources)
    print("mist: 3x2 cells of %dx%d" % MIST_CELL)

    # Sand gusts.
    cells, sources = [], []
    for i in range(1, 7):
        art = load(os.path.join(src, "sand", "sand_gust_%02d.png" % i))
        cut, bottom = fix_sand(art, i)
        if cut or bottom:
            print("  sand_gust_%02d: removed %d top-cut pieces; bottom row %d" % (i, len(cut), bottom))
        cells.append(place_centered(SAND_CELL[0], SAND_CELL[1], art))
        sources.append("sand/sand_gust_%02d.png" % i)
    previews["sand_gust"], _ = write_grid(out_dir, "sand_gust", cells, 3, 2, SAND_CELL[0], SAND_CELL[1], sources)
    print("sand_gust: 3x2 cells of %dx%d" % SAND_CELL)

    # Painted bits -> particles_small. Component indices from ndimage.label of each cluster:
    # autumn_08 keeps the three whole leaflets (2 is cut by the cell edge, 4 is a stray pink
    # petal); winter_08 keeps the flake (1) and six snowballs (0 is cut flat on top; 4-6 specks).
    autumn = load(os.path.join(src, "leaves", "autumn_08.png"))
    winter = load(os.path.join(src, "leaves", "winter_08.png"))
    a_bits = cluster_bits(autumn, [0, 1, 3])
    flake = cluster_bits(winter, [1])
    balls = cluster_bits(winter, [2, 3, 7, 9, 10, 8])
    previews["particles_small"] = patch_particles(out_dir, [
        ("autumn_leaflets", AUTUMN_BITS_FIRST, a_bits, "leaves/autumn_08.png"),
        ("snowflake_painted", SNOWFLAKES_FIRST, flake, "leaves/winter_08.png"),
        ("snowballs_painted", SNOWBALLS_FIRST, balls, "leaves/winter_08.png"),
    ])
    print("particles_small: painted bits in cells %d-%d, %d, %d-%d" % (
        AUTUMN_BITS_FIRST, AUTUMN_BITS_FIRST + 2, SNOWFLAKES_FIRST, SNOWBALLS_FIRST, SNOWBALLS_FIRST + 5))

    if preview_dir:
        os.makedirs(preview_dir, exist_ok=True)
        for name, atlas in previews.items():
            for tag, col in (("dark", (30, 30, 36, 255)), ("light", (236, 226, 200, 255))):
                bg = Image.new("RGBA", (atlas.shape[1], atlas.shape[0]), col)
                bg.alpha_composite(Image.fromarray(atlas))
                bg.convert("RGB").save(os.path.join(preview_dir, "%s_on_%s.png" % (name, tag)))


if __name__ == "__main__":
    main()
