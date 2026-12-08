# Revisão W3.1 — Compressão de texturas, rodada 1 (Forja) — Lupa, QA — 08/12/2026

Pares: `E:\Cartitas_w31\docs\visual-reference\w3_1_compression\{base,w31}` (30 + 30: menu, settings, map, collection e level5 em 640x360, 360x640 e 720x1480, PT/EN).

**Veredito: APROVADO (rodada 1). Sem perda visível.**

## Medição (PSNR base × w31, % de px com Δ>40)
| Tela | PSNR | Δ>40 | Leitura |
|---|---|---|---|
| collection | 28.5–29.3 dB | 1.9–2.5% | Determinística. O mapa de diferenças mostra **zero** nas 4 Hero Cards (lossless OK, D1). O diff fica no fundo da biblioteca e nos 1–2 px de contorno das molduras |
| level5 | 25.0–26.9 dB | 3.2–5.0% | **Zero** na arte das cartas (lossless OK). O diff está em fumaça e folhas (aleatórias), no fundo outonal e nos contornos da moldura |
| map | 25.1–26.2 dB | 2.4–3.3% | Pino do herói com **zero** (lossless). O diff fica na arte pintada do mapa e no contorno dos medalhões de cadeado |
| menu / settings | 12–21 dB | 10–42% | Dominado pelo sorteio de fundo e herói (ruído conhecido); não serve para medir |

## Inspeção visual (ampliada 1.2–2.4x, NEAREST)
- Medalhão de cadeado do mapa, ícones de Poder (torre, ampulheta, mão), barra superior do mapa e da Coleção (seta, placa, gema, folhas), estrelas e cadeado dos cartões da Coleção, logo do menu (texto pintado "Claw & Crown") e painel de Configurações (bordas, gemas, placas, X): **indistinguíveis** do antes. Sem blocos, sem borrão nas bordas e sem banding visível nos degradês.
- As diferenças do mapa de calor nos contornos são de ~1 px e não aparecem na ampliação.

## Para a rodada 2 (ETC2 nos fundos opacos + sem mipmaps)
Mandar os mesmos pares e incluir, se possível, um par **sem o sorteio** do menu (fundo e herói fixos, ou seed) para dar para medir o menu. Vou olhar com atenção os degradês de céu e água (o ETC2 tende a criar banding) e o fundo da Coleção em 360x640 (sem mipmaps pode surgir serrilhado ao reduzir).
