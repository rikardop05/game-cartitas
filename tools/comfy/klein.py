"""Asset pipeline on the local ComfyUI (http://127.0.0.1:8188) for Cartitas.

Generation: FLUX.2 Klein 4B distilled (Apache-2.0), with up to 4 reference images of existing game
art so new assets keep the house style (dark riveted metal frames, parchment, gold, royal blue).
Cut-out: BiRefNet v2 (core RemoveBackground node), or a luminance key for glow FX on black.
Upscale: RealESRGAN anime 6B with alpha bleed (same approach as the 2026-12-09 upscale batch).

usage (as a module):
    from klein import generate, remove_background, luma_key, upscale
    img = generate("prompt", refs=["E:/Cartitas/assets/cards/card_cat.png"], size=(1024, 1024), seed=7)
"""
import io
import json
import time
import urllib.request
import uuid

import numpy as np
from PIL import Image, ImageFilter

API = "http://127.0.0.1:8188"
UNET = "flux-2-klein-4b-fp8.safetensors"
CLIP = "qwen_3_4b.safetensors"
VAE = "flux2-vae.safetensors"
BG_MODEL = "birefnet_v2_dis5k_bf16.safetensors"
UPSCALE_MODEL = "RealESRGAN_x4plus_anime_6B.pth"


def _post(path, data, headers):
    req = urllib.request.Request(API + path, data=data, headers=headers)
    return json.loads(urllib.request.urlopen(req).read())


def upload(img: Image.Image, name: str = "") -> str:
    name = name or f"cart_{uuid.uuid4().hex[:10]}.png"
    buf = io.BytesIO()
    img.save(buf, "PNG")
    b = "----b" + uuid.uuid4().hex
    body = (f"--{b}\r\nContent-Disposition: form-data; name=\"image\"; filename=\"{name}\"\r\n"
            f"Content-Type: image/png\r\n\r\n").encode() + buf.getvalue() + \
        f"\r\n--{b}\r\nContent-Disposition: form-data; name=\"overwrite\"\r\n\r\ntrue\r\n--{b}--\r\n".encode()
    return _post("/upload/image", body, {"Content-Type": f"multipart/form-data; boundary={b}"})["name"]


def run(wf: dict, out_node: str, timeout: float = 900.0) -> list:
    pid = _post("/prompt", json.dumps({"prompt": wf}).encode(), {"Content-Type": "application/json"})["prompt_id"]
    t0 = time.time()
    while True:
        h = json.loads(urllib.request.urlopen(f"{API}/history/{pid}").read())
        if pid in h:
            st = h[pid].get("status", {})
            if st.get("status_str") == "error":
                raise RuntimeError(json.dumps(st)[:1500])
            if h[pid].get("outputs"):
                break
        if time.time() - t0 > timeout:
            raise TimeoutError(pid)
        time.sleep(0.5)
    images = []
    for o in h[pid]["outputs"][out_node]["images"]:
        q = f"/view?filename={o['filename']}&subfolder={o['subfolder']}&type={o['type']}"
        images.append(Image.open(io.BytesIO(urllib.request.urlopen(API + q).read())))
    return images


def _flat(img: Image.Image, bg=(255, 255, 255)) -> Image.Image:
    img = img.convert("RGBA")
    base = Image.new("RGBA", img.size, bg + (255,))
    base.alpha_composite(img)
    return base.convert("RGB")


def generate(prompt: str, refs=(), size=(1024, 1024), seed: int = 1, steps: int = 4,
             ref_bg=(255, 255, 255), batch: int = 1) -> list:
    """Text to image with optional reference images (FLUX.2 Klein multi-reference).
    Returns `batch` PIL images (RGB). Size is rounded to multiples of 16."""
    w, h = (int(size[0]) // 16 * 16, int(size[1]) // 16 * 16)
    wf = {
        "unet": {"class_type": "UNETLoader", "inputs": {"unet_name": UNET, "weight_dtype": "default"}},
        "clip": {"class_type": "CLIPLoader", "inputs": {"clip_name": CLIP, "type": "flux2", "device": "default"}},
        "vae": {"class_type": "VAELoader", "inputs": {"vae_name": VAE}},
        "pos": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["clip", 0], "text": prompt}},
        "neg": {"class_type": "ConditioningZeroOut", "inputs": {"conditioning": ["pos", 0]}},
        "lat": {"class_type": "EmptyFlux2LatentImage", "inputs": {"width": w, "height": h, "batch_size": batch}},
        "sch": {"class_type": "Flux2Scheduler", "inputs": {"steps": steps, "width": w, "height": h}},
        "noise": {"class_type": "RandomNoise", "inputs": {"noise_seed": int(seed)}},
        "smp": {"class_type": "KSamplerSelect", "inputs": {"sampler_name": "euler"}},
    }
    pos, neg = ["pos", 0], ["neg", 0]
    for i, ref in enumerate(refs):
        img = ref if isinstance(ref, Image.Image) else Image.open(ref)
        name = upload(_flat(img, ref_bg))
        wf[f"ld{i}"] = {"class_type": "LoadImage", "inputs": {"image": name}}
        wf[f"sc{i}"] = {"class_type": "ImageScaleToTotalPixels",
                        "inputs": {"image": [f"ld{i}", 0], "upscale_method": "lanczos", "megapixels": 1.0, "resolution_steps": 16}}
        wf[f"en{i}"] = {"class_type": "VAEEncode", "inputs": {"pixels": [f"sc{i}", 0], "vae": ["vae", 0]}}
        wf[f"rp{i}"] = {"class_type": "ReferenceLatent", "inputs": {"conditioning": pos, "latent": [f"en{i}", 0]}}
        wf[f"rn{i}"] = {"class_type": "ReferenceLatent", "inputs": {"conditioning": neg, "latent": [f"en{i}", 0]}}
        pos, neg = [f"rp{i}", 0], [f"rn{i}", 0]
    wf["guide"] = {"class_type": "CFGGuider", "inputs": {"model": ["unet", 0], "positive": pos, "negative": neg, "cfg": 1.0}}
    wf["samp"] = {"class_type": "SamplerCustomAdvanced", "inputs": {
        "noise": ["noise", 0], "guider": ["guide", 0], "sampler": ["smp", 0], "sigmas": ["sch", 0], "latent_image": ["lat", 0]}}
    wf["dec"] = {"class_type": "VAEDecode", "inputs": {"samples": ["samp", 0], "vae": ["vae", 0]}}
    wf["save"] = {"class_type": "SaveImage", "inputs": {"images": ["dec", 0], "filename_prefix": "cartitas_gen/klein"}}
    return [im.convert("RGB") for im in run(wf, "save")]


def zimage(prompt: str, size=(1344, 768), seed: int = 1, steps: int = 8, shift: float = 3.0) -> Image.Image:
    """Text to image with Z-Image Turbo (already installed): richer painterly detail for wide
    backgrounds, where FLUX.2 Klein 4B tends to flatten. No reference images."""
    w, h = (int(size[0]) // 16 * 16, int(size[1]) // 16 * 16)
    wf = {
        "unet": {"class_type": "UNETLoader", "inputs": {"unet_name": "z_image_turbo_bf16.safetensors", "weight_dtype": "default"}},
        "clip": {"class_type": "CLIPLoader", "inputs": {"clip_name": CLIP, "type": "lumina2", "device": "default"}},
        "vae": {"class_type": "VAELoader", "inputs": {"vae_name": "ae.safetensors"}},
        "ms": {"class_type": "ModelSamplingAuraFlow", "inputs": {"model": ["unet", 0], "shift": shift}},
        "pos": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["clip", 0], "text": prompt}},
        "neg": {"class_type": "ConditioningZeroOut", "inputs": {"conditioning": ["pos", 0]}},
        "lat": {"class_type": "EmptySD3LatentImage", "inputs": {"width": w, "height": h, "batch_size": 1}},
        "ks": {"class_type": "KSampler", "inputs": {"model": ["ms", 0], "seed": int(seed), "steps": steps, "cfg": 1.0,
               "sampler_name": "res_multistep", "scheduler": "simple", "positive": ["pos", 0], "negative": ["neg", 0],
               "latent_image": ["lat", 0], "denoise": 1.0}},
        "dec": {"class_type": "VAEDecode", "inputs": {"samples": ["ks", 0], "vae": ["vae", 0]}},
        "save": {"class_type": "SaveImage", "inputs": {"images": ["dec", 0], "filename_prefix": "cartitas_gen/zimg"}},
    }
    return run(wf, "save")[0].convert("RGB")


def sdxl(prompt: str, negative: str = "", ckpt: str = "animagine-xl-4.0-opt.safetensors", size=(1024, 1024),
         seed: int = 1, steps: int = 28, cfg: float = 5.0, sampler: str = "euler_ancestral", scheduler: str = "normal",
         control_image: str | None = None, control_strength: float = 0.6, control_type: str = "canny/lineart/anime_lineart/mlsd",
         init_image: str | None = None, denoise: float = 1.0) -> Image.Image:
    """SDXL checkpoint (DreamShaper XL Turbo, Animagine XL 4.0...). Optional ControlNet Union guide
    image (keeps a pose or outline) and optional img2img start (init_image + denoise < 1)."""
    w, h = (int(size[0]) // 8 * 8, int(size[1]) // 8 * 8)
    wf = {
        "ck": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": ckpt}},
        "pos": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["ck", 1], "text": prompt}},
        "neg": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["ck", 1], "text": negative}},
        "lat": {"class_type": "EmptyLatentImage", "inputs": {"width": w, "height": h, "batch_size": 1}},
    }
    positive, negative_ref, latent = ["pos", 0], ["neg", 0], ["lat", 0]
    if init_image:
        wf["init"] = {"class_type": "LoadImage", "inputs": {"image": upload(Image.open(init_image).convert("RGB"))}}
        wf["init_s"] = {"class_type": "ImageScale", "inputs": {"image": ["init", 0], "upscale_method": "lanczos",
                        "width": w, "height": h, "crop": "center"}}
        wf["init_l"] = {"class_type": "VAEEncode", "inputs": {"pixels": ["init_s", 0], "vae": ["ck", 2]}}
        latent = ["init_l", 0]
    if control_image:
        wf["cn"] = {"class_type": "ControlNetLoader", "inputs": {"control_net_name": "controlnet-union-sdxl-promax.safetensors"}}
        wf["cnt"] = {"class_type": "SetUnionControlNetType", "inputs": {"control_net": ["cn", 0], "type": control_type}}
        wf["cimg"] = {"class_type": "LoadImage", "inputs": {"image": upload(Image.open(control_image).convert("RGB"))}}
        wf["cimg_s"] = {"class_type": "ImageScale", "inputs": {"image": ["cimg", 0], "upscale_method": "lanczos",
                        "width": w, "height": h, "crop": "center"}}
        wf["apply"] = {"class_type": "ControlNetApplyAdvanced", "inputs": {"positive": positive, "negative": negative_ref,
                       "control_net": ["cnt", 0], "image": ["cimg_s", 0], "strength": control_strength,
                       "start_percent": 0.0, "end_percent": 0.8, "vae": ["ck", 2]}}
        positive, negative_ref = ["apply", 0], ["apply", 1]
    wf["ks"] = {"class_type": "KSampler", "inputs": {"model": ["ck", 0], "seed": int(seed), "steps": steps, "cfg": cfg,
                "sampler_name": sampler, "scheduler": scheduler, "positive": positive, "negative": negative_ref,
                "latent_image": latent, "denoise": denoise}}
    wf["dec"] = {"class_type": "VAEDecode", "inputs": {"samples": ["ks", 0], "vae": ["ck", 2]}}
    wf["save"] = {"class_type": "SaveImage", "inputs": {"images": ["dec", 0], "filename_prefix": "cartitas_gen/sdxl"}}
    return run(wf, "save")[0].convert("RGB")


def sdxl_inpaint(image: Image.Image, mask: Image.Image, prompt: str, negative: str = "",
                 ckpt: str = "DreamShaperXL_Turbo_v2_1.safetensors", seed: int = 1, steps: int = 10, cfg: float = 2.0,
                 denoise: float = 0.9, sampler: str = "dpmpp_sde", scheduler: str = "karras") -> Image.Image:
    """Repaints only the white area of `mask` (same size as `image`), keeping everything else pixel-exact.
    Work on a ~1024 px crop around the defect and paste the result back with the same mask."""
    wf = {
        "ck": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": ckpt}},
        "pos": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["ck", 1], "text": prompt}},
        "neg": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["ck", 1], "text": negative}},
        "img": {"class_type": "LoadImage", "inputs": {"image": upload(image.convert("RGB"))}},
        "msk": {"class_type": "LoadImage", "inputs": {"image": upload(mask.convert("RGB"))}},
        "m": {"class_type": "ImageToMask", "inputs": {"image": ["msk", 0], "channel": "red"}},
        "enc": {"class_type": "VAEEncode", "inputs": {"pixels": ["img", 0], "vae": ["ck", 2]}},
        "nm": {"class_type": "SetLatentNoiseMask", "inputs": {"samples": ["enc", 0], "mask": ["m", 0]}},
        "ks": {"class_type": "KSampler", "inputs": {"model": ["ck", 0], "seed": int(seed), "steps": steps, "cfg": cfg,
               "sampler_name": sampler, "scheduler": scheduler, "positive": ["pos", 0], "negative": ["neg", 0],
               "latent_image": ["nm", 0], "denoise": denoise}},
        "dec": {"class_type": "VAEDecode", "inputs": {"samples": ["ks", 0], "vae": ["ck", 2]}},
        "save": {"class_type": "SaveImage", "inputs": {"images": ["dec", 0], "filename_prefix": "cartitas_gen/inpaint"}},
    }
    out = run(wf, "save")[0].convert("RGB").resize(image.size, Image.LANCZOS)
    return Image.composite(out, image.convert("RGB"), mask.convert("L"))


def remove_background(img: Image.Image, resolution: int = 1024) -> Image.Image:
    """BiRefNet v2 matte -> RGBA (straight alpha)."""
    name = upload(img.convert("RGB"))
    wf = {
        "ld": {"class_type": "LoadImage", "inputs": {"image": name}},
        "bm": {"class_type": "LoadBackgroundRemovalModel", "inputs": {"bg_removal_name": BG_MODEL}},
        "rb": {"class_type": "RemoveBackground", "inputs": {"bg_removal_model": ["bm", 0], "image": ["ld", 0], "resolution": resolution}},
        "mi": {"class_type": "MaskToImage", "inputs": {"mask": ["rb", 0]}},
        "save": {"class_type": "SaveImage", "inputs": {"images": ["mi", 0], "filename_prefix": "cartitas_gen/mask"}},
    }
    mask = run(wf, "save")[0].convert("L").resize(img.size, Image.LANCZOS)
    out = img.convert("RGBA")
    out.putalpha(mask)
    return out


def solid_cutout(img: Image.Image, resolution: int = 1024, erode: int = 3) -> Image.Image:
    """Cut-out for closed shapes (card frames, plates, medallions): BiRefNet gives the outline,
    the interior is filled so painted centres are never keyed out; the outer edge stays soft."""
    from scipy import ndimage
    a = np.asarray(remove_background(img, resolution))[..., 3].astype(np.float32) / 255.0
    solid = ndimage.binary_fill_holes(a > 0.5)
    core = ndimage.binary_erosion(solid, iterations=erode).astype(np.float32)
    alpha = np.maximum(np.where(solid, a, 0.0), core)
    out = img.convert("RGBA")
    out.putalpha(Image.fromarray((alpha * 255).astype(np.uint8)))
    return out


def finalize(img: Image.Image, side_or_size, factor: float = 2.0, solid: bool = True) -> Image.Image:
    """Cut-out + anime upscale + exact final size (int side for squares, or (w, h))."""
    rgba = solid_cutout(img) if solid else remove_background(img)
    size = (side_or_size, side_or_size) if isinstance(side_or_size, int) else tuple(side_or_size)
    return upscale(rgba, factor).resize(size, Image.LANCZOS)


def luma_key(img: Image.Image, black_point: float = 0.04, gamma: float = 1.0) -> Image.Image:
    """Glow FX painted on pure black -> straight-alpha RGBA. Alpha = max channel (screen-like),
    colour un-premultiplied so the glow keeps its hue when alpha-blended."""
    a = np.asarray(img.convert("RGB")).astype(np.float32) / 255.0
    m = a.max(axis=2)
    alpha = np.clip((m - black_point) / (1.0 - black_point), 0.0, 1.0) ** gamma
    rgb = np.where(alpha[..., None] > 1e-4, np.clip(a / np.maximum(m[..., None], 1e-4), 0, 1), 0)
    # Keep the original brightness where the paint is opaque-ish: blend the un-premultiplied
    # colour back toward the original by alpha so cores stay white-hot.
    rgb = rgb * (1.0 - alpha[..., None]) + a / np.maximum(alpha[..., None], 1e-4) * alpha[..., None]
    rgb = np.clip(rgb, 0, 1)
    out = np.dstack([rgb, alpha])
    return Image.fromarray((out * 255.0 + 0.5).astype(np.uint8), "RGBA")


def _bleed(rgba: Image.Image, passes: int = 8) -> Image.Image:
    """Fill transparent pixels with nearby colours so the upscaler sees no dark fringe."""
    im = rgba.convert("RGBA")
    rgb = np.asarray(im)[..., :3].astype(np.float32)
    a = np.asarray(im)[..., 3].astype(np.float32) / 255.0
    known = (a > 0.02).astype(np.float32)
    acc = rgb * known[..., None]
    w = known.copy()
    for _ in range(passes):
        acc = _box(acc)
        w = _box(w)
    fill = np.where(w[..., None] > 1e-3, acc / np.maximum(w[..., None], 1e-3), 0)
    out = np.where(known[..., None] > 0, rgb, fill)
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGB")


def _box(x: np.ndarray, r: int = 2) -> np.ndarray:
    k = 2 * r + 1
    pad = [(r, r), (r, r)] + [(0, 0)] * (x.ndim - 2)
    p = np.pad(x, pad, mode="edge")
    c = p.cumsum(0).cumsum(1)
    c = np.pad(c, [(1, 0), (1, 0)] + [(0, 0)] * (x.ndim - 2))
    return (c[k:, k:] - c[:-k, k:] - c[k:, :-k] + c[:-k, :-k]) / (k * k)


def _upscale_rgb(img: Image.Image, factor: float) -> Image.Image:
    name = upload(img.convert("RGB"))
    wf = {
        "ld": {"class_type": "LoadImage", "inputs": {"image": name}},
        "um": {"class_type": "UpscaleModelLoader", "inputs": {"model_name": UPSCALE_MODEL}},
        "up": {"class_type": "ImageUpscaleWithModel", "inputs": {"upscale_model": ["um", 0], "image": ["ld", 0]}},
        "sc": {"class_type": "ImageScaleBy", "inputs": {"image": ["up", 0], "upscale_method": "lanczos", "scale_by": factor / 4.0}},
        "save": {"class_type": "SaveImage", "inputs": {"images": ["sc", 0], "filename_prefix": "cartitas_gen/up"}},
    }
    return run(wf, "save")[0].convert("RGB")


def upscale(img: Image.Image, factor: float = 2.0) -> Image.Image:
    """Anime upscale; RGBA keeps a crisp alpha (alpha upscaled through the same model)."""
    if img.mode != "RGBA":
        return _upscale_rgb(img, factor)
    rgb = _upscale_rgb(_bleed(img), factor)
    a = img.getchannel("A")
    a_up = _upscale_rgb(Image.merge("RGB", (a, a, a)), factor).convert("L")
    rgb.putalpha(a_up.resize(rgb.size, Image.LANCZOS))
    return rgb
