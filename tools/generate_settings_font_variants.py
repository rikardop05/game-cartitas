"""Build padded, size-specific BMFont atlases from the shipped SettingsGlyphs atlas.

Usage: python tools/generate_settings_font_variants.py

The 80 px SettingsGlyphs source remains untouched. Each output is reconstructed glyph-by-glyph,
downsampled with premultiplied alpha, and packed with a transparent gutter for linear sampling.
The en dash is a widened copy of the hand-painted hyphen; the middle dot aliases the pack's
period glyph (whose painted vertical position is already the pack's middle-dot position).
"""

from __future__ import annotations

import re
from dataclasses import dataclass
from pathlib import Path

import numpy as np
from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
FONT_DIR = ROOT / "assets" / "ui" / "settings" / "font"
SOURCE_FNT = FONT_DIR / "settings_glyphs.fnt"
SOURCE_PNG = FONT_DIR / "settings_glyphs.png"
SIZES = (80, 48, 32, 24)
PAGE_WIDTH = 1024
GUTTER = 4
FONT_FACE = "SettingsGlyphs"


@dataclass
class Glyph:
	codepoint: int
	image: Image.Image | None
	xoffset: int
	yoffset: int
	advance: int
	x: int = 0
	y: int = 0


def premultiplied_resize(image: Image.Image, size: tuple[int, int]) -> Image.Image:
	"""LANCZOS resize without colored fringes from transparent RGB in the packed atlas."""
	rgba = np.asarray(image.convert("RGBA"), dtype=np.float32) / 255.0
	rgba[..., :3] *= rgba[..., 3:4]
	channels = [
		np.asarray(Image.fromarray(rgba[..., channel], mode="F").resize(size, Image.Resampling.LANCZOS), dtype=np.float32)
		for channel in range(4)
	]
	resized = np.clip(np.stack(channels, axis=-1), 0.0, 1.0)
	alpha = resized[..., 3:4]
	rgb = np.where(alpha > 1e-5, resized[..., :3] / np.maximum(alpha, 1e-5), 0.0)
	straight = np.concatenate((np.clip(rgb, 0.0, 1.0), alpha), axis=-1)
	out = Image.fromarray((straight * 255.0 + 0.5).astype(np.uint8), mode="RGBA")
	alpha_channel = np.array(out.getchannel("A"), copy=True)
	alpha_channel[alpha_channel < 3] = 0
	out.putalpha(Image.fromarray(alpha_channel, mode="L"))
	return out


def parse_source() -> tuple[list[str], dict[int, Glyph], Image.Image]:
	lines = SOURCE_FNT.read_text(encoding="utf-8").splitlines()
	info = next(line for line in lines if line.startswith("info "))
	common = next(line for line in lines if line.startswith("common "))
	page = Image.open(SOURCE_PNG).convert("RGBA")
	chars: dict[int, Glyph] = {}
	for line in lines:
		if not line.startswith("char "):
			continue
		values = {k: int(v) for k, v in re.findall(r"(\w+)=(-?\d+)", line)}
		codepoint = values["id"]
		w, h = values["width"], values["height"]
		image = page.crop((values["x"], values["y"], values["x"] + w, values["y"] + h)) if w and h else None
		chars[codepoint] = Glyph(codepoint, image, values["xoffset"], values["yoffset"], values["xadvance"])

	# The original period is painted at the x-height/middle-dot position, and is intentionally
	# duplicated rather than redrawn in a different style.
	period = chars[ord(".")]
	chars[0x00B7] = Glyph(0x00B7, period.image.copy() if period.image else None,
		period.xoffset, period.yoffset, period.advance)

	# Lengthen the painted hyphen to the common en-dash proportion while preserving its ink and baseline.
	hyphen = chars[ord("-")]
	assert hyphen.image is not None
	hw, hh = hyphen.image.size
	dash_width = max(hw + 1, int(round(hw * 1.45)))
	dash_image = premultiplied_resize(hyphen.image, (dash_width, hh))
	dash_advance = max(hyphen.advance + 1, int(round(hyphen.advance * 1.4)))
	chars[0x2013] = Glyph(0x2013, dash_image,
		int(round((dash_advance - dash_width) * 0.5)), hyphen.yoffset, dash_advance)
	return [info, common], chars, page


def pack(size: int, headers: list[str], glyphs: dict[int, Glyph]) -> None:
	ratio = float(size) / 80.0
	resized: dict[int, tuple[Glyph, Image.Image] | Glyph] = {}
	for codepoint, src in glyphs.items():
		advance = int(round(src.advance * ratio))
		if src.image is None:
			resized[codepoint] = Glyph(codepoint, None, int(round(src.xoffset * ratio)),
				int(round(src.yoffset * ratio)), advance)
			continue
		w = max(1, int(round(src.image.width * ratio)))
		h = max(1, int(round(src.image.height * ratio)))
		image = src.image.copy() if size == 80 and image_is_sized(src.image, w, h) else premultiplied_resize(src.image, (w, h))
		glyph = Glyph(codepoint, image, int(round(src.xoffset * ratio)),
			int(round(src.yoffset * ratio)), advance)
		resized[codepoint] = (glyph, image)

	entries = [item for item in resized.values() if isinstance(item, tuple)]
	entries.sort(key=lambda pair: -(pair[1].height + GUTTER * 2))
	x = y = GUTTER
	shelf_height = 0
	for glyph, image in entries:
		box_w, box_h = image.width + GUTTER * 2, image.height + GUTTER * 2
		if x + box_w + GUTTER > PAGE_WIDTH:
			x = GUTTER
			y += shelf_height + GUTTER
			shelf_height = 0
		glyph.x = x + GUTTER
		glyph.y = y + GUTTER
		x += box_w + GUTTER
		shelf_height = max(shelf_height, box_h)
	page_height = 1 << (y + shelf_height + GUTTER - 1).bit_length()
	page = Image.new("RGBA", (PAGE_WIDTH, page_height), (0, 0, 0, 0))
	for glyph, image in entries:
		page.alpha_composite(image, (glyph.x, glyph.y))

	font_dir = FONT_DIR
	stem = f"settings_glyphs_{size}"
	page.save(font_dir / f"{stem}.png", optimize=True)
	(font_dir / f"{stem}.png.import").write_text("[remap]\n\nimporter=\"skip\"\n", encoding="utf-8")

	common_match = re.search(r"lineHeight=(-?\d+) base=(-?\d+)", headers[1])
	assert common_match is not None
	line_height = int(round(int(common_match.group(1)) * ratio))
	base = int(round(int(common_match.group(2)) * ratio))
	spacing = max(1, int(round(2 * ratio)))
	info = (f'info face="{FONT_FACE}" size={size} bold=0 italic=0 charset="" unicode=1 '
		f'stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing={spacing},{spacing} outline=0')
	common = (f"common lineHeight={line_height} base={base} scaleW={PAGE_WIDTH} scaleH={page_height} "
		"pages=1 packed=0 alphaChnl=0 redChnl=0 greenChnl=0 blueChnl=0")
	lines = [info, common, f'page id=0 file="{stem}.png"', f"chars count={len(resized)}"]
	for codepoint in sorted(resized):
		item = resized[codepoint]
		if isinstance(item, tuple):
			glyph, image = item
			w, h = image.size
			lines.append(
				f"char id={glyph.codepoint} x={glyph.x} y={glyph.y} width={w} height={h} "
				f"xoffset={glyph.xoffset} yoffset={glyph.yoffset} xadvance={glyph.advance} page=0 chnl=15"
			)
		else:
			glyph = item
			lines.append(
				f"char id={glyph.codepoint} x=0 y=0 width=0 height=0 xoffset=0 yoffset=0 "
				f"xadvance={glyph.advance} page=0 chnl=15"
			)
	(font_dir / f"{stem}.fnt").write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
	print(f"{stem}: {len(resized)} glyphs, atlas {PAGE_WIDTH}x{page_height}, gutter {GUTTER}px")


def image_is_sized(image: Image.Image, width: int, height: int) -> bool:
	return image.width == width and image.height == height


def main() -> None:
	if not SOURCE_FNT.exists() or not SOURCE_PNG.exists():
		raise SystemExit(f"SettingsGlyphs source files not found: {SOURCE_FNT} / {SOURCE_PNG}")
	headers, glyphs, _page = parse_source()
	for size in SIZES:
		pack(size, headers, glyphs)


if __name__ == "__main__":
	main()
