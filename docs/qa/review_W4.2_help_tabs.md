# Revisao Lupa — W4.2 Abas na Ajuda + vinhetas "Como jogar" (Trinca) — 08/12
Capturas: docs/visual-reference/help_w42/ (640x360, 740x360, 360x640, 360x800; PT e EN; todas as abas + `*_level_how`). Escala 2x (dp = px/2; 360x640 e 360x800 a 1,25x). Codigo: scripts/ui/help_panel.gd, scripts/ui/tutorial/how_to_play.gd.

## Veredito: DESVIOS (2 a corrigir, 3 nits)

### Desvios
1. **"Rever tutorial": o rotulo invade as faixas azuis da placa** (todas as abas "Como jogar" do menu, 640x360 PT e retrato). Medida (640x360 PT, aba 1): texto 462 px de largura (~231 dp) numa placa cujo miolo livre entre faixas e ~420 px; o "R" sobrepoe a faixa esquerda ~12 px (~6 dp) e o "l" toca a direita (<2 dp de folga). Esperado: folga >=6 dp entre texto e cada faixa (reduzir a fonte, encurtar o texto — PT "Rever tutorial" ja e curto — ou alargar a placa). Em retrato 360x640/360x800 o mesmo (placa ~120 dp, texto idem); em EN "Replay tutorial" e mais longo e deve ser pior (360x800 en_5: texto cobre as faixas). Arquivo: help_panel.gd (botao Rever tutorial).
2. **Vinheta 5 (Baralhos de Apoio): quadrado bege vazio** (pagina 4, "Os Baralhos de Apoio dao cartas extras"): ~50x50 dp de moldura em branco, sem carta nem as grades/contador que o HUD usa para o baralho de apoio (compare HUD: pilha com grade e numero). Parece placeholder. Esperado: o mesmo desenho do baralho de apoio do Level (grade + contador) ou uma carta de costas do pack. Arquivo: how_to_play.gd (asset `card_frame_standard_open` / `menu_plate_blank`).

### Nits
- Abas: arte `option_normal`/`option_highlight` OK (arte ~22 dp de altura, area de toque 30 dp = TAB_H, conforme o pedido; nao verificavel em captura). Mas a diferenca selecionada x nao selecionada e so um brilho dourado mais forte no contorno; texto igual nas duas. Em PT 640x360 aba 0 a diferenca mal se ve. Sugestao: tom do texto ou do miolo mais distinto.
- Retrato 360x800: a vinheta fica no terco superior e a legenda no meio, com ~25% do painel vazio embaixo; texto da aba Regras em EN ~11 dp (pequeno). Aceitavel, mas centralizar vinheta+legenda no espaco livre melhoraria.
- Vinhetas 1 e 4 (carta pequena sobre a ponta esquerda da barra): a carta que "entra" na zona fica encostada na borda esquerda da barra em vez de dentro de um slot; ok como instantaneo de animacao, confirmar no aparelho.

### Conferido OK
- Legendas sem corte e sem sobrepor a vinheta nos 4 tamanhos, PT e EN; estrelas de pagina (1/5…5/5) legiveis (~9 dp).
- Vinheta 3 (combo_burst) e vinheta 6 (3 poderes com rotulos Segurar/Desfazer/Embaralhar; EN Hold/Undo/Refresh) legiveis, icones ~40 dp.
- "Rever tutorial" aparece so na Ajuda do menu; `*_level_how` (Ajuda dentro do Level) nao tem o botao, como pedido. A aba Regras nao tem o botao (aceitavel).
- Texto da aba Regras igual ao glossario aprovado (W2.3).

---
## Reenvio (18:08): APROVADO nas capturas finais (640x360 PT, 360x640 EN); 740x360/360x800/demais ainda em regeneracao
- (1) "Rever tutorial": o texto agora cabe na pedra entre as faixas, sem tocar nelas. 640x360 PT (zoom 3x): folga visivel de ~8–9 dp de cada lado ate as faixas azuis (era -6 dp); 360x640 EN "Replay tutorial" tambem entre as faixas, folga ~6 dp. Placa esticada inteira, sem deformar. OK.
- (2) Vinheta 5: sem quadrado vazio; mesa de baralho com borda em leque/grade + face da proxima carta embaixo, igual ao baralho de apoio do HUD; a carta que sai aparece sobre a barra. OK (640 PT e 360x640 EN).
- Abas com fonte maior, legiveis; texto de Regras centrado na vertical.
- Nit que permanece: retrato 360x640/360x800 deixa a vinheta no terco superior e a legenda no meio, com ~30% do painel vazio abaixo.
- Pendente (so conferencia): as capturas 740x360, 360x800 e demais PT/EN que ainda tem data antiga (17:27) devem ser regeneradas; ao chegarem confirmo so que "Rever tutorial" nao invade as faixas nelas. Sem bloqueio.
