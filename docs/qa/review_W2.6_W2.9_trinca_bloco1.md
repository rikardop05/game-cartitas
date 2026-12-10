# Revisão bloco 1 da Trinca — W2.6 (carta coberta) + W2.9 (haptics) — Lupa, QA — 08/12/2026

Capturas: `docs/visual-reference/gameplay_w26/covered_after_*_{0_idle,1_wiggle,2_hint}.png` (24: 360x640, 360x800, 640x360, 740x360 a 1.5x, PT e EN).

**Veredito: APROVADO no balão; falta 1 evidência visual (o tremor).**

| Item | Resultado |
|---|---|
| Balão "Essa carta está coberta. Libere as de cima!" / "That card is covered. Clear the ones on top!" | OK. No mesmo balão da dica inicial do Ace, numa linha só, dentro da tela nos 4 tamanhos, PT e EN (360x640 PT: x 128–420 de 540; 360x800 EN: x 128–430) |
| Sem penalidade | OK no que a tela mostra: o tabuleiro, a bandeja, os poderes e o relógio não mudam entre idle, wiggle e hint, exceto as folhas animadas e o relógio correndo |
| Tremor da carta | **SEM EVIDÊNCIA.** No diff idle→wiggle (limiar 40, 360x640 PT e 640x360 PT), as únicas diferenças são o texto do balão e as folhas. Nenhuma carta está fora do lugar, porque a captura saiu depois do fim do tween (`BLOCKED_SHAKE_SECONDS`). O código (`_wiggle_card_face`, só no filho de face, com kill do tween anterior) está correto. Pedido: 1 captura no meio do tween (ex.: ~1/5 da duração, com a face em −BLOCKED_SHAKE_PX), PT 360x640 e 640x360, ou uma tira de 3 quadros. Não precisa repetir o resto |
| Limite de 3 dicas | Coberto pelo teste (`hint_count`/`note_hint`, salvo); não há captura da 4ª vez sem balão, e não é necessária |

## W2.9 haptics (Trinca)
- Não tem parte visual além da linha "Vibração" da Vitral (já aprovada em `review_W2.9_haptics.md`, com o rótulo "Inclinação").
- A vibração real fica para o Note9, com o APK do tronco da Forja e o aparelho destravado.

## Observação
As capturas da Trinca não mostram o nome sob os poderes (W2.2 da Vitral). Elas foram feitas antes da integração, e não é desvio desta entrega. Depois do merge, vale 1 captura de regressão do balão junto com os nomes em 360x640.
