# Revisão W2.3 — Glossário PT (Lupa, QA) — 08/12/2026

Entrega do Vitral: `scripts/ui/localizer.gd` (29 chaves, só `pt`), `CONTEXT.md`. Capturas em `docs/visual-reference/w2_3_glossary/{before,after}`.

**Veredito: APROVADO com 1 pendência de captura e 1 nit.**

## Verificações
| Item | Resultado | Como |
|---|---|---|
| Nenhum termo EN nas strings PT | OK | Varredura por regex dos valores `pt` (263 de 265 de uma linha) contra Clearing/Zone/Reserve/Support/Deck/Hold/Undo/Refresh/Power/Endless/Hero/Level/Reset etc.: zero ocorrências. As 2 multilinha (incl. `help_text`) foram lidas à mão. |
| EN idêntico ao antes | OK | Ajuda EN (6 capturas): diff de pixel = 0. Settings EN: o diff fica só no fundo animado (fumaça e pessoas no cais do menu; tabuleiro e ambiente no Level). O texto EN é idêntico (recortes comparados). |
| Ajuda PT sem corte nem estouro | OK | 360x640, 360x800 e 640x360, no menu e no Level: 3 parágrafos dentro do painel, com margem inferior (~30 px a 1.25x em retrato). |
| Balão do HUD sem corte | OK | "Junte 3 na Zona de Limpeza!" inteiro em 360x640/740/800 (`after_hud0_*`), alinhado como o antes. |
| Settings "Apagar progresso" cabendo | OK | 640x360 e 360x640: o texto cabe no botão, com folga maior que "Resetar progresso". |
| Diffs do HUD e do Settings no Level | Esperado | O tabuleiro é sorteado e o ambiente é animado. Não houve deslocamento de layout. |

## Pendência (pedido de captura, não bloqueia)
- `hero_card_new_title`: "Nova Hero Card!" (15) → "Nova Carta de Herói!" (20 caracteres). Não há captura. Pedido: revelação da Hero Card em PT, 360x640 e 640x360, para confirmar que o título cabe na placa.

## Nit
- Ajuda em retrato: "enviá-la" quebra na linha como "enviá-" / "la" (`after_help_pt_*_portrait_*`). É uma quebra legítima no hífen, mas fica feia. Opcional: reordenar a frase para não terminar a linha em ênclise (ex.: "Toque numa carta disponível e ela vai para a Zona de Limpeza."). Fica a critério do dono.

## Contexto do aparelho
Na build instalada no Note9 (eb3878b), os balões do mascote ainda mostravam "Reserve", "Refresh", "Hold", "Undo" e "Support Decks" (`docs/qa/w0/note9_*`). Essas são exatamente as chaves `mascot_tip_*` que esta entrega corrige. Vale reconferir no aparelho no próximo export.
