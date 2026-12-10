# Revisao W2.6 bloco 1 - reenvio (tremor), Lupa

Veredito: APROVADO.

Capturas: docs/visual-reference/gameplay_w26/wiggle_after_{360x640,640x360}_pt_{0,1,2}.png (1,5x).

Medicao (640x360, correlacao da carta coberta, frame 0 como referencia):
- frame 1: +9 px de captura = +6,0 px de design em relacao ao frame 0 (esperado: -3,0 -> +3,0 = 6,0). OK.
- frame 2: +1 px de captura = ~0,7 a 1,2 px de design (esperado: -3,0 -> -1,8 = 1,2). OK.
- A carta da frente (coruja) e o resto do tabuleiro ficam parados (diff 0,00); so a carta coberta se move.
- Retrato 360x640: a carta coberta esta quase toda escondida pela da frente, mas o diff local so existe nela (8-12 de erro medio contra 0 nas vizinhas) e o sentido bate com a paisagem.
Balao "Essa carta esta coberta. Libere as de cima!" ausente no frame 0 (0,2 da duracao) e presente em 1 e 2, inteiro e sem corte nas duas orientacoes.

Nit (sem bloqueio): em retrato o deslocamento da carta coberta e pouco legivel por estar quase toda sob a carta de cima; aceitavel.
