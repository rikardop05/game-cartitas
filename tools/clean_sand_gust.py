"""Removes the painted pebbles from assets/fx/ambient/sand_gust.png (3x2 cells of 768x256), keeping
the veil and the filaments. On screen a gust is drawn at 0.3-0.45 x, so a 25x35 px pebble became a
flying coin; anything whose largest side is >= MAX_KEEP px in the art (about 4 px on screen) goes.

How: in every cell, find compact, solid blobs (alpha >= 170/200/225/240, fill >= 0.55, aspect <= 2.6,
mean alpha >= 190, side <= 60 px). Veil bands and filaments are large or thin and never match.
The blob (grown by GROW px, which also takes its anti-aliased rim: no halo) is erased and refilled
from the surrounding veil with a normalised gaussian blur of the neighbouring pixels, so a pebble that
sat inside the veil leaves smooth veil (no hole, no flat cut) and one in empty air just disappears.

Idempotent: running it again finds nothing. NOTE: tools/build_env_atlases.py rebuilds sand_gust.png
from the painted pack WITH the pebbles, so run this script after it.

Usage: python tools/clean_sand_gust.py [atlas.png]
"""
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

ATLAS = "assets/fx/ambient/sand_gust.png"
CELL = (768, 256)
GRID = (3, 2)
THRESHOLDS = (170, 200, 225, 240)
MAX_KEEP = 10      # art px; the specks under this stay (about 3-4 px on screen)
MAX_SIDE = 60
GROW = 4
SIGMA = 7.0


def pebbles(alpha):
    """Mask of the compact solid blobs of one cell whose largest side is >= MAX_KEEP."""
    found = np.zeros(alpha.shape, bool)
    for threshold in THRESHOLDS:
        labels, count = ndimage.label(alpha >= threshold)
        for index, box in enumerate(ndimage.find_objects(labels), start=1):
            height = box[0].stop - box[0].start
            width = box[1].stop - box[1].start
            side = max(width, height)
            if side < MAX_KEEP or side > MAX_SIDE:
                continue
            mask = labels[box] == index
            area = int(mask.sum())
            if area < 30 or area / float(width * height) < 0.55:
                continue
            if side / float(max(1, min(width, height))) > 2.6:
                continue
            if alpha[box][mask].mean() < 190:
                continue
            found[box] |= mask
    return found


def clean_cell(cell):
    alpha = cell[..., 3]
    found = pebbles(alpha)
    if not found.any():
        return cell, 0
    erase = ndimage.binary_dilation(found, iterations=GROW)
    keep = (~erase).astype(np.float32)
    premultiplied = cell.copy()
    premultiplied[..., :3] *= (alpha[..., None] / 255.0)
    weight = ndimage.gaussian_filter(keep, SIGMA)
    filled = np.empty_like(premultiplied)
    for channel in range(4):
        filled[..., channel] = ndimage.gaussian_filter(premultiplied[..., channel] * keep, SIGMA) / np.maximum(weight, 1e-4)
    # Feather the patch edge so it blends into the untouched pixels (no hard seam).
    blend = ndimage.gaussian_filter(erase.astype(np.float32), 1.2)[..., None]
    patched = premultiplied * (1.0 - blend) + filled * blend
    out = cell.copy()
    new_alpha = np.clip(patched[..., 3], 0.0, 255.0)
    out[..., 3] = new_alpha
    safe = np.maximum(new_alpha, 1.0)[..., None]
    out[..., :3] = np.clip(patched[..., :3] * 255.0 / safe, 0.0, 255.0)
    out[new_alpha < 1.0, :3] = 0.0
    labels, count = ndimage.label(found)
    return out, count


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else ATLAS
    image = np.array(Image.open(path).convert("RGBA")).astype(np.float32)
    removed = 0
    for row in range(GRID[1]):
        for col in range(GRID[0]):
            ys = slice(row * CELL[1], (row + 1) * CELL[1])
            xs = slice(col * CELL[0], (col + 1) * CELL[0])
            cell, count = clean_cell(image[ys, xs])
            image[ys, xs] = cell
            removed += count
            print("cell %d: %d pebble blobs removed" % (row * GRID[0] + col, count))
    Image.fromarray(np.clip(image + 0.5, 0, 255).astype(np.uint8), "RGBA").save(path, optimize=True)
    print("done: %d blobs removed in %s" % (removed, path))


if __name__ == "__main__":
    main()
