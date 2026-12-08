# Revisão W3.1 rodada 2 — ETC2 nos fundos opacos, sem mipmaps (Forja) — Lupa, QA — 08/12/2026

Pares: `E:/Cartitas_w31/docs/visual-reference/w3_1_compression_r2/{base,w31}` (30+30: collection, level5, map, menu e settings × 360x640, 640x360 e 720x1480 × PT/EN).

**Veredito: APROVADO, com 1 observação para conferir no aparelho.**

## Números (PSNR base→w31, diferença média por canal)
| Tela | PSNR | média |
|---|---|---|
| collection | 28.5–29.3 dB | 2.9–3.6 |
| level5 | 26.6–28.6 dB | 3.2–4.5 |
| map | 24.1–24.8 dB | 7.2–7.8 |
| menu / settings | 19.3–20.0 dB | 12.2–14.7 |

- Menu e settings: confirmei que a diferença não é só compressão. O fundo do menu está deslocado 1 px na vertical entre as duas capturas (ao alinhar com dy=−1, o PSNR de um recorte do fundo sobe de 17.7 para 21.0 dB), e o heatmap marca as bordas do fundo inteiro, não só as folhas. É o movimento do ambiente (paralaxe/balanço). Com o fundo fixo, o menu ainda não é um par limpo, mas a comparação visual vale.

## Banding (ETC2)
- Mapa, água e cachoeira (360x640, 3x): sem faixas, e a espuma e os reflexos estão iguais. **OK.**
- Mapa, céu (720x1480, 2x): gradiente liso, sem degraus. **OK.**
- Level 5 (fundo de outono, 640x360): sem diferença visível. **OK.**

## Serrilhado (sem mipmaps)
- Energia de borda (FIND_EDGES) w31/base: collection 1.03–1.04, level5 1.02, map 1.05, menu 1.05–1.14, settings 1.13. Ou seja, um pouco mais nítido/ruidoso, como esperado sem mipmaps.
- Collection 360x640 (3x): globo, tecido e moldura sem serrilhado perceptível. **OK.**
- Menu 360x640 (3x): o castelo e as nuvens ficam iguais em leitura.

## Observação (conferir no Note9, não bloqueia)
- Menu 720x1480, ampliado 2x: no céu ao redor do castelo aparecem manchas leves em blocos de 4x4 (ETC2), e as bordas das torres ficam um pouco mais duras. Em 1x não se nota. O Note9 mostra a 1080x2220, ~1.5x desta captura. Conferir no aparelho, em movimento, que (a) as manchas do céu não aparecem e (b) o fundo do menu, que balança, não cintila sem mipmaps. Se cintilar, voltar os mipmaps só no fundo do menu (e no de settings, que é o mesmo).

Heróis, cartas e o pino do herói seguem lossless (rodada 1, sem mudança).
