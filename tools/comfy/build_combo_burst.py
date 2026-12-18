"""Builds the combo explosion sprite sheet from painted FX layers (generated on black with FLUX.2
Klein, see tools/comfy/klein.py) by animating them procedurally, so every frame stays on model.

usage: python build_combo_burst.py <layers_dir> <out_png> [frames=24] [cols=8] [cell=384]

Layers (PNG on pure black): core, rays, ring, dust, sparkles, leaves. Glow layers are luma-keyed
(alpha = brightness); the leaves are keyed hard and split into single leaves that fly outward.
Timeline (t in 0..1): shockwave rings expand, the core flashes white-hot near t=0.22, rays spin,
dust blooms then drifts and fades, sparkles twinkle, leaves burst out and fall.
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from klein import luma_key  # noqa: E402


def ease_out(x):
    x = min(max(x, 0.0), 1.0)
    return 1.0 - (1.0 - x) ** 3


def ramp(t, a, b):
    if b <= a:
        return 1.0 if t >= b else 0.0
    return min(max((t - a) / (b - a), 0.0), 1.0)


def env(t, t_in, t_peak, t_hold, t_out):
    """0 before t_in, rises to 1 at t_peak, holds until t_hold, falls to 0 at t_out."""
    if t < t_in or t > t_out:
        return 0.0
    if t < t_peak:
        return ramp(t, t_in, t_peak)
    if t <= t_hold:
        return 1.0
    return 1.0 - ramp(t, t_hold, t_out)


def load_glow(path, black=0.05, gamma=1.0):
    return luma_key(Image.open(path), black_point=black, gamma=gamma)


def load_hard(path, lo=0.10, hi=0.22):
    a = np.asarray(Image.open(path).convert("RGB")).astype(np.float32) / 255.0
    m = a.max(axis=2)
    alpha = np.clip((m - lo) / (hi - lo), 0.0, 1.0)
    out = np.dstack([a, alpha])
    return Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA")


def split_leaves(img: Image.Image, min_px=400):
    a = np.asarray(img)[..., 3] > 40
    lab, n = ndimage.label(a)
    leaves = []
    for i, sl in enumerate(ndimage.find_objects(lab)):
        if sl is None:
            continue
        mask = lab[sl] == (i + 1)
        if mask.sum() < min_px:
            continue
        crop = np.asarray(img)[sl].copy()
        crop[..., 3] = np.where(mask, crop[..., 3], 0)
        leaves.append(Image.fromarray(crop, "RGBA"))
    return leaves


def place(canvas, layer, scale, alpha, rot=0.0, center=None, cell=384):
    if alpha <= 0.003 or scale <= 0.01:
        return
    side = max(2, int(cell * scale))
    im = layer.resize((side, int(side * layer.height / layer.width)), Image.LANCZOS)
    if rot:
        im = im.rotate(rot, resample=Image.BICUBIC, expand=True)
    if alpha < 1.0:
        a = np.asarray(im).copy()
        a[..., 3] = (a[..., 3].astype(np.float32) * alpha).astype(np.uint8)
        im = Image.fromarray(a, "RGBA")
    cx, cy = center if center else (cell / 2, cell / 2)
    x, y = int(cx - im.width / 2), int(cy - im.height / 2)
    canvas.alpha_composite(im, (x, y)) if (x >= 0 and y >= 0 and x + im.width <= cell and y + im.height <= cell) \
        else _composite_clipped(canvas, im, x, y)


def _composite_clipped(canvas, im, x, y):
    big = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    big.paste(im, (x, y), im)
    canvas.alpha_composite(big)


def cream(layer: Image.Image, amount: float) -> Image.Image:
    """Lifts the painted dust toward warm cream so it never reads as dark smoke."""
    a = np.asarray(layer).astype(np.float32)
    a[..., :3] = a[..., :3] * (1 - amount) + np.array([250.0, 236.0, 205.0]) * amount
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


def white_hot(layer: Image.Image, amount: float) -> Image.Image:
    if amount <= 0:
        return layer
    a = np.asarray(layer).astype(np.float32)
    a[..., :3] = a[..., :3] + (255.0 - a[..., :3]) * amount
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


def build(layers_dir, out_png, frames=24, cols=8, cell=384):
    L = {k: os.path.join(layers_dir, k + ".png") for k in ("core", "rays", "ring", "dust", "sparkles", "leaves")}
    core = load_glow(L["core"], 0.04)
    rays = load_glow(L["rays"], 0.05)
    ring = load_glow(L["ring"], 0.05)
    dust = cream(load_hard(L["dust"], 0.06, 0.42), 0.45)
    sparkles = load_glow(L["sparkles"], 0.06)
    leaves = split_leaves(load_hard(L["leaves"]))
    rng = np.random.default_rng(7)
    leaf_paths = []
    for i in range(8):
        lf = leaves[i % len(leaves)]
        ang = (i / 8.0) * 2 * math.pi + rng.uniform(-0.25, 0.25)
        leaf_paths.append({"leaf": lf, "ang": ang, "dist": rng.uniform(0.36, 0.47), "spin": rng.uniform(-260, 260),
                           "rot0": rng.uniform(0, 360), "size": rng.uniform(0.09, 0.12), "delay": rng.uniform(0.20, 0.28)})
    rows = math.ceil(frames / cols)
    sheet = Image.new("RGBA", (cols * cell, rows * cell), (0, 0, 0, 0))
    for f in range(frames):
        t = f / (frames - 1)
        c = Image.new("RGBA", (cell, cell), (0, 0, 0, 0))
        # Dust bloom (behind everything), drifts outward and fades.
        place(c, dust, 0.45 + 0.6 * ease_out(ramp(t, 0.08, 0.9)), 0.9 * env(t, 0.10, 0.32, 0.50, 0.88), rot=-25 * t, cell=cell)
        # Two shockwave rings.
        place(c, ring, 0.12 + 1.05 * ease_out(ramp(t, 0.0, 0.55)), env(t, 0.0, 0.05, 0.18, 0.55), cell=cell)
        place(c, ring, 0.10 + 0.95 * ease_out(ramp(t, 0.16, 0.75)), 0.8 * env(t, 0.16, 0.22, 0.34, 0.75), rot=40, cell=cell)
        # Rays spin and stretch, strongest around the flash.
        place(c, rays, 0.35 + 0.70 * ease_out(ramp(t, 0.04, 0.45)), env(t, 0.04, 0.18, 0.34, 0.62), rot=-30 * t, cell=cell)
        # Core: grows fast, flashes white-hot, then shrinks and fades.
        grow = ease_out(ramp(t, 0.0, 0.24))
        shrink = ramp(t, 0.36, 0.78)
        core_scale = (0.22 + 0.78 * grow) * (1.0 - 0.55 * shrink)
        flash = env(t, 0.14, 0.22, 0.26, 0.40)
        place(c, white_hot(core, 0.65 * flash), core_scale, max(0.55, env(t, 0.0, 0.06, 0.42, 0.80)) if t < 0.06 else env(t, 0.0, 0.06, 0.42, 0.80), rot=12 * t, cell=cell)
        # Sparkles expand and twinkle.
        tw = 0.75 + 0.25 * math.sin(f * 2.3)
        place(c, sparkles, 0.55 + 0.6 * ease_out(ramp(t, 0.12, 1.0)), tw * env(t, 0.12, 0.3, 0.7, 1.0), rot=20 * t, cell=cell)
        # Leaves burst out, spin and fall a little.
        for p in leaf_paths:
            lt = ramp(t, p["delay"], 1.0)
            if lt <= 0:
                continue
            r = (0.16 + (p["dist"] - 0.16) * ease_out(lt)) * cell  # born at the core's rim, not on it
            fall = 0.10 * cell * lt * lt
            cx = cell / 2 + math.cos(p["ang"]) * r
            cy = cell / 2 + math.sin(p["ang"]) * r + fall
            a = env(t, p["delay"], p["delay"] + 0.06, 0.72, 1.0)
            place(c, p["leaf"], p["size"] * (0.6 + 0.4 * ease_out(lt * 2)), a, rot=p["rot0"] + p["spin"] * lt, center=(cx, cy), cell=cell)
        sheet.alpha_composite(c, ((f % cols) * cell, (f // cols) * cell))
    sheet.save(out_png)
    meta = {"texture": "res://assets/ui/fx/combo_burst/combo_burst.png", "hframes": cols, "vframes": rows,
            "frame_count": frames, "cell_size": [cell, cell], "explosion_centre_in_cell": [cell / 2, cell / 2],
            "peak_span": 0.95, "source": "tools/comfy/build_combo_burst.py (FLUX.2 Klein 4B painted layers, luma-keyed)"}
    with open(os.path.splitext(out_png)[0] + ".json", "w", encoding="utf-8") as fh:
        json.dump(meta, fh, indent=2)
    return sheet


if __name__ == "__main__":
    args = sys.argv[1:]
    build(args[0], args[1], *(int(a) for a in args[2:5]))
