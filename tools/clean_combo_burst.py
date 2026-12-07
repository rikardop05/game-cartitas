"""Cleans the combo explosion board and cuts its 16 frames into a uniform, centre-aligned grid.

Usage: python tools/clean_combo_burst.py <combo_explosion_sprite_sheet.png> [out_dir] [preview_dir]

The painted board (2172x724, 2 rows x 8 frames) carries a white semi-transparent haze over the
whole background (near-neutral, bright, alpha up to ~170) and stray low-alpha specks along the
top edge. The haze is keyed out with smooth ramps on three cues at once - low saturation, high
brightness and alpha below the solid paint - so the warm gold/orange glow, the green leaves, the
beige dust and the solid white-hot core (alpha ~250) survive.

Frames are then aligned on the explosion centre so the animation does not jitter: the board's
rows are not registered to each other (row 2 sits ~30 px higher), so each frame's anchor is the
centre of its glow (alpha-weighted warm/bright pixels), smoothed along the sequence.
"""
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

COLS, ROWS = 8, 2
OUT_SIDE = 256           # cell side of the output frames (square)
GUTTER = 4               # clear border kept inside each output cell
TOP_BAND = 150          # board rows with scan artifacts along the top edge


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def haze_field(a, pure):
    """Smooth haze alpha everywhere, interpolated from the pure-haze pixels (normalized
    convolution, widening until every pixel is covered)."""
    est = np.zeros_like(a)
    have = np.zeros_like(a, bool)
    for sigma in (6, 16, 40, 100):
        w = ndimage.gaussian_filter(pure.astype(np.float32), sigma)
        v = ndimage.gaussian_filter(np.where(pure, a, 0.0).astype(np.float32), sigma)
        ok = (w > 0.05) & ~have
        est[ok] = v[ok] / w[ok]
        have |= ok
    est[~have] = np.median(a[pure])
    return est


def clean(rgba):
    """Soft key of the haze. Measured on the board: haze (240,240,236) at alpha 28-170, and a
    denser cream film around each burst (~(252,243,222), saturation 27-30, alpha ~180-200).
    Kept: the gold/orange glow (saturation >= 60), beige dust (darker: min channel 146-180),
    green leaves, and the white-hot core (alpha >= 245)."""
    f = rgba.astype(np.float32)
    rgb, a = f[..., :3], f[..., 3]
    sat = rgb.max(-1) - rgb.min(-1)
    bright = rgb.min(-1)
    neutral = 1.0 - smoothstep(20.0, 50.0, sat)           # 1 = white/cream, 0 = coloured
    light = smoothstep(190.0, 215.0, bright)               # 1 = very light (dust is darker)
    thin = 1.0 - smoothstep(200.0, 245.0, a)               # 0 = solid paint / hot core
    key = neutral * light * thin
    a2 = a * (1.0 - key)
    # The board's top band carries grey/black scan artifacts: there only coloured paint (the
    # gold rays of the peak frames reach it) or solid paint stays.
    band = np.zeros_like(a2, bool)
    band[:TOP_BAND] = True
    a2 = np.where(band & (sat < 40.0) & (a < 220.0), 0.0, a2)
    # Grey scan lines elsewhere: neutral, not light, not solid (the beige dust has sat >= 35).
    a2 = np.where((sat < 22.0) & (bright < 190.0) & (a < 200.0), 0.0, a2)
    # Faint neutral film left after the ramps (glow tails are coloured, so they stay).
    a2 = np.where((sat < 30.0) & (a2 < 40.0), 0.0, a2)
    a2 = np.where(a2 < 12.0, 0.0, a2)                      # specks
    out = rgba.copy()
    out[..., 3] = np.clip(a2 + 0.5, 0, 255).astype(np.uint8)
    out[..., :3] = np.where(out[..., 3:4] == 0, 0, rgba[..., :3])
    return out


def split_frames(cleaned, boxes, reach=70):
    """Each frame = the visible components whose centroid falls in its board box, taken from a
    window `reach` px larger so glows that cross the box edge are not cut."""
    a = cleaned[..., 3]
    H, W = a.shape
    # Seeds: each frame's solid paint inside its own box (10 px in from the edges). Every visible
    # pixel then belongs to the frame whose solid paint is nearest (glows crossing a box edge
    # follow their own burst; merged neighbours are split between them).
    seeds = np.zeros((H, W), np.int32)
    for k, (x0, y0, x1, y1) in enumerate(boxes):
        s = np.zeros((H, W), bool)
        s[y0 + 10:y1 - 10, x0 + 10:x1 - 10] = a[y0 + 10:y1 - 10, x0 + 10:x1 - 10] > 200
        seeds[s] = k + 1
    _, (iy, ix) = ndimage.distance_transform_edt(seeds == 0, return_indices=True)
    nearest = seeds[iy, ix] - 1
    frames = []
    for k, (x0, y0, x1, y1) in enumerate(boxes):
        wx0, wy0 = max(0, x0 - reach), max(0, y0 - reach)
        wx1, wy1 = min(W, x1 + reach), min(H, y1 + reach)
        win = cleaned[wy0:wy1, wx0:wx1].copy()
        mine = nearest[wy0:wy1, wx0:wx1] == k
        win[..., 3] = np.where(mine, win[..., 3], 0)
        # Pad back to a common window size (box + 2*reach) with the box at the same spot.
        full = np.zeros((y1 - y0 + 2 * reach, x1 - x0 + 2 * reach, 4), np.uint8)
        full[wy0 - (y0 - reach):wy1 - (y0 - reach), wx0 - (x0 - reach):wx1 - (x0 - reach)] = win
        frames.append(full)
    return frames


def frame_boxes(w, h):
    fw, fh = w / float(COLS), h / float(ROWS)
    return [(int(round(c * fw)), int(round(r * fh)), int(round((c + 1) * fw)), int(round((r + 1) * fh)))
            for r in range(ROWS) for c in range(COLS)]


def core_centre(frame):
    """Centre of the largest white-hot core blob (None if the frame has none)."""
    core = (frame[..., :3].min(-1) > 245) & (frame[..., 3] > 235)
    lab, n = ndimage.label(core)
    if n == 0:
        return None
    sizes = ndimage.sum(core, lab, range(1, n + 1))
    ys, xs = np.nonzero(lab == int(np.argmax(sizes)) + 1)
    return np.array([xs.mean(), ys.mean()])


def main():
    src = sys.argv[1]
    out_dir = sys.argv[2] if len(sys.argv) > 2 else "assets/ui/fx/combo_burst"
    preview_dir = sys.argv[3] if len(sys.argv) > 3 else None
    os.makedirs(out_dir, exist_ok=True)
    rgba = np.asarray(Image.open(src).convert("RGBA"))
    cleaned = clean(rgba)
    h, w = cleaned.shape[:2]
    boxes = frame_boxes(w, h)
    frames = split_frames(cleaned, boxes)
    # The painted rise (ground ring -> burst overhead) is kept; only the row-to-row registration
    # is fixed. Across the row seam (frames 7 -> 8) the white core should keep moving the way it
    # does on either side; the rest of the jump is the board's row offset.
    cores = [core_centre(f) for f in frames]
    last, first = COLS - 1, COLS
    natural = ((cores[last] - cores[last - 1]) + (cores[first + 1] - cores[first])) / 2.0
    row_offset = (cores[first] - cores[last]) - natural
    anchors = np.zeros((len(frames), 2))
    anchors[COLS:] = row_offset                       # anchor = per-frame shift to undo
    smooth = anchors
    peak = (cores[last] + cores[first] - row_offset) / 2.0   # explosion centre at its peak
    target = peak
    # Common canvas: every frame shifted so its anchor lands on `target`, then one crop that
    # holds all visible pixels of all frames.
    fh, fw = max(f.shape[0] for f in frames), max(f.shape[1] for f in frames)
    margin = 80
    canvas_frames = []
    for f, anc in zip(frames, smooth):
        c = np.zeros((fh + 2 * margin, fw + 2 * margin, 4), np.uint8)
        dx, dy = int(round(-anc[0])) + margin, int(round(-anc[1])) + margin
        c[dy:dy + f.shape[0], dx:dx + f.shape[1]] = f
        canvas_frames.append(c)
    stack = np.stack([c[..., 3] for c in canvas_frames]).max(axis=0)
    ys, xs = np.nonzero(stack > 0)
    cx, cy = target[0] + margin, target[1] + margin
    # Square crop centred on the explosion centre, large enough for every frame.
    half = int(np.ceil(max(cx - xs.min(), xs.max() + 1 - cx, cy - ys.min(), ys.max() + 1 - cy)))
    x0, y0 = int(round(cx)) - half, int(round(cy)) - half
    side = 2 * half
    scale = (OUT_SIDE - 2 * GUTTER) / float(side)
    inner = OUT_SIDE - 2 * GUTTER
    atlas = np.zeros((ROWS * OUT_SIDE, COLS * OUT_SIDE, 4), np.uint8)
    for i, c in enumerate(canvas_frames):
        crop = np.zeros((side, side, 4), np.uint8)
        sx0, sy0 = max(0, x0), max(0, y0)
        sx1, sy1 = min(c.shape[1], x0 + side), min(c.shape[0], y0 + side)
        crop[sy0 - y0:sy1 - y0, sx0 - x0:sx1 - x0] = c[sy0:sy1, sx0:sx1]
        p = crop.astype(np.float32) / 255.0
        p[..., :3] *= p[..., 3:4]
        chans = [np.asarray(Image.fromarray(p[..., k]).resize((inner, inner), Image.LANCZOS)) for k in range(4)]
        p = np.clip(np.stack(chans, -1), 0, 1)
        rgb = np.where(p[..., 3:4] > 1e-4, p[..., :3] / np.maximum(p[..., 3:4], 1e-4), 0)
        img = (np.concatenate([np.clip(rgb, 0, 1), p[..., 3:4]], -1) * 255 + 0.5).astype(np.uint8)
        img[..., 3] = np.where(img[..., 3] < 3, 0, img[..., 3])
        gx, gy = (i % COLS) * OUT_SIDE + GUTTER, (i // COLS) * OUT_SIDE + GUTTER
        atlas[gy:gy + inner, gx:gx + inner] = img
    Image.fromarray(atlas).save(os.path.join(out_dir, "combo_burst.png"), optimize=True)
    meta = {"texture": "res://assets/ui/fx/combo_burst/combo_burst.png", "hframes": COLS, "vframes": ROWS,
            "frame_count": COLS * ROWS, "cell_size": [OUT_SIDE, OUT_SIDE],
            "explosion_centre_in_cell": [OUT_SIDE / 2.0, OUT_SIDE / 2.0],
            "source_px_per_cell_px": round(1.0 / scale, 4),
            "row_offset_corrected_source_px": [round(float(v), 1) for v in row_offset]}
    with open(os.path.join(out_dir, "combo_burst.json"), "w", encoding="utf-8") as fh_:
        json.dump(meta, fh_, indent=1)
        fh_.write("\n")
    print("crop side %d px -> %d (scale %.3f); row 2 offset undone (%.1f, %.1f); peak centre (%.1f, %.1f)" % (
        side, OUT_SIDE, scale, row_offset[0], row_offset[1], peak[0], peak[1]))
    for i, c in enumerate(cores):
        if c is not None:
            fixed = c - anchors[i]
            print("  frame %2d core (%.1f, %.1f)" % (i, fixed[0], fixed[1]))
    if preview_dir:
        os.makedirs(preview_dir, exist_ok=True)
        Image.fromarray(cleaned).save(os.path.join(preview_dir, "combo_cleaned_sheet.png"))
        for tag, col in (("dark", (40, 36, 52, 255)), ("light", (236, 226, 200, 255))):
            bg = Image.new("RGBA", (atlas.shape[1], atlas.shape[0]), col)
            bg.alpha_composite(Image.fromarray(atlas))
            bg.convert("RGB").save(os.path.join(preview_dir, "combo_atlas_on_%s.png" % tag))


if __name__ == "__main__":
    main()
