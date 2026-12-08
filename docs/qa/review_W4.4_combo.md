# Revisao Lupa — W4.4 combos (Ponte), spec-combos-results.md §2 — 08/12
Capturas: docs/visual-reference/w4_4_combo/ (before sem popup; after_x2/x3/x5 x 4 vistas x PT/EN). So PC: pitch, shake, haptica, fala, janela de 7 s e Infinito nao sao verificaveis em captura (ficam para o aparelho; o Ponte relata run_tests 385 OK e smoke_combo OK, nao rodei).
## Veredito: DESVIO (1) + 2 nits
### Desvio
1. **A placa "COMBO xN" sobrepoe o balao do mascote** (a placa nasce sobre a Zona, no mesmo lugar do balao). x5 640x360 PT: "Tres iguais abrem o caminho" cortado ao meio pela placa (so a metade de cima das letras aparece); 740x360 EN: "Ready? Let's clear the board" idem; retrato 360x640 PT x5 e 360x800 EN x5: a placa cobre a ultima linha do balao ("Pronto? Vamos limpar o tabuleiro.", "Fico de olho aqui." encostado). O Ponte ja registrou a obs.; para mim e desvio porque as duas coisas ficam ilegiveis juntas. Esperado: nenhuma sobreposicao (>=4 dp). Opcoes: deslocar a placa para cima da moldura do Zona/centro (como na spec: "centrado na trinca"), ou segurar/ocultar o balao do mascote enquanto o popup existe, ou nao disparar a fala `combo` no mesmo instante. Arquivos: level_screen.gd `_show_combo_popup` (posicao) / mascote (balao).
### OK
- Texto "COMBO x2/x3/x5" cabe na pedra escura da placa A-3 (letras douradas legiveis, nao encostam nas fitas), igual em PT e EN; placa de ~125 dp em 640x360 e ~115 dp em retrato (spec: ~120/~110); so uma placa por captura (nao empilha). Pop/subida em movimento nao verificavel.
- Zona vazia nas capturas: a placa fica sobre o topo da Zona sem cobrir cartas (nao ha carta da Zona nestes quadros; conferir no aparelho com a Zona cheia, onde a spec manda subir a placa).
### Nits
- Em retrato 360x640 o rotulo tem ~8 dp de altura de caixa-alta (pequeno, mas legivel); se a placa pudesse crescer ~15% em retrato ficaria melhor.
- Em varios quadros o balao do mascote aparece vazio (so a moldura creme, sem texto); ja era assim no before, provavelmente instante entre falas.

---
## Reenvio (18:51): APROVADO (2 nits)
- Placa agora acima das FX e sem texto de balao cortado em 640x360 PT/EN e retrato (360x640 PT x2, 360x640 EN x5, 360x800 PT x5 e EN x3: balao escondido, so placa + explosao). Texto "COMBO xN" cabe na pedra e e legivel.
- Nit 1: em 740x360 (EN x5 e PT x5) ainda aparece uma lasca do balao ao lado esquerdo da placa ("I'll w..." cortado por baixo da explosao). Nao e texto cortado pela placa, mas e um fragmento visivel; se o balao "esconde" na entrada da placa, a captura pegou o fade; confirmar no aparelho que o balao some inteiro (ou animar a saida mais rapido).
- Nit 2: em retrato o rotulo (~8 dp) perde contraste sobre o brilho da explosao no quadro x2; legivel mas fraco. Se der, reforcar o contorno escuro do texto da placa.
