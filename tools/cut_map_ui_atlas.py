"""Cuts the delivered "Ativos de UI Fantasia" sheet into assets/ui/map/*.png (lossless, native size).

The sheet is an RGB PNG with the transparency checkerboard BAKED into the pixels, so it is keyed here:
  1. background = light, low-chroma pixels connected to the sheet border (flood fill). Every item has a
     dark outline, so the fill never leaks inside (the blue pin cores, the snow on the ice lock stay);
  2. the foreground mask is eroded by 1 px; the ring of pixels that blended with the checker takes the
     colour of the nearest solid pixel (no light halo), and alpha is that mask feathered by ~0.8 px;
  3. items = connected groups of the foreground (grown by GROUP px so loose vine leaves stay with their
     item), sorted left to right on each row and named from the list below.

Outputs (assets/ui/map/): lock_stone / lock_vine / lock_ice / lock_arcane, pin_gold / pin_vine /
pin_arcane (pin core is the blue gem: alpha is kept, the face goes in front at runtime), plus the
star, the top bar and the back button group (kept for later, not used by the map yet).

Usage: python tools/cut_map_ui_atlas.py [sheet.png]
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

SHEET = "C:/Users/Ricardo/Downloads/Ativos de UI Fantasia em PNG Transparente.png"
OUT = "assets/ui/map"
LIGHT = 205      # background luminance floor
CHROMA = 22      # background max channel spread
GROUP = 1
PAD = 2
# Row 1 is the top bar (one big item); row 2 is, left to right, these names.
ROW2 = ["lock_stone", "lock_vine", "lock_ice", "lock_arcane", "pin_gold", "pin_vine", "pin_arcane", "star"]


def key(rgb):
    lum = rgb.mean(axis=2)
    chroma = rgb.max(axis=2) - rgb.min(axis=2)
    candidate = (lum >= LIGHT) & (chroma <= CHROMA)
    labels, _ = ndimage.label(candidate)
    border = set(np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]]))) - {0}
    background = np.isin(labels, list(border))
    return ~background


def cutout(rgb, solid):
    inner = ndimage.binary_erosion(solid, iterations=1)
    _, (iy, ix) = ndimage.distance_transform_edt(~inner, return_indices=True)
    colour = rgb[iy, ix]
    alpha = ndimage.gaussian_filter(inner.astype(np.float32), 0.8)
    alpha = np.where(solid, np.clip(alpha * 1.6, 0.0, 1.0), 0.0)
    out = np.dstack([colour, alpha * 255.0])
    return np.clip(out + 0.5, 0, 255).astype(np.uint8)


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else SHEET
    rgb = np.array(Image.open(path).convert("RGB")).astype(np.float32)
    solid = key(rgb)
    rgba = cutout(rgb, solid)
    labels, count = ndimage.label(ndimage.binary_dilation(solid, iterations=GROUP))
    boxes = []
    small = []
    for index, box in enumerate(ndimage.find_objects(labels), start=1):
        area = int((labels[box] == index).sum())
        (boxes if area >= 4000 else small).append((box, index))
    # Loose fragments (a stray leaf, a gem tip) join the big item whose padded box holds their centre.
    for box, index in small:
        cy = (box[0].start + box[0].stop) / 2
        cx = (box[1].start + box[1].stop) / 2
        for big, big_index in boxes:
            if big[0].start - 14 <= cy <= big[0].stop + 14 and big[1].start - 14 <= cx <= big[1].stop + 14:
                labels[labels == index] = big_index
                break
    # Row 2 = items whose centre is in the lower part; row 1 = the bar (largest, on top).
    height = rgb.shape[0]
    lower = [b for b in boxes if (b[0][0].start + b[0][0].stop) / 2 > height * 0.55]
    upper = [b for b in boxes if b not in lower]
    lower.sort(key=lambda b: b[0][1].start)
    if len(lower) != len(ROW2):
        raise SystemExit("expected %d items in the lower row, found %d" % (len(ROW2), len(lower)))
    os.makedirs(OUT, exist_ok=True)
    jobs = list(zip(ROW2, lower))
    for box, index in upper:
        jobs.append(("top_bar", (box, index)))
    for name, (box, index) in jobs:
        ys, xs = box
        y0, y1 = max(0, ys.start - PAD), min(height, ys.stop + PAD)
        x0, x1 = max(0, xs.start - PAD), min(rgb.shape[1], xs.stop + PAD)
        piece = rgba[y0:y1, x0:x1].copy()
        # Keep only this item's pixels (neighbours' stray leaves would otherwise ride along).
        own = (labels[y0:y1, x0:x1] == index)
        piece[~own, 3] = 0
        Image.fromarray(piece, "RGBA").save(os.path.join(OUT, "%s.png" % name), optimize=True)
        print("%s.png %dx%d" % (name, piece.shape[1], piece.shape[0]))


if __name__ == "__main__":
    main()
