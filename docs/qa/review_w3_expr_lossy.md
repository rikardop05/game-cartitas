# Revisão O-46 — 52 expressões do mascote: lossless → lossy q0,85 (PC)

Entrega: Forja. A/B em `docs/visual-reference/w3_expr_lossy/` (ab_*, mode0_*, mode1_* decodificadas do jogo a 920 px de altura) e cenas em `docs/visual-reference/w2x_r2/r3_*.png` x `r2after_*.png`.

## Veredito PC: APROVADO (sem artefato visível). Falta conferir no Note9.

### Medidas (refiz do zero com os mode0/mode1 completos)
| Expressão | PSNR (fg) | Alfa (max |Δ|) | px com ΔRGB>24 | Tamanho mode0 → mode1 |
|---|---|---|---|---|
| wolf_knight_0 | 31,7 dB | 0 | 3,2% | 1052 → 798 KB (−24%) |
| cat_1 | 29,7 dB | 0 | 5,9% | 864 → 719 KB (−17%) |
| owl_2 | 29,7 dB | 0 | 5,9% | 892 → 754 KB (−15%) |
| frog_3 | 32,7 dB | 0 | 2,3% | 1035 → 807 KB (−22%) |
(PSNR confere com os 29,8–32,8 dB informados.)
- **Sem halo/franja de silhueta**: o canal alfa é idêntico (Δ máx 0) nos 4; a borda externa não muda. A diferença x8 se concentra nos contornos internos (linhas pretas e bordas de metal/pelo), padrão de croma; no interior liso, Δ médio ~4 níveis.
- Ampliação 2x (wolf, cat, frog): lado a lado sem diferença perceptível; sem blocos 8x8, sem anéis de ringing nem mudança de cor. Único achado, só na diferença x8: leve deslocamento de croma em detalhes dourados pequenos (broches da capa do gato), imperceptível.
- Cenas do PC (r3 x r2after): onde o estado é o mesmo (recortes do mascote e menu), PSNR 34–43 dB e Δ médio 0,16–0,58 níveis (heroes_1 36,7 dB, heroes_2 34,5 dB; menu retrato 40,6–42,6 dB). As versões `_full` e 2 recortes (landL9_640x360, landL1_740x360) não são comparáveis: o r2after foi capturado com a pausa aberta ou outro embaralhamento/tempo (PSNR 11 e 21–27 dB), não por causa da compressão; o mascote em si aparece idêntico (mesma pose "?").

### Observação
- Os atuais ~230 px de altura na tela mantêm o artefato bem abaixo do limiar de percepção; no 2x de 4 px/dp do Note9 também deve passar, mas confirmo no aparelho quando a Forja liberar (recortes 1:1 do mascote em pose "gritando" e "?", mais as 4 expressões se der).
