# Tutorial completo no PC, perfil novo - Lupa, 09/12

Arvore de trabalho com a mudanca da Trinca (balao sem rabicho), sem commit. APPDATA hermetico (dir temporario vazio; save real intocado).
Driver: docs/qa/tutorial_pc_fresh/drive_tutorial.gd. Capturas: docs/qa/tutorial_pc_fresh/NN_run1_{pt,en}_*.png (+ r16x9/ = 1a rodada PT).

## Limite do ambiente
A janela do Godot ficou em 2405x1353 (16:9, layout do 640x360) nas tres rodadas; `window_set_size` / `--resolution` nao deram 1480x720 nem 740x360.
NAO testei a proporcao 2,05:1 do Note9 nem 740x360. As conclusoes valem para 16:9 paisagem.

## Resultado: REPROVADO em 1 ponto (placa cobre carta jogavel); resto OK
Fluxo (PT e EN, perfil novo): Iniciar -> 9 passos em ordem (welcome, select, find_two, trio, zone_full, covered, take_this, undo, your_turn) -> tabuleiro limpo -> Nivel 1 abre. Sem travar. Sem erro.
- Textos: todos via Localizer, nenhuma chave crua (PT e EN). Passo 1 mostra "Toque para continuar".
- Balao sem rabicho: confirmado em todos os passos (so a placa dourada).
- Nenhuma fala de passo do tutorial foi ocultada: os 9 passos mostram placa, em PT e EN (a ocultacao de falas longas e do mascote, nao do tutorial; nada sumiu aqui).
- Maozinha/anel: no alvo certo em todos os passos com alvo (carta c0, c6, Zona, carta coberta c3, carta c1, botao Desfazer). Nos passos sem alvo (welcome, your_turn) a mao fica escondida.
- tutorial_done: `"tutorial_done": true` gravado no save.json do perfil ao fim (PT e EN).
- Reabrir (mesmo APPDATA): menu mostra so Iniciar/Opcoes/Sair, tutorial_done=true no inicio; o tutorial nao reaparece. (Meu driver esperava abrir fase direto pelo Iniciar, mas o Iniciar abre o mapa; nao e bug.) Nao cliquei Iniciar -> Nivel 1 -> verificar manualmente se quiser.

## Desvio
| Elemento | Medida atual | Esperado | Onde |
|---|---|---|---|
| Placa do tutorial no canto sup. esq. (passos tut_find_two, tut_trio, tut_zone_full; PT e EN) | placa x=106..288(PT 181,8 largura) / ate 347 (zone_full 240,8), y=29..61 (unid. de canvas 640x360); a carta livre c1 fica em x=270..329, y=25..84: sobreposicao ~18 a ~77 un. em x (30-100% conforme a fala; em zone_full a placa cobre quase toda a metade esquerda de c1) | placa nao cobre carta jogavel (c1 e o alvo do passo tut_take_this logo depois) | capturas 04, 07, 08 (_pt e _en); logica de posicao do balao em scripts/ui/tutorial/tutorial_director.gd (a placa escolhe canto sup. esq. mas nao evita c1 no tabuleiro 2) |
No passo tut_undo a placa tambem fica no canto sup. esq., mas c1 ja voltou para a Zona (nada coberto).
Nit: nos passos "tap" com a placa no fundo (welcome, covered) o "Toque para continuar" fica logo abaixo da placa, sobre a moldura da Zona/fundo; legivel.

## Posicao de referencia
docs/visual-reference/bubble_no_tail/user_target_position.png: o usuario circulou a faixa sup.-esquerda (entre voltar/relogio e a moldura). Interpretei como "placa nessa faixa". No tutorial a placa fica nessa faixa nos passos de cima, mas e preciso confirmar com o usuario se era posicao desejada ou a evitar.


---
# Rodada 2 - apos a correcao da Trinca (placa sem cobrir carta/mao)

Capturas: docs/qa/tutorial_pc_fresh/v_16x9/ (janela 1280x720), v_r2/ (1480x720 = 2,05:1 do Note9), v_r3/ (740x360); PT e EN, perfil novo (APPDATA temp) em cada rodada.
Janela agora no tamanho certo via `--window=WxH` (ver ROTEIRO.md). O tutorial tem 9 passos (nao 10); todos percorridos.
Referencia do usuario (circulo = posicao DESEJADA): placa no canto sup. esq.

## Resultado
- c1 / mao: **corrigido**. Placa fixa em (48, 1), canto sup. esq., nas tres janelas; nenhum passo flagrou sobreposicao com carta jogavel, botao ou a mao (checagem automatica no driver + olho em tut_find_two, tut_trio, tut_zone_full). 0 issues em 6 rodadas.
- Posicao = a do circulo do usuario (canto sup. esq., ao lado do botao voltar). OK.
- Fala nunca some: 9/9 passos com placa em PT e EN em 1280x720, 1480x720 e 740x360. Sem chave crua. tutorial_done=true ao fim em todas.
- 1480x720 e 740x360: placas de 2 linhas, texto dentro da moldura, legivel (fonte menor em "Cartas escuras estao cobertas...", ok).

## Desvio novo (so 16:9 / 1280x720)
Em 1280x720 (tamanho padrao da janela do PC) a placa tem altura fixa ~49,5 un e as falas quebram em 3 linhas; a 1a e a 3a linha saem por cima das folhas/borda da moldura (texto sobre a decoracao, 1a linha cortada ao meio).
- PT: tut_welcome, tut_select, tut_zone_full, tut_covered, tut_undo ("Ops! Desfazer devolve a ultima carta."), tut_your_turn.
- EN: tut_select, tut_zone_full, tut_covered, tut_your_turn.
- Esperado: placa cresce para 3 linhas (ou a fonte encolhe) com o texto inteiro dentro da moldura, como em 1480x720 e 740x360.
- Capturas: v_16x9/02,03,07..12 (_pt e _en). Dono: Trinca (tutorial_director.gd / SpeechBubble).
Nit: a placa comeca em y=1, colada ao topo da tela (folhas decorativas cortadas pela borda). Em 1480x720/740x360 tambem.


---
# Rodada 3 - apos "texto nunca sai da placa" (Trinca)

Capturas: docs/qa/tutorial_pc_fresh/v2_16x9/ (1280x720), v2_r2/ (1480x720), v2_r3/ (740x360); PT e EN, perfil novo (APPDATA temp) em cada uma das 6 rodadas.

## Resultado: APROVADO (placa) + 1 artefato encontrado (nao e da placa)
- 9/9 passos em PT e EN nas 3 janelas, sem travar, sem chave crua, tutorial_done=true ao fim. 0 issues do driver (placa x carta jogavel, botao, mao).
- 1280x720: em todas as falas o texto fica inteiro dentro da moldura (sem vazar nas folhas); as falas de 3 linhas foram para a barra da Zona, o meio-baixo do tabuleiro ou a placa cresceu. Verificado nas 18 capturas.
- Nit anterior (y=1 colado ao topo) segue: placa de 2/3 linhas em y=1; as de 1 linha em y=3 (respiro ok); undo em y=21 no 1280.

## (1) Retangulo escuro translucido sob a seta Voltar - ARTEFATO
- Medida: ~x 38-184, y 92-232 px em 1280x720 (canvas 19..92 x 46..116, 73x69,8 un.), fundo escuro ~28% de opacidade, cantos arredondados, bem fraco.
- E o **ClockShadow**: a sombra projetada do relogio (`hud.ClockShadow`, TextureRect criado em level_screen.gd ~1206-1211 por `_make_drop_shadow(clock_texture...)`). No tutorial o relogio (ClockPill) e escondido, mas a sombra nao: `level_screen.gd:4609` esconde so `["StarsPill", "ClockPill"]`. Sobra a sombra sem relogio por cima. Reproduzido com probe (docs/qa/tutorial_pc_fresh/probe_dark_rect.gd; captura probe_dark_rect_crop.png); a lista de Controls sob o retangulo so tem ClockShadow (alem de fundo/quadro/mascote).
- Esperado: "ClockShadow" escondido junto com ClockPill no tutorial (como ja faz `_show_error`, level_screen.gd:6051, que lista os tres). Dono: Trinca (level_screen.gd:4609). Aparece em todas as resolucoes, mais evidente em 1280x720.

## (2) Quantas vezes a placa sai do canto (48, 1..3)
| Janela | PT | EN |
|---|---|---|
| 1280x720 | 5 de 9 fora do canto (welcome, select, zone_full, covered, undo) | 6 de 9 (select, trio, zone_full, covered, undo, your_turn) |
| 1480x720 | 0 de 9 | 0 de 9 |
| 740x360 | 0 de 9 | 0 de 9 |
No 1280x720 o pulo e frequente (5-6 trocas de posicao nos 9 passos, ex. PT: baixo, baixo, canto, canto, meio, baixo, canto, topo-meio, canto). Posicoes usadas: canto sup. esq. (48,1..3); barra da Zona (198,300); meio-baixo do tabuleiro (~250-265,234); topo-meio (106,21). So 1280x720 incomoda; em 2,05:1 (Note9 e 740x360) a placa fica sempre no canto, como no print do usuario.
