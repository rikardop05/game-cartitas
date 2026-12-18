# Note9 Settings typography measurements

Capture window: 1080×2220, `canvas_items`, design size 360×640, final render transform 3×. The before render reproduces the previous full-atlas bitmap font, original portrait panel width, and pre-fix text insets. Crops are native screenshot pixels with no resize.

| Locale | Text | Before left/right (% of plate miolo) | Before vertical offset (px) | After left/right (% of plate miolo) | After vertical offset (px) |
|---|---|---:|---:|---:|---:|
| PT | Configurações | 5.42 / 5.58 | −0.67 | 10.01 / 10.01 | 0.00 |
| PT | Idioma: Português | 11.62 / 11.53 | −0.30 | 17.25 / 17.25 | 0.00 |
| PT | Orientação: Paisagem | 4.53 / 4.63 | −0.60 | 11.27 / 11.27 | 0.00 |
| PT | Som | 41.79 / 41.59 | −2.10 | 42.91 / 42.91 | 0.00 |
| PT | Vídeo | 37.73 / 37.92 | −2.10 | 39.64 / 39.64 | 0.00 |
| PT | Apagar progresso | 7.82 / 8.26 | +0.90 | 10.97 / 10.97 | 0.00 |
| EN | Settings | 6.32 / 5.39 | 0.00 | 10.01 / 10.01 | 0.00 |
| EN | Language: English | 10.50 / 10.40 | 0.00 | 18.52 / 18.52 | 0.00 |
| EN | Orientation: Landscape | 0.14 / 0.33 | −0.30 | 10.41 / 10.41 | 0.00 |
| EN | Sound | 36.65 / 36.26 | −2.40 | 39.23 / 39.23 | 0.00 |
| EN | Display | 34.06 / 34.36 | 0.00 | 37.34 / 37.34 | 0.00 |
| EN | Reset progress | 14.68 / 15.00 | +0.30 | 19.52 / 19.52 | 0.00 |

All after rows meet the 10% per-side inner-miolo clearance; `Orientation: Landscape` is the narrowest at 10.41% per side in English and 11.27% in Portuguese. The title also meets the 10% threshold after widening its header plate to the available body width. All after rows are visually centered within 2 physical pixels.

Full screens: `before_pt_portrait_1080x2220_options.png`, `before_en_portrait_1080x2220_options.png`, and matching `after_*` files in this directory. Native 1:1 line crops use `{before|after}_{pt|en}_{settings|languagebutton|orientationbutton|soundpagebutton|displaypagebutton|resetbutton}_1to1.png`.
